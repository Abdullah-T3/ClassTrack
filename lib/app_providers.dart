import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import 'repositories/device/device_repositories.dart';
import 'repositories/firebase/firebase_auth_repository.dart';
import 'repositories/firebase/firestore_attendance_repository.dart';
import 'repositories/firebase/firestore_class_repository.dart';
import 'repositories/firebase/firestore_quiz_repository.dart';
import 'repositories/firebase/firestore_session_repository.dart';
import 'repositories/repositories.dart';
import 'services/attendance_service.dart';
import 'services/server_clock.dart';
import 'viewmodels/auth_view_model.dart';
import 'viewmodels/settings_view_model.dart';

/// The composition root: the one place that knows which concrete class
/// stands behind each repository interface.
///
/// Everything else in the app asks for the abstract type
/// (`context.read<ClassRepository>()`), so swapping Firebase for a fake, or
/// for another backend, means changing only this file (dependency inversion).
List<SingleChildWidget> buildAppProviders() {
  final auth = FirebaseAuth.instance;
  final db = FirebaseFirestore.instance;

  return [
    // ---- Repositories (Firebase) ----
    Provider<AuthRepository>(create: (_) => FirebaseAuthRepository(auth, db)),
    Provider<ClassRepository>(create: (_) => FirestoreClassRepository(db)),
    Provider<QuizRepository>(create: (_) => FirestoreQuizRepository(db)),
    Provider<SessionRepository>(create: (_) => FirestoreSessionRepository(db)),
    Provider<AttendanceRepository>(
      create: (_) => FirestoreAttendanceRepository(db),
    ),

    // ---- Repositories (device) ----
    Provider<LocationRepository>(
      create: (_) => const GeolocatorLocationRepository(),
    ),
    Provider<QrScanRepository>(
      create: (_) => MlKitQrScanRepository(),
      dispose: (_, repository) {
        if (repository is MlKitQrScanRepository) repository.dispose();
      },
    ),
    Provider<ImageSourceRepository>(create: (_) => ImagePickerImageSource()),
    Provider<SettingsRepository>(
      create: (_) => SharedPrefsSettingsRepository(),
    ),
    Provider<SecureStorageRepository>(
      create: (_) => const FlutterSecureStorageRepository(),
    ),
    Provider<ConnectivityRepository>(
      create: (_) => const DnsConnectivityRepository(),
    ),
    Provider<ShareRepository>(create: (_) => const SystemShareRepository()),
    Provider<ServerTimeRepository>(
      create: (_) => const HttpServerTimeRepository(),
    ),

    // ---- Services ----
    // Created at start-up (lazy: false) so the offset is usually measured
    // before the first session is opened.
    Provider<ServerClock>(
      lazy: false,
      create: (context) =>
          ServerClock(context.read<ServerTimeRepository>())..sync(),
    ),
    Provider<AttendanceService>(
      create: (context) => AttendanceService(
        context.read<AttendanceRepository>(),
        context.read<ConnectivityRepository>(),
        clock: context.read<ServerClock>().now,
      ),
    ),

    // ---- App-wide ViewModels ----
    ChangeNotifierProvider<AuthViewModel>(
      create: (context) => AuthViewModel(
        context.read<AuthRepository>(),
        context.read<SecureStorageRepository>(),
      ),
    ),
    ChangeNotifierProvider<SettingsViewModel>(
      create: (context) =>
          SettingsViewModel(context.read<SettingsRepository>()),
    ),
  ];
}

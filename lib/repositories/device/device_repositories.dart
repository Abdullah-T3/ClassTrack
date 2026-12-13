import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_mlkit_barcode_scanning/google_mlkit_barcode_scanning.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/failures.dart';
import '../../models/models.dart';
import '../repositories.dart';

/// Repositories backed by the phone itself: GPS, the camera/gallery, the
/// on-device ML Kit model, local storage and the network state.

// ------------------------------------------------------------- location ----

class GeolocatorLocationRepository implements LocationRepository {
  const GeolocatorLocationRepository();

  @override
  Future<LocationFix> getCurrentLocation() async {
    // The permission flow, in the order Geolocator requires:
    // 1. Is the location service (GPS) switched on?
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const AppFailure(FailureType.locationOff);
    }
    // 2. What is the current permission?
    var permission = await Geolocator.checkPermission();
    // 3. If it was never granted, ask once.
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        throw const AppFailure(FailureType.permissionDenied);
      }
    }
    // 4. "Don't ask again": only system Settings can change it now.
    if (permission == LocationPermission.deniedForever) {
      throw const AppFailure(FailureType.permissionDeniedForever);
    }
    // 5. Read the position, with a limit so the UI never waits forever.
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      return LocationFix(
        latitude: position.latitude,
        longitude: position.longitude,
        accuracy: position.accuracy,
        // Android sets this when a fake GPS app supplied the position.
        isMocked: position.isMocked,
      );
    } on TimeoutException {
      throw const AppFailure(FailureType.locationTimeout);
    } on LocationServiceDisabledException {
      throw const AppFailure(FailureType.locationOff);
    } catch (error) {
      throw AppFailure(FailureType.locationTimeout, error.toString());
    }
  }

  @override
  Future<void> openAppSettings() => Geolocator.openAppSettings();

  @override
  Future<void> openLocationSettings() => Geolocator.openLocationSettings();
}

// ------------------------------------------------------- AI: QR scanning ----

/// The AI capability (P6): Google ML Kit's on-device barcode model reads the
/// class join code from a photo. Nothing is uploaded; it works offline.
class MlKitQrScanRepository implements QrScanRepository {
  // One scanner is reused, so only the first scan pays to load the model.
  BarcodeScanner? _scanner;

  @override
  Future<QrScanResult> scan(String imagePath) async {
    final scanner = _scanner ??= BarcodeScanner(
      formats: [BarcodeFormat.qrCode],
    );
    // The stopwatch measures the model's latency for the performance report.
    final stopwatch = Stopwatch()..start();
    final List<Barcode> barcodes;
    try {
      barcodes = await scanner.processImage(InputImage.fromFilePath(imagePath));
    } catch (error) {
      throw AppFailure(FailureType.noQrFound, error.toString());
    } finally {
      stopwatch.stop();
    }
    for (final barcode in barcodes) {
      final value = barcode.rawValue;
      if (value != null && value.trim().isNotEmpty) {
        return QrScanResult(
          value: value.trim(),
          latencyMs: stopwatch.elapsedMilliseconds,
        );
      }
    }
    throw const AppFailure(FailureType.noQrFound);
  }

  /// Frees the native model. Called when the app's providers are disposed.
  Future<void> dispose() async {
    await _scanner?.close();
    _scanner = null;
  }
}

class ImagePickerImageSource implements ImageSourceRepository {
  ImagePickerImageSource({ImagePicker? picker})
    : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<String?> pickImage({required bool fromCamera}) async {
    try {
      // The camera source opens the system camera app, so ClassTrack itself
      // does not need the CAMERA permission (least privilege).
      final file = await _picker.pickImage(
        source: fromCamera ? ImageSource.camera : ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 90,
      );
      return file?.path;
    } catch (error) {
      throw AppFailure(FailureType.unknown, error.toString());
    }
  }
}

// ------------------------------------------------------- local settings ----

/// Non-sensitive preferences in SharedPreferences.
class SharedPrefsSettingsRepository implements SettingsRepository {
  static const _darkModeKey = 'dark_mode';
  static const _lastClassKey = 'last_class_id';

  @override
  Future<bool?> getDarkMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_darkModeKey);
  }

  @override
  Future<void> setDarkMode(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_darkModeKey, value);
  }

  @override
  Future<String?> getLastClassId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_lastClassKey);
  }

  @override
  Future<void> setLastClassId(String classId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastClassKey, classId);
  }
}

/// Personal data in the Android Keystore-backed secure storage. Login tokens
/// are never stored by the app at all: Firebase Auth keeps the session.
class FlutterSecureStorageRepository implements SecureStorageRepository {
  const FlutterSecureStorageRepository([
    this._storage = const FlutterSecureStorage(),
  ]);

  static const _lastEmailKey = 'last_email';

  final FlutterSecureStorage _storage;

  @override
  Future<String?> getLastEmail() => _storage.read(key: _lastEmailKey);

  @override
  Future<void> setLastEmail(String email) =>
      _storage.write(key: _lastEmailKey, value: email);
}

// --------------------------------------------------------- connectivity ----

/// Checks for a working connection by resolving the Firestore host.
class DnsConnectivityRepository implements ConnectivityRepository {
  const DnsConnectivityRepository();

  @override
  Future<bool> isOnline() async {
    try {
      final result = await InternetAddress.lookup(
        'firestore.googleapis.com',
      ).timeout(const Duration(seconds: 4));
      return result.isNotEmpty && result.first.rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }
}

// ---------------------------------------------------------- server time ----

/// Reads the HTTP "Date" header of Firestore's own host. Every HTTPS
/// response carries it, so no sign-in, Firestore read or write is needed.
class HttpServerTimeRepository implements ServerTimeRepository {
  const HttpServerTimeRepository();

  static final Uri _host = Uri.https('firestore.googleapis.com', '/');

  @override
  Future<DateTime> fetchServerTime() async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    try {
      final request = await client.headUrl(_host);
      final response = await request.close().timeout(
        const Duration(seconds: 5),
      );
      await response.drain<void>();
      final date = response.headers.date;
      if (date == null) throw const AppFailure(FailureType.unknown);
      return date;
    } finally {
      client.close(force: true);
    }
  }
}

// ---------------------------------------------------------------- share ----

/// The Android share sheet, through the share_plus package. The file is
/// built in memory; share_plus writes a temporary copy to the app's private
/// cache so the receiving app can read it.
class SystemShareRepository implements ShareRepository {
  const SystemShareRepository();

  @override
  Future<bool> shareTextFile({
    required String fileName,
    required String mimeType,
    required String content,
    String? subject,
  }) async {
    final file = XFile.fromData(
      utf8.encode(content),
      mimeType: mimeType,
      name: fileName,
    );
    final result = await SharePlus.instance.share(
      ShareParams(
        files: [file],
        fileNameOverrides: [fileName],
        subject: subject,
      ),
    );
    // Android often cannot tell whether the user shared ("unavailable"),
    // so only an explicit dismissal counts as not shared.
    return result.status != ShareResultStatus.dismissed;
  }
}

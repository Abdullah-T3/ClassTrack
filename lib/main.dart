import 'package:firebase_core/firebase_core.dart';
import 'dart:ui' show FramePhase, FrameTiming;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'app_providers.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (const bool.fromEnvironment('PERF')) {
    SchedulerBinding.instance.addTimingsCallback((List<FrameTiming> timings) {
      for (final t in timings) {
        debugPrint('FT ${t.buildDuration.inMicroseconds} '
            '${t.rasterDuration.inMicroseconds} '
            '${t.totalSpan.inMicroseconds} '
            '${t.timestampInMicroseconds(FramePhase.rasterFinish)}');
      }
    });
  }

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (error) {
    // NFR3: never crash. Without Firebase the app explains what is missing.
    runApp(_FirebaseNotConfiguredApp(detail: error.toString()));
    return;
  }

  runApp(
    MultiProvider(providers: buildAppProviders(), child: const ClassTrackApp()),
  );
}

/// Shown only when Firebase could not start, which in practice means
/// `flutterfire configure` has not been run for this project yet.
class _FirebaseNotConfiguredApp extends StatelessWidget {
  const _FirebaseNotConfiguredApp({required this.detail});

  final String detail;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.cloud_off, size: 48),
                const SizedBox(height: 16),
                const Text(
                  'Firebase is not set up yet',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Run "flutterfire configure" in the project folder, then '
                  'start the app again.',
                ),
                const SizedBox(height: 16),
                Text(detail, style: const TextStyle(fontSize: 12)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

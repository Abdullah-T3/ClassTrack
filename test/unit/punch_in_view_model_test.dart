import 'package:classtrack/core/failures.dart';
import 'package:classtrack/core/strings.dart';
import 'package:classtrack/models/models.dart';
import 'package:classtrack/services/attendance_service.dart';
import 'package:classtrack/viewmodels/punch_in_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fakes.dart';
import '../fakes/test_data.dart';

/// PunchInViewModel tested with fake repositories (constructor injection).
void main() {
  late FakeAttendanceRepository attendance;
  late FakeConnectivityRepository connectivity;
  late FakeLocationRepository location;

  setUp(() {
    attendance = FakeAttendanceRepository();
    connectivity = FakeConnectivityRepository();
    location = FakeLocationRepository(fix: fixAt(12));
  });

  PunchInViewModel build({AttendanceSession? session}) {
    return PunchInViewModel(
      AttendanceService(attendance, connectivity, clock: () => testNow),
      location,
      session: session ?? testSession(),
      student: testStudent,
      clock: () => testNow,
    );
  }

  test('U9: inside the radius -> ready, then PUNCH IN is accepted', () async {
    final viewModel = build();
    await viewModel.ready;

    expect(viewModel.state, PunchState.readyInside);
    expect(viewModel.distance, closeTo(12, 0.01));
    expect(viewModel.canPunch, isTrue);

    await viewModel.punchIn();

    expect(viewModel.state, PunchState.accepted);
    expect(viewModel.statusMessage, AppStrings.attendanceRecorded);
    expect(attendance.records, hasLength(1));
    expect(viewModel.record!.status, AttendanceStatus.present);
  });

  test(
    'U10: outside the radius -> PUNCH IN is rejected with the message',
    () async {
      location.fix = fixAt(64);
      final viewModel = build();
      await viewModel.ready;

      expect(viewModel.state, PunchState.readyOutside);
      expect(viewModel.isInside, isFalse);

      await viewModel.punchIn();

      expect(viewModel.state, PunchState.rejectedOutside);
      expect(viewModel.statusMessage, 'Outside allowed area');
      expect(
        attendance.records.values.single.status,
        AttendanceStatus.rejected,
      );
    },
  );

  test(
    'a session that has already expired never asks for the location',
    () async {
      final viewModel = build(
        session: testSession(
          startTime: testNow.subtract(const Duration(minutes: 5)),
        ),
      );
      await viewModel.ready;

      expect(viewModel.state, PunchState.expired);
      expect(viewModel.statusMessage, AppStrings.sessionExpired);
      expect(location.calls, 0);
      expect(viewModel.canPunch, isFalse);
    },
  );

  test('a student with a record sees "Already recorded"', () async {
    attendance.seed(testRecord());
    final viewModel = build();
    await viewModel.ready;

    expect(viewModel.state, PunchState.alreadyRecorded);
    expect(viewModel.statusMessage, AppStrings.alreadyRecorded);
    expect(viewModel.record, isNotNull);

    await viewModel.punchIn();
    expect(attendance.submitCalls, 0);
  });

  test('tapping twice saves only one record', () async {
    final viewModel = build();
    await viewModel.ready;

    await viewModel.punchIn();
    await viewModel.punchIn();

    expect(attendance.records, hasLength(1));
    expect(attendance.submitCalls, 1);
  });

  test(
    'permission denied, blocked and GPS off each have their own state',
    () async {
      location.failure = const AppFailure(FailureType.permissionDenied);
      final denied = build();
      await denied.ready;
      expect(denied.state, PunchState.permissionNeeded);
      expect(denied.statusMessage, AppStrings.permissionNeeded);

      location.failure = const AppFailure(FailureType.permissionDeniedForever);
      final blocked = build();
      await blocked.ready;
      expect(blocked.state, PunchState.permissionBlocked);
      await blocked.openSettings();
      expect(location.openedAppSettings, isTrue);

      location.failure = const AppFailure(FailureType.locationOff);
      final gpsOff = build();
      await gpsOff.ready;
      expect(gpsOff.state, PunchState.locationOff);
      await gpsOff.openSettings();
      expect(location.openedLocationSettings, isTrue);
    },
  );

  test('after the permission is granted, refreshLocation recovers', () async {
    location.failure = const AppFailure(FailureType.permissionDenied);
    final viewModel = build();
    await viewModel.ready;
    expect(viewModel.state, PunchState.permissionNeeded);

    location.failure = null;
    await viewModel.refreshLocation();

    expect(viewModel.state, PunchState.readyInside);
  });

  test('a mock location disables the button and saves nothing', () async {
    location.fix = fixAt(5, isMocked: true);
    final viewModel = build();
    await viewModel.ready;

    expect(viewModel.state, PunchState.mockLocation);
    expect(viewModel.canPunch, isFalse);
    await viewModel.punchIn();
    expect(attendance.records, isEmpty);
  });

  test('offline: shows "No internet connection" and saves nothing', () async {
    final viewModel = build();
    await viewModel.ready;
    connectivity.online = false;

    await viewModel.punchIn();

    expect(viewModel.state, PunchState.noInternet);
    expect(viewModel.statusMessage, AppStrings.noInternet);
    expect(attendance.records, isEmpty);
  });

  test(
    'when the countdown ends the screen moves to "Session expired"',
    () async {
      final viewModel = build();
      await viewModel.ready;

      viewModel.onTimerFinished();

      expect(viewModel.state, PunchState.expired);
      await viewModel.punchIn();
      expect(attendance.records, isEmpty);
    },
  );

  test(
    'an accepted result is not overwritten when the countdown ends',
    () async {
      final viewModel = build();
      await viewModel.ready;
      await viewModel.punchIn();

      viewModel.onTimerFinished();

      expect(viewModel.state, PunchState.accepted);
    },
  );
}

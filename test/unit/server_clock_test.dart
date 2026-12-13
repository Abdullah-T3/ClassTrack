import 'package:classtrack/repositories/repositories.dart';
import 'package:classtrack/services/server_clock.dart';
import 'package:flutter_test/flutter_test.dart';

/// Returns a fixed server time, or throws when [fail] is set.
class _FakeServerTime implements ServerTimeRepository {
  _FakeServerTime(this.serverTime);

  DateTime serverTime;
  bool fail = false;

  @override
  Future<DateTime> fetchServerTime() async {
    if (fail) throw Exception('offline');
    return serverTime;
  }
}

void main() {
  // The phone's clock, frozen so the results are exact.
  final phoneTime = DateTime.utc(2026, 12, 14, 10, 0, 0);

  test('before syncing, the server clock is the phone clock', () {
    final clock = ServerClock(
      _FakeServerTime(phoneTime),
      deviceClock: () => phoneTime,
    );
    expect(clock.isSynced, isFalse);
    expect(clock.now(), phoneTime);
  });

  test('a phone 72 s slow is corrected to the server time', () async {
    // The emulator used in testing was 72 s behind Google's servers.
    final server = phoneTime.add(const Duration(seconds: 72));
    final clock = ServerClock(
      _FakeServerTime(server),
      deviceClock: () => phoneTime,
    );

    await clock.sync();

    expect(clock.isSynced, isTrue);
    // +72 s, plus 0.5 s because the HTTP Date header drops the milliseconds.
    expect(clock.offset, const Duration(seconds: 72, milliseconds: 500));
    expect(
      clock.now(),
      phoneTime.add(const Duration(seconds: 72, milliseconds: 500)),
    );
  });

  test('a phone that is fast gets a negative offset', () async {
    final server = phoneTime.subtract(const Duration(seconds: 30));
    final clock = ServerClock(
      _FakeServerTime(server),
      deviceClock: () => phoneTime,
    );

    await clock.sync();

    expect(clock.offset, const Duration(seconds: -29, milliseconds: -500));
  });

  test('a failed sync keeps the last good offset', () async {
    final repository = _FakeServerTime(
      phoneTime.add(const Duration(seconds: 10)),
    );
    final clock = ServerClock(repository, deviceClock: () => phoneTime);
    await clock.sync();
    final before = clock.offset;

    repository.fail = true;
    await clock.sync();

    expect(clock.offset, before);
    expect(clock.isSynced, isTrue);
  });
}

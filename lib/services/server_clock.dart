import '../core/attendance_logic.dart';
import '../repositories/repositories.dart';

/// The time on Google's servers, as well as the phone can estimate it.
///
/// Why: a session's start and expiry are written from the teacher's phone,
/// but the Security Rules compare them with the server's clock
/// (`request.time`). A phone whose clock is wrong by a minute would create a
/// session that, for the server, ends a minute early or late, and its
/// countdown would disagree with what the server accepts.
///
/// [sync] measures the difference (the offset) between the server and this
/// phone once; [now] is then the phone's time corrected by that offset.
/// Every ViewModel and countdown gets [now] as its [Clock].
class ServerClock {
  ServerClock(this._serverTime, {Clock? deviceClock})
    : _device = deviceClock ?? DateTime.now;

  final ServerTimeRepository _serverTime;
  final Clock _device;

  Duration _offset = Duration.zero;
  bool _synced = false;

  /// Server time minus phone time. Zero until [sync] succeeds.
  Duration get offset => _offset;

  /// Whether at least one [sync] has succeeded.
  bool get isSynced => _synced;

  /// The estimated server time. Use it as a [Clock].
  DateTime now() => _device().add(_offset);

  /// Measures the offset. A failure (for example no internet) keeps the
  /// previous offset, so the app still works with the phone's own clock.
  Future<void> sync() async {
    try {
      final sent = _device();
      final server = await _serverTime.fetchServerTime();
      final received = _device();
      // The server's answer describes a moment in the middle of the round
      // trip. Its "Date" header has whole seconds (rounded down), so on
      // average the real time is half a second later.
      final roundTrip = received.difference(sent);
      final serverAtReceive = server.add(
        roundTrip ~/ 2 + const Duration(milliseconds: 500),
      );
      _offset = serverAtReceive.difference(received);
      _synced = true;
    } catch (_) {
      // Keep the last known offset.
    }
  }
}

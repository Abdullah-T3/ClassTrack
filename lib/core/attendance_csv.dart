import '../models/models.dart';

/// One line of a session export: an enrolled student and what happened.
class AttendanceExportRow {
  const AttendanceExportRow({
    required this.studentName,
    required this.studentNumber,
    required this.status,
    this.record,
    this.score,
  });

  final String studentName;
  final String studentNumber;
  final AttendanceStatus status;

  /// Null for a student who has no record (counted as absent).
  final AttendanceRecord? record;

  /// Quiz score out of 5, or null.
  final int? score;
}

/// Builds the CSV file of one session's results. Pure Dart, so it is unit
/// tested without Flutter.
///
/// * UTF-8 with a byte order mark, so Excel shows Arabic names correctly.
/// * CRLF line endings and quoted fields (RFC 4180).
/// * Text that a spreadsheet would run as a formula (starting with =, +, -,
///   @, tab or carriage return) is prefixed with an apostrophe. Student
///   names are typed by students, so this stops "CSV injection".
class AttendanceCsv {
  const AttendanceCsv._();

  static const header = [
    'Student name',
    'Student ID',
    'Status',
    'Time',
    'Distance (m)',
    'Quiz score',
    'Changed by teacher',
    'Reason',
  ];

  static String build(
    AttendanceSession session,
    List<AttendanceExportRow> rows,
  ) {
    final lines = <List<String>>[
      ['Class', session.className],
      ['Session', '${_date(session.startTime)} ${_time(session.startTime)}'],
      ['Mode', session.isQuiz ? 'Quiz' : 'Check-In'],
      ['Radius (m)', session.radius.round().toString()],
      const [],
      header,
      for (final row in rows) _line(row),
    ];
    final body = lines.map((cells) => cells.map(_cell).join(',')).join('\r\n');
    return '﻿$body\r\n';
  }

  /// For example `classtrack_Mobile-Programming-II_2026-12-13_1418.csv`.
  static String fileName(AttendanceSession session) {
    final name = session.className
        .trim()
        .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    final t = session.startTime;
    final stamp = '${_date(t)}_${_two(t.hour)}${_two(t.minute)}';
    return 'classtrack_${name.isEmpty ? 'class' : name}_$stamp.csv';
  }

  static List<String> _line(AttendanceExportRow row) {
    final record = row.record;
    final attempted = record != null && !record.isAbsent;
    return [
      row.studentName,
      row.studentNumber,
      _status(row.status),
      attempted ? _time(record.time, seconds: true) : '',
      attempted && record.distance != null
          ? record.distance!.round().toString()
          : '',
      row.score?.toString() ?? '',
      record?.isOverridden == true ? 'Yes' : 'No',
      record?.overrideReason ?? '',
    ];
  }

  static String _status(AttendanceStatus status) => switch (status) {
    AttendanceStatus.present => 'Present',
    AttendanceStatus.rejected => 'Rejected',
    AttendanceStatus.absent => 'Absent',
  };

  static String _cell(String value) {
    var text = value;
    if (text.isNotEmpty && '=+-@\t\r'.contains(text[0])) text = "'$text";
    final needsQuotes =
        text.contains(',') ||
        text.contains('"') ||
        text.contains('\n') ||
        text.contains('\r');
    return needsQuotes ? '"${text.replaceAll('"', '""')}"' : text;
  }

  static String _two(int n) => n.toString().padLeft(2, '0');

  static String _date(DateTime t) =>
      '${t.year}-${_two(t.month)}-${_two(t.day)}';

  static String _time(DateTime t, {bool seconds = false}) =>
      '${_two(t.hour)}:${_two(t.minute)}${seconds ? ':${_two(t.second)}' : ''}';
}

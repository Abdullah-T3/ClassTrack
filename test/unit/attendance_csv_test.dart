import 'package:classtrack/core/attendance_csv.dart';
import 'package:classtrack/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/test_data.dart';

void main() {
  final session = testSession(mode: SessionMode.quiz);

  List<String> lines(String csv) => csv.substring(1).trimRight().split('\r\n');

  test('starts with a BOM, uses CRLF and has the summary and header', () {
    final csv = AttendanceCsv.build(session, const []);
    expect(csv.startsWith('﻿'), isTrue);
    expect(csv.endsWith('\r\n'), isTrue);
    final all = lines(csv);
    expect(all.first, 'Class,${testClass.name}');
    expect(all[2], 'Mode,Quiz');
    expect(all.last, AttendanceCsv.header.join(','));
  });

  test('one line per student with time, distance, score and override', () {
    final present = testRecord(
      studentId: 's1',
      name: 'Amal',
      distance: 12.4,
      quizScore: 4,
    );
    final changed =
        testRecord(
          studentId: 's2',
          name: 'Basel',
          status: AttendanceStatus.absent,
        ).copyWith(
          status: AttendanceStatus.present,
          overrideReason: 'GPS problem',
          originalStatus: AttendanceStatus.absent,
        );
    final csv = AttendanceCsv.build(session, [
      AttendanceExportRow(
        studentName: 'Amal',
        studentNumber: '20260001',
        status: AttendanceStatus.present,
        record: present,
        score: 4,
      ),
      AttendanceExportRow(
        studentName: 'Basel',
        studentNumber: '20260002',
        status: AttendanceStatus.present,
        record: changed,
      ),
      const AttendanceExportRow(
        studentName: 'Dina',
        studentNumber: '20260003',
        status: AttendanceStatus.absent,
      ),
    ]);

    final rows = lines(csv).reversed.take(3).toList().reversed.toList();
    expect(rows[0], 'Amal,20260001,Present,10:00:30,12,4,No,');
    expect(rows[1], 'Basel,20260002,Present,10:00:30,12,,Yes,GPS problem');
    expect(rows[2], 'Dina,20260003,Absent,,,,No,');
  });

  test('commas and quotes are quoted; formulas are neutralised', () {
    final csv = AttendanceCsv.build(session, const [
      AttendanceExportRow(
        studentName: 'Hassan, "Sam"',
        studentNumber: '=HYPERLINK("http://x")',
        status: AttendanceStatus.absent,
      ),
    ]);
    expect(
      lines(csv).last,
      '"Hassan, ""Sam""","\'=HYPERLINK(""http://x"")",Absent,,,,No,',
    );
  });

  test('file name is safe and dated', () {
    expect(
      AttendanceCsv.fileName(session),
      'classtrack_${testClass.name.replaceAll(' ', '-')}_2026-12-14_1000.csv',
    );
  });
}

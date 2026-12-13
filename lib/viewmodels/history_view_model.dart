import 'dart:async';

import '../models/models.dart';
import '../repositories/repositories.dart';
import 'base_view_model.dart';

/// The student's attendance history across all classes, with filters.
class HistoryViewModel extends BaseViewModel {
  HistoryViewModel(this._attendance, this._classes, {required this.student}) {
    _listen();
  }

  final AttendanceRepository _attendance;
  final ClassRepository _classes;
  final AppUser student;

  StreamSubscription<List<AttendanceRecord>>? _recordSub;
  StreamSubscription<List<ClassRoom>>? _classSub;

  List<AttendanceRecord> _records = const [];
  List<ClassRoom> _classList = const [];
  AttendanceStatus? _statusFilter;
  String? _classFilter;
  bool _hasLoaded = false;

  bool get hasLoaded => _hasLoaded;
  List<ClassRoom> get classes => _classList;

  /// Null shows every status.
  AttendanceStatus? get statusFilter => _statusFilter;

  /// Null shows every class.
  String? get classFilter => _classFilter;

  void setStatusFilter(AttendanceStatus? value) {
    _statusFilter = value;
    notifyListeners();
  }

  void setClassFilter(String? classId) {
    _classFilter = classId;
    notifyListeners();
  }

  /// Records of the selected class (all statuses), for the summary card.
  List<AttendanceRecord> get _inClass => _classFilter == null
      ? _records
      : _records.where((r) => r.classId == _classFilter).toList();

  /// Records after both filters, newest first.
  List<AttendanceRecord> get filtered => _statusFilter == null
      ? _inClass
      : _inClass.where((r) => r.status == _statusFilter).toList();

  int get presentCount => _inClass.where((r) => r.isPresent).length;
  int get rejectedCount => _inClass.where((r) => r.isRejected).length;
  int get absentCount => _inClass.where((r) => r.isAbsent).length;
  int get totalCount => _inClass.length;

  /// 0.0 to 1.0, for the attendance ring.
  double get attendanceRate => totalCount == 0 ? 0 : presentCount / totalCount;

  /// The filtered records grouped by month (first day of the month as key),
  /// newest month first.
  Map<DateTime, List<AttendanceRecord>> get groupedByMonth {
    final groups = <DateTime, List<AttendanceRecord>>{};
    for (final record in filtered) {
      final month = DateTime(record.time.year, record.time.month);
      groups.putIfAbsent(month, () => []).add(record);
    }
    return groups;
  }

  String classNameFor(String classId) {
    for (final classRoom in _classList) {
      if (classRoom.id == classId) return classRoom.name;
    }
    return '';
  }

  void _listen() {
    _recordSub = _attendance
        .watchStudentRecords(student.uid)
        .listen(
          (list) {
            _records = [...list]..sort((a, b) => b.time.compareTo(a.time));
            _hasLoaded = true;
            setError(null);
          },
          onError: (Object error) {
            _hasLoaded = true;
            setError(messageFor(error));
          },
        );
    _classSub = _classes.watchStudentClasses(student.uid).listen((list) {
      _classList = list;
      notifyListeners();
    }, onError: (Object _) {});
  }

  @override
  void dispose() {
    _recordSub?.cancel();
    _classSub?.cancel();
    super.dispose();
  }
}

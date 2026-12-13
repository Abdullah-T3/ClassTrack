import '../models/models.dart';

/// Screen labels: titles, button captions, hints and helper lines.
///
/// The result and error messages that the ViewModels and the tests rely on
/// ("Attendance recorded", "Outside allowed area", ...) live in
/// `AppStrings` (lib/core/strings.dart). This file only holds wording that
/// belongs to the layout of a screen, so the widgets contain no hard-coded
/// text either.
abstract final class UiText {
  // ---- Common ----
  static const remaining = 'remaining';
  static const cancel = 'Cancel';
  static const save = 'Save';
  static const close = 'Close';
  static const back = 'Back';
  static const next = 'Next';
  static const continueLabel = 'Continue';
  static const notNow = 'Not now';
  static const live = 'Live';
  static const copy = 'Copy';
  static const all = 'All';
  static const seeAll = 'See all';
  static const openSettings = 'Open Settings';
  static const turnOn = 'Turn on';
  static const allowLocation = 'Allow location';

  // ---- Status and mode labels ----
  static const present = 'Present';
  static const rejected = 'Rejected';
  static const absent = 'Absent';
  static const active = 'Active';
  static const closed = 'Closed';
  static const submitted = 'Submitted';
  static const notYet = 'Not yet';

  // Teacher override
  static const exportCsv = 'Export as CSV';
  static const changeStatus = 'Change status';
  static const changeStatusHint = 'Tap a student to change their status.';
  static const newStatus = 'New status';
  static const reason = 'Reason';
  static const reasonHint = 'Why are you changing it?';
  static const saveChange = 'Save change';
  static const statusChanged = 'Status updated';
  static const recordedAs = 'Recorded as';
  static const overrideReasons = [
    'GPS problem',
    'Phone problem',
    'Excused',
    'Recorded by mistake',
  ];
  static String changedByTeacher(String reason) =>
      'Changed by teacher: $reason';
  static const modePunchIn = 'Punch-In';
  static const modeQuiz = 'Quiz';

  static String statusLabel(AttendanceStatus status) => switch (status) {
    AttendanceStatus.present => present,
    AttendanceStatus.rejected => rejected,
    AttendanceStatus.absent => absent,
  };

  static String modeLabel(SessionMode mode) =>
      mode == SessionMode.quiz ? modeQuiz : modePunchIn;

  // ---- Splash, sign in, sign up ----
  static const welcomeBack = 'Sign in';
  static const email = 'Email';
  static const universityEmail = 'University email';
  static const password = 'Password';
  static const confirmPassword = 'Confirm password';
  static const showPassword = 'Show password';
  static const hidePassword = 'Hide password';
  static const signIn = 'Sign in';
  static const newHere = 'New here? Create an account';
  static const createAccount = 'Create account';
  static const createAccountSubtitle = 'I am a';
  static const alreadyHaveAccount = 'Already have an account? Sign in';
  static const fullName = 'Full name';
  static const studentId = 'Student ID';
  static const roleStudent = 'Student';
  static const roleTeacher = 'Teacher';

  // ---- Profile ----
  static const profile = 'Profile';
  static const preferences = 'Preferences';
  static const darkMode = 'Dark mode';
  static const about = 'About';
  static const appVersion = 'App version';
  static const appVersionValue = '1.0.0';
  static const signOut = 'Sign out';
  static const signOutTitle = 'Sign out?';
  static const signOutMessage =
      'You will need to sign in again to use ClassTrack.';

  // ---- Classes (both roles) ----
  static const myClasses = 'My classes';
  static const sessionActive = 'Session active';
  static const newClass = 'New class';
  static const className = 'Class name';
  static const classNameHint = 'Mobile Programming II – Section 3';
  static const create = 'Create';
  static const classCreated = 'Class created';
  static const shareCodeHint = 'Students join with this code';
  static const openClass = 'Open class';
  static const noClassesTeacher = 'No classes yet. Create your first class.';
  static const noClassesStudent = 'You have not joined a class yet.';
  static const joinClass = 'Join class';
  static const joinCode = 'Join code';
  static const copyCode = 'Copy join code';
  static const showQr = 'Show QR code full screen';
  static const scanToJoin = 'Scan to join';
  static const students = 'Students';
  static const noStudentsYet = 'No students have joined yet.';
  static const quiz = 'Quiz';
  static const quizReady = 'Quiz ready: 5 questions';
  static const noQuizYet = 'No quiz yet';
  static const edit = 'Edit';
  static const createQuiz = 'Create quiz';
  static const pastSessions = 'Past sessions';
  static const noPastSessions = 'No sessions yet.';
  static const startAttendanceSession = 'Start attendance session';
  static const openLiveSession = 'Open live session';

  static String studentsEnrolled(int count) =>
      count == 1 ? '1 student enrolled' : '$count students enrolled';
  static String studentCount(int count) =>
      count == 1 ? '1 student' : '$count students';
  static String presentOf(int present, int total) =>
      '$present of $total present';

  // ---- Quiz editor ----
  static const quizEditor = 'Quiz editor';
  static const quizTitle = 'Quiz title';
  static const quizTitleHint = 'Week 6 – State management';
  static const questionText = 'Question';
  static const incomplete = 'Incomplete';
  static const complete = 'Complete';
  static const markCorrect = 'Mark as the correct answer';
  static const discardTitle = 'Discard changes?';
  static const discardMessage = 'Your edits to this quiz will be lost.';
  static const discard = 'Discard';
  static const keepEditing = 'Keep editing';

  static String questionNumber(int number) => 'Question $number';
  static String optionLabel(String letter) => 'Option $letter';
  static String completeOf(int done, int total) => '$done of $total complete';

  // ---- Start session ----
  static const mode = 'Mode';
  static const punchInDescription = 'Students tap once from inside the room';
  static const quizDescription =
      'Students answer 5 questions from inside the room';
  static const allowedRadius = 'Allowed radius';
  static const yourLocation = 'Your location';
  static const gettingLocation = 'Getting your location…';
  static const duration = 'Duration';
  static const twoMinutes = '2 minutes';
  static const startSession = 'Start session';

  static String meters(num value) => '${value.round()} m';
  static String locationFound(String accuracy) =>
      'Location found · accuracy $accuracy';

  // ---- Live dashboard and results ----
  static const endNow = 'End now';
  static const endNowTitle = 'End the session now?';
  static const endNowMessage =
      'Students who have not checked in will be marked absent.';
  static const attendance = 'Attendance';
  static const waitingForStudents = 'Waiting for students…';
  static const sessionClosed = 'Session closed';
  static const sessionClosedHint = 'No more attempts are accepted.';
  static const savingResults = 'Saving results…';
  static const viewResults = 'View results';
  static const sessionResults = 'Session results';
  static const quizResults = 'Quiz results';
  static const averageScore = 'Average score';
  static const noSubmissions = 'No quiz submissions.';
  static const noStudentsInFilter = 'No students in this group.';
  static const mockFlag = 'Mock location';

  static String radiusAndMode(String radius, String mode) =>
      'Radius $radius · $mode';
  static String scoreOf(int score, [int total = 5]) => '$score/$total';

  // ---- Join class and QR scan ----
  static const joinAClass = 'Join a class';
  static const enterCodeHint = 'Enter the 6-character code from your teacher';
  static const or = 'or';
  static const scanQrCode = 'Scan QR code';
  static const scanPrivacy =
      'Scanned on your phone. The image is not uploaded.';
  static const join = 'Join';
  static const scanInstruction =
      "Point your camera at the QR code on the teacher's screen";
  static const takePhoto = 'Take photo';
  static const chooseFromGallery = 'Choose from gallery';
  static const joinThisClass = 'Join this class';
  static const scanAgain = 'Scan again';
  static const scannedPhoto = 'The photo being scanned';

  static String recognisedIn(int ms) => 'Recognised on device in $ms ms';
  static String taughtBy(String teacher) => 'Teacher: $teacher';

  // ---- Student class detail and history ----
  static const punchInNow = 'Punch in now';
  static const startQuiz = 'Start quiz';
  static const viewResult = 'View result';
  static const myAttendance = 'My attendance';
  static const attendanceHistory = 'Attendance history';
  static const noSessionsYet = 'No sessions yet.';
  static const noActiveSession = 'No session is running right now.';
  static const allClasses = 'All classes';
  static const attendanceRate = 'Attendance rate';

  static String presentOfSessions(int present, int total) =>
      'Present $present of $total sessions';

  // ---- Punch-in ----
  static const punchIn = 'Punch in';
  static const checking = 'Checking…';
  static const insideArea = 'Inside the area';
  static const outsideArea = 'Outside the area';
  static const outsideWarning = 'You can try, but it will be rejected.';
  static const locationUnknown = 'Location not available';
  static const sessionExpiredHint =
      'The two minutes are over. Ask your teacher if this is a mistake.';
  static const noInternetHint =
      'Check your connection. The timer keeps running.';

  static String youAreFrom(String distance) =>
      'You are $distance from the teacher';
  static String radiusAndAccuracy(String radius, String accuracy) =>
      'Allowed radius $radius · GPS accuracy $accuracy';
  static String outsideAreaAt(String distance) =>
      'Outside the area · $distance';
  static String insideAreaAt(String distance) => 'Inside the area · $distance';
  static String awayLimit(String distance, String radius) =>
      'You are $distance away. The limit is $radius.';
  static String recordedAt(String time, String distance) =>
      'Recorded at $time · $distance from the teacher';
  static String earlierResult(String status, String time) => '$status · $time';

  // ---- Quiz ----
  static const submitQuiz = 'Submit quiz';
  static const submitTitle = 'Submit your answers?';
  static const submitMessage = 'You cannot change them afterwards.';
  static const submit = 'Submit';
  static const loadingQuiz = 'Loading the quiz…';
  static const backToClass = 'Back to class';
  static const yourAnswer = 'Your answer';
  static const scorePending =
      'Your answers are saved. Your score appears here after the session ends.';
  static const correctAnswer = 'Correct answer';
  static const notAnswered = 'Not answered';
  static const review = 'Review';
  static const submissionTime = 'Submitted at';
  static const distanceLabel = 'Distance';

  static String questionOf(int number, int total) =>
      'Question $number of $total';
  static String answeredOf(int done, int total) => '$done of $total answered';
  static String goToQuestion(int number) => 'Go to question $number';

  // ---- Permission rationale and errors ----
  static const locationRationaleTitle = 'Allow location while you punch in';
  static const locationRationale =
      'ClassTrack uses your location only while you punch in, to confirm '
      'you are in the room.';
  static const cameraRationaleTitle = 'Allow the camera to scan';
  static const cameraRationale =
      'The camera is used only to scan the class QR code.';
}

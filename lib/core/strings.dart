/// Every user-facing message lives here so that the screens, the ViewModels
/// and the tests all use exactly the same wording.
class AppStrings {
  AppStrings._();

  static const appName = 'ClassTrack';

  // ---- Attendance results (the widget tests look for these exact texts) ----
  static const attendanceRecorded = 'Attendance recorded';
  static const outsideAllowedArea = 'Outside allowed area';
  static const sessionExpired = 'Session expired';
  static const alreadyRecorded = 'Already recorded';
  static const mockLocation = 'Mock location detected';
  static const mockLocationHint = 'Turn off any fake GPS app and try again.';

  // ---- Location and network problems ----
  static const permissionNeeded = 'Location permission is needed to check in';
  static const permissionBlocked =
      'Location permission is blocked. Open Settings to allow it.';
  static const locationOff = 'Turn on location to continue';
  static const locationTimeout =
      'Could not get your location. Move near a window and try again.';
  static const noInternet = 'No internet connection';
  static const weakGps = 'Weak GPS signal. Move near a window if you can.';

  // ---- Quiz ----
  static const answerAll = 'Answer all 5 questions to submit';
  static const quizSaved = 'Quiz saved';
  static const completeQuizToSave =
      'Add a title and complete all 5 questions to save';
  static const noQuizYet = 'Create a quiz first';

  // ---- Classes ----
  static const classNotFound = 'No class found with this code';
  static const alreadyInClass = 'You are already in this class';
  static const classJoined = 'Class joined';
  static const joinCodeCopied = 'Join code copied';

  // ---- QR scan (AI feature) ----
  static const noQrFound = 'No QR code found in this photo';
  static const readingCode = 'Reading code…';
  static const codeFound = 'Code found';

  // ---- Sign in / sign up ----
  static const enterEmail = 'Enter your email';
  static const invalidEmail = 'Enter a valid email address';
  static const enterPassword = 'Enter your password';
  static const shortPassword = 'Password must be at least 6 characters';
  static const passwordMismatch = 'Passwords do not match';
  static const enterName = 'Enter your full name';
  static const enterStudentNumber = 'Enter your student ID';
  static const wrongCredentials = 'Wrong email or password';
  static const emailInUse = 'This email already has an account';

  // ---- Generic ----
  static const somethingWentWrong = 'Something went wrong';
  static const tryAgain = 'Try again';
  static const notAllowed = 'The server refused this action';
}

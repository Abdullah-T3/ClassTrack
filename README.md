# ClassTrack

Smart mobile attendance and quiz system for Android, built with Flutter and
Firebase. A teacher opens a two-minute session at their location; students
inside the allowed radius either punch in (Mode 1) or answer a five-question
quiz (Mode 2). Each student gets one record per session: present, rejected
(outside the area) or absent.

## Features

- Teacher and student roles (Firebase Authentication, role stored in `users`)
- Classes with a six-character join code and a QR code; students join by
  typing the code or scanning it (on-device ML Kit barcode scanning)
- Two-minute sessions with GPS location and a 10–100 m radius
- Mode 1: location punch-in with clear results (recorded, outside the area,
  session expired, already recorded, mock location)
- Mode 2: location-restricted five-question quiz with a visible countdown
- Teacher override after a session: change a student's status by hand
  (for example when their GPS failed) with a required reason; the original
  status is kept and the student sees the reason
- CSV export of a session's results through the share sheet (UTF-8,
  Excel-friendly, with protection against spreadsheet formula injection)
- Live teacher dashboard (real-time Firestore streams), session results and
  student attendance history
- Backend validation in Firestore Security Rules: enrolment, time window
  against the server clock, distance from the teacher, one record per student
- Quiz answer key kept apart from the questions (`quiz_keys`, teacher only):
  students submit answers, the teacher's app marks them, and the rules
  recount every score before it is stored
- Sessions (which hold the teacher's location) are readable only by the
  class teacher and enrolled students
- Phone clock correction (`ServerClock`) so countdowns match the server
- Light and dark themes (follows the phone until the user chooses)

## Architecture

MVVM with the Repository pattern and constructor injection (`provider`).
Widgets contain no Firestore or location code.

```
lib/
  core/          pure logic (distance, expiry, scoring), strings, failures, theme
  models/        plain Dart models
  repositories/  abstract interfaces + Firebase and device implementations
  services/      AttendanceService (shared Mode 1/2 use case), ServerClock
  viewmodels/    one ChangeNotifier per screen
  views/         screens and widgets
  app_providers.dart  composition root
firestore.rules  Security Rules (backend validation)
test/            unit and widget tests with handwritten fakes
```

## Running

Requirements: Flutter 3.41 or newer, an Android device or emulator.

```
flutter pub get
flutter run
```

The app is connected to the Firebase project in `lib/firebase_options.dart`
and `android/app/google-services.json`. These files identify the project;
access is controlled by `firestore.rules`.

Deploy the rules after changing them:

```
firebase deploy --only firestore
```

## Tests

```
flutter analyze
flutter test
```

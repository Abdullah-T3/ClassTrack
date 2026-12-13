import 'strings.dart';

/// The kinds of problem the app knows how to explain to the user.
enum FailureType {
  noInternet,
  locationOff,
  permissionDenied,
  permissionDeniedForever,
  locationTimeout,
  sessionExpired,
  alreadyRecorded,
  classNotFound,
  alreadyEnrolled,
  wrongCredentials,
  emailInUse,
  weakPassword,
  noQrFound,
  notAllowed,
  unknown,
}

/// A typed error thrown by repositories.
///
/// Repositories translate package-specific exceptions (Firebase, Geolocator,
/// ML Kit) into an [AppFailure], so ViewModels never see package types and can
/// be tested with plain fakes (NFR3: a clear message, never a crash).
class AppFailure implements Exception {
  const AppFailure(this.type, [this.detail]);

  final FailureType type;

  /// Optional technical detail, used for logs only.
  final String? detail;

  /// The message shown to the user for this failure.
  String get message {
    switch (type) {
      case FailureType.noInternet:
        return AppStrings.noInternet;
      case FailureType.locationOff:
        return AppStrings.locationOff;
      case FailureType.permissionDenied:
        return AppStrings.permissionNeeded;
      case FailureType.permissionDeniedForever:
        return AppStrings.permissionBlocked;
      case FailureType.locationTimeout:
        return AppStrings.locationTimeout;
      case FailureType.sessionExpired:
        return AppStrings.sessionExpired;
      case FailureType.alreadyRecorded:
        return AppStrings.alreadyRecorded;
      case FailureType.classNotFound:
        return AppStrings.classNotFound;
      case FailureType.alreadyEnrolled:
        return AppStrings.alreadyInClass;
      case FailureType.wrongCredentials:
        return AppStrings.wrongCredentials;
      case FailureType.emailInUse:
        return AppStrings.emailInUse;
      case FailureType.weakPassword:
        return AppStrings.shortPassword;
      case FailureType.noQrFound:
        return AppStrings.noQrFound;
      case FailureType.notAllowed:
        return AppStrings.notAllowed;
      case FailureType.unknown:
        return AppStrings.somethingWentWrong;
    }
  }

  @override
  String toString() => 'AppFailure($type${detail == null ? '' : ', $detail'})';
}

import 'dart:async';

import '../core/strings.dart';
import '../models/models.dart';
import '../repositories/repositories.dart';
import 'base_view_model.dart';

/// Where the app is in the sign-in flow. The root gate in `app.dart` shows
/// the splash, the sign-in screen or the correct home screen from this.
enum AuthStatus { unknown, signedOut, signedIn }

class AuthViewModel extends BaseViewModel {
  AuthViewModel(this._auth, this._secureStorage) {
    _subscription = _auth.authState().listen(
      _onUserChanged,
      onError: (Object _) => _onUserChanged(null),
    );
    _loadLastEmail();
  }

  final AuthRepository _auth;
  final SecureStorageRepository _secureStorage;
  StreamSubscription<AppUser?>? _subscription;

  AuthStatus _status = AuthStatus.unknown;
  AppUser? _user;
  String _lastEmail = '';

  AuthStatus get status => _status;

  /// The signed-in user with their role (teacher or student).
  AppUser? get user => _user;

  /// Prefills the email field on the sign-in screen.
  String get lastEmail => _lastEmail;

  void _onUserChanged(AppUser? user) {
    _user = user;
    _status = user == null ? AuthStatus.signedOut : AuthStatus.signedIn;
    notifyListeners();
  }

  Future<void> _loadLastEmail() async {
    try {
      _lastEmail = await _secureStorage.getLastEmail() ?? '';
      notifyListeners();
    } catch (_) {
      // Not being able to prefill the email is harmless.
    }
  }

  /// Returns true when the user is signed in.
  Future<bool> signIn(String email, String password) async {
    setError(null);
    setLoading(true);
    try {
      final user = await _auth.signIn(email: email.trim(), password: password);
      await _secureStorage.setLastEmail(email.trim());
      _onUserChanged(user);
      return true;
    } catch (error) {
      setError(messageFor(error));
      return false;
    } finally {
      setLoading(false);
    }
  }

  /// Returns true when the account was created and the user is signed in.
  Future<bool> signUp({
    required String name,
    required String email,
    required String password,
    required UserRole role,
    String? studentNumber,
  }) async {
    setError(null);
    setLoading(true);
    try {
      final user = await _auth.signUp(
        name: name.trim(),
        email: email.trim(),
        password: password,
        role: role,
        studentNumber: role == UserRole.student ? studentNumber?.trim() : null,
      );
      await _secureStorage.setLastEmail(email.trim());
      _onUserChanged(user);
      return true;
    } catch (error) {
      setError(messageFor(error));
      return false;
    } finally {
      setLoading(false);
    }
  }

  Future<void> signOut() async {
    try {
      await _auth.signOut();
      _onUserChanged(null);
    } catch (error) {
      setError(messageFor(error));
    }
  }

  // ---- Form validation (kept here so it can be unit-tested) ----

  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  static String? validateEmail(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return AppStrings.enterEmail;
    if (!_emailPattern.hasMatch(text)) return AppStrings.invalidEmail;
    return null;
  }

  /// Used on the sign-in screen: only checks that something was typed.
  static String? validatePassword(String? value) {
    if (value == null || value.isEmpty) return AppStrings.enterPassword;
    return null;
  }

  /// Used on the sign-up screen: also enforces a minimum length.
  static String? validateNewPassword(String? value) {
    if (value == null || value.isEmpty) return AppStrings.enterPassword;
    if (value.length < 6) return AppStrings.shortPassword;
    return null;
  }

  static String? validateConfirmPassword(String? value, String password) {
    if (value == null || value.isEmpty) return AppStrings.enterPassword;
    if (value != password) return AppStrings.passwordMismatch;
    return null;
  }

  static String? validateName(String? value) {
    if (value == null || value.trim().isEmpty) return AppStrings.enterName;
    return null;
  }

  static String? validateStudentNumber(String? value) {
    if (value == null || value.trim().isEmpty) {
      return AppStrings.enterStudentNumber;
    }
    return null;
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}

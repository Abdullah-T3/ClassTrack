import 'package:flutter/foundation.dart';

import '../core/failures.dart';
import '../core/strings.dart';

/// Shared behaviour for every ViewModel: a loading flag, an error message and
/// a `notifyListeners` that is safe to call after the screen has closed.
abstract class BaseViewModel extends ChangeNotifier {
  bool _disposed = false;
  bool _isLoading = false;
  String? _errorMessage;

  /// True while the ViewModel is waiting for the network, GPS or the AI model.
  bool get isLoading => _isLoading;

  /// The last problem, already worded for the user. Null when there is none.
  String? get errorMessage => _errorMessage;

  @protected
  void setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  @protected
  void setError(String? message) {
    _errorMessage = message;
    notifyListeners();
  }

  /// Clears the error, for example when the user edits a field again.
  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    notifyListeners();
  }

  /// Turns any thrown object into a message the user can read.
  @protected
  String messageFor(Object error) =>
      error is AppFailure ? error.message : AppStrings.somethingWentWrong;

  /// An async result can arrive after the user has left the screen. Calling
  /// notifyListeners on a disposed ChangeNotifier throws, so it is guarded.
  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  bool get isDisposed => _disposed;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

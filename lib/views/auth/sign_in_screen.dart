import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/strings.dart';
import '../../core/theme/app_theme.dart';
import '../../viewmodels/auth_view_model.dart';
import '../routes.dart';
import '../ui_text.dart';
import '../widgets/common.dart';
import '../widgets/message_card.dart';
import '../widgets/password_field.dart';

/// B2. Sign in.
///
/// The screen only collects the text and shows state. Checking the fields
/// and talking to Firebase happen in [AuthViewModel].
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _emailPrefilled = false;
  late final AuthViewModel _auth;

  @override
  void initState() {
    super.initState();
    // The last email is read from secure storage asynchronously, so listen
    // for it and fill the field when it arrives.
    _auth = context.read<AuthViewModel>();
    _auth.addListener(_prefillEmail);
    _prefillEmail();
  }

  void _prefillEmail() {
    final lastEmail = _auth.lastEmail;
    if (!_emailPrefilled && lastEmail.isNotEmpty && _email.text.isEmpty) {
      _email.text = lastEmail;
      _emailPrefilled = true;
    }
  }

  @override
  void dispose() {
    _auth.removeListener(_prefillEmail);
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  // Off until the first submit; afterwards each field re-checks itself as
  // the user types, so a fixed mistake's message disappears at once.
  AutovalidateMode _autovalidate = AutovalidateMode.disabled;

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (_autovalidate == AutovalidateMode.disabled) {
      setState(() => _autovalidate = AutovalidateMode.onUserInteraction);
    }
    // Shows "Enter your email" / "Enter your password" under the fields.
    if (!_formKey.currentState!.validate()) return;
    await context.read<AuthViewModel>().signIn(_email.text, _password.text);
    // On success the root gate in app.dart replaces this screen.
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    final loading = auth.isLoading;
    final error = auth.errorMessage;
    final offline = error == AppStrings.noInternet;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            OfflineStrip(visible: offline, message: AppStrings.noInternet),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.screen,
                    vertical: AppSpacing.xxl,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Form(
                      key: _formKey,
                      autovalidateMode: _autovalidate,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const _SignInHeader(),
                          const SizedBox(height: AppSpacing.xxxl),
                          TextFormField(
                            key: const Key('emailField'),
                            controller: _email,
                            enabled: !loading,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.email],
                            autocorrect: false,
                            decoration: const InputDecoration(
                              labelText: UiText.email,
                              prefixIcon: Icon(Icons.mail_outline),
                            ),
                            validator: AuthViewModel.validateEmail,
                            onChanged: (_) => auth.clearError(),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          PasswordField(
                            key: const Key('passwordField'),
                            controller: _password,
                            label: UiText.password,
                            showTooltip: UiText.showPassword,
                            hideTooltip: UiText.hidePassword,
                            enabled: !loading,
                            textInputAction: TextInputAction.done,
                            autofillHints: const [AutofillHints.password],
                            validator: AuthViewModel.validatePassword,
                            onChanged: (_) => auth.clearError(),
                            onSubmitted: _submit,
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          // Wrong credentials and other failures.
                          FormErrorSlot(message: offline ? null : error),
                          PrimaryButton(
                            key: const Key('signInButton'),
                            label: UiText.signIn,
                            loading: loading,
                            onPressed: _submit,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          TextButton(
                            onPressed: loading
                                ? null
                                : () {
                                    auth.clearError();
                                    AppRoutes.openSignUp(context);
                                  },
                            child: const Text(UiText.newHere),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Logo, "Welcome back" and the one-line explanation.
class _SignInHeader extends StatelessWidget {
  const _SignInHeader();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          AppStrings.appName,
          style: theme.textTheme.titleMedium?.copyWith(color: scheme.primary),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(UiText.welcomeBack, style: theme.textTheme.headlineSmall),
      ],
    );
  }
}

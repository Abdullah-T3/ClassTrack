import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/strings.dart';
import '../../core/theme/app_theme.dart';
import '../../models/models.dart';
import '../../viewmodels/auth_view_model.dart';
import '../ui_text.dart';
import '../widgets/common.dart';
import '../widgets/message_card.dart';
import '../widgets/password_field.dart';

/// B3. Sign up with a role selector. The Student ID field is only shown for
/// students.
class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _studentNumber = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  UserRole _role = UserRole.student;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _studentNumber.dispose();
    _password.dispose();
    _confirm.dispose();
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
    if (!_formKey.currentState!.validate()) return;
    final navigator = Navigator.of(context);
    final ok = await context.read<AuthViewModel>().signUp(
      name: _name.text,
      email: _email.text,
      password: _password.text,
      role: _role,
      studentNumber: _studentNumber.text,
    );
    // The root gate now shows the home screen; close this pushed screen.
    if (ok && mounted) navigator.popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final loading = auth.isLoading;
    final error = auth.errorMessage;
    final offline = error == AppStrings.noInternet;
    final isStudent = _role == UserRole.student;

    return Scaffold(
      appBar: AppBar(title: const Text(UiText.createAccount)),
      body: SafeArea(
        child: Column(
          children: [
            OfflineStrip(visible: offline, message: AppStrings.noInternet),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screen,
                  AppSpacing.sm,
                  AppSpacing.screen,
                  AppSpacing.xxl,
                ),
                child: Form(
                  key: _formKey,
                  autovalidateMode: _autovalidate,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        UiText.createAccountSubtitle,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      // Role selector: two cards side by side.
                      _RoleSelector(
                        role: _role,
                        enabled: !loading,
                        onChanged: (role) => setState(() => _role = role),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      TextFormField(
                        controller: _name,
                        enabled: !loading,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.name],
                        decoration: const InputDecoration(
                          labelText: UiText.fullName,
                          prefixIcon: Icon(Icons.person_outline),
                        ),
                        validator: AuthViewModel.validateName,
                      ),
                      // The Student ID field slides open for students and
                      // closes for teachers.
                      _StudentIdField(
                        controller: _studentNumber,
                        visible: isStudent,
                        enabled: !loading,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      TextFormField(
                        controller: _email,
                        enabled: !loading,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.email],
                        autocorrect: false,
                        decoration: const InputDecoration(
                          labelText: UiText.universityEmail,
                          prefixIcon: Icon(Icons.mail_outline),
                        ),
                        validator: AuthViewModel.validateEmail,
                        onChanged: (_) => auth.clearError(),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      PasswordField(
                        controller: _password,
                        label: UiText.password,
                        showTooltip: UiText.showPassword,
                        hideTooltip: UiText.hidePassword,
                        enabled: !loading,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.newPassword],
                        validator: AuthViewModel.validateNewPassword,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      PasswordField(
                        controller: _confirm,
                        label: UiText.confirmPassword,
                        showTooltip: UiText.showPassword,
                        hideTooltip: UiText.hidePassword,
                        enabled: !loading,
                        textInputAction: TextInputAction.done,
                        validator: (value) =>
                            AuthViewModel.validateConfirmPassword(
                              value,
                              _password.text,
                            ),
                        onSubmitted: _submit,
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      FormErrorSlot(message: offline ? null : error),
                      PrimaryButton(
                        key: const Key('createAccountButton'),
                        label: UiText.createAccount,
                        loading: loading,
                        onPressed: _submit,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      TextButton(
                        onPressed: loading
                            ? null
                            : () {
                                auth.clearError();
                                Navigator.of(context).pop();
                              },
                        child: const Text(UiText.alreadyHaveAccount),
                      ),
                    ],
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

/// Two cards side by side: Student or Teacher.
class _RoleSelector extends StatelessWidget {
  const _RoleSelector({
    required this.role,
    required this.enabled,
    required this.onChanged,
  });

  final UserRole role;
  final bool enabled;
  final ValueChanged<UserRole> onChanged;

  @override
  Widget build(BuildContext context) {
    final isStudent = role == UserRole.student;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ChoiceCard(
              key: const Key('roleStudent'),
              vertical: true,
              selected: isStudent,
              enabled: enabled,
              icon: Icons.school_outlined,
              title: UiText.roleStudent,
              onTap: () => onChanged(UserRole.student),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: ChoiceCard(
              key: const Key('roleTeacher'),
              vertical: true,
              selected: !isStudent,
              enabled: enabled,
              icon: Icons.co_present_outlined,
              title: UiText.roleTeacher,
              onTap: () => onChanged(UserRole.teacher),
            ),
          ),
        ],
      ),
    );
  }
}

/// The Student ID field. It is only part of the form for students, and it
/// opens and closes with an [AnimatedSize].
class _StudentIdField extends StatelessWidget {
  const _StudentIdField({
    required this.controller,
    required this.visible,
    required this.enabled,
  });

  final TextEditingController controller;
  final bool visible;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: AppDurations.fast,
      alignment: Alignment.topCenter,
      child: !visible
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(top: AppSpacing.lg),
              child: TextFormField(
                controller: controller,
                enabled: enabled,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: UiText.studentId,
                  prefixIcon: Icon(Icons.badge_outlined),
                ),
                validator: (value) =>
                    visible ? AuthViewModel.validateStudentNumber(value) : null,
              ),
            ),
    );
  }
}

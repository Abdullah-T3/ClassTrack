import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/strings.dart';
import '../../core/theme/app_theme.dart';
import '../../models/models.dart';
import '../../viewmodels/teacher_home_view_model.dart';
import '../ui_text.dart';
import '../widgets/common.dart';
import '../widgets/message_card.dart';

/// C2. "New class" bottom sheet. After the class is created the sheet shows
/// the join code. It pops with the new [ClassRoom] when the teacher taps
/// "Open class".
class CreateClassSheet extends StatefulWidget {
  const CreateClassSheet({super.key});

  @override
  State<CreateClassSheet> createState() => _CreateClassSheetState();
}

class _CreateClassSheetState extends State<CreateClassSheet> {
  final _name = TextEditingController();
  ClassRoom? _created;

  @override
  void initState() {
    super.initState();
    // Rebuild when the text changes so the Create button can enable itself.
    _name.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    FocusScope.of(context).unfocus();
    final created = await context.read<TeacherHomeViewModel>().createClass(
      _name.text,
    );
    if (created != null && mounted) setState(() => _created = created);
  }

  Future<void> _copy(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (mounted) showAppSnackBar(context, AppStrings.joinCodeCopied);
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<TeacherHomeViewModel>();
    final created = _created;
    return SafeArea(
      child: Padding(
        // Moves the sheet above the keyboard.
        padding: EdgeInsets.only(
          left: AppSpacing.screen,
          right: AppSpacing.screen,
          bottom: MediaQuery.of(context).viewInsets.bottom + AppSpacing.xl,
        ),
        child: SingleChildScrollView(
          child: AnimatedSize(
            duration: AppDurations.fast,
            alignment: Alignment.topCenter,
            child: created == null ? _form(context, vm) : _success(created),
          ),
        ),
      ),
    );
  }

  Widget _form(BuildContext context, TeacherHomeViewModel vm) {
    final theme = Theme.of(context);
    final error = vm.errorMessage;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(UiText.newClass, style: theme.textTheme.headlineSmall),
        const SizedBox(height: AppSpacing.lg),
        TextField(
          key: const Key('classNameField'),
          controller: _name,
          autofocus: true,
          enabled: !vm.isLoading,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(
            labelText: UiText.className,
            hintText: UiText.classNameHint,
          ),
          onSubmitted: (_) => _create(),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (error != null) ...[
          MessageCard(kind: MessageKind.error, title: error),
          const SizedBox(height: AppSpacing.lg),
        ],
        PrimaryButton(
          key: const Key('createClassButton'),
          label: UiText.create,
          loading: vm.isLoading,
          onPressed: _name.text.trim().isEmpty ? null : _create,
        ),
      ],
    );
  }

  Widget _success(ClassRoom created) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final status = context.statusColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Center(
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: status.successContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.check_rounded, size: 36, color: status.success),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          UiText.classCreated,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall,
        ),
        Text(
          created.name,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 16, 8, 16),
          decoration: BoxDecoration(
            color: scheme.primaryContainer,
            borderRadius: AppRadius.cardBorder,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      UiText.shareCodeHint,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: SelectableText(
                        created.joinCode,
                        key: const Key('createdJoinCode'),
                        style: AppTextStyles.code.copyWith(
                          fontSize: 36,
                          letterSpacing: 8,
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: UiText.copyCode,
                icon: Icon(Icons.copy, color: scheme.onPrimaryContainer),
                onPressed: () => _copy(created.joinCode),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        PrimaryButton(
          label: UiText.openClass,
          onPressed: () => Navigator.of(context).pop(created),
        ),
        const SizedBox(height: AppSpacing.sm),
        SizedBox(
          width: double.infinity,
          child: TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text(UiText.close),
          ),
        ),
      ],
    );
  }
}

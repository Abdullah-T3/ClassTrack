import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/models.dart';
import '../../viewmodels/dashboard_view_model.dart';
import '../ui_text.dart';
import '../widgets/attendance_widgets.dart';
import '../widgets/common.dart';
import '../widgets/message_card.dart';

/// Lets the teacher change one student's status after the session, with a
/// reason (for example when the student's GPS failed). Pops with true when
/// the change was saved.
class OverrideStatusSheet extends StatefulWidget {
  const OverrideStatusSheet({super.key, required this.record});

  final AttendanceRecord record;

  @override
  State<OverrideStatusSheet> createState() => _OverrideStatusSheetState();
}

class _OverrideStatusSheetState extends State<OverrideStatusSheet> {
  final _reason = TextEditingController();
  late AttendanceStatus _status;

  @override
  void initState() {
    super.initState();
    _status = DashboardViewModel.suggestedOverride(widget.record);
    _reason.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  bool get _canSave =>
      DashboardViewModel.canSaveOverride(widget.record, _status, _reason.text);

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    final saved = await context.read<DashboardViewModel>().overrideStatus(
      widget.record,
      _status,
      _reason.text,
    );
    if (saved && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<DashboardViewModel>();
    final theme = Theme.of(context);
    final record = widget.record;
    final error = vm.errorMessage;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: AppSpacing.screen,
          right: AppSpacing.screen,
          bottom: MediaQuery.of(context).viewInsets.bottom + AppSpacing.xl,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(UiText.changeStatus, style: theme.textTheme.headlineSmall),
              const SizedBox(height: AppSpacing.md),
              // The same row the results list uses.
              Card(
                child: RecordTile(
                  title: record.studentName,
                  subtitle: record.studentNumber,
                  detail: record.originalStatus == null
                      ? null
                      : '${UiText.recordedAs} '
                            '${UiText.statusLabel(record.originalStatus!)}',
                  trailing: AttendanceChip(status: record.status),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(UiText.newStatus, style: theme.textTheme.titleSmall),
              const SizedBox(height: AppSpacing.sm),
              SegmentedButton<AttendanceStatus>(
                key: const Key('overrideStatusPicker'),
                showSelectedIcon: false,
                segments: [
                  for (final choice in DashboardViewModel.overrideChoices)
                    ButtonSegment(
                      value: choice,
                      label: Text(UiText.statusLabel(choice)),
                    ),
                ],
                selected: {_status},
                onSelectionChanged: vm.isLoading
                    ? null
                    : (value) => setState(() => _status = value.first),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(UiText.reason, style: theme.textTheme.titleSmall),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: [
                  for (final text in UiText.overrideReasons)
                    ActionChip(
                      label: Text(text),
                      onPressed: vm.isLoading
                          ? null
                          : () => _reason.text = text,
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                key: const Key('overrideReasonField'),
                controller: _reason,
                enabled: !vm.isLoading,
                maxLength: DashboardViewModel.maxReasonLength,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(hintText: UiText.reasonHint),
              ),
              if (error != null) ...[
                const SizedBox(height: AppSpacing.sm),
                MessageCard(kind: MessageKind.error, title: error),
              ],
              const SizedBox(height: AppSpacing.md),
              PrimaryButton(
                key: const Key('saveOverrideButton'),
                label: UiText.saveChange,
                loading: vm.isLoading,
                onPressed: _canSave ? _save : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

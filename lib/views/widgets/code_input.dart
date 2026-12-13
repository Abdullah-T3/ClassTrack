import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';

/// Six separate boxes for the class join code.
///
/// There is really one invisible [TextField] on top of the boxes. Typing
/// fills the boxes from left to right, so "auto-advance" and paste work
/// without moving focus between six fields.
class CodeInput extends StatefulWidget {
  const CodeInput({
    super.key,
    required this.length,
    required this.onChanged,
    required this.semanticLabel,
    this.initialValue = '',
    this.enabled = true,
    this.hasError = false,
    this.onSubmitted,
    this.autofocus = false,
  });

  final int length;
  final ValueChanged<String> onChanged;
  final String semanticLabel;
  final String initialValue;
  final bool enabled;
  final bool hasError;
  final VoidCallback? onSubmitted;
  final bool autofocus;

  @override
  State<CodeInput> createState() => _CodeInputState();
}

class _CodeInputState extends State<CodeInput> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialValue,
  );
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final status = context.statusColors;
    final text = _controller.text;

    return Semantics(
      label: widget.semanticLabel,
      textField: true,
      value: text,
      child: Stack(
        children: [
          // The visible boxes.
          ExcludeSemantics(
            child: Row(
              children: [
                for (var i = 0; i < widget.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: AnimatedContainer(
                      duration: AppDurations.fast,
                      height: 60,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: scheme.surface,
                        borderRadius: BorderRadius.circular(AppRadius.field),
                        border: Border.all(
                          color: widget.hasError
                              ? status.danger
                              : (_focus.hasFocus && i == _activeIndex(text)
                                    ? scheme.primary
                                    : scheme.outline),
                          width: _focus.hasFocus && i == _activeIndex(text)
                              ? 2
                              : 1,
                        ),
                      ),
                      child: Text(
                        i < text.length ? text[i] : '',
                        // Fixed size: one character must always fit a box.
                        textScaler: TextScaler.noScaling,
                        style: AppTextStyles.code.copyWith(
                          fontSize: 26,
                          letterSpacing: 0,
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          // The real, invisible text field that receives the typing.
          Positioned.fill(
            child: Opacity(
              opacity: 0,
              child: TextField(
                key: const Key('joinCodeField'),
                controller: _controller,
                focusNode: _focus,
                enabled: widget.enabled,
                autofocus: widget.autofocus,
                showCursor: false,
                enableInteractiveSelection: false,
                autocorrect: false,
                enableSuggestions: false,
                keyboardType: TextInputType.visiblePassword,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.done,
                maxLength: widget.length,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp('[a-zA-Z0-9]')),
                  _UpperCaseFormatter(),
                ],
                decoration: const InputDecoration(
                  counterText: '',
                  border: InputBorder.none,
                  filled: false,
                ),
                onChanged: (value) {
                  setState(() {});
                  widget.onChanged(value);
                },
                onSubmitted: (_) => widget.onSubmitted?.call(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The box that the next character goes into.
  int _activeIndex(String text) =>
      text.length >= widget.length ? widget.length - 1 : text.length;
}

class _UpperCaseFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) => newValue.copyWith(text: newValue.text.toUpperCase());
}

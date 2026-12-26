import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../theme.dart';
import '../tokens/spacing.dart';

/// What [SerenityNumberField] lets the user type or paste.
enum NumberFieldInput {
  /// Any text on one line, up to [SerenityNumberField.maxFreeTextLength]
  /// characters: grouping ("1,234.5"), fractions ("1 1/2"), a Unicode minus
  /// ("−2") or a pasted unit ("5 km"). The app parses it, with serenity_text's
  /// `LocaleNumberParser`, and shows its own error for text that isn't a
  /// number. The keyboard is still the numeric one.
  free,

  /// Only digits, one decimal separator (`.` or `,`) and, when
  /// [SerenityNumberField.allowNegative] is true, a leading `-`. An edit or
  /// paste that would break this keeps the previous text.
  strict,
}

/// A labeled field for typing a number, with an optional error line.
///
/// By default ([NumberFieldInput.free]) it takes free text with a numeric
/// keyboard and leaves parsing to the app, which knows the user's locale;
/// [NumberFieldInput.strict] accepts only digits, one separator and a minus.
/// Autocorrect, suggestions and smart dashes are off in both modes, so a
/// typed `-` stays a minus.
class SerenityNumberField extends StatefulWidget {
  const SerenityNumberField({
    super.key,
    required this.label,
    required this.controller,
    this.onChanged,
    this.errorText,
    this.allowNegative = true,
    this.autofocus = false,
    this.input = NumberFieldInput.free,
  });

  /// The most characters [NumberFieldInput.free] keeps; a longer paste is
  /// cut to this length.
  static const int maxFreeTextLength = 64;

  final String label;
  final TextEditingController controller;
  final ValueChanged<String>? onChanged;
  final String? errorText;

  /// Whether the keyboard offers a minus sign and, in
  /// [NumberFieldInput.strict], whether a leading `-` is accepted.
  final bool allowNegative;
  final bool autofocus;

  /// Free text (default) or strict digits.
  final NumberFieldInput input;

  @override
  State<SerenityNumberField> createState() => _SerenityNumberFieldState();
}

class _SerenityNumberFieldState extends State<SerenityNumberField> {
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = SerenityTheme.of(context);
    final c = theme.colors;
    final hasError = widget.errorText != null;
    final borderColor = hasError
        ? c.danger
        : (_focus.hasFocus ? c.focus : c.outline);
    final formatter = switch (widget.input) {
      NumberFieldInput.free => LengthLimitingTextInputFormatter(
        SerenityNumberField.maxFreeTextLength,
      ),
      NumberFieldInput.strict => _WholeValueFormatter(
        RegExp(widget.allowNegative ? r'^-?\d*[.,]?\d*$' : r'^\d*[.,]?\d*$'),
      ),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: Text(
            widget.label,
            style: theme.typography.caption.copyWith(color: c.onSurfaceMuted),
          ),
        ),
        const SizedBox(height: SerenitySpacing.xs),
        Semantics(
          container: true,
          textField: true,
          label: widget.label,
          hint: widget.errorText,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _focus.requestFocus,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(SerenityRadius.m),
                  border: Border.all(
                    color: borderColor,
                    width: _focus.hasFocus || hasError ? 2 : 1,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: SerenitySpacing.m,
                    vertical: SerenitySpacing.m,
                  ),
                  child: EditableText(
                    controller: widget.controller,
                    focusNode: _focus,
                    autofocus: widget.autofocus,
                    style: theme.typography.display.copyWith(
                      color: c.onSurface,
                      fontSize: 28,
                    ),
                    cursorColor: c.focus,
                    backgroundCursorColor: c.outline,
                    keyboardType: TextInputType.numberWithOptions(
                      decimal: true,
                      signed: widget.allowNegative,
                    ),
                    autocorrect: false,
                    enableSuggestions: false,
                    smartDashesType: SmartDashesType.disabled,
                    smartQuotesType: SmartQuotesType.disabled,
                    inputFormatters: [formatter],
                    onChanged: widget.onChanged,
                  ),
                ),
              ),
            ),
          ),
        ),
        if (hasError) ...[
          const SizedBox(height: SerenitySpacing.xs),
          Semantics(
            liveRegion: true,
            child: Text(
              widget.errorText!,
              style: theme.typography.caption.copyWith(color: c.danger),
            ),
          ),
        ],
      ],
    );
  }
}

/// Keeps the previous text when an edit would make the value invalid,
/// instead of stripping characters one by one.
class _WholeValueFormatter extends TextInputFormatter {
  _WholeValueFormatter(this._valid);

  final RegExp _valid;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) => _valid.hasMatch(newValue.text) ? newValue : oldValue;
}

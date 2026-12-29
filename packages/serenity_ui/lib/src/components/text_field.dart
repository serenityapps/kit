import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../theme.dart';
import '../tokens/icons.dart';
import '../tokens/spacing.dart';
import 'icon_button.dart';

/// The texts of a [SerenityTextField]'s character counter, from the app
/// (serenity_core's `TextFieldStrings` gives them in en, pt and es).
@immutable
class TextFieldCounterLabels {
  const TextFieldCounterLabels({required this.shown, required this.spoken});

  /// The counter as shown under the field: "12/40".
  final String Function(int length, int maxLength) shown;

  /// What screen readers hear with the field: "28 characters left".
  final String Function(int remaining) spoken;
}

/// A labeled one-line text field (a pattern's name, a label), with an
/// optional helper or error line, a character counter and a clear button.
///
/// [label] is shown above the field and is its screen-reader label; the
/// field's hint for screen readers is the error (or else [helperText]) and
/// the characters left. [errorText] replaces [helperText] and is announced
/// when it appears.
///
/// [maxLength] limits the text in user-perceived characters (an emoji with
/// a skin tone is one); with [counter] the count shows at the end of the
/// line under the field. A paste past the limit is cut to it.
///
/// Autocorrect is off by default, so a typed name is kept as typed;
/// suggestions above the keyboard stay on, as they change nothing until
/// tapped. Smart dashes and quotes follow [autocorrect].
///
/// With [clearLabel] ("Clear Name") a × button clears the text while there
/// is any and the field is enabled. With [enabled] false the field can't be
/// focused or edited and is drawn in muted colours. Text scaling is capped
/// at 2×.
class SerenityTextField extends StatefulWidget {
  const SerenityTextField({
    super.key,
    required this.label,
    required this.controller,
    this.focusNode,
    this.onChanged,
    this.onSubmitted,
    this.helperText,
    this.errorText,
    this.maxLength,
    this.counter,
    this.clearLabel,
    this.textInputAction = TextInputAction.done,
    this.textCapitalization = TextCapitalization.sentences,
    this.autofocus = false,
    this.enabled = true,
    this.autocorrect = false,
    this.enableSuggestions = true,
  }) : assert(maxLength == null || maxLength > 0, 'maxLength must be > 0'),
       assert(
         counter == null || maxLength != null,
         'a counter needs a maxLength',
       );

  /// Shown above the field; the field's screen-reader label ("Name").
  final String label;
  final TextEditingController controller;

  /// The field's focus node; the field makes its own when null.
  final FocusNode? focusNode;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  /// A line under the field while there is no error ("Optional").
  final String? helperText;

  /// What's wrong with the text; replaces [helperText], drawn in the danger
  /// colour and announced to screen readers when it appears.
  final String? errorText;

  /// The most characters the field keeps; null for no limit.
  final int? maxLength;

  /// Counter texts; the count shows only with a [maxLength].
  final TextFieldCounterLabels? counter;

  /// Label of the clear button; no clear button when null.
  final String? clearLabel;

  /// The keyboard's action key; [onSubmitted] runs when it is pressed.
  final TextInputAction textInputAction;
  final TextCapitalization textCapitalization;
  final bool autofocus;
  final bool enabled;

  /// Whether the keyboard may replace words as they are typed (off by
  /// default: no surprises in a name).
  final bool autocorrect;

  /// Whether the keyboard shows word suggestions (only applied when tapped).
  final bool enableSuggestions;

  @override
  State<SerenityTextField> createState() => _SerenityTextFieldState();
}

class _SerenityTextFieldState extends State<SerenityTextField> {
  FocusNode? _own;

  FocusNode get _focus => widget.focusNode ?? (_own ??= FocusNode());

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
    _focus.addListener(_changed);
    _applyEnabled();
  }

  @override
  void didUpdateWidget(SerenityTextField old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_changed);
      widget.controller.addListener(_changed);
    }
    final oldFocus = old.focusNode ?? _own;
    if (oldFocus != _focus) {
      oldFocus?.removeListener(_changed);
      _focus.addListener(_changed);
    }
    _applyEnabled();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    _focus.removeListener(_changed);
    _own?.dispose();
    super.dispose();
  }

  void _changed() => setState(() {});

  /// A disabled field gives up focus and can't take it again.
  void _applyEnabled() {
    _focus.canRequestFocus = widget.enabled;
    if (!widget.enabled) _focus.unfocus();
  }

  void _clear() {
    widget.controller.clear();
    widget.onChanged?.call('');
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final theme = SerenityTheme.of(context);
    final c = theme.colors;
    final enabled = widget.enabled;
    final error = widget.errorText;
    final hasError = error != null;
    final focused = _focus.hasFocus;
    final text = widget.controller.text;
    final maxLength = widget.maxLength;
    final counter = maxLength == null ? null : widget.counter;
    final length = text.characters.length;
    final message = error ?? widget.helperText;
    final hint = [
      ?message,
      if (counter != null)
        counter.spoken((maxLength! - length).clamp(0, maxLength)),
    ].join('\n');
    final borderColor = hasError ? c.danger : (focused ? c.focus : c.outline);
    final style = theme.typography.body.copyWith(
      color: enabled ? c.onSurface : c.onSurfaceMuted,
    );
    final caption = theme.typography.caption;
    final showClear = widget.clearLabel != null && enabled && text.isNotEmpty;

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // The field's node reads the label.
          ExcludeSemantics(
            child: Text(
              widget.label,
              style: caption.copyWith(color: c.onSurfaceMuted),
            ),
          ),
          const SizedBox(height: SerenitySpacing.xs),
          DecoratedBox(
            decoration: BoxDecoration(
              // A disabled field sits flat on the background.
              color: enabled ? c.surface : c.background,
              borderRadius: BorderRadius.circular(SerenityRadius.m),
              border: Border.all(
                color: borderColor,
                width: focused || hasError
                    ? SerenityStroke.regular
                    : SerenityStroke.hairline,
              ),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: serenityMinTouchTarget,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      // Screen readers tap the text field itself.
                      excludeFromSemantics: true,
                      onTap: enabled ? _focus.requestFocus : null,
                      child: Semantics(
                        container: true,
                        textField: true,
                        enabled: enabled,
                        label: widget.label,
                        hint: hint.isEmpty ? null : hint,
                        child: Padding(
                          padding: const EdgeInsetsDirectional.only(
                            start: SerenitySpacing.m,
                            end: SerenitySpacing.s,
                            top: SerenitySpacing.s + SerenitySpacing.xs,
                            bottom: SerenitySpacing.s + SerenitySpacing.xs,
                          ),
                          child: EditableText(
                            controller: widget.controller,
                            focusNode: _focus,
                            autofocus: widget.autofocus && enabled,
                            readOnly: !enabled,
                            style: style,
                            cursorColor: c.focus,
                            backgroundCursorColor: c.outline,
                            keyboardType: TextInputType.text,
                            textInputAction: widget.textInputAction,
                            textCapitalization: widget.textCapitalization,
                            autocorrect: widget.autocorrect,
                            enableSuggestions: widget.enableSuggestions,
                            smartDashesType: widget.autocorrect
                                ? SmartDashesType.enabled
                                : SmartDashesType.disabled,
                            smartQuotesType: widget.autocorrect
                                ? SmartQuotesType.enabled
                                : SmartQuotesType.disabled,
                            inputFormatters: [
                              if (maxLength != null)
                                LengthLimitingTextInputFormatter(maxLength),
                            ],
                            onChanged: widget.onChanged,
                            onSubmitted: widget.onSubmitted,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (showClear)
                    SerenityIconButton(
                      icon: SerenityIcons.x,
                      label: widget.clearLabel!,
                      onPressed: _clear,
                      size: SerenityIconSize.s,
                    ),
                ],
              ),
            ),
          ),
          if (message != null || counter != null) ...[
            const SizedBox(height: SerenitySpacing.xs),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: switch ((error, message)) {
                    // Its own node, so it is announced when it appears; the
                    // field's hint repeats it for later visits.
                    (final String e, _) => Semantics(
                      liveRegion: true,
                      child: Text(e, style: caption.copyWith(color: c.danger)),
                    ),
                    // The field's hint reads the helper.
                    (null, final String m) => ExcludeSemantics(
                      child: Text(
                        m,
                        style: caption.copyWith(color: c.onSurfaceMuted),
                      ),
                    ),
                    (null, null) => const SizedBox.shrink(),
                  },
                ),
                if (counter != null) ...[
                  const SizedBox(width: SerenitySpacing.s),
                  // The field's hint reads the characters left.
                  ExcludeSemantics(
                    child: Text(
                      counter.shown(length, maxLength!),
                      style: caption.copyWith(
                        color: c.onSurfaceMuted,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

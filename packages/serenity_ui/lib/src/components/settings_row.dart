import 'package:flutter/widgets.dart';

import '../theme.dart';
import '../tokens/icons.dart';
import '../tokens/motion.dart';
import '../tokens/spacing.dart';
import 'pressable.dart';

enum _Kind { toggle, choice, link, value }

/// One row of a settings screen, in four kinds:
///
/// - [SettingsRow.toggle]: an on/off switch (the whole row toggles);
/// - [SettingsRow.choice]: shows the current choice; the app opens a sheet;
/// - [SettingsRow.link]: opens a screen, or an external page ([external]);
/// - [SettingsRow.value]: a read-only value (version), optionally tappable.
///
/// One semantics node per row reads title, subtitle and value together.
class SettingsRow extends StatelessWidget {
  const SettingsRow.toggle({
    super.key,
    required this.title,
    required bool this.on,
    required ValueChanged<bool>? onChanged,
    this.subtitle,
  }) : _kind = _Kind.toggle,
       onToggle = onChanged,
       value = null,
       onTap = null,
       external = false;

  const SettingsRow.choice({
    super.key,
    required this.title,
    required String this.value,
    required this.onTap,
    this.subtitle,
  }) : _kind = _Kind.choice,
       on = null,
       onToggle = null,
       external = false;

  const SettingsRow.link({
    super.key,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.external = false,
  }) : _kind = _Kind.link,
       value = null,
       on = null,
       onToggle = null;

  const SettingsRow.value({
    super.key,
    required this.title,
    required String this.value,
    this.onTap,
    this.subtitle,
  }) : _kind = _Kind.value,
       on = null,
       onToggle = null,
       external = false;

  final _Kind _kind;
  final String title;
  final String? subtitle;

  /// The choice or value shown at the trailing end.
  final String? value;

  /// The switch state of a toggle row.
  final bool? on;
  final ValueChanged<bool>? onToggle;
  final VoidCallback? onTap;

  /// A link row that leaves the app shows an external-link icon.
  final bool external;

  @override
  Widget build(BuildContext context) {
    final subtitle = this.subtitle;
    final value = this.value;
    final label = [title, ?subtitle, ?value].join(', ');
    final toggle = _kind == _Kind.toggle;
    final tap = toggle
        ? (onToggle == null ? null : () => onToggle!(!on!))
        : onTap;
    Widget content(PressState state) => LayoutBuilder(
      builder: (context, constraints) =>
          _content(context, state, maxWidth: constraints.maxWidth),
    );

    if (_kind == _Kind.value && onTap == null) {
      return Semantics(
        container: true,
        label: label,
        excludeSemantics: true,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: content(
            const PressState(enabled: false, pressed: false, focused: false),
          ),
        ),
      );
    }
    return PressableFeedback(
      onTap: tap,
      semanticLabel: label,
      toggled: on,
      borderRadius: BorderRadius.zero,
      minSize: const Size(serenityMinTouchTarget, 56),
      builder: (context, state) => content(state),
    );
  }

  Widget _content(
    BuildContext context,
    PressState state, {
    required double maxWidth,
  }) {
    final theme = SerenityTheme.of(context);
    final c = theme.colors;
    final subtitle = this.subtitle;
    final value = this.value;
    final toggle = _kind == _Kind.toggle;
    final ink = state.enabled || _kind == _Kind.value
        ? c.onSurface
        : c.onSurfaceMuted;
    final chevron =
        _kind == _Kind.choice ||
        _kind == _Kind.link ||
        (_kind == _Kind.value && onTap != null);
    final valueStyle = theme.typography.body.copyWith(color: c.onSurfaceMuted);
    final stacked =
        value != null &&
        !_titleFitsBeside(
          context,
          title: title,
          value: value,
          maxWidth: maxWidth,
          trailing: chevron ? SerenitySpacing.s + SerenityIconSize.s : 0,
        );
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: SerenitySpacing.m,
        vertical: SerenitySpacing.s,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: theme.typography.body.copyWith(color: ink)),
                if (subtitle != null)
                  Text(
                    subtitle,
                    style: theme.typography.caption.copyWith(
                      color: c.onSurfaceMuted,
                    ),
                  ),
                if (stacked) Text(value, style: valueStyle),
              ],
            ),
          ),
          if (value != null && !stacked) ...[
            const SizedBox(width: SerenitySpacing.m),
            ConstrainedBox(
              // The value never takes more than half the row from the
              // title; long values wrap.
              constraints: BoxConstraints(maxWidth: maxWidth / 2),
              child: Text(value, textAlign: TextAlign.end, style: valueStyle),
            ),
          ],
          if (toggle) ...[
            const SizedBox(width: SerenitySpacing.m),
            _Switch(on: on!, enabled: state.enabled),
          ],
          if (chevron) ...[
            const SizedBox(width: SerenitySpacing.s),
            Icon(
              external
                  ? SerenityIcons.externalLink
                  : SerenityIcons.chevronRight,
              size: SerenityIconSize.s,
              color: c.onSurfaceMuted,
            ),
          ],
        ],
      ),
    );
  }

  /// Whether [title] can sit beside [value] in a row [maxWidth] wide (with
  /// [trailing] dp of icon after the value) without a word of the title
  /// breaking: the value takes its one-line width, at most half the row. When
  /// not (long words, large text), the row shows the value under the title.
  static bool _titleFitsBeside(
    BuildContext context, {
    required String title,
    required String value,
    required double maxWidth,
    double trailing = 0,
  }) {
    final style = SerenityTheme.of(context).typography.body;
    final direction = Directionality.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    double width(String text) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: direction,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final w = painter.width;
      painter.dispose();
      return w;
    }

    final valueWidth = width(value).clamp(0, maxWidth / 2);
    final titleWidth =
        maxWidth -
        2 * SerenitySpacing.m -
        SerenitySpacing.m -
        valueWidth -
        trailing;
    return title
        .split(RegExp(r'\s+'))
        .every((word) => width(word) <= titleWidth);
  }
}

/// The switch of a toggle row: the thumb's side and a check mark show the
/// state, not colour alone (D30).
class _Switch extends StatelessWidget {
  const _Switch({required this.on, required this.enabled});

  final bool on;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final c = SerenityTheme.of(context).colors;
    final track = !enabled
        ? c.surfaceVariant
        : (on ? c.primary : c.surfaceVariant);
    final thumb = !enabled ? c.outline : (on ? c.onPrimary : c.outline);
    return AnimatedContainer(
      duration: SerenityMotion.of(context, SerenityMotion.short),
      curve: SerenityMotion.standard,
      width: 52,
      height: 32,
      padding: const EdgeInsets.all(4),
      alignment: on
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      decoration: BoxDecoration(
        color: track,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: on && enabled ? c.primary : c.outline),
      ),
      child: Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(color: thumb, shape: BoxShape.circle),
        alignment: Alignment.center,
        child: on
            ? Icon(SerenityIcons.check, size: 16, color: c.primary)
            : null,
      ),
    );
  }
}

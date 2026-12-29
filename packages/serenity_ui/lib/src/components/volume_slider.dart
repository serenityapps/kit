import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../theme.dart';
import '../tokens/icons.dart';
import '../tokens/motion.dart';
import '../tokens/spacing.dart';
import 'focus_ring.dart';
import 'icon_button.dart';

/// The texts of a [VolumeSlider]. Core's `CoreLocalizations.volumeLabels`
/// builds them in en, pt and es.
@immutable
class VolumeLabels {
  const VolumeLabels({
    required this.decrease,
    required this.increase,
    required this.percent,
    required this.spokenPercent,
  });

  /// The − button's label ("Decrease Sound cues").
  final String decrease;

  /// The + button's label ("Increase Sound cues").
  final String increase;

  /// A whole percent as shown ("60%").
  final String Function(int percent) percent;

  /// A whole percent as screen readers say it ("60 percent").
  final String Function(int percent) spokenPercent;
}

/// A volume from 0 to 1 (PLATFORM §5, W5): − and + buttons around a slider,
/// with the [label] and the percent above it and an optional [trailing]
/// widget beside them (a "Test" button). breathe's and interval-timer's
/// cue volume, white-noise's layers and master, metronome's click.
///
/// Values are whole percents: [onChanged] gets `percent / 100`. The buttons
/// and screen-reader actions move to the next multiple of [step] (10 % by
/// default) and are disabled at 0 and 1; drag or tap the track for any
/// percent. The buttons are labelled 48 × 48 targets; the slider is one
/// semantics node, "Sound cues, 60 percent", with increase and decrease
/// actions. With keyboard focus, the arrow keys step and Home and End go
/// to 0 and 1. A step slides the thumb, instantly with reduce motion; a drag
/// follows the finger.
class VolumeSlider extends StatefulWidget {
  const VolumeSlider({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    required this.labels,
    this.onChangeEnd,
    this.step = 0.1,
    this.trailing,
  }) : assert(step >= 0.01 && step <= 1);

  /// What the volume is for ("Sound cues", "Rain").
  final String label;

  /// From 0 to 1; values outside are shown clamped.
  final double value;

  /// Null disables the control (not [trailing]).
  final ValueChanged<double>? onChanged;

  /// Called with the final value when a drag or tap ends, and after each
  /// step: where to save the setting.
  final ValueChanged<double>? onChangeEnd;
  final VolumeLabels labels;
  final double step;

  /// Shown at the end of the label's row, e.g. a `SerenityButton` "Test".
  final Widget? trailing;

  /// Diameter of the slider's thumb.
  static const thumbSize = SerenityIconSize.s;

  @override
  State<VolumeSlider> createState() => _VolumeSliderState();
}

enum _Move { up, down, min, max }

class _MoveIntent extends Intent {
  const _MoveIntent(this.move);

  final _Move move;
}

class _VolumeSliderState extends State<VolumeSlider> {
  bool _dragging = false;
  bool _focused = false;

  /// The last percent a drag or tap reached; the parent may not have
  /// rebuilt yet.
  int _reached = 0;

  bool get _enabled => widget.onChanged != null;

  @override
  void didUpdateWidget(VolumeSlider old) {
    super.didUpdateWidget(old);
    // Disabled mid-drag: the drag's end never comes.
    if (!_enabled) _dragging = false;
  }

  int get _percent => (widget.value.clamp(0.0, 1.0) * 100).round();

  int get _stepPercent => (widget.step * 100).round();

  /// The percent [move] leads to, or null when disabled or already there.
  int? _target(_Move move) {
    if (!_enabled) return null;
    final p = _percent;
    final s = _stepPercent;
    final next = switch (move) {
      _Move.up => math.min(100, (p ~/ s + 1) * s),
      _Move.down => math.max(0, ((p + s - 1) ~/ s - 1) * s),
      _Move.min => 0,
      _Move.max => 100,
    };
    return next == p ? null : next;
  }

  void _emit(int percent) {
    _reached = percent;
    if (percent != _percent) widget.onChanged!(percent / 100);
  }

  void _move(_Move move) {
    final next = _target(move);
    if (next == null) return;
    widget.onChanged!(next / 100);
    widget.onChangeEnd?.call(next / 100);
  }

  int _percentAt(double dx, double width) {
    final usable = math.max(width - VolumeSlider.thumbSize, 1.0);
    final f = ((dx - VolumeSlider.thumbSize / 2) / usable).clamp(0.0, 1.0);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return ((rtl ? 1 - f : f) * 100).round();
  }

  void _drag(double dx, double width) {
    if (!_dragging) setState(() => _dragging = true);
    _emit(_percentAt(dx, width));
  }

  /// Ends a drag. A tap also cancels the drag recognizer, which then never
  /// started.
  void _end() {
    if (!_dragging) return;
    setState(() => _dragging = false);
    widget.onChangeEnd?.call(_reached / 100);
  }

  Widget _button(_Move move, IconData icon, String label) => SerenityIconButton(
    icon: icon,
    label: label,
    onPressed: _target(move) == null ? null : () => _move(move),
  );

  Widget _track(SerenityThemeData theme) {
    final c = theme.colors;
    final fill = _enabled ? c.gaugeNeedle : c.onSurfaceMuted;
    final up = _target(_Move.up);
    final down = _target(_Move.down);
    final spoken = widget.labels.spokenPercent;
    final ltr = Directionality.of(context) == TextDirection.ltr;
    const increase = _MoveIntent(_Move.up);
    const decrease = _MoveIntent(_Move.down);
    return Semantics(
      container: true,
      slider: true,
      enabled: _enabled,
      focusable: _enabled,
      label: widget.label,
      value: spoken(_percent),
      increasedValue: up == null ? null : spoken(up),
      decreasedValue: down == null ? null : spoken(down),
      onIncrease: up == null ? null : () => _move(_Move.up),
      onDecrease: down == null ? null : () => _move(_Move.down),
      // Drags and taps are for sight; screen readers adjust.
      excludeSemantics: true,
      child: FocusableActionDetector(
        enabled: _enabled,
        onShowFocusHighlight: (v) => setState(() => _focused = v),
        shortcuts: {
          const SingleActivator(LogicalKeyboardKey.arrowUp): increase,
          const SingleActivator(LogicalKeyboardKey.arrowDown): decrease,
          const SingleActivator(LogicalKeyboardKey.arrowRight): ltr
              ? increase
              : decrease,
          const SingleActivator(LogicalKeyboardKey.arrowLeft): ltr
              ? decrease
              : increase,
          const SingleActivator(LogicalKeyboardKey.home): const _MoveIntent(
            _Move.min,
          ),
          const SingleActivator(LogicalKeyboardKey.end): const _MoveIntent(
            _Move.max,
          ),
        },
        actions: {
          _MoveIntent: CallbackAction<_MoveIntent>(
            onInvoke: (intent) {
              _move(intent.move);
              return null;
            },
          ),
        },
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: _enabled
                  ? (d) {
                      _emit(_percentAt(d.localPosition.dx, width));
                      widget.onChangeEnd?.call(_reached / 100);
                    }
                  : null,
              onHorizontalDragStart: _enabled
                  ? (d) => _drag(d.localPosition.dx, width)
                  : null,
              onHorizontalDragUpdate: _enabled
                  ? (d) => _drag(d.localPosition.dx, width)
                  : null,
              onHorizontalDragEnd: _enabled ? (_) => _end() : null,
              onHorizontalDragCancel: _enabled ? _end : null,
              child: FocusRing(
                focused: _focused,
                child: SizedBox(
                  height: serenityMinTouchTarget,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(end: _percent / 100),
                    duration: _dragging
                        ? Duration.zero
                        : SerenityMotion.of(context, SerenityMotion.short),
                    curve: SerenityMotion.standard,
                    builder: (context, f, _) => Stack(
                      alignment: Alignment.center,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: VolumeSlider.thumbSize / 2,
                          ),
                          child: Container(
                            height: SerenityStroke.bold,
                            decoration: BoxDecoration(
                              color: c.gaugeTrack,
                              borderRadius: BorderRadius.circular(
                                SerenityStroke.bold,
                              ),
                            ),
                            alignment: AlignmentDirectional.centerStart,
                            child: FractionallySizedBox(
                              widthFactor: f,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: fill,
                                  borderRadius: BorderRadius.circular(
                                    SerenityStroke.bold,
                                  ),
                                ),
                                child: const SizedBox.expand(),
                              ),
                            ),
                          ),
                        ),
                        Align(
                          alignment: AlignmentDirectional(f * 2 - 1, 0),
                          child: Container(
                            width: VolumeSlider.thumbSize,
                            height: VolumeSlider.thumbSize,
                            decoration: BoxDecoration(
                              color: fill,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = SerenityTheme.of(context);
    final c = theme.colors;
    final color = _enabled ? c.onSurface : c.onSurfaceMuted;
    final percentStyle = theme.typography.label.copyWith(
      color: color,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final trailing = widget.trailing;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 2,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The percent and trailing go under the label when they don't
          // fit beside it (2× text, long labels).
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: SerenitySpacing.s,
            children: [
              // The slider's node reads the label and the percent.
              ExcludeSemantics(
                child: Text(
                  widget.label,
                  style: theme.typography.label.copyWith(color: color),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // As wide as "100%", so nothing moves as it changes.
                  ExcludeSemantics(
                    child: Stack(
                      alignment: AlignmentDirectional.centerEnd,
                      children: [
                        Visibility(
                          visible: false,
                          maintainSize: true,
                          maintainAnimation: true,
                          maintainState: true,
                          child: Text(
                            widget.labels.percent(100),
                            style: percentStyle,
                          ),
                        ),
                        Text(
                          widget.labels.percent(_percent),
                          style: percentStyle,
                        ),
                      ],
                    ),
                  ),
                  if (trailing != null) ...[
                    const SizedBox(width: SerenitySpacing.s),
                    trailing,
                  ],
                ],
              ),
            ],
          ),
          Row(
            children: [
              _button(_Move.down, SerenityIcons.minus, widget.labels.decrease),
              Expanded(child: _track(theme)),
              _button(_Move.up, SerenityIcons.plus, widget.labels.increase),
            ],
          ),
        ],
      ),
    );
  }
}

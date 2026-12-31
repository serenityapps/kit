import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../theme.dart';
import '../tokens/colors.dart';
import '../tokens/icons.dart';
import '../tokens/spacing.dart';
import 'focus_ring.dart';
import 'pressable.dart';
import 'word_safe_text.dart';

/// A preset of a [SerenityColorPicker]: a colour and the name screen
/// readers and the preview give it ("Ocean").
@immutable
class NamedColor {
  const NamedColor(this.name, this.color);

  final String name;
  final Color color;
}

/// The coarse name of a colour, so a custom colour is never described by
/// numbers alone ("Custom (blue)", "200 degrees, blue").
enum ColorFamily {
  red,
  orange,
  yellow,
  green,
  teal,
  blue,
  purple,
  pink,
  gray,
  black,
  white;

  /// The family of [color]: black when it is very dark, white or gray when
  /// it has almost no saturation, else the family of its hue.
  static ColorFamily of(Color color) => ofHsv(HSVColor.fromColor(color));

  /// [of] for a colour already in HSV (keeps the hue of grays).
  static ColorFamily ofHsv(HSVColor hsv) {
    if (hsv.value < 0.15) return black;
    if (hsv.saturation < 0.12) return hsv.value > 0.9 ? white : gray;
    return ofHue(hsv.hue);
  }

  /// The family of a fully saturated colour at [hue] degrees.
  static ColorFamily ofHue(double hue) {
    final h = hue % 360;
    if (h < 15) return red;
    if (h < 45) return orange;
    if (h < 70) return yellow;
    if (h < 165) return green;
    if (h < 195) return teal;
    if (h < 255) return blue;
    if (h < 290) return purple;
    if (h < 345) return pink;
    return red;
  }
}

/// The texts of a [SerenityColorPicker]. Core's
/// `CoreLocalizations.colorPickerLabels` builds them in en, pt and es.
@immutable
class ColorPickerLabels {
  const ColorPickerLabels({
    required this.custom,
    required this.customName,
    required this.family,
    required this.hue,
    required this.saturation,
    required this.brightness,
    required this.degrees,
    required this.spokenHue,
    required this.percent,
    required this.spokenPercent,
  });

  /// The heading above the sliders ("Custom color").
  final String custom;

  /// The name of a colour that is no preset, from its family's name
  /// ("Custom (blue)").
  final String Function(String family) customName;

  /// A family's name ("blue").
  final String Function(ColorFamily family) family;

  /// The sliders' labels ("Hue", "Saturation", "Brightness").
  final String hue;
  final String saturation;
  final String brightness;

  /// A hue as shown ("200°").
  final String Function(int degrees) degrees;

  /// A hue as screen readers say it, with its family's name ("200 degrees,
  /// blue").
  final String Function(int degrees, String family) spokenHue;

  /// A whole percent as shown ("60%").
  final String Function(int percent) percent;

  /// A whole percent as screen readers say it ("60 percent").
  final String Function(int percent) spokenPercent;
}

/// A colour chosen from named presets or made with hue, saturation and
/// brightness sliders: breathe's colour guide, which fills the screen with
/// it.
///
/// From the top: a preview (a swatch, the [label] and the colour's name: the
/// preset's, or "Custom (blue)"), a row of preset swatches, then the
/// [ColorPickerLabels.custom] heading and three sliders. Colour is never the
/// only signal (D30): every swatch has its name for screen readers and the
/// preview names the colour; a chosen preset shows a check mark.
///
/// - Swatches are 48 × 48 buttons, marked selected when [value] is that
///   preset; a tap picks it exactly.
/// - Each slider is one semantics node ("Hue, 200 degrees, blue";
///   "Saturation, 40 percent") with increase and decrease actions (10° and
///   5 %). With keyboard focus the arrow keys step (left and right follow the
///   text direction) and Home and End go to the ends; tap or drag the track
///   for any whole degree or percent. Tracks run from the start edge, so
///   they flip right to left.
/// - The preview is one node: "[label], Ocean".
///
/// Colours are opaque; [value]'s alpha is ignored. Grays keep the hue and
/// saturation the sliders last had while [value] comes back unchanged.
/// [onChanged] gets every change; [onChangeEnd] once per tap, step or drag,
/// where to save the setting. Text scaling is capped at 2×.
///
/// PLATFORM's `SwatchPicker` stays its own component: it picks a theme role
/// (`chartSeries1..4`) that changes with the scheme; this one picks one fixed
/// colour.
class SerenityColorPicker extends StatefulWidget {
  const SerenityColorPicker({
    super.key,
    required this.label,
    required this.value,
    required this.presets,
    required this.labels,
    required this.onChanged,
    this.onChangeEnd,
  });

  /// What the colour is for ("Color", "Guide color").
  final String label;

  /// The chosen colour.
  final Color value;

  /// The swatches, in order; core's `calmColors` are the usual eight.
  final List<NamedColor> presets;
  final ColorPickerLabels labels;

  /// Null disables the picker.
  final ValueChanged<Color>? onChanged;

  /// Called with the final colour after a tap, a step or a drag.
  final ValueChanged<Color>? onChangeEnd;

  /// Diameter of a swatch's colour, inside its 48 × 48 target.
  static const swatchSize = 40.0;

  /// Diameter of a slider's thumb.
  static const thumbSize = SerenityIconSize.l;

  /// The step of the hue slider's actions and arrow keys, in degrees.
  static const hueStep = 10;

  /// The step of the saturation and brightness sliders, in percent.
  static const percentStep = 5;

  @override
  State<SerenityColorPicker> createState() => _SerenityColorPickerState();
}

class _SerenityColorPickerState extends State<SerenityColorPicker> {
  /// What the sliders show; kept apart from [_color] so grays keep a hue.
  late HSVColor _hsv;

  /// The colour last emitted or received.
  late Color _color;

  bool get _enabled => widget.onChanged != null;

  @override
  void initState() {
    super.initState();
    _take(widget.value);
  }

  @override
  void didUpdateWidget(SerenityColorPicker old) {
    super.didUpdateWidget(old);
    if (_argb(widget.value) != _argb(_color)) _take(widget.value);
  }

  static int _argb(Color c) => c.toARGB32() | 0xFF000000;

  void _take(Color c) {
    _color = c.withValues(alpha: 1);
    _hsv = HSVColor.fromColor(_color);
  }

  void _emit(Color c, {required bool end}) {
    widget.onChanged!(c);
    if (end) widget.onChangeEnd?.call(c);
  }

  void _pick(NamedColor preset) {
    setState(() => _take(preset.color));
    _emit(_color, end: true);
  }

  void _setHsv(HSVColor hsv) {
    setState(() {
      _hsv = hsv;
      _color = hsv.toColor();
    });
    _emit(_color, end: false);
  }

  void _end() => widget.onChangeEnd?.call(_color);

  NamedColor? get _preset {
    for (final p in widget.presets) {
      if (_argb(p.color) == _argb(_color)) return p;
    }
    return null;
  }

  String get _name {
    final preset = _preset;
    if (preset != null) return preset.name;
    final l = widget.labels;
    return l.customName(l.family(ColorFamily.ofHsv(_hsv)));
  }

  Widget _preview(SerenityThemeData theme) {
    final c = theme.colors;
    return Semantics(
      container: true,
      label: widget.label,
      value: _name,
      excludeSemantics: true,
      child: Row(
        children: [
          Container(
            width: serenityMinTouchTarget * 1.5,
            height: serenityMinTouchTarget,
            decoration: BoxDecoration(
              color: _color,
              borderRadius: BorderRadius.circular(SerenityRadius.m),
              border: Border.all(color: c.outline),
            ),
          ),
          const SizedBox(width: SerenitySpacing.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                WordSafeText(
                  widget.label,
                  style: theme.typography.caption.copyWith(
                    color: c.onSurfaceMuted,
                  ),
                ),
                WordSafeText(
                  _name,
                  style: theme.typography.label.copyWith(
                    color: _enabled ? c.onSurface : c.onSurfaceMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _swatch(SerenityThemeData theme, NamedColor preset) {
    final c = theme.colors;
    final selected = _argb(preset.color) == _argb(_color);
    final shape = BorderRadius.circular(serenityMinTouchTarget / 2);
    return PressableFeedback(
      onTap: _enabled ? () => _pick(preset) : null,
      semanticLabel: preset.name,
      selected: selected,
      borderRadius: shape,
      builder: (context, state) => SizedBox.square(
        dimension: serenityMinTouchTarget,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: selected
                ? Border.all(color: c.onSurface, width: SerenityStroke.regular)
                : null,
          ),
          child: Center(
            child: Container(
              width: SerenityColorPicker.swatchSize,
              height: SerenityColorPicker.swatchSize,
              decoration: BoxDecoration(
                color: preset.color,
                shape: BoxShape.circle,
                border: Border.all(color: c.outline),
              ),
              child: selected
                  ? Icon(
                      SerenityIcons.check,
                      size: SerenityIconSize.m,
                      color: SerenityPresetColors.contentOn(preset.color),
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = SerenityTheme.of(context);
    final c = theme.colors;
    final l = widget.labels;
    final h = _hsv;
    final hue = h.hue.round() % 360;
    final saturation = (h.saturation * 100).round();
    final brightness = (h.value * 100).round();
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 2,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _preview(theme),
          const SizedBox(height: SerenitySpacing.m),
          Wrap(
            spacing: SerenitySpacing.xs,
            runSpacing: SerenitySpacing.xs,
            children: [for (final p in widget.presets) _swatch(theme, p)],
          ),
          const SizedBox(height: SerenitySpacing.m),
          Semantics(
            header: true,
            child: WordSafeText(
              l.custom,
              style: theme.typography.label.copyWith(
                color: _enabled ? c.onSurface : c.onSurfaceMuted,
              ),
            ),
          ),
          const SizedBox(height: SerenitySpacing.s),
          _ChannelSlider(
            label: l.hue,
            value: hue,
            max: 359,
            step: SerenityColorPicker.hueStep,
            shown: l.degrees,
            spoken: (d) =>
                l.spokenHue(d, l.family(ColorFamily.ofHue(d.toDouble()))),
            track: [
              for (var d = 0; d <= 360; d += 60)
                HSVColor.fromAHSV(1, d % 360, 1, 1).toColor(),
            ],
            thumb: _color,
            enabled: _enabled,
            onChanged: (d) => _setHsv(h.withHue(d.toDouble())),
            onChangeEnd: _end,
          ),
          _ChannelSlider(
            label: l.saturation,
            value: saturation,
            max: 100,
            step: SerenityColorPicker.percentStep,
            shown: l.percent,
            spoken: l.spokenPercent,
            track: [
              h.withSaturation(0).toColor(),
              h.withSaturation(1).toColor(),
            ],
            thumb: _color,
            enabled: _enabled,
            onChanged: (p) => _setHsv(h.withSaturation(p / 100)),
            onChangeEnd: _end,
          ),
          _ChannelSlider(
            label: l.brightness,
            value: brightness,
            max: 100,
            step: SerenityColorPicker.percentStep,
            shown: l.percent,
            spoken: l.spokenPercent,
            track: [h.withValue(0).toColor(), h.withValue(1).toColor()],
            thumb: _color,
            enabled: _enabled,
            onChanged: (p) => _setHsv(h.withValue(p / 100)),
            onChangeEnd: _end,
          ),
        ],
      ),
    );
  }
}

enum _Move { up, down, min, max }

class _MoveIntent extends Intent {
  const _MoveIntent(this.move);

  final _Move move;
}

/// One channel of the picker: a label and value above a gradient track,
/// whole numbers from 0 to [max].
class _ChannelSlider extends StatefulWidget {
  const _ChannelSlider({
    required this.label,
    required this.value,
    required this.max,
    required this.step,
    required this.shown,
    required this.spoken,
    required this.track,
    required this.thumb,
    required this.enabled,
    required this.onChanged,
    required this.onChangeEnd,
  });

  final String label;
  final int value;
  final int max;
  final int step;
  final String Function(int) shown;
  final String Function(int) spoken;

  /// The track's colours, from the start edge to the end.
  final List<Color> track;
  final Color thumb;
  final bool enabled;
  final ValueChanged<int> onChanged;
  final VoidCallback onChangeEnd;

  @override
  State<_ChannelSlider> createState() => _ChannelSliderState();
}

class _ChannelSliderState extends State<_ChannelSlider> {
  bool _dragging = false;
  bool _focused = false;

  @override
  void didUpdateWidget(_ChannelSlider old) {
    super.didUpdateWidget(old);
    // Disabled mid-drag: the drag's end never comes.
    if (!widget.enabled) _dragging = false;
  }

  /// The value [move] leads to, or null when disabled or already there.
  int? _target(_Move move) {
    if (!widget.enabled) return null;
    final v = widget.value;
    final s = widget.step;
    final next = switch (move) {
      _Move.up => (v ~/ s + 1) * s,
      _Move.down => ((v + s - 1) ~/ s - 1) * s,
      _Move.min => 0,
      _Move.max => widget.max,
    }.clamp(0, widget.max);
    return next == v ? null : next;
  }

  void _move(_Move move) {
    final next = _target(move);
    if (next == null) return;
    widget.onChanged(next);
    widget.onChangeEnd();
  }

  int _valueAt(double dx, double width) {
    const thumb = SerenityColorPicker.thumbSize;
    final usable = math.max(width - thumb, 1.0);
    final f = ((dx - thumb / 2) / usable).clamp(0.0, 1.0);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return ((rtl ? 1 - f : f) * widget.max).round();
  }

  void _set(double dx, double width) {
    final v = _valueAt(dx, width);
    if (v != widget.value) widget.onChanged(v);
  }

  void _drag(double dx, double width) {
    if (!_dragging) setState(() => _dragging = true);
    _set(dx, width);
  }

  /// Ends a drag. A tap also cancels the drag recognizer, which then never
  /// started.
  void _end() {
    if (!_dragging) return;
    setState(() => _dragging = false);
    widget.onChangeEnd();
  }

  Widget _track(SerenityThemeData theme) {
    final c = theme.colors;
    final enabled = widget.enabled;
    final up = _target(_Move.up);
    final down = _target(_Move.down);
    final spoken = widget.spoken;
    final ltr = Directionality.of(context) == TextDirection.ltr;
    const increase = _MoveIntent(_Move.up);
    const decrease = _MoveIntent(_Move.down);
    const thumb = SerenityColorPicker.thumbSize;
    final f = widget.value / widget.max;
    return Semantics(
      container: true,
      slider: true,
      enabled: enabled,
      focusable: enabled,
      label: widget.label,
      value: spoken(widget.value),
      increasedValue: up == null ? null : spoken(up),
      decreasedValue: down == null ? null : spoken(down),
      onIncrease: up == null ? null : () => _move(_Move.up),
      onDecrease: down == null ? null : () => _move(_Move.down),
      // Drags and taps are for sight; screen readers adjust.
      excludeSemantics: true,
      child: FocusableActionDetector(
        enabled: enabled,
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
              onTapUp: enabled
                  ? (d) {
                      _set(d.localPosition.dx, width);
                      widget.onChangeEnd();
                    }
                  : null,
              onHorizontalDragStart: enabled
                  ? (d) => _drag(d.localPosition.dx, width)
                  : null,
              onHorizontalDragUpdate: enabled
                  ? (d) => _drag(d.localPosition.dx, width)
                  : null,
              onHorizontalDragEnd: enabled ? (_) => _end() : null,
              onHorizontalDragCancel: enabled ? _end : null,
              child: FocusRing(
                focused: _focused,
                child: SizedBox(
                  height: serenityMinTouchTarget,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: thumb / 2,
                        ),
                        child: Container(
                          height: SerenitySpacing.m,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: AlignmentDirectional.centerStart,
                              end: AlignmentDirectional.centerEnd,
                              colors: widget.track,
                            ),
                            borderRadius: BorderRadius.circular(
                              SerenitySpacing.m,
                            ),
                            border: Border.all(color: c.outline),
                          ),
                        ),
                      ),
                      Align(
                        alignment: AlignmentDirectional(f * 2 - 1, 0),
                        child: Container(
                          width: thumb,
                          height: thumb,
                          decoration: BoxDecoration(
                            color: widget.thumb,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: c.surface,
                              width: SerenityStroke.bold,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: c.onSurface,
                                spreadRadius: SerenityStroke.hairline,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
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
    final color = widget.enabled ? c.onSurface : c.onSurfaceMuted;
    final valueStyle = theme.typography.label.copyWith(
      color: color,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The value goes under the label when it doesn't fit beside it.
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: SerenitySpacing.s,
          children: [
            // The slider's node reads the label and the value.
            ExcludeSemantics(
              child: WordSafeText(
                widget.label,
                style: theme.typography.label.copyWith(color: color),
              ),
            ),
            ExcludeSemantics(
              child: Text(widget.shown(widget.value), style: valueStyle),
            ),
          ],
        ),
        _track(theme),
      ],
    );
  }
}

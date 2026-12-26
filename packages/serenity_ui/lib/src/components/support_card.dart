import 'dart:async';

import 'package:flutter/widgets.dart';

import '../announce.dart';
import '../theme.dart';
import '../tokens/icons.dart';
import '../tokens/spacing.dart';
import 'button.dart';

/// The supporter card (PLATFORM §7.5, ANTI-FEATURES): presentational only;
/// core's `SupportPromptSlot` decides when it shows and supplies every
/// label, the price included.
///
/// Its buttons have equal weight (all outlined, same width, none
/// pre-focused), so "No thanks" is as easy as "Support". It sits in the
/// normal layout flow, never over content, never takes focus, and is
/// announced once, politely ([announcement]). Without [onRate] (iOS, CR-04)
/// there is no Rate button.
class SupportCard extends StatefulWidget {
  const SupportCard({
    super.key,
    required this.title,
    required this.message,
    required this.supportLabel,
    required this.onSupport,
    required this.dismissLabel,
    required this.onDismiss,
    required this.announcement,
    this.rateLabel,
    this.onRate,
  }) : assert(
         (rateLabel == null) == (onRate == null),
         'Rate needs both a label and a callback',
       );

  final String title;
  final String message;

  /// "Support · R$ 9,90 once".
  final String supportLabel;
  final VoidCallback onSupport;

  /// "Rate on Google Play"; null hides the button.
  final String? rateLabel;
  final VoidCallback? onRate;

  /// "No thanks".
  final String dismissLabel;
  final VoidCallback onDismiss;

  /// Read once when the card appears ("Support this app, card").
  final String announcement;

  @override
  State<SupportCard> createState() => _SupportCardState();
}

class _SupportCardState extends State<SupportCard> {
  bool _announced = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_announced) return;
    _announced = true;
    unawaited(announcePolitely(context, widget.announcement));
  }

  @override
  Widget build(BuildContext context) {
    final theme = SerenityTheme.of(context);
    final c = theme.colors;
    final rate = widget.rateLabel;
    final buttons = [
      SerenityButton(
        label: widget.supportLabel,
        variant: SerenityButtonVariant.secondary,
        onPressed: widget.onSupport,
      ),
      if (rate != null)
        SerenityButton(
          label: rate,
          variant: SerenityButtonVariant.secondary,
          onPressed: widget.onRate,
        ),
      SerenityButton(
        label: widget.dismissLabel,
        variant: SerenityButtonVariant.secondary,
        onPressed: widget.onDismiss,
      ),
    ];
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(SerenityRadius.m),
          border: Border.all(color: c.outline),
        ),
        child: Padding(
          padding: const EdgeInsets.all(SerenitySpacing.m),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  ExcludeSemantics(
                    child: Icon(
                      SerenityIcons.heart,
                      size: SerenityIconSize.m,
                      color: c.primary,
                    ),
                  ),
                  const SizedBox(width: SerenitySpacing.s),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        widget.title,
                        style: theme.typography.title.copyWith(
                          color: c.onSurface,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: SerenitySpacing.s),
              Text(
                widget.message,
                style: theme.typography.body.copyWith(color: c.onSurface),
              ),
              const SizedBox(height: SerenitySpacing.m),
              for (final (i, b) in buttons.indexed) ...[
                if (i > 0) const SizedBox(height: SerenitySpacing.s),
                b,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

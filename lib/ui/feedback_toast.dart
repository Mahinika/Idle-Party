import 'package:flutter/material.dart';

import '../core/ui_feedback.dart';
import 'game_theme.dart';

/// Single ephemeral notice painter (tips, celebrate, danger).
/// Callers should hide this while full-screen meta overlays are open so it
/// does not cover Contracts / Forge chrome.
class FeedbackToast extends StatelessWidget {
  const FeedbackToast({
    super.key,
    required this.message,
    this.kind = NoticeKind.tip,
    this.maxLines = 2,
    this.alignment = const Alignment(0, -0.42),
    this.docked = false,
    this.pop = false,
  });

  final String message;
  final NoticeKind kind;
  final int maxLines;
  final Alignment alignment;

  /// Sit in the dungeon column under the action row. An [Align] would
  /// expand and cover the fight.
  final bool docked;

  /// First-power banner: scale in with a small overshoot instead of just
  /// appearing. Off for every other notice.
  final bool pop;

  static const Duration popDuration = Duration(milliseconds: 520);

  /// The first-power banner reads at this multiple of the celebrate text.
  static const double popTextScale = 1.6;

  TextStyle _textStyle(Color color) {
    final base = kind == NoticeKind.celebrate
        ? GameTheme.hint(color: color)
        : GameTheme.readable(color: color);
    if (!pop) return base;
    return base.copyWith(
      fontSize: (base.fontSize ?? 14) * popTextScale,
      fontWeight: FontWeight.w700,
    );
  }

  @override
  Widget build(BuildContext context) {
    final (Color fillTop, Color fillBot, Color border, Color text) =
        switch (kind) {
          NoticeKind.celebrate => (
            GameTheme.toastCelebrateTop,
            GameTheme.toastCelebrateBottom,
            GameTheme.clear,
            GameTheme.clear,
          ),
          NoticeKind.danger => (
            GameTheme.blood.withValues(alpha: 0.92),
            GameTheme.toastDangerBottom,
            GameTheme.torchHot,
            GameTheme.torchHot,
          ),
          NoticeKind.tip => (
            GameTheme.stoneRaised.withValues(alpha: 0.96),
            GameTheme.stoneDeep.withValues(alpha: 0.96),
            GameTheme.borderLit.withValues(alpha: 0.55),
            GameTheme.parchment,
          ),
        };

    const hMargin = 16.0;
    final maxToastWidth = MediaQuery.sizeOf(context).width - hMargin * 2;
    final plain = Semantics(
          liveRegion: true,
          label: message,
          child: Container(
            constraints: BoxConstraints(maxWidth: maxToastWidth),
            margin: const EdgeInsets.symmetric(horizontal: hMargin),
            padding: pop
                ? const EdgeInsets.symmetric(horizontal: 20, vertical: 14)
                : const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [fillTop, fillBot],
              ),
              borderRadius: BorderRadius.circular(
                kind == NoticeKind.celebrate
                    ? 4
                    : GameTheme.radiusMd,
              ),
              border: Border.all(color: border),
              boxShadow: kind == NoticeKind.tip
                  ? [
                      BoxShadow(
                        color: GameTheme.torch.withValues(alpha: 0.12),
                        blurRadius: 16,
                      ),
                      const BoxShadow(
                        color: GameTheme.shadowMid,
                        blurRadius: 18,
                        offset: Offset(0, 8),
                      ),
                    ]
                  : null,
            ),
            // ExcludeSemantics: otherwise TalkBack / UI dump hears the toast twice.
            child: ExcludeSemantics(
              child: Text(
                message,
                textAlign: TextAlign.center,
                maxLines: maxLines,
                softWrap: true,
                overflow: TextOverflow.ellipsis,
                style: _textStyle(text),
              ),
            ),
          ),
        );
    final Widget card = pop
        ? TweenAnimationBuilder<double>(
            key: ValueKey<String>('pop:$message'),
            tween: Tween<double>(begin: 0.6, end: 1.0),
            duration: popDuration,
            curve: Curves.elasticOut,
            child: plain,
            builder: (context, scale, child) =>
                Transform.scale(scale: scale, child: child),
          )
        : plain;
    if (docked) {
      return IgnorePointer(
        child: Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 2),
          child: card,
        ),
      );
    }
    return IgnorePointer(
      child: Align(
        alignment: alignment,
        child: SizedBox(
          width: MediaQuery.sizeOf(context).width,
          child: Center(child: card),
        ),
      ),
    );
  }
}

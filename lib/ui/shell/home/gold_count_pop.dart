import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../game_icon.dart';

/// Coins fly into the gold HUD chip and the counter scale-pops (juice).
/// Respects reduced motion: the pop and coins are skipped.
class GoldCountPop extends StatefulWidget {
  const GoldCountPop({super.key, required this.gold, required this.child});

  final int gold;
  final Widget child;

  @override
  State<GoldCountPop> createState() => _GoldCountPopState();
}

class _GoldCountPopState extends State<GoldCountPop>
    with TickerProviderStateMixin {
  late int _gold = widget.gold;
  AnimationController? _pop;
  AnimationController? _coins;
  final _bursts = <_Burst>[];

  bool get _motion {
    final disable = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return !disable;
  }

  @override
  void didUpdateWidget(covariant GoldCountPop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.gold <= _gold) {
      _gold = widget.gold;
      return;
    }
    final gained = widget.gold - _gold;
    _gold = widget.gold;
    if (!_motion || gained <= 0) return;
    _kickPop();
    _kickCoins(gained);
  }

  void _kickPop() {
    _pop?.dispose();
    _pop = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    )..forward();
    _pop!.addListener(() {
      if (mounted) setState(() {});
    });
  }

  void _kickCoins(int gained) {
    _coins?.dispose();
    final n = math.min(6, math.max(3, (gained / 8).round()));
    _bursts
      ..clear()
      ..addAll(List.generate(n, (i) => _Burst(i, n)));
    _coins = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    )..forward();
    _coins!.addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) {
        setState(() => _bursts.clear());
      }
    });
    _coins!.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _pop?.dispose();
    _coins?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final popT = Curves.easeOutBack.transform(_pop?.value ?? 1);
    final scale = 1.0 + 0.16 * math.sin(popT * math.pi);
    final coinT = _coins?.value ?? 1;
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.centerLeft,
      children: [
        Transform.scale(scale: scale, child: widget.child),
        for (final b in _bursts)
          Positioned(
            left: b.dx(coinT),
            top: b.dy(coinT),
            child: Opacity(
              opacity: (1 - coinT).clamp(0.0, 1.0),
              child: GameIcon.asset(UiIcon.gold, size: 12),
            ),
          ),
      ],
    );
  }
}

class _Burst {
  _Burst(this.index, this.total);
  final int index;
  final int total;

  double dx(double t) {
    final start = -18.0 - index * 7;
    return start * (1 - Curves.easeIn.transform(t));
  }

  double dy(double t) {
    final arc = math.sin(t * math.pi) * -14;
    final spread = (index - (total - 1) / 2) * 5 * (1 - t);
    return arc + spread;
  }
}

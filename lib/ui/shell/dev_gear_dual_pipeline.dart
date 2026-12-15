import 'package:flutter/material.dart';

import '../../core/game_director.dart';
import '../../models/hero.dart';
import '../../visual/body_family.dart';
import '../../visual/gear_dual_pipeline_paint.dart';
import '../../visual/lpc/lpc_frame_catalog.dart';
import '../../visual/rig/hero_rig_painter.dart';
import '../decoded_image_cache.dart';
import '../game_theme.dart';
import '../menu_chrome.dart';

/// Debug: same worn hero, cutout GEAR skeleton (left) vs LPC fight frame (right).
///
/// Open from MORE → SETTINGS. Does not change live GEAR dolls or fight flags.
class DevGearDualPipelineScreen extends StatefulWidget {
  const DevGearDualPipelineScreen({super.key, required this.director});

  final GameDirector director;

  @override
  State<DevGearDualPipelineScreen> createState() =>
      _DevGearDualPipelineScreenState();
}

class _DevGearDualPipelineScreenState extends State<DevGearDualPipelineScreen> {
  int _heroIndex = 0;
  GearDualPipelineArt? _art;
  Object? _loadError;
  int _loadGen = 0;

  List<PartyHero> get _heroes => widget.director.state.heroes;

  PartyHero get _hero {
    final list = _heroes;
    if (list.isEmpty) {
      return widget.director.state.heroRoster.first;
    }
    return list[_heroIndex.clamp(0, list.length - 1)];
  }

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final gen = ++_loadGen;
    final hero = _hero;
    setState(() {
      _art = null;
      _loadError = null;
    });
    try {
      final art = await GearDualPipelinePaint.load(
        hero,
        decode: DecodedImageCache.load,
      );
      if (!mounted || gen != _loadGen) return;
      setState(() => _art = art);
    } catch (e, st) {
      if (!mounted || gen != _loadGen) return;
      setState(() => _loadError = '$e\n$st');
    }
  }

  void _pickHero(int index) {
    setState(() => _heroIndex = index);
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final hero = _hero;
    final family = BodyFamilyCatalog.familyFor(hero).name;
    final lpcReady = LpcFrameCatalog.drawsHeroInFight(hero);
    final art = _art;

    return Scaffold(
      backgroundColor: GameTheme.ink,
      appBar: AppBar(
        backgroundColor: GameTheme.stoneDeep,
        foregroundColor: GameTheme.parchment,
        title: const Text('GEAR PIPELINE COMPARE'),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              child: Text(
                '${hero.name} · ${hero.specId.name} · $family'
                '${lpcReady ? '' : ' (LPC N/A — cutout only)'}',
                style: GameTheme.body(color: GameTheme.parchment),
                textAlign: TextAlign.center,
              ),
            ),
            if (_heroes.length > 1)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Row(
                  children: [
                    for (var i = 0; i < _heroes.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(_heroes[i].name),
                          selected: i == _heroIndex,
                          onSelected: (_) => _pickHero(i),
                        ),
                      ),
                  ],
                ),
              ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: MenuChrome.sheet,
                    borderRadius: MenuChrome.sheetRadius,
                    border: Border.all(color: GameTheme.stoneRaised),
                  ),
                  child: art == null
                      ? Center(
                          child: _loadError != null
                              ? Text(
                                  'Load failed',
                                  style: GameTheme.hint(color: GameTheme.statDown),
                                )
                              : const CircularProgressIndicator(),
                        )
                      : Row(
                          children: [
                            Expanded(
                              child: _PipelineColumn(
                                label: 'Cutout',
                                child: CustomPaint(
                                  painter: _HalfPainter(
                                    hero: hero,
                                    art: art,
                                    lpc: false,
                                    partyIndex: _heroIndex,
                                  ),
                                  child: const SizedBox.expand(),
                                ),
                              ),
                            ),
                            VerticalDivider(
                              width: 1,
                              color: GameTheme.stoneRaised,
                            ),
                            Expanded(
                              child: _PipelineColumn(
                                label: 'LPC',
                                child: CustomPaint(
                                  painter: _HalfPainter(
                                    hero: hero,
                                    art: art,
                                    lpc: true,
                                    partyIndex: _heroIndex,
                                  ),
                                  child: const SizedBox.expand(),
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Text(
                'Idle pose · worn gear · left is live GEAR; right is dungeon LPC.',
                style: GameTheme.hint(color: GameTheme.parchmentDim),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PipelineColumn extends StatelessWidget {
  const _PipelineColumn({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 4),
          child: Text(
            label,
            style: GameTheme.hint(color: GameTheme.torch),
          ),
        ),
        Expanded(child: child),
      ],
    );
  }
}

class _HalfPainter extends CustomPainter {
  _HalfPainter({
    required this.hero,
    required this.art,
    required this.lpc,
    required this.partyIndex,
  }) : super(repaint: lpc ? null : HeroRigPainter.frameTick);

  final PartyHero hero;
  final GearDualPipelineArt art;
  final bool lpc;
  final int partyIndex;

  @override
  void paint(Canvas canvas, Size size) {
    final panel = Rect.fromLTWH(4, 4, size.width - 8, size.height - 8);
    if (lpc) {
      GearDualPipelinePaint.paintLpc(
        canvas,
        panel,
        hero,
        lpcImages: art.lpcImages,
        partyIndex: partyIndex,
      );
    } else {
      GearDualPipelinePaint.paintCutout(
        canvas,
        panel,
        hero,
        rigBody: art.rigBody,
        rigOverlays: art.rigOverlays,
        partyIndex: partyIndex,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HalfPainter oldDelegate) =>
      hero.equipped != oldDelegate.hero.equipped ||
      hero.id != oldDelegate.hero.id ||
      lpc != oldDelegate.lpc ||
      partyIndex != oldDelegate.partyIndex ||
      !identical(art, oldDelegate.art);
}

/// Full-width comparison frame for artifact PNG export (tests / QA).
class GearDualPipelineFrame extends StatelessWidget {
  const GearDualPipelineFrame({
    super.key,
    required this.hero,
    required this.art,
    this.partyIndex = 0,
    this.width = 360,
    this.height = 280,
  });

  final PartyHero hero;
  final GearDualPipelineArt art;
  final int partyIndex;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: GameTheme.ink,
      child: SizedBox(
        width: width,
        height: height,
        child: Row(
          children: [
            Expanded(
              child: _PipelineColumn(
                label: 'Cutout',
                child: CustomPaint(
                  painter: _HalfPainter(
                    hero: hero,
                    art: art,
                    lpc: false,
                    partyIndex: partyIndex,
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
            Expanded(
              child: _PipelineColumn(
                label: 'LPC',
                child: CustomPaint(
                  painter: _HalfPainter(
                    hero: hero,
                    art: art,
                    lpc: true,
                    partyIndex: partyIndex,
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

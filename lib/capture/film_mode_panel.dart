import 'package:flutter/material.dart';

import '../core/game_director.dart';
import '../models/dungeon_def.dart';
import '../models/loot.dart';
import '../ui/menu_chrome.dart';
import '../ui/theme.dart';
import 'film_capture_build.dart';
import 'film_mode_session.dart';

/// In-app controls for the capture flavor.
class FilmModePanel extends StatefulWidget {
  const FilmModePanel({required this.director, super.key});

  final GameDirector director;

  @override
  State<FilmModePanel> createState() => _FilmModePanelState();
}

class _FilmModePanelState extends State<FilmModePanel> {
  String _zoneId = 'sandy';
  int _seed = 42_001;
  LootRarity _burstRarity = LootRarity.legendary;
  int _burstCount = 8;
  double _speed = 1.0;

  @override
  void initState() {
    super.initState();
    final s = FilmModeSession.instance;
    _zoneId = s.sceneZoneId;
    _seed = s.sceneSeed ?? _seed;
    _speed = s.timeScale;
  }

  @override
  Widget build(BuildContext context) {
    if (!filmCaptureActive) return const SizedBox.shrink();
    final d = widget.director;
    final session = FilmModeSession.instance;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MenuChrome.sectionLabelScoped(
          'CAPTURE (isolated save)',
          scope: MenuScope.account,
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: _zoneId,
          items: [
            for (final z in DungeonCatalog.all)
              DropdownMenuItem(value: z.id, child: Text(z.name)),
          ],
          onChanged: (v) => setState(() => _zoneId = v ?? _zoneId),
          decoration: const InputDecoration(labelText: 'Zone'),
        ),
        const SizedBox(height: 8),
        TextFormField(
          initialValue: '$_seed',
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Layout seed'),
          onChanged: (v) => _seed = int.tryParse(v) ?? _seed,
        ),
        const SizedBox(height: 8),
        GameButton(
          label: 'START BOSS SCENE',
          style: GameButtonStyle.go,
          onPressed: () {
            d.filmStartBossScene(
              dungeonId: _zoneId,
              layoutSeed: _seed,
            );
          },
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          title: const Text('Invulnerable party'),
          value: session.invulnerableParty,
          onChanged: (v) => setState(() => session.invulnerableParty = v),
        ),
        DropdownButtonFormField<LootRarity>(
          value: _burstRarity,
          items: [
            for (final r in LootRarity.values)
              DropdownMenuItem(value: r, child: Text(r.name.toUpperCase())),
          ],
          onChanged: (v) => setState(() => _burstRarity = v ?? _burstRarity),
          decoration: const InputDecoration(labelText: 'Burst rarity'),
        ),
        TextFormField(
          initialValue: '$_burstCount',
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Burst count on kill'),
          onChanged: (v) => _burstCount = int.tryParse(v) ?? _burstCount,
        ),
        GameButton(
          label: 'ARM BURST ON NEXT KILL',
          style: GameButtonStyle.grey,
          onPressed: () {
            d.filmArmDropBurst(rarity: _burstRarity, count: _burstCount);
          },
        ),
        const SizedBox(height: 8),
        Text('Speed ${_speed.toStringAsFixed(2)}×', style: GameTheme.hint()),
        Slider(
          min: 0.25,
          max: 4,
          divisions: 15,
          value: _speed.clamp(0.25, 4),
          onChanged: (v) {
            setState(() {
              _speed = v;
              session.timeScale = v;
            });
            d.filmNotifyUi();
          },
        ),
        SwitchListTile(
          title: const Text('Hide HUD'),
          value: session.hudHidden,
          onChanged: (v) {
            setState(() => session.hudHidden = v);
            d.filmNotifyUi();
          },
        ),
        SwitchListTile(
          title: const Text('Lock camera on boss'),
          value: session.lockOnBoss,
          onChanged: (v) {
            setState(() => session.lockOnBoss = v);
            d.filmNotifyUi();
          },
        ),
        Text('Zoom in (max 2×)', style: GameTheme.hint()),
        Slider(
          min: 0,
          max: 8,
          divisions: 8,
          value: session.zoomColsDelta.clamp(0, 8),
          onChanged: (v) {
            setState(() => session.zoomColsDelta = v);
            d.filmNotifyUi();
          },
        ),
        DropdownButtonFormField<int>(
          value: session.critMode,
          items: const [
            DropdownMenuItem(value: 0, child: Text('Hide CRIT numbers')),
            DropdownMenuItem(value: 1, child: Text('Big CRIT payoffs only')),
          ],
          onChanged: (v) {
            setState(() => session.critMode = v ?? 0);
            d.filmNotifyUi();
          },
          decoration: const InputDecoration(labelText: 'Crit display'),
        ),
      ],
    );
  }
}
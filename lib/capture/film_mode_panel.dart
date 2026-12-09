import 'package:flutter/material.dart';

import '../core/film_capture_gate.dart';
import '../core/film_runtime.dart';
import '../core/game_director.dart';
import '../models/dungeon_def.dart';
import '../models/loot.dart';
import '../ui/game_button.dart';
import '../ui/menu_chrome.dart';
import '../ui/theme.dart';
import 'film_presets.dart';

/// In-app controls for the capture flavor (loaded only from [main_capture.dart]).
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
  String _preset = FilmPresets.all.first.name;

  @override
  void initState() {
    super.initState();
    _zoneId = FilmRuntime.sceneZoneId;
    _seed = FilmRuntime.sceneSeed ?? _seed;
    _speed = FilmRuntime.timeScale;
  }

  @override
  Widget build(BuildContext context) {
    if (!filmCaptureActive) return const SizedBox.shrink();
    final d = widget.director;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MenuChrome.sectionLabelScoped(
          'CAPTURE (isolated save)',
          scope: MenuScope.account,
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          initialValue: _preset,
          items: [
            for (final p in FilmPresets.all)
              DropdownMenuItem(
                value: p.name,
                child: Text('${p.name} · ${p.hook}'),
              ),
          ],
          onChanged: (v) => setState(() => _preset = v ?? _preset),
          decoration: const InputDecoration(labelText: 'Shorts preset'),
        ),
        const SizedBox(height: 8),
        GameButton(
          label: 'PLAY PRESET',
          style: GameButtonStyle.go,
          onPressed: () {
            FilmPresets.apply(d, _preset);
            setState(() => _speed = FilmRuntime.timeScale);
          },
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          initialValue: _zoneId,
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
            d.startCaptureBossScene(dungeonId: _zoneId, layoutSeed: _seed);
          },
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          title: const Text('Invulnerable party'),
          value: FilmRuntime.invulnerableParty,
          onChanged: (v) => setState(() => FilmRuntime.invulnerableParty = v),
        ),
        DropdownButtonFormField<LootRarity>(
          initialValue: _burstRarity,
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
          decoration: const InputDecoration(
            labelText: 'Burst count on boss kill',
          ),
          onChanged: (v) => _burstCount = int.tryParse(v) ?? _burstCount,
        ),
        GameButton(
          label: 'ARM BURST ON BOSS KILL',
          style: GameButtonStyle.grey,
          onPressed: () {
            d.armCaptureDropBurst(rarity: _burstRarity, count: _burstCount);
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
              FilmRuntime.timeScale = v;
            });
            d.refreshCaptureUi();
          },
        ),
        SwitchListTile(
          title: const Text('Hide HUD'),
          value: FilmRuntime.hudHidden,
          onChanged: (v) {
            setState(() => FilmRuntime.hudHidden = v);
            d.refreshCaptureUi();
          },
        ),
        SwitchListTile(
          title: const Text('Lock camera on boss'),
          value: FilmRuntime.lockOnBoss,
          onChanged: (v) {
            setState(() => FilmRuntime.lockOnBoss = v);
            d.refreshCaptureUi();
          },
        ),
        Text('Zoom in (max 2×)', style: GameTheme.hint()),
        Slider(
          min: 0,
          max: 8,
          divisions: 8,
          value: FilmRuntime.zoomColsDelta.clamp(0, 8),
          onChanged: (v) {
            setState(() => FilmRuntime.zoomColsDelta = v);
            d.refreshCaptureUi();
          },
        ),
        DropdownButtonFormField<int>(
          initialValue: FilmRuntime.critMode,
          items: const [
            DropdownMenuItem(value: 0, child: Text('Hide CRIT numbers')),
            DropdownMenuItem(value: 1, child: Text('Big CRIT payoffs only')),
          ],
          onChanged: (v) {
            setState(() => FilmRuntime.critMode = v ?? 0);
            d.refreshCaptureUi();
          },
          decoration: const InputDecoration(labelText: 'Crit display'),
        ),
      ],
    );
  }
}

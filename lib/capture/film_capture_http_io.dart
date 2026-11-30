import 'dart:convert';
import 'dart:io';

import '../core/game_director.dart';
import '../models/dungeon_def.dart';
import '../models/loot.dart';
import 'film_capture_build.dart';
import 'film_mode_session.dart';

/// Localhost-only control plane for adb port-forward recording scripts (VM / desktop).
abstract final class FilmCaptureHttp {
  static HttpServer? _server;
  static GameDirector? _director;

  static void bindDirector(GameDirector director) => _director = director;

  static Future<void> ensureStarted() async {
    if (!filmCaptureActive || _server != null) return;
    try {
      _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 9473);
    } catch (e, st) {
      assert(() {
        // ignore: avoid_print
        print('FilmCaptureHttp bind failed: $e\n$st');
        return true;
      }());
      return;
    }
    _server!.listen(_handle);
  }

  static Future<void> stop() async {
    await _server?.close(force: true);
    _server = null;
  }

  static Future<void> _handle(HttpRequest req) async {
    final remote = req.connectionInfo?.remoteAddress;
    if (remote == null ||
        !remote.isLoopback ||
        (remote.type != InternetAddressType.IPv4 &&
            remote.type != InternetAddressType.IPv6)) {
      req.response.statusCode = HttpStatus.forbidden;
      await req.response.close();
      return;
    }
    final d = _director;
    if (d == null) {
      req.response.statusCode = HttpStatus.serviceUnavailable;
      await req.response.close();
      return;
    }
    final path = req.uri.path;
    try {
      final body = await utf8.decoder.bind(req).join();
      final json = body.isEmpty ? <String, dynamic>{} : jsonDecode(body) as Map;
      switch ('${req.method} $path') {
        case 'POST /scene':
          d.filmStartBossScene(
            dungeonId: json['zone'] as String? ??
                FilmModeSession.instance.sceneZoneId,
            layoutSeed: json['seed'] as int?,
            invulnerable: json['invulnerable'] as bool?,
            winnable: json['winnable'] as bool?,
          );
          break;
        case 'POST /burst':
          final rarityName = (json['rarity'] as String? ?? 'legendary')
              .toLowerCase();
          final rarity = LootRarity.values.firstWhere(
            (r) => r.name == rarityName,
            orElse: () => LootRarity.legendary,
          );
          d.filmArmDropBurst(
            rarity: rarity,
            count: (json['count'] as num?)?.toInt() ?? 6,
          );
          break;
        case 'POST /speed':
          FilmModeSession.instance.timeScale =
              (json['scale'] as num?)?.toDouble() ?? 1.0;
          d.filmNotifyUi();
          break;
        case 'POST /hud':
          FilmModeSession.instance.hudHidden = json['hidden'] as bool? ?? true;
          d.filmNotifyUi();
          break;
        case 'POST /crit':
          FilmModeSession.instance.critMode =
              (json['mode'] as num?)?.toInt() ?? 0;
          d.filmNotifyUi();
          break;
        case 'POST /camera':
          FilmModeSession.instance.lockOnBoss =
              json['lockBoss'] as bool? ?? true;
          FilmModeSession.instance.zoomColsDelta =
              (json['zoomCols'] as num?)?.toDouble() ?? 0;
          d.filmNotifyUi();
          break;
        case 'GET /zones':
          req.response.write(
            jsonEncode([
              for (final z in DungeonCatalog.all) z.id,
            ]),
          );
          await req.response.close();
          return;
        default:
          req.response.statusCode = HttpStatus.notFound;
          await req.response.close();
          return;
      }
      req.response.statusCode = HttpStatus.ok;
      req.response.write('ok');
    } catch (e) {
      req.response.statusCode = HttpStatus.badRequest;
      req.response.write('$e');
    }
    await req.response.close();
  }
}
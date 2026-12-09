import 'dart:convert';
import 'dart:io';

import '../core/film_runtime.dart';
import '../core/game_director.dart';
import '../models/dungeon_def.dart';
import '../models/loot.dart';
import '../core/film_capture_gate.dart';
import 'film_presets.dart';

/// Localhost-only control plane for adb port-forward recording scripts (VM / desktop).
abstract final class FilmCaptureHttp {
  static const _maxBodyBytes = 65536;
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
    _director = null;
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
      final chunks = <int>[];
      await for (final data in req) {
        chunks.addAll(data);
        if (chunks.length > _maxBodyBytes) {
          req.response.statusCode = HttpStatus.requestEntityTooLarge;
          await req.response.close();
          return;
        }
      }
      final body = utf8.decode(chunks);
      final json = body.isEmpty ? <String, dynamic>{} : jsonDecode(body) as Map;
      switch ('${req.method} $path') {
        case 'POST /scene':
          d.startCaptureBossScene(
            dungeonId: json['zone'] as String? ?? FilmRuntime.sceneZoneId,
            layoutSeed: json['seed'] as int?,
            invulnerable: json['invulnerable'] as bool?,
            winnable: json['winnable'] as bool?,
            heroLevel: (json['heroLevel'] as num?)?.toInt(),
          );
          break;
        case 'POST /preset':
          final name = json['name'] as String? ?? '';
          if (!FilmPresets.apply(d, name)) {
            req.response.statusCode = HttpStatus.notFound;
            req.response.write('unknown preset: $name');
            await req.response.close();
            return;
          }
          break;
        case 'GET /presets':
          req.response.headers.contentType = ContentType.json;
          req.response.write(
            jsonEncode([for (final p in FilmPresets.all) p.toJson()]),
          );
          await req.response.close();
          return;
        case 'GET /status':
          req.response.headers.contentType = ContentType.json;
          req.response.write(jsonEncode(d.captureStatus()));
          await req.response.close();
          return;
        case 'POST /burst':
          final rarityName = (json['rarity'] as String? ?? 'legendary')
              .toLowerCase();
          final rarity = LootRarity.values.firstWhere(
            (r) => r.name == rarityName,
            orElse: () => LootRarity.legendary,
          );
          d.armCaptureDropBurst(
            rarity: rarity,
            count: (json['count'] as num?)?.toInt() ?? 6,
          );
          break;
        case 'POST /speed':
          FilmRuntime.timeScale = (json['scale'] as num?)?.toDouble() ?? 1.0;
          d.refreshCaptureUi();
          break;
        case 'POST /hud':
          FilmRuntime.hudHidden = json['hidden'] as bool? ?? true;
          d.refreshCaptureUi();
          break;
        case 'POST /crit':
          FilmRuntime.critMode = (json['mode'] as num?)?.toInt() ?? 0;
          d.refreshCaptureUi();
          break;
        case 'POST /camera':
          FilmRuntime.lockOnBoss = json['lockBoss'] as bool? ?? true;
          FilmRuntime.zoomColsDelta =
              (json['zoomCols'] as num?)?.toDouble() ?? 0;
          d.refreshCaptureUi();
          break;
        case 'GET /zones':
          req.response.write(
            jsonEncode([for (final z in DungeonCatalog.all) z.id]),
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

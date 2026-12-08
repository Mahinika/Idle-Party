import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'app_analytics.dart';
import 'flutter_test_env_stub.dart'
    if (dart.library.io) 'flutter_test_env_io.dart' as test_env;
import 'local_reminders.dart';

const _channelId = 'idle_party_away';
const _channelName = 'Away reminders';
const _channelDesc =
    'Gold and prize reminders while you are away. At most a couple a day.';

const _chestChannelId = 'idle_party_chest';
const _chestChannelName = 'Gold filling';
const _chestChannelDesc =
    'A quiet line while hub gold fills. It goes away when you open the game.';

final FlutterLocalNotificationsPlugin _plugin =
    FlutterLocalNotificationsPlugin();

bool _tzReady = false;
bool _pluginReady = false;

bool get _androidLive {
  if (test_env.inFlutterTestProcess()) return false;
  if (kIsWeb) return false;
  return defaultTargetPlatform == TargetPlatform.android;
}

void _ensureTz() {
  if (_tzReady) return;
  tzdata.initializeTimeZones();
  _tzReady = true;
}

Future<void> init() async {
  if (!_androidLive || _pluginReady) return;
  const android = AndroidInitializationSettings('@mipmap/ic_launcher');
  await _plugin.initialize(
    const InitializationSettings(android: android),
    onDidReceiveNotificationResponse: _onNotificationTap,
    onDidReceiveBackgroundNotificationResponse: _onNotificationTapBackground,
  );
  _pluginReady = true;
  await _noteLaunchFromNotification();
}

/// A tap on a ping while the app was closed launches the app without
/// [_onNotificationTap]. Count those too, or most opens are missed.
bool _launchNoted = false;

Future<void> _noteLaunchFromNotification() async {
  if (_launchNoted) return;
  _launchNoted = true;
  try {
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch == null || !launch.didNotificationLaunchApp) return;
    final response = launch.notificationResponse;
    final id = response?.id;
    unawaited(
      AppAnalytics.notifyOpen(
        channel: _channelFromPayload(response?.payload, id),
        kind: LocalPing.kindFor(id),
        coldStart: true,
      ),
    );
  } catch (e, st) {
    if (kDebugMode) debugPrint('notify launch details: $e\n$st');
  }
}

@pragma('vm:entry-point')
void _onNotificationTapBackground(NotificationResponse response) {}

void _onNotificationTap(NotificationResponse response) {
  final channel = switch (response.notificationResponseType) {
    NotificationResponseType.selectedNotification => _channelFromPayload(
      response.payload,
      response.id,
    ),
    _ => 'unknown',
  };
  unawaited(
    AppAnalytics.notifyOpen(
      channel: channel,
      kind: LocalPing.kindFor(response.id),
    ),
  );
}

String _channelFromPayload(String? payload, int? id) {
  if (id == ChestTray.id) return 'chest_tray';
  return 'away_ping';
}

Future<bool> requestPermission() async {
  if (!_androidLive) return false;
  await init();
  final android = _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();
  if (android == null) return false;
  try {
    final already = await android.areNotificationsEnabled();
    if (already == true) return true;
    final ok = await android.requestNotificationsPermission();
    return ok ?? false;
  } catch (e, st) {
    if (kDebugMode) debugPrint('notify permission: $e\n$st');
    return false;
  }
}

Future<void> present({
  required List<LocalPing> pings,
  ChestTray? tray,
}) async {
  if (!_androidLive) return;
  await init();
  _ensureTz();
  await _plugin.cancelAll();
  if (pings.isNotEmpty) {
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDesc,
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
        playSound: false,
        enableVibration: false,
        category: AndroidNotificationCategory.reminder,
      ),
    );
    final nowUtc = tz.TZDateTime.now(tz.UTC);
    for (final ping in pings) {
      final when = tz.TZDateTime.from(ping.fireAt.toUtc(), tz.UTC);
      if (!when.isAfter(nowUtc)) continue;
      await _plugin.zonedSchedule(
        ping.id,
        ping.title,
        ping.body,
        when,
        details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }
  final chest = tray;
  if (chest == null) return;
  final details = NotificationDetails(
    android: AndroidNotificationDetails(
      _chestChannelId,
      _chestChannelName,
      channelDescription: _chestChannelDesc,
      importance: Importance.low,
      priority: Priority.low,
      playSound: false,
      enableVibration: false,
      silent: true,
      ongoing: true,
      autoCancel: false,
      onlyAlertOnce: true,
      showWhen: true,
      when: chest.fullAt.millisecondsSinceEpoch,
      usesChronometer: true,
      chronometerCountDown: true,
      category: AndroidNotificationCategory.status,
    ),
  );
  await _plugin.show(ChestTray.id, ChestTray.title, chest.body, details);
}

Future<void> cancelAll() async {
  if (!_androidLive || !_pluginReady) return;
  await _plugin.cancelAll();
}

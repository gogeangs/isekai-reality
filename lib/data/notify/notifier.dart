import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// 휴대폰 알림 (정령 원정이 돌아올 때, 여관 휴식이 끝날 때).
/// 게임 규칙은 알림이 없어도 똑같이 돌아간다.
abstract class Notifier {
  /// [at] 에 알림을 하나 예약한다. 같은 [id] 는 바꿔치기한다.
  Future<void> schedule(int id, DateTime at, String title, String body);

  Future<void> cancel(int id);

  /// 알림을 눌러 앱을 열었으면 그 알림 id (한 번만). 6-2
  Future<int?> takeLaunchId() async => null;

  /// 앱이 켜져 있을 때 알림을 누르면 그 id
  Stream<int> get taps => const Stream.empty();
}

/// 알림 id
class NotifyId {
  NotifyId._();
  static const int expedition = 1;
  static const int rest = 2;
  static const int hatch = 3;
  static const int find = 4;
  static const int merchant = 5;
  static const int letter = 6;
  static const int quest = 7;
  static const int petTraining = 8;

  /// 하늘에 섬이 떠오름 (#146)
  static const int highland = 9;

  /// 건물을 다 고침
  static const int building = 10;

  /// 잿빛 틈 · 섬에 펫이 닿음 (#375)
  static const int trip = 11;

  /// #557 동료 훈련이 끝남 (두 칸: 12 · 13)
  static const int allyTraining = 12;

  /// #575 게시판 호위 의뢰에서 동료가 돌아옴
  static const int escort = 14;

  /// #576 펫이 지도의 물건을 가져옴
  static const int fetch = 15;

  /// 알림을 누르면 갈 곳
  static NotifyTarget targetOf(int id) => switch (id) {
        expedition || >= 100 && < 200 => NotifyTarget.expedition,
        rest || petTraining || allyTraining || 13 => NotifyTarget.status,
        hatch => NotifyTarget.bag,
        letter => NotifyTarget.mail,
        quest || escort => NotifyTarget.board,
        fetch => NotifyTarget.expedition,
        _ => NotifyTarget.map,
      };
}

/// 알림을 눌렀을 때 열 화면
enum NotifyTarget { map, expedition, status, bag, mail, board }

/// 테스트용: 예약한 알림을 기억만 한다
class FakeNotifier implements Notifier {
  final Map<int, (DateTime, String, String)> scheduled = {};

  @override
  Future<void> schedule(int id, DateTime at, String title, String body) async {
    scheduled[id] = (at, title, body);
  }

  @override
  Future<void> cancel(int id) async => scheduled.remove(id);

  int? launchId;
  final tapsController = StreamController<int>.broadcast();

  @override
  Future<int?> takeLaunchId() async {
    final id = launchId;
    launchId = null;
    return id;
  }

  @override
  Stream<int> get taps => tapsController.stream;
}

/// 실제 휴대폰 알림 (flutter_local_notifications).
/// 처음 예약할 때 알림 권한을 묻는다.
class DeviceNotifier implements Notifier {
  final _plugin = FlutterLocalNotificationsPlugin();
  final _taps = StreamController<int>.broadcast();
  bool _ready = false;

  @override
  Stream<int> get taps => _taps.stream;

  @override
  Future<int?> takeLaunchId() async {
    try {
      await _init();
      final d = await _plugin.getNotificationAppLaunchDetails();
      if (d?.didNotificationLaunchApp != true) return null;
      final r = d!.notificationResponse;
      return int.tryParse(r?.payload ?? '') ?? r?.id;
    } catch (_) {
      return null;
    }
  }
  bool _asked = false;

  static const _channel = AndroidNotificationDetails(
    'arca_spirit',
    '원정 소식',
    channelDescription: '원정이 돌아오거나 여관 휴식이 끝나면 알려 줘요.',
    importance: Importance.high,
    priority: Priority.high,
  );

  Future<void> _init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    await _plugin.initialize(const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    ), onDidReceiveNotificationResponse: (r) {
      final id = int.tryParse(r.payload ?? '') ?? r.id;
      if (id != null) _taps.add(id);
    });
    _ready = true;
  }

  Future<void> _askOnce() async {
    if (_asked) return;
    _asked = true;
    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
    await _plugin
        .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(alert: true, badge: false, sound: true);
  }

  @override
  Future<void> schedule(int id, DateTime at, String title, String body) async {
    try {
      await _init();
      await _askOnce();
      if (!at.isAfter(DateTime.now())) return;
      await _plugin.zonedSchedule(
        id,
        title,
        body,
        tz.TZDateTime.from(at.toUtc(), tz.UTC),
        const NotificationDetails(
          android: _channel,
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: '$id',
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    } catch (_) {
      // 알림이 안 돼도 게임은 그대로
    }
  }

  @override
  Future<void> cancel(int id) async {
    try {
      await _init();
      await _plugin.cancel(id);
    } catch (_) {}
  }
}

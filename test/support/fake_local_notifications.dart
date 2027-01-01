import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

/// Satu panggilan `zonedSchedule` yang direkam plugin notifikasi palsu.
class ZonedNotificationCall {
  ZonedNotificationCall({
    required this.id,
    required this.title,
    required this.body,
    required this.scheduledDate,
    required this.payload,
    required this.matchDateTimeComponents,
    required this.channelId,
    required this.importance,
    required this.priority,
    required this.category,
    required this.playSound,
    required this.enableVibration,
    required this.scheduleMode,
  });

  final int id;
  final String? title;
  final String? body;
  final tz.TZDateTime scheduledDate;
  final String? payload;
  final DateTimeComponents? matchDateTimeComponents;
  final String? channelId;
  final Importance? importance;
  final Priority? priority;
  final AndroidNotificationCategory? category;
  final bool? playSound;
  final bool? enableVibration;
  final AndroidScheduleMode scheduleMode;
}

/// Implementasi Android `AndroidFlutterLocalNotificationsPlugin` palsu untuk
/// menguji [NotificationService] tanpa method channel native.
///
/// Harus berupa turunan [AndroidFlutterLocalNotificationsPlugin] karena
/// `FlutterLocalNotificationsPlugin.resolvePlatformSpecificImplementation`
/// memeriksa tipe konkret tersebut pada platform Android (default di test).
class FakeLocalNotificationsPlugin
    extends AndroidFlutterLocalNotificationsPlugin {
  bool initialized = false;
  bool notificationsEnabled = true;
  bool exactAlarmsAllowed = true;
  int requestNotificationsPermissionCalls = 0;
  int requestExactAlarmsPermissionCalls = 0;
  int cancelAllCalls = 0;
  final List<PendingNotificationRequest> pending = [];
  final List<ZonedNotificationCall> zonedCalls = [];
  final List<int> cancelledIds = [];

  @override
  Future<bool> initialize({
    required AndroidInitializationSettings settings,
    DidReceiveNotificationResponseCallback? onDidReceiveNotificationResponse,
    DidReceiveBackgroundNotificationResponseCallback?
        onDidReceiveBackgroundNotificationResponse,
  }) async {
    initialized = true;
    return true;
  }

  @override
  Future<bool?> areNotificationsEnabled() async => notificationsEnabled;

  @override
  Future<bool?> requestNotificationsPermission() async {
    requestNotificationsPermissionCalls++;
    return notificationsEnabled;
  }

  @override
  Future<bool?> canScheduleExactNotifications() async => exactAlarmsAllowed;

  @override
  Future<bool?> requestExactAlarmsPermission() async {
    requestExactAlarmsPermissionCalls++;
    return exactAlarmsAllowed;
  }

  @override
  Future<void> zonedSchedule({
    required int id,
    String? title,
    String? body,
    required tz.TZDateTime scheduledDate,
    String? payload,
    DateTimeComponents? matchDateTimeComponents,
    AndroidNotificationDetails? notificationDetails,
    AndroidScheduleMode scheduleMode = AndroidScheduleMode.exact,
  }) async {
    zonedCalls.add(
      ZonedNotificationCall(
        id: id,
        title: title,
        body: body,
        scheduledDate: scheduledDate,
        payload: payload,
        matchDateTimeComponents: matchDateTimeComponents,
        channelId: notificationDetails?.channelId,
        importance: notificationDetails?.importance,
        priority: notificationDetails?.priority,
        category: notificationDetails?.category,
        playSound: notificationDetails?.playSound,
        enableVibration: notificationDetails?.enableVibration,
        scheduleMode: scheduleMode,
      ),
    );
  }

  @override
  Future<List<PendingNotificationRequest>> pendingNotificationRequests() async =>
      List<PendingNotificationRequest>.of(pending);

  @override
  Future<void> cancel({required int id, String? tag}) async {
    cancelledIds.add(id);
  }

  @override
  Future<void> cancelAll() async {
    cancelAllCalls++;
  }
}

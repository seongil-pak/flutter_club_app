import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:io';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FirebaseMessaging _firebaseMessaging = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  Future<void> init() async {
    // 1. 권한 요청
    NotificationSettings settings = await _firebaseMessaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    print("🔔 알림 권한 상태: ${settings.authorizationStatus}");

    // 2. 토큰 가져오기 및 DB 저장 (핵심!)
    String? token = await _firebaseMessaging.getToken();
    if (token != null) {
      await _saveTokenToDB(token);
    }

    // 3. 토큰이 갱신될 때마다 다시 저장
    _firebaseMessaging.onTokenRefresh.listen(_saveTokenToDB);

    // 4. 안드로이드 채널 설정
    const AndroidNotificationChannel channel = AndroidNotificationChannel(
      'high_importance_channel',
      'High Importance Notifications',
      description: 'This channel is used for important notifications.',
      importance: Importance.max,
    );

    await _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);

    // 5. 로컬 알림 초기화
    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const DarwinInitializationSettings iosSettings =
        DarwinInitializationSettings();
    const InitializationSettings initSettings =
        InitializationSettings(android: androidSettings, iOS: iosSettings);

    await _localNotifications.initialize(initSettings);

    // 6. 포그라운드 알림 리스너
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      RemoteNotification? notification = message.notification;
      AndroidNotification? android = message.notification?.android;

      if (notification != null && android != null) {
        _localNotifications.show(
          notification.hashCode,
          notification.title,
          notification.body,
          NotificationDetails(
            android: AndroidNotificationDetails(
              channel.id,
              channel.name,
              channelDescription: channel.description,
              icon: '@mipmap/ic_launcher',
            ),
            iOS: const DarwinNotificationDetails(),
          ),
        );
      }
    });
  }

  // 🔥 [NEW] 내 토큰을 users 컬렉션에 저장하는 함수
  Future<void> _saveTokenToDB(String token) async {
    final user = FirebaseAuth.instance.currentUser;
    // 로그인이 안 되어 있으면 저장 못 함
    if (user == null) return;

    try {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'fcmToken': token, // 토큰 저장
        'lastLogin': FieldValue.serverTimestamp(), // 마지막 활동 시간 (옵션)
      }, SetOptions(merge: true)); // 기존 데이터 안 날리고 합치기(merge)

      print("✅ FCM 토큰 저장 완료: $token");
    } catch (e) {
      print("❌ 토큰 저장 실패: $e");
    }
  }
}

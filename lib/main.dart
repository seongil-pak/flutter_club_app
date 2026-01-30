import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_auth/firebase_auth.dart'; // 로그인 상태 확인용
import 'firebase_options.dart';

// 화면들
import 'package:flutter_club_app/screen/splash_screen.dart';
import 'package:flutter_club_app/screen/chat_screen.dart'; // 채팅방 이동용

// 서비스
import 'package:flutter_club_app/service/notification_service.dart';

// 🔔 백그라운드 메시지 핸들러 (앱이 꺼져있을 때 처리)
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  print('백그라운드 메시지 처리: ${message.messageId}');
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // 1. 백그라운드 핸들러 등록
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

  // 2. 알림 권한 요청 및 채널 설정 (기존 코드 유지)
  await NotificationService().init();

  runApp(const MyApp());
}

// 🔥 [변경] 리스너 등록을 위해 Stateful로 변경
class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  // 🧭 네비게이터 키 (화면 이동을 위해 필요)
  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    _setupInteractedMessage();
  }

  // 🔔 알림 클릭 감지 로직
  Future<void> _setupInteractedMessage() async {
    // 1. 앱이 완전히 꺼진 상태에서 알림 누르고 들어올 때
    RemoteMessage? initialMessage =
        await FirebaseMessaging.instance.getInitialMessage();
    if (initialMessage != null) {
      _handleMessage(initialMessage);
    }

    // 2. 앱이 백그라운드(숨겨진 상태)에서 알림 누르고 들어올 때
    FirebaseMessaging.onMessageOpenedApp.listen(_handleMessage);
  }

  // 🚀 실제 이동 함수
  void _handleMessage(RemoteMessage message) {
    // 데이터에 docId(방ID)가 있는지 확인
    if (message.data['docId'] != null) {
      String docId = message.data['docId'];
      String title = message.data['title'] ?? '채팅방';
      String collection = message.data['collection'] ?? 'flash_meetups';

      // 로그인이 되어있을 때만 이동
      if (FirebaseAuth.instance.currentUser != null) {
        navigatorKey.currentState?.push(
          MaterialPageRoute(
            builder: (context) => ChatScreen(
              collectionName: collection,
              docId: docId,
              title: title,
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      // 🔑 키 등록 필수 (이게 있어야 알림 눌렀을 때 이동함)
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      title: 'Flash Club',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepOrange),
        useMaterial3: true,
        scaffoldBackgroundColor: Colors.white,
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
          elevation: 0,
        ),
      ),

      // 🔥 [기존 유지] 앱 전체에 "빈 곳 터치 시 키보드 내리기" 적용
      builder: (context, child) {
        return GestureDetector(
          onTap: () {
            // 현재 화면의 포커스를 해제하여 키보드를 내림
            FocusManager.instance.primaryFocus?.unfocus();
          },
          child: child!,
        );
      },

      home: const SplashScreen(),
    );
  }
}

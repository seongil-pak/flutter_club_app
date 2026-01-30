import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:async'; // 시간 타이머 쓰려고 추가
import 'home_screen.dart';
import 'login_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _checkLoginAndNavigate();
  }

  void _checkLoginAndNavigate() {
    // 2초 동안 멋진 로고 보여주고 이동하기
    Timer(const Duration(seconds: 2), () {
      // 로그인 상태 확인
      final user = FirebaseAuth.instance.currentUser;

      if (!mounted) return;

      if (user != null) {
        // 이미 로그인됨 -> 메인 화면으로 (뒤로가기 불가)
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const HomeScreen()),
        );
      } else {
        // 로그인 안 됨 -> 로그인 화면으로
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const LoginScreen()),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // 배경: 주황색 그라데이션 (고급짐 UP)
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.deepOrange, Colors.orangeAccent],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // 로고 아이콘
            Icon(Icons.bolt_rounded, size: 100, color: Colors.white),
            SizedBox(height: 20),
            // 앱 이름
            Text(
              "Flash Club",
              style: TextStyle(
                color: Colors.white,
                fontSize: 32,
                fontWeight: FontWeight.bold,
                letterSpacing: 2, // 글자 간격 넓게
              ),
            ),
            SizedBox(height: 10),
            Text(
              "우리 동네 번개 모임 & 동호회",
              style: TextStyle(color: Colors.white70, fontSize: 14),
            ),
            SizedBox(height: 50),
            // 로딩 동그라미 (흰색)
            CircularProgressIndicator(color: Colors.white),
          ],
        ),
      ),
    );
  }
}

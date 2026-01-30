import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_club_app/screen/club/culb_screen.dart';
import 'package:flutter_club_app/screen/flash/flash_screen.dart'; // 경로 확인 필요

import 'package:flutter_club_app/screen/profile/profile_screen.dart'; // 경로 확인 필요

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;

  // 각 탭별 화면 (번개, 동호회, 프로필)
  final List<Widget> _screens = [
    const FlashScreen(), // 번개 탭 (여기 상단에 지역 선택 & 검색 있음)
    const ClubScreen(), // 동호회 탭
    const ProfileScreen(), // 프로필 탭
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // IndexedStack을 사용하면 탭을 이동해도 스크롤 위치나 상태가 유지됩니다.
      body: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        selectedItemColor: Colors.deepOrange, // 선택된 아이콘 색상
        unselectedItemColor: Colors.grey, // 선택 안 된 아이콘 색상
        showUnselectedLabels: true,
        type: BottomNavigationBarType.fixed, // 탭 고정 스타일
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.flash_on),
            label: '번개',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.groups),
            label: '동호회',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person),
            label: '프로필',
          ),
        ],
      ),
    );
  }
}

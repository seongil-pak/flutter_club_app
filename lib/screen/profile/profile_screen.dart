import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_club_app/screen/policy/policy_screen.dart';
import '../login_screen.dart';
import '../flash/flash_detail_screen.dart';
import '../club/club_detail_screen.dart';
import 'profile_edit_screen.dart';
import 'blocked_users_screen.dart'; // 👈 [추가] 차단 관리 화면 연결

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  User? user;

  @override
  void initState() {
    super.initState();
    user = FirebaseAuth.instance.currentUser;
  }

  // 사용자 정보 새로고침
  void _refreshUser() async {
    if (user != null) {
      await user!.reload();
      setState(() {
        user = FirebaseAuth.instance.currentUser;
      });
    }
  }

  // 🚪 로그아웃
  void _logout() async {
    await FirebaseAuth.instance.signOut();
    if (mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  // 🚨 회원 탈퇴 (심사 필수 기능)
  void _deleteAccount() async {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("정말 떠나시나요? 😢"),
        content: const Text(
          "계정을 삭제하면 모든 활동 내역과 채팅 기록이 사라지며 복구할 수 없습니다.\n정말 탈퇴하시겠습니까?",
          style: TextStyle(color: Colors.redAccent),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("취소", style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context); // 팝업 닫기
              await _performDelete();
            },
            child: const Text("탈퇴하기", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  // 실제 데이터 삭제 로직
  Future<void> _performDelete() async {
    try {
      if (user == null) return;
      // 1. Firestore 유저 정보 삭제
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user!.uid)
          .delete();
      // 2. Auth 계정 삭제
      await user!.delete();
      // 3. 로그인 화면으로 이동
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text("탈퇴가 완료되었습니다.")));
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) => const LoginScreen()),
          (route) => false,
        );
      }
    } catch (e) {
      // 소셜 로그인의 경우 보안상 재인증이 필요할 수 있음
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("오류: 로그아웃 후 다시 로그인해서 시도해주세요.\n($e)")),
        );
      }
    }
  }

  // ⚙️ [핵심] 통합 설정 메뉴 (바텀 시트)
  void _showSettingsMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(10)),
              ),
              const SizedBox(height: 20),

              // 1. 프로필 수정
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text("프로필 수정"),
                onTap: () async {
                  Navigator.pop(context); // 메뉴 닫기
                  await Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (context) => const ProfileEditScreen()));
                  _refreshUser(); // 돌아오면 정보 갱신
                },
              ),

              // 🔥 [추가됨] 차단 관리 메뉴
              ListTile(
                leading: const Icon(Icons.block, color: Colors.black87),
                title: const Text("차단 관리"),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (context) => const BlockedUsersScreen()));
                },
              ),
              const Divider(),

              // 2. 이용약관
              ListTile(
                leading: const Icon(Icons.article_outlined),
                title: const Text("이용약관"),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (context) =>
                              const PolicyScreen(title: "이용약관")));
                },
              ),

              // 3. 개인정보 처리방침
              ListTile(
                leading: const Icon(Icons.privacy_tip_outlined),
                title: const Text("개인정보 처리방침"),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (context) =>
                              const PolicyScreen(title: "개인정보 처리방침")));
                },
              ),
              const Divider(),

              // 4. 로그아웃
              ListTile(
                leading: const Icon(Icons.logout, color: Colors.black87),
                title: const Text("로그아웃"),
                onTap: () {
                  Navigator.pop(context);
                  _logout();
                },
              ),

              // 5. 회원 탈퇴
              ListTile(
                leading:
                    const Icon(Icons.person_off_outlined, color: Colors.red),
                title: const Text("회원 탈퇴", style: TextStyle(color: Colors.red)),
                onTap: () {
                  Navigator.pop(context);
                  _deleteAccount();
                },
              ),
              const SizedBox(height: 20),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (user == null)
      return const Scaffold(body: Center(child: Text("로그인이 필요합니다.")));

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: Colors.grey[50],
        appBar: AppBar(
          title: const Text("내 프로필",
              style: TextStyle(fontWeight: FontWeight.bold)),
          backgroundColor: Colors.white,
          elevation: 0,
          foregroundColor: Colors.black, // 아이콘 색상 검정
          actions: [
            // 🍔 햄버거 메뉴 (설정 버튼 하나로 통합)
            IconButton(
              icon: const Icon(Icons.menu, color: Colors.black),
              onPressed: _showSettingsMenu, // 메뉴 열기
            ),
          ],
        ),
        body: Column(
          children: [
            // 상단 프로필 영역 (흰색 배경)
            Container(
              color: Colors.white,
              width: double.infinity,
              padding: const EdgeInsets.only(bottom: 20, top: 10),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 40,
                    backgroundColor: Colors.deepOrange,
                    backgroundImage:
                        (user!.photoURL != null && user!.photoURL!.isNotEmpty)
                            ? NetworkImage(user!.photoURL!)
                            : null,
                    child: (user!.photoURL == null || user!.photoURL!.isEmpty)
                        ? const Icon(Icons.person,
                            size: 40, color: Colors.white)
                        : null,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    user!.displayName ?? user!.email!.split('@')[0],
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    user!.email ?? "",
                    style: TextStyle(fontSize: 14, color: Colors.grey[500]),
                  ),
                ],
              ),
            ),

            // 탭 메뉴
            Container(
              color: Colors.white,
              child: const TabBar(
                labelColor: Colors.deepOrange,
                unselectedLabelColor: Colors.grey,
                indicatorColor: Colors.deepOrange,
                indicatorWeight: 3,
                tabs: [
                  Tab(text: "⚡️ 참여 번개"),
                  Tab(text: "👥 참여 동호회"),
                ],
              ),
            ),

            // 리스트 영역
            Expanded(
              child: TabBarView(
                children: [
                  _buildMyPostList('flash_meetups', user!.uid),
                  _buildMyPostList('clubs', user!.uid),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 👇 기존 코드 그대로 유지 (리스트 빌더)
  Widget _buildMyPostList(String collectionName, String userId) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection(collectionName)
          .where('members', arrayContains: userId)
          .orderBy('created_at', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
              child: CircularProgressIndicator(color: Colors.deepOrange));
        }
        // 인덱스 에러가 날 경우에 대비해 에러 로그 출력
        if (snapshot.hasError) {
          print("Firestore Error: ${snapshot.error}");
          return const Center(
              child: Text("데이터를 불러올 수 없습니다.\n(색인 생성 필요)",
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey)));
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                    collectionName == 'flash_meetups'
                        ? Icons.bolt
                        : Icons.groups,
                    size: 60,
                    color: Colors.grey[300]),
                const SizedBox(height: 16),
                Text(
                  collectionName == 'flash_meetups'
                      ? "참여 중인 번개가 없습니다."
                      : "가입한 동호회가 없습니다.",
                  style: const TextStyle(color: Colors.grey),
                ),
              ],
            ),
          );
        }

        final docs = snapshot.data!.docs;
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          separatorBuilder: (context, index) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final doc = docs[index];
            final data = doc.data() as Map<String, dynamic>;
            if (collectionName == 'flash_meetups') {
              return _buildMyFlashCard(context, doc, data);
            } else {
              return _buildMyClubCard(context, doc, data);
            }
          },
        );
      },
    );
  }

  // ⚡️ 번개 카드 (기존 유지)
  Widget _buildMyFlashCard(
      BuildContext context, DocumentSnapshot doc, Map<String, dynamic> data) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: Colors.grey.withOpacity(0.1),
              blurRadius: 8,
              offset: const Offset(0, 4))
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (context) =>
                      FlashDetailScreen(docId: doc.id, data: data))),
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                          color: Colors.deepOrange.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8)),
                      child: Text(data['category'] ?? '기타',
                          style: const TextStyle(
                              color: Colors.deepOrange,
                              fontWeight: FontWeight.bold,
                              fontSize: 12)),
                    ),
                    if (data['userId'] == user!.uid)
                      const Text("👑 내가 만든 모임",
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Colors.blueAccent)),
                  ],
                ),
                const SizedBox(height: 10),
                Text(data['title'] ?? '제목 없음',
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.access_time, size: 14, color: Colors.grey[400]),
                    const SizedBox(width: 4),
                    Text(data['time'] ?? '미정',
                        style:
                            TextStyle(color: Colors.grey[600], fontSize: 12)),
                    const SizedBox(width: 12),
                    Icon(Icons.location_on, size: 14, color: Colors.grey[400]),
                    const SizedBox(width: 4),
                    Text(data['location'] ?? '미정',
                        style:
                            TextStyle(color: Colors.grey[600], fontSize: 12)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // 👥 동호회 카드 (기존 유지)
  Widget _buildMyClubCard(
      BuildContext context, DocumentSnapshot doc, Map<String, dynamic> data) {
    final imageUrl = data['imageUrl'] ?? '';
    final colorCode = data['colorCode'] ?? Colors.blue.value;
    final clubColor = Color(colorCode);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: Colors.grey.withOpacity(0.1),
              blurRadius: 8,
              offset: const Offset(0, 4))
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (context) =>
                      ClubDetailScreen(docId: doc.id, data: data))),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: clubColor.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(12),
                    image: (imageUrl.isNotEmpty && imageUrl.startsWith('http'))
                        ? DecorationImage(
                            image: NetworkImage(imageUrl), fit: BoxFit.cover)
                        : null,
                  ),
                  child: (imageUrl.isEmpty || !imageUrl.startsWith('http'))
                      ? Center(
                          child: Icon(Icons.groups, color: clubColor, size: 24))
                      : null,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                              child: Text(data['title'] ?? '이름 없음',
                                  style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis)),
                          if (data['userId'] == user!.uid)
                            const Icon(Icons.star,
                                size: 16, color: Colors.amber),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(data['desc'] ?? '',
                          style:
                              TextStyle(fontSize: 13, color: Colors.grey[600]),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 6),
                      Text("${data['memberCount']}명 활동 중",
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: clubColor)),
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward_ios,
                    size: 14, color: Colors.grey),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

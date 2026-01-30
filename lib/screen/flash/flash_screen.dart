import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_club_app/screen/write_screen.dart'; // 경로 확인
import 'package:flutter_club_app/screen/search_screen.dart'; // 경로 확인
import 'flash_detail_screen.dart'; // 경로 확인
import '../../service/report_service.dart'; // 경로 확인

class FlashScreen extends StatefulWidget {
  const FlashScreen({super.key});

  @override
  State<FlashScreen> createState() => _FlashScreenState();
}

class _FlashScreenState extends State<FlashScreen> {
  final user = FirebaseAuth.instance.currentUser;

  // 기본 지역 설정
  String _currentRegion = 'NSW';
  final List<String> _regions = [
    'NSW',
    'VIC',
    'QLD',
    'WA',
    'SA',
    'TAS',
    'ACT',
    'NT'
  ];

  // ⏰ [추가] 시간 계산 함수 (예: "방금 전", "2시간 전")
  String _getTimeAgo(Timestamp? timestamp) {
    if (timestamp == null) return "";
    final date = timestamp.toDate();
    final now = DateTime.now();
    final diff = now.difference(date);

    if (diff.inMinutes < 1) return "방금 전";
    if (diff.inMinutes < 60) return "${diff.inMinutes}분 전";
    if (diff.inHours < 24) return "${diff.inHours}시간 전";
    return "하루 전"; // 24시간 지나면 어차피 목록에서 사라짐
  }

  // 지역 변경 팝업
  void _changeRegion() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) {
        return SizedBox(
          height: 400,
          child: Column(
            children: [
              const SizedBox(height: 20),
              const Text("지역을 선택해주세요",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 20),
              Expanded(
                child: ListView.builder(
                  itemCount: _regions.length,
                  itemBuilder: (context, index) {
                    final region = _regions[index];
                    return ListTile(
                      title: Text(region,
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: _currentRegion == region
                                  ? Colors.deepOrange
                                  : Colors.black)),
                      trailing: _currentRegion == region
                          ? const Icon(Icons.check, color: Colors.deepOrange)
                          : null,
                      onTap: () {
                        setState(() => _currentRegion = region);
                        Navigator.pop(context);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // 🚨 신고/차단 메뉴
  void _showSirenMenu(String docId, String writerId) {
    showModalBottomSheet(
        context: context,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        builder: (context) {
          return SafeArea(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
            const SizedBox(height: 10),
            Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(10))),
            const SizedBox(height: 20),
            const Text("이 번개에 문제가 있나요?",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 20),
            ListTile(
                leading: const Icon(Icons.report_problem_rounded,
                    color: Colors.redAccent, size: 28),
                title: const Text("신고하기",
                    style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text("부적절한 제목, 스팸 등"),
                onTap: () {
                  Navigator.pop(context);
                  _reportContent(docId, writerId);
                }),
            const Divider(),
            ListTile(
                leading: const Icon(Icons.block, color: Colors.grey, size: 28),
                title: const Text("차단하기"),
                subtitle: const Text("이 사람이 쓴 글 안 보기"),
                onTap: () {
                  Navigator.pop(context);
                  _blockUser(writerId);
                }),
            const SizedBox(height: 20)
          ]));
        });
  }

  void _reportContent(String docId, String writerId) async {
    await ReportService().reportContent(
        targetUserId: writerId, contentId: docId, reason: "부적절한 번개 모임");
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text("신고가 접수되었습니다.")));
    }
  }

  void _blockUser(String writerId) async {
    await ReportService().blockUser(writerId);
    if (mounted) {
      setState(() {}); // 화면 갱신해서 차단한 글 숨김
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text("차단되었습니다.")));
    }
  }

  void _deleteFlash(String docId) {
    showDialog(
        context: context,
        builder: (context) =>
            AlertDialog(title: const Text("삭제하시겠습니까?"), actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text("취소")),
              TextButton(
                  onPressed: () async {
                    await FirebaseFirestore.instance
                        .collection('flash_meetups')
                        .doc(docId)
                        .delete();
                    if (mounted) Navigator.pop(context);
                  },
                  child: const Text("삭제", style: TextStyle(color: Colors.red)))
            ]));
  }

  Widget _buildGenderPreview(List<dynamic> memberIds, bool isPublic) {
    if (!isPublic)
      return Padding(
          padding: const EdgeInsets.only(right: 6),
          child: Icon(Icons.lock_outline, size: 14, color: Colors.grey[400]));
    return FutureBuilder<List<DocumentSnapshot>>(
      future: Future.wait(memberIds.map((id) =>
          FirebaseFirestore.instance.collection('users').doc(id).get())),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const SizedBox();
        int maleCount = 0;
        int femaleCount = 0;
        for (var doc in snapshot.data!) {
          if (doc.exists) {
            final data = doc.data() as Map<String, dynamic>;
            final String gender = data['gender'] ?? '';
            if (gender == '남성') maleCount++;
            if (gender == '여성') femaleCount++;
          }
        }
        return Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (maleCount > 0) ...[
                const Icon(Icons.male, size: 14, color: Colors.blue),
                Text("$maleCount ",
                    style: const TextStyle(
                        fontSize: 11,
                        color: Colors.blue,
                        fontWeight: FontWeight.bold))
              ],
              if (femaleCount > 0) ...[
                const Icon(Icons.female, size: 14, color: Colors.pink),
                Text("$femaleCount",
                    style: const TextStyle(
                        fontSize: 11,
                        color: Colors.pink,
                        fontWeight: FontWeight.bold))
              ],
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: GestureDetector(
          onTap: _changeRegion,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text("⚡ $_currentRegion 번개",
                  style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 20,
                      color: Colors.black)),
              const Icon(Icons.keyboard_arrow_down, color: Colors.black),
            ],
          ),
        ),
        centerTitle: false,
        backgroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
              icon: const Icon(Icons.search, color: Colors.black),
              onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (context) => SearchScreen(
                          initialCollection: 'flash_meetups',
                          searchState: _currentRegion)))),
        ],
      ),
      body: FutureBuilder<List<String>>(
        future: ReportService().getBlockedUsers(),
        builder: (context, blockedSnapshot) {
          if (!blockedSnapshot.hasData)
            return const Center(child: CircularProgressIndicator());
          final blockedUsers = blockedSnapshot.data!;

          return StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('flash_meetups')
                .where('state', isEqualTo: _currentRegion)
                .orderBy('created_at', descending: true)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting)
                return const Center(
                    child: CircularProgressIndicator(color: Colors.deepOrange));

              if (snapshot.hasError) {
                return const Center(
                    child: Text("데이터 로딩 중...\n(첫 실행 시 인덱스 생성이 필요합니다)"));
              }

              final docs = snapshot.data?.docs ?? [];

              // 🔥 [핵심 로직] 24시간 지난 글 & 차단한 유저 글 필터링
              final now = DateTime.now();
              final filteredDocs = docs.where((doc) {
                final data = doc.data() as Map<String, dynamic>;
                final String writerId = data['userId'] ?? '';

                // 1. 차단 체크
                if (blockedUsers.contains(writerId)) return false;

                // 2. ⏰ 24시간 체크
                if (data['created_at'] != null) {
                  Timestamp createdAt = data['created_at'];
                  final createdDateTime = createdAt.toDate();
                  final diff = now.difference(createdDateTime);
                  if (diff.inHours >= 24) return false; // 24시간 이상이면 숨김
                }

                return true;
              }).toList();

              if (filteredDocs.isEmpty) {
                return Center(
                  child: Text(
                      "현재 $_currentRegion 지역에 번개가 없습니다.\n(24시간이 지나면 자동으로 사라집니다)",
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.grey, fontSize: 16)),
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: filteredDocs.length,
                separatorBuilder: (context, index) =>
                    const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  return _buildFlashCard(context, filteredDocs[index]);
                },
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'flash_fab',
        onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
                builder: (context) => const WriteScreen(isFlash: true))),
        label:
            const Text('번개 만들기', style: TextStyle(fontWeight: FontWeight.bold)),
        icon: const Icon(Icons.add),
        backgroundColor: Colors.deepOrange,
        elevation: 4,
      ),
    );
  }

  Widget _buildFlashCard(BuildContext context, DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final String title = data['title'] ?? '제목 없음';

    // 카테고리 처리
    List<dynamic> categoryList = [];
    if (data['categories'] != null && data['categories'] is List) {
      categoryList = data['categories'];
    } else if (data['category'] != null) {
      categoryList = [data['category']];
    } else {
      categoryList = ['기타'];
    }

    final String location = data['location'] ?? '미정';
    final String time = data['time'] ?? '미정';
    final int current = data['currentMembers'] ?? data['current'] ?? 1;
    final int max = data['maxMembers'] ?? data['max'] ?? 4;
    final String author = data['author'] ?? '익명';
    final String writerId = data['userId'] ?? '';
    final bool isMyPost = (user != null && writerId == user!.uid);
    final bool isApprovalRequired = data['isApprovalRequired'] ?? false;
    final bool isGenderRatioPublic = data['isGenderRatioPublic'] ?? true;
    final List<dynamic> members = data['members'] ?? [];

    // ⏰ 생성 시간 가져오기
    final Timestamp? createdAt = data['created_at'];
    final String timeAgo = _getTimeAgo(createdAt);

    return Container(
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
                color: Colors.grey.withOpacity(0.1),
                spreadRadius: 1,
                blurRadius: 8,
                offset: const Offset(0, 4))
          ]),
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
                    Expanded(
                      child: Wrap(
                        spacing: 6.0,
                        runSpacing: 6.0,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          ...categoryList.map((cat) => Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                  color: Colors.deepOrange.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(6)),
                              child: Text(cat.toString(),
                                  style: const TextStyle(
                                      color: Colors.deepOrange,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 11)))),
                          if (isApprovalRequired)
                            Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 3),
                                decoration: BoxDecoration(
                                    border:
                                        Border.all(color: Colors.deepOrange),
                                    borderRadius: BorderRadius.circular(6)),
                                child: const Text("승인제",
                                    style: TextStyle(
                                        color: Colors.deepOrange,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold))),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    // ⏰ [추가] 우측 상단 시간 표시 (방금 전, 2시간 전)
                    Text(timeAgo,
                        style: TextStyle(
                            color: Colors.grey[400],
                            fontSize: 11,
                            fontWeight: FontWeight.w500)),
                  ],
                ),
                const SizedBox(height: 12),
                Text(title,
                    style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                const SizedBox(height: 8),
                Row(children: [
                  Icon(Icons.access_time_filled,
                      size: 15, color: Colors.grey[400]),
                  const SizedBox(width: 4),
                  Text(time,
                      style: TextStyle(color: Colors.grey[600], fontSize: 13)),
                  const SizedBox(width: 12),
                  Icon(Icons.location_on, size: 15, color: Colors.grey[400]),
                  const SizedBox(width: 4),
                  Text(location,
                      style: TextStyle(color: Colors.grey[600], fontSize: 13))
                ]),
                const SizedBox(height: 16),
                Divider(color: Colors.grey[100], thickness: 1),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(children: [
                      CircleAvatar(
                          radius: 10,
                          backgroundColor: Colors.grey[200],
                          child: const Icon(Icons.person,
                              size: 14, color: Colors.grey)),
                      const SizedBox(width: 6),
                      Text("$author 님의 번개",
                          style:
                              TextStyle(fontSize: 12, color: Colors.grey[500])),
                    ]),
                    Row(
                      children: [
                        _buildGenderPreview(members, isGenderRatioPublic),
                        const SizedBox(width: 4),
                        Text("$current/$max명",
                            style: TextStyle(
                                color: Colors.grey[600],
                                fontSize: 12,
                                fontWeight: FontWeight.w600)),
                        const SizedBox(width: 8),
                        if (isMyPost)
                          PopupMenuButton<String>(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            icon: const Icon(Icons.more_horiz,
                                size: 20, color: Colors.grey),
                            onSelected: (value) {
                              if (value == 'edit')
                                Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                        builder: (context) => WriteScreen(
                                            isFlash: true,
                                            docId: doc.id,
                                            initialData: data)));
                              else if (value == 'delete') _deleteFlash(doc.id);
                            },
                            itemBuilder: (context) => [
                              const PopupMenuItem(
                                  value: 'edit', child: Text("수정하기")),
                              const PopupMenuItem(
                                  value: 'delete',
                                  child: Text("삭제하기",
                                      style: TextStyle(color: Colors.red)))
                            ],
                          )
                        else
                          GestureDetector(
                              onTap: () => _showSirenMenu(doc.id, writerId),
                              child: const Padding(
                                  padding: EdgeInsets.only(left: 4),
                                  child: Icon(Icons.report_problem_rounded,
                                      size: 20, color: Colors.redAccent))),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

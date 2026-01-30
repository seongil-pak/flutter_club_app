import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'club_write_screen.dart';
import 'club_detail_screen.dart';
import '../search_screen.dart';
import '../../service/report_service.dart'; // 👈 차단/신고 서비스 (경로 확인)

class ClubScreen extends StatefulWidget {
  const ClubScreen({super.key});

  @override
  State<ClubScreen> createState() => _ClubScreenState();
}

class _ClubScreenState extends State<ClubScreen> {
  final user = FirebaseAuth.instance.currentUser;

  // 🔥 [추가] 지역 선택 변수
  String _currentRegion = 'NSW'; // 기본값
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

  // 지역 변경 바텀시트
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        // 🔥 [수정] 지역 선택 버튼으로 변경
        title: GestureDetector(
          onTap: _changeRegion,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text("👥 $_currentRegion 동호회",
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
                    builder: (context) =>
                        const SearchScreen(initialCollection: 'clubs'))),
          ),
        ],
      ),

      // DB 연결 (차단 목록 필터링 + 지역 필터링)
      body: FutureBuilder<List<String>>(
        future: ReportService().getBlockedUsers(),
        builder: (context, blockedSnapshot) {
          if (!blockedSnapshot.hasData)
            return const Center(child: CircularProgressIndicator());
          final blockedUsers = blockedSnapshot.data!;

          return StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('clubs')
                .where('state', isEqualTo: _currentRegion) // 🔥 지역 필터링
                .orderBy('created_at', descending: true)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting)
                return const Center(
                    child: CircularProgressIndicator(color: Colors.deepOrange));

              // 인덱스 에러 처리 (콘솔 링크 클릭 필요)
              if (snapshot.hasError) {
                print(snapshot.error);
                return const Center(
                    child: Text("로딩 중...\n(첫 실행 시 콘솔의 인덱스 링크를 클릭하세요)"));
              }

              final docs = snapshot.data?.docs ?? [];

              // 차단된 유저 필터링
              final filteredDocs = docs.where((doc) {
                final data = doc.data() as Map<String, dynamic>;
                final String writerId = data['leaderId'] ??
                    data['userId'] ??
                    ''; // 동호회장 ID 필드명 확인 필요
                return !blockedUsers.contains(writerId);
              }).toList();

              if (filteredDocs.isEmpty) {
                return Center(
                  child: Text("아직 $_currentRegion 지역에\n동호회가 없어요.",
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.grey)),
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: filteredDocs.length,
                separatorBuilder: (context, index) =>
                    const SizedBox(height: 12),
                itemBuilder: (context, index) =>
                    _buildClubCard(context, filteredDocs[index]),
              );
            },
          );
        },
      ),

      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'club_fab2',
        onPressed: () => Navigator.push(context,
            MaterialPageRoute(builder: (context) => const ClubWriteScreen())),
        label: const Text('동호회 만들기',
            style: TextStyle(fontWeight: FontWeight.bold)),
        icon: const Icon(Icons.group_add),
        backgroundColor: Colors.deepOrange,
      ),
    );
  }

  Widget _buildClubCard(BuildContext context, DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;

    final int colorCode = data['colorCode'] ?? Colors.deepOrange.value;
    final Color clubColor = Color(colorCode);
    final List<dynamic> tags = data['tags'] ?? [];
    final String imageUrl = data['imageUrl'] ?? '';

    // 🔥 [추가] 새 필드 가져오기
    final String location = data['location'] ?? '위치 미정';
    final bool isApprovalRequired =
        data['isApprovalRequired'] ?? false; // 승인제 여부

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
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 로고
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: clubColor.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(12),
                    image: (imageUrl.isNotEmpty && imageUrl.startsWith('http'))
                        ? DecorationImage(
                            image: NetworkImage(imageUrl),
                            fit: BoxFit.cover,
                            onError: (e, s) {})
                        : null,
                  ),
                  child: (imageUrl.isEmpty || !imageUrl.startsWith('http'))
                      ? Center(
                          child: Icon(Icons.groups, color: clubColor, size: 30))
                      : null,
                ),
                const SizedBox(width: 16),

                // 정보
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 태그 + 승인제 배지
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            // 승인제 배지 먼저 표시
                            if (isApprovalRequired)
                              Container(
                                margin: const EdgeInsets.only(right: 6),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                    border: Border.all(color: Colors.redAccent),
                                    borderRadius: BorderRadius.circular(4)),
                                child: const Text("승인제",
                                    style: TextStyle(
                                        fontSize: 10,
                                        color: Colors.redAccent,
                                        fontWeight: FontWeight.bold)),
                              ),

                            ...tags.map((tag) => Container(
                                  margin: const EdgeInsets.only(right: 4),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                      color: Colors.grey[100],
                                      borderRadius: BorderRadius.circular(4)),
                                  child: Text("#$tag",
                                      style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.grey[600])),
                                )),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(data['title'] ?? '이름 없음',
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 4),
                      Text(data['desc'] ?? '',
                          style:
                              TextStyle(fontSize: 13, color: Colors.grey[600]),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 10),

                      // 인원 + 위치 + 일정
                      Row(
                        children: [
                          Icon(Icons.people, size: 14, color: clubColor),
                          Text(" ${data['memberCount']}명",
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: clubColor)),

                          Container(
                              width: 1,
                              height: 10,
                              color: Colors.grey[300],
                              margin:
                                  const EdgeInsets.symmetric(horizontal: 8)),

                          // 🔥 [추가] 위치 표시
                          Icon(Icons.location_on,
                              size: 13, color: Colors.grey[500]),
                          Expanded(
                              child: Text(" $location",
                                  style: TextStyle(
                                      fontSize: 12, color: Colors.grey[500]),
                                  overflow: TextOverflow.ellipsis)),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

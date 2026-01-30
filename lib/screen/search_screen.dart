import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'flash/flash_detail_screen.dart'; // 경로 확인해주세요
import 'club/club_detail_screen.dart'; // 경로 확인해주세요

class SearchScreen extends StatefulWidget {
  final String initialCollection; // 처음에 번개 검색할지 동호회 검색할지 결정
  final String? searchState; // 👈 [추가] 지역 필터 (예: 'NSW')

  const SearchScreen({
    super.key,
    required this.initialCollection,
    this.searchState, // 선택 사항
  });

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _searchController = TextEditingController();
  String _searchText = "";
  late String _currentCollection;

  @override
  void initState() {
    super.initState();
    _currentCollection = widget.initialCollection;
  }

  @override
  Widget build(BuildContext context) {
    // 힌트 텍스트에 지역 표시 (예: [NSW] 번개 제목 검색)
    String regionPrefix =
        widget.searchState != null ? "[${widget.searchState}] " : "";

    return Scaffold(
      backgroundColor: Colors.grey[50], // 배경색 살짝 회색
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
        // 🔍 검색창 디자인 (기존 디자인 유지)
        title: Container(
          height: 40,
          decoration: BoxDecoration(
            color: Colors.grey[200],
            borderRadius: BorderRadius.circular(8),
          ),
          child: TextField(
            controller: _searchController,
            autofocus: true,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search, color: Colors.grey),
              suffixIcon: _searchText.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.cancel,
                          size: 18, color: Colors.grey),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchText = "");
                      },
                    )
                  : null,
              hintText: _currentCollection == 'flash_meetups'
                  ? "$regionPrefix번개 제목, 장소 검색"
                  : "$regionPrefix동호회 이름, 태그 검색",
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(vertical: 8),
            ),
            onChanged: (value) => setState(() => _searchText = value),
          ),
        ),
      ),
      body: Column(
        children: [
          // 탭 선택 (흰색 배경)
          Container(
            color: Colors.white,
            child: Row(
              children: [
                _buildTabButton("⚡️ 번개", 'flash_meetups'),
                _buildTabButton("👥 동호회", 'clubs'),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // 검색 결과 리스트
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection(_currentCollection)
                  .orderBy('created_at', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData)
                  return const Center(child: CircularProgressIndicator());

                // 🔍 필터링 로직 (지역 + 텍스트)
                final docs = snapshot.data!.docs.where((doc) {
                  final data = doc.data() as Map<String, dynamic>;

                  // 1. 지역 필터링 (searchState가 있으면 해당 지역만)
                  if (widget.searchState != null &&
                      widget.searchState != "전체") {
                    if (data['state'] != widget.searchState) return false;
                  }

                  // 2. 검색어 필터링 (없으면 전체 보여줌 or 검색어 포함 여부)
                  if (_searchText.isEmpty)
                    return true; // 검색어 없으면 리스트 다 보여줌 (선택사항)

                  final title = data['title']?.toString().toLowerCase() ?? '';
                  final location =
                      data['location']?.toString().toLowerCase() ?? '';
                  final desc = data['content']?.toString().toLowerCase() ??
                      ''; // 내용(content) 또는 desc
                  final input = _searchText.toLowerCase();

                  // 제목, 장소, 내용 중 하나라도 포함되면 보여줌
                  return title.contains(input) ||
                      location.contains(input) ||
                      desc.contains(input);
                }).toList();

                if (docs.isEmpty) {
                  return _buildEmptyState();
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: docs.length,
                  separatorBuilder: (c, i) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final doc = docs[index];
                    final data = doc.data() as Map<String, dynamic>;

                    // 번개냐 동호회냐에 따라 다른 카드 보여주기
                    if (_currentCollection == 'flash_meetups') {
                      return _buildFlashCard(context, doc, data);
                    } else {
                      return _buildClubCard(context, doc, data);
                    }
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // 탭 버튼 위젯
  Widget _buildTabButton(String text, String collection) {
    final bool isSelected = _currentCollection == collection;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _currentCollection = collection),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            border: isSelected
                ? const Border(
                    bottom: BorderSide(color: Colors.deepOrange, width: 3))
                : null,
          ),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              color: isSelected ? Colors.deepOrange : Colors.grey,
              fontSize: 16,
            ),
          ),
        ),
      ),
    );
  }

  // 검색어/결과 없을 때 보여줄 화면
  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.search_rounded, size: 80, color: Colors.grey[300]),
          const SizedBox(height: 20),
          Text(
            _searchText.isEmpty ? "검색어를 입력해주세요." : "검색 결과가 없습니다.",
            style: TextStyle(color: Colors.grey[500], fontSize: 16),
          ),
        ],
      ),
    );
  }

  // ⚡️ 번개 카드 디자인 (기존 디자인 유지)
  Widget _buildFlashCard(
      BuildContext context, DocumentSnapshot doc, Map<String, dynamic> data) {
    // 데이터 안전하게 가져오기 (호환성)
    final current = data['currentMembers'] ?? data['current'] ?? 1;
    final max = data['maxMembers'] ?? data['max'] ?? 4;

    return Container(
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
                color: Colors.grey.withOpacity(0.1),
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
                    Text("$current/$max명",
                        style: TextStyle(
                            color: Colors.grey[600],
                            fontSize: 12,
                            fontWeight: FontWeight.w600)),
                  ],
                ),
                const SizedBox(height: 8),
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

  // 👥 동호회 카드 디자인 (기존 디자인 유지)
  Widget _buildClubCard(
      BuildContext context, DocumentSnapshot doc, Map<String, dynamic> data) {
    final imageUrl = data['imageUrl'] ?? '';
    // colorCode가 없으면 기본값 파란색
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
          ]),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          // ClubDetailScreen이 없다면 에러가 날 수 있으니 파일 존재 확인 필요
          onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (context) =>
                      ClubDetailScreen(docId: doc.id, data: data))),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                // 썸네일
                Container(
                  width: 70,
                  height: 70,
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
                      Text(data['title'] ?? '이름 없음',
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 4),
                      Text(data['content'] ?? data['desc'] ?? '',
                          style:
                              TextStyle(fontSize: 13, color: Colors.grey[600]),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(Icons.people, size: 14, color: clubColor),
                          // memberCount가 없으면 1명으로 표시
                          Text(" ${data['memberCount'] ?? 1}명",
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: clubColor)),
                        ],
                      ),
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

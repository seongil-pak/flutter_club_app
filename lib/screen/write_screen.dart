import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';

class WriteScreen extends StatefulWidget {
  final bool isFlash; // 👈 번개 vs 동호회 구분
  final String? docId;
  final Map<String, dynamic>? initialData;

  const WriteScreen({
    super.key,
    required this.isFlash,
    this.docId,
    this.initialData,
  });

  @override
  State<WriteScreen> createState() => _WriteScreenState();
}

class _WriteScreenState extends State<WriteScreen> {
  final _titleController = TextEditingController();
  final _contentController = TextEditingController();
  final _locationController = TextEditingController();
  final _timeController = TextEditingController();

  // 동호회용 인원 입력 컨트롤러
  final _maxMemberController = TextEditingController();

  // 번개용 인원 변수
  int _maxMemberFlash = 4;

  List<String> _selectedCategories = ['식사/카페'];
  final List<String> _flashCategories = [
    '식사/카페',
    '운동',
    '게임/PC방',
    '술/호프',
    '스터디',
    '기타'
  ];
  final List<String> _clubCategories = [
    '스포츠/운동',
    '음악/악기',
    '언어교환',
    '여행/캠핑',
    '자기계발',
    '친목/모임',
    '기타'
  ];

  String _selectedState = 'NSW';
  final List<String> _states = [
    'NSW',
    'VIC',
    'QLD',
    'WA',
    'SA',
    'TAS',
    'ACT',
    'NT'
  ];

  bool _isApprovalRequired = false;
  bool _isGenderRatioPublic = true;
  bool _isMemberCountPublic = true;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();

    // 초기값 설정
    if (widget.initialData != null) {
      _titleController.text = widget.initialData!['title'];
      _contentController.text = widget.initialData!['content'] ?? '';
      _locationController.text = widget.initialData!['location'];
      _timeController.text = widget.initialData!['time'] ?? '';

      int savedMax = widget.initialData!['maxMembers'] ?? 4;

      if (widget.isFlash) {
        _maxMemberFlash = savedMax;
      } else {
        _maxMemberController.text = savedMax.toString();
      }

      _isApprovalRequired = widget.initialData!['isApprovalRequired'] ?? false;
      _isGenderRatioPublic = widget.initialData!['isGenderRatioPublic'] ?? true;
      _isMemberCountPublic = widget.initialData!['isMemberCountPublic'] ?? true;
      _selectedState = widget.initialData!['state'] ?? 'NSW';

      var catData = widget.initialData!['categories'];
      if (catData is List) {
        _selectedCategories = List<String>.from(catData);
      } else if (widget.initialData!['category'] != null) {
        _selectedCategories = [widget.initialData!['category']];
      }
    } else {
      _selectedCategories = [widget.isFlash ? '식사/카페' : '스포츠/운동'];
      if (!widget.isFlash) {
        _maxMemberController.text = "50"; // 동호회 기본값
      } else {
        _maxMemberFlash = 4; // 번개 기본값
      }
    }
  }

  Future<void> _submit() async {
    if (_titleController.text.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('제목을 입력해주세요.')));
      return;
    }
    if (_selectedCategories.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('카테고리를 최소 1개 선택해주세요.')));
      return;
    }

    // 🔥 [핵심] 인원수 가져오기 분기 처리
    int finalMaxMember = 0;
    if (widget.isFlash) {
      finalMaxMember = _maxMemberFlash;
    } else {
      finalMaxMember = int.tryParse(_maxMemberController.text) ?? 0;
      if (finalMaxMember < 2) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('최소 인원은 2명 이상이어야 합니다.')));
        return;
      }
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    String nickname = user.displayName ?? user.email!.split('@')[0];
    setState(() => _isLoading = true);

    try {
      String collectionName = widget.isFlash ? 'flash_meetups' : 'clubs';

      final data = {
        'title': _titleController.text,
        'content': _contentController.text,
        'category': _selectedCategories.first,
        'categories': _selectedCategories,
        'state': _selectedState,
        'location':
            _locationController.text.isEmpty ? '미정' : _locationController.text,
        'time': _timeController.text.isEmpty ? '협의' : _timeController.text,

        // 🔥 결정된 인원수 저장
        'maxMembers': finalMaxMember,
        'max': finalMaxMember,

        'isApprovalRequired': _isApprovalRequired,
        'isGenderRatioPublic': _isGenderRatioPublic,
        'isMemberCountPublic': _isMemberCountPublic,

        'author': nickname,
        'userId': user.uid,
        'leaderId': user.uid,
        'leaderName': nickname,
        'notice': '',

        if (widget.docId == null) ...{
          'created_at': FieldValue.serverTimestamp(),
          'createdAt': FieldValue.serverTimestamp(),
          'currentMembers': 1,
          'current': 1,
          'memberCount': 1,
          'members': [user.uid],
          'pendingMembers': [],
        }
      };

      if (widget.docId == null) {
        await FirebaseFirestore.instance.collection(collectionName).add(data);
      } else {
        await FirebaseFirestore.instance
            .collection(collectionName)
            .doc(widget.docId)
            .update(data);
      }

      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('저장되었습니다!')));
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('저장 실패')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentCategories =
        widget.isFlash ? _flashCategories : _clubCategories;
    final pageTitle = widget.docId != null
        ? "수정하기"
        : (widget.isFlash ? "번개 만들기 ⚡️" : "동호회 만들기 👥");

    return Scaffold(
      appBar: AppBar(
        title: Text(pageTitle,
            style: const TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: Colors.black,
        actions: [
          TextButton(
            onPressed: _isLoading ? null : _submit,
            child: const Text("완료",
                style: TextStyle(
                    color: Colors.deepOrange,
                    fontWeight: FontWeight.bold,
                    fontSize: 16)),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. 지역 선택
            const Text("지역 선택 (State)",
                style:
                    TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                  color: Colors.grey[100],
                  borderRadius: BorderRadius.circular(12)),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _selectedState,
                  isExpanded: true,
                  items: _states.map((String value) {
                    return DropdownMenuItem<String>(
                      value: value,
                      child: Text(value,
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                    );
                  }).toList(),
                  onChanged: (newValue) =>
                      setState(() => _selectedState = newValue!),
                ),
              ),
            ),
            const SizedBox(height: 24),

            // 2. 카테고리
            const Text("카테고리",
                style:
                    TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8.0,
              runSpacing: 4.0,
              children: currentCategories.map((category) {
                final isSelected = _selectedCategories.contains(category);
                return FilterChip(
                  label: Text(category,
                      style: TextStyle(
                          color: isSelected ? Colors.white : Colors.black)),
                  selected: isSelected,
                  selectedColor: Colors.deepOrange,
                  checkmarkColor: Colors.white,
                  onSelected: (selected) {
                    setState(() {
                      _selectedCategories.clear();
                      if (selected) _selectedCategories.add(category);
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 24),

            // 3. 제목
            const Text("제목",
                style:
                    TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
            TextField(
                controller: _titleController,
                decoration: const InputDecoration(
                    hintText: "모임 이름을 입력하세요",
                    enabledBorder: UnderlineInputBorder(
                        borderSide: BorderSide(color: Colors.grey)))),
            const SizedBox(height: 24),

            // 4. 시간 & 장소
            Row(
              children: [
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(widget.isFlash ? "만남 시간" : "주 활동 시간",
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, color: Colors.grey)),
                      TextField(
                          controller: _timeController,
                          decoration: const InputDecoration(
                              hintText: "예: 저녁 7시",
                              enabledBorder: UnderlineInputBorder(
                                  borderSide: BorderSide(color: Colors.grey))))
                    ])),
                const SizedBox(width: 16),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      const Text("상세 장소",
                          style: TextStyle(
                              fontWeight: FontWeight.bold, color: Colors.grey)),
                      TextField(
                          controller: _locationController,
                          decoration: const InputDecoration(
                              hintText: "예: 타운홀, 스트라스필드",
                              enabledBorder: UnderlineInputBorder(
                                  borderSide: BorderSide(color: Colors.grey))))
                    ])),
              ],
            ),
            const SizedBox(height: 24),

            // 5. 🔥 [핵심 수정] 번개냐 동호회냐에 따라 인원 입력 방식 다르게!
            if (widget.isFlash) ...[
              // ⚡️ 번개: 버튼 방식 (+/-)
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text("최대 인원",
                    style: TextStyle(
                        fontWeight: FontWeight.bold, color: Colors.grey)),
                Row(children: [
                  IconButton(
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: () {
                        if (_maxMemberFlash > 2)
                          setState(() => _maxMemberFlash--);
                      }),
                  Text("$_maxMemberFlash명",
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold)),
                  IconButton(
                      icon: const Icon(Icons.add_circle_outline),
                      onPressed: () => setState(() => _maxMemberFlash++))
                ])
              ]),
            ] else ...[
              // 👥 동호회: 입력 방식 (텍스트 필드)
              const Text("동호회 정원 (명)",
                  style: TextStyle(
                      fontWeight: FontWeight.bold, color: Colors.grey)),
              TextField(
                controller: _maxMemberController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                    hintText: "숫자만 입력 (예: 50)",
                    suffixText: "명",
                    enabledBorder: UnderlineInputBorder(
                        borderSide: BorderSide(color: Colors.grey))),
              ),
            ],

            const Divider(height: 40),

            // 6. 스위치 설정
            SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text("승인 후 참여 가능",
                    style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text("방장이 수락해야 입장 가능"),
                value: _isApprovalRequired,
                activeColor: Colors.deepOrange,
                onChanged: (value) =>
                    setState(() => _isApprovalRequired = value)),
            SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text("참여자 성비 공개",
                    style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text("참여자의 남/녀 비율을 보여줍니다"),
                value: _isGenderRatioPublic,
                activeColor: Colors.deepOrange,
                onChanged: (value) =>
                    setState(() => _isGenderRatioPublic = value)),

            // 동호회일 때만 멤버 수 공개 설정 보여주기 (선택사항, 일단 다 보여줌)
            SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text("참여 인원 수 공개",
                    style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text("현재 몇 명이 참여 중인지 공개합니다"),
                value: _isMemberCountPublic,
                activeColor: Colors.deepOrange,
                onChanged: (value) =>
                    setState(() => _isMemberCountPublic = value)),
            const Divider(height: 40),

            // 7. 상세 내용
            const Text("상세 내용",
                style:
                    TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
            const SizedBox(height: 8),
            TextField(
                controller: _contentController,
                maxLines: 5,
                decoration: InputDecoration(
                    hintText: widget.isFlash
                        ? "어떤 번개인지 설명해주세요. (회비, 준비물 등)"
                        : "우리 동호회는 어떤 모임인가요? (가입 조건, 정모 안내 등)",
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: Colors.grey[300]!)),
                    filled: true,
                    fillColor: Colors.grey[50])),
            const SizedBox(height: 50),
          ],
        ),
      ),
    );
  }
}

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/services.dart'; // 숫자 입력 제한용

class ClubWriteScreen extends StatefulWidget {
  final String? docId;
  final Map<String, dynamic>? initialData; // 수정 시 사용

  const ClubWriteScreen({super.key, this.docId, this.initialData});

  @override
  State<ClubWriteScreen> createState() => _ClubWriteScreenState();
}

class _ClubWriteScreenState extends State<ClubWriteScreen> {
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  final _scheduleController = TextEditingController();
  final _locationController = TextEditingController();
  final _contentController = TextEditingController();
  final _tagController = TextEditingController();

  // 🔥 [추가] 인원수 설정 컨트롤러 (기본 50명)
  final _maxMemberController = TextEditingController(text: "50");

  bool _isLoading = false;
  int _selectedColorIndex = 0;
  final List<Color> _colors = [
    Colors.deepOrange,
    Colors.blue,
    Colors.green,
    Colors.purple,
    Colors.redAccent,
    Colors.teal
  ];
  List<String> _tags = [];
  File? _imageFile;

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
  // 🔥 [추가] 인원수 공개 여부 (기본값: 공개)
  bool _isMemberCountPublic = true;

  @override
  void initState() {
    super.initState();
    // 수정 모드일 때 데이터 불러오기
    if (widget.initialData != null) {
      final data = widget.initialData!;
      _titleController.text = data['title'];
      _descController.text = data['desc'];
      _scheduleController.text = data['schedule'];
      _locationController.text = data['location'];
      _contentController.text = data['content'];
      _selectedState = data['state'] ?? 'NSW';
      _isApprovalRequired = data['isApprovalRequired'] ?? false;
      _tags = List<String>.from(data['tags'] ?? []);

      // 🔥 [추가] 기존 인원 설정 불러오기
      _maxMemberController.text =
          (data['maxMembers'] ?? data['max'] ?? 50).toString();
      _isMemberCountPublic = data['isMemberCountPublic'] ?? true;
    }
  }

  // 사진 고르기
  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final pickedFile =
        await picker.pickImage(source: ImageSource.gallery, imageQuality: 60);
    if (pickedFile != null) setState(() => _imageFile = File(pickedFile.path));
  }

  Future<void> _saveClub() async {
    if (_titleController.text.isEmpty || _scheduleController.text.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('제목과 일정을 입력해주세요.')));
      return;
    }

    // 인원수 체크
    int maxMember = int.tryParse(_maxMemberController.text) ?? 0;
    if (maxMember < 2) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('정원은 최소 2명 이상이어야 합니다.')));
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('로그인이 필요합니다.')));
      return;
    }
    String nickname = user.displayName ?? user.email!.split('@')[0];

    setState(() => _isLoading = true);

    try {
      String imageUrl = widget.initialData?['imageUrl'] ?? "";

      if (_imageFile != null) {
        final ref = FirebaseStorage.instance
            .ref()
            .child('club_images')
            .child('${DateTime.now().millisecondsSinceEpoch}.jpg');
        await ref.putFile(_imageFile!);
        imageUrl = await ref.getDownloadURL();
      }

      final data = {
        'title': _titleController.text,
        'desc': _descController.text,
        'schedule': _scheduleController.text,
        'location': _locationController.text,
        'state': _selectedState,
        'content': _contentController.text,
        'colorCode': _colors[_selectedColorIndex].value,
        'imageUrl': imageUrl,
        'tags': _tags,

        // 🔥 [저장] 인원 및 공개 설정
        'maxMembers': maxMember,
        'max': maxMember,
        'isApprovalRequired': _isApprovalRequired,
        'isMemberCountPublic': _isMemberCountPublic, // DB 저장

        'leaderName': nickname,
        'author': nickname,

        // 새 글일 때만 초기화
        if (widget.docId == null) ...{
          'created_at': FieldValue.serverTimestamp(),
          'createdAt': FieldValue.serverTimestamp(), // 호환성
          'memberCount': 1,
          'currentMembers': 1, // 호환성
          'current': 1, // 호환성
          'userId': user.uid,
          'leaderId': user.uid,
          'members': [user.uid],
          'pendingMembers': [],
        }
      };

      if (widget.docId == null) {
        await FirebaseFirestore.instance.collection('clubs').add(data);
      } else {
        await FirebaseFirestore.instance
            .collection('clubs')
            .doc(widget.docId)
            .update(data);
      }

      if (!mounted) return;
      Navigator.pop(context);
    } catch (e) {
      print(e);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('저장 실패')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.docId == null ? "동호회 개설" : "동호회 수정",
            style: const TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: Colors.black,
        actions: [
          _isLoading
              ? const Center(
                  child: Padding(
                      padding: EdgeInsets.only(right: 16),
                      child: CircularProgressIndicator()))
              : TextButton(
                  onPressed: _saveClub,
                  child: const Text("완료",
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: Colors.deepOrange))),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 📸 사진 업로드
            GestureDetector(
              onTap: _pickImage,
              child: Container(
                width: double.infinity,
                height: 200,
                decoration: BoxDecoration(
                  color: Colors.grey[200],
                  borderRadius: BorderRadius.circular(12),
                  image: _imageFile != null
                      ? DecorationImage(
                          image: FileImage(_imageFile!), fit: BoxFit.cover)
                      : (widget.initialData?['imageUrl'] != null &&
                              widget.initialData!['imageUrl'] != '')
                          ? DecorationImage(
                              image:
                                  NetworkImage(widget.initialData!['imageUrl']),
                              fit: BoxFit.cover)
                          : null,
                ),
                child: (_imageFile == null &&
                        (widget.initialData?['imageUrl'] == null ||
                            widget.initialData!['imageUrl'] == ''))
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                            Icon(Icons.add_photo_alternate,
                                size: 40, color: Colors.grey[400]),
                            const SizedBox(height: 8),
                            Text("터치하여 대표 사진 등록",
                                style: TextStyle(color: Colors.grey[500]))
                          ])
                    : null,
              ),
            ),

            const SizedBox(height: 24),

            // 지역 선택
            const Text("활동 지역 (State)",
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
                  items: _states
                      .map((s) => DropdownMenuItem(
                          value: s,
                          child: Text(s,
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold))))
                      .toList(),
                  onChanged: (val) => setState(() => _selectedState = val!),
                ),
              ),
            ),

            const SizedBox(height: 24),

            // 색상 선택
            const Text("대표 색상",
                style:
                    TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                  children: List.generate(_colors.length, (index) {
                return GestureDetector(
                    onTap: () => setState(() => _selectedColorIndex = index),
                    child: Container(
                        margin: const EdgeInsets.only(right: 12),
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                            color: _colors[index],
                            shape: BoxShape.circle,
                            border: _selectedColorIndex == index
                                ? Border.all(color: Colors.black, width: 2)
                                : null),
                        child: _selectedColorIndex == index
                            ? const Icon(Icons.check,
                                color: Colors.white, size: 20)
                            : null));
              })),
            ),

            const SizedBox(height: 24),

            _buildTextField("동호회 이름", "예: 시드니 런닝 크루", _titleController),
            const SizedBox(height: 16),
            _buildTextField("한 줄 소개", "예: 매주 아침 함께 달려요!", _descController),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(
                  child: _buildTextField(
                      "정기 일정", "예: 매주 토요일 7시", _scheduleController)),
              const SizedBox(width: 16),
              Expanded(
                  child: _buildTextField(
                      "세부 위치", "예: 센트럴 파크", _locationController))
            ]),

            const SizedBox(height: 24),

            // 🔥 [추가] 정원 설정 (텍스트 필드)
            const Text("최대 정원 (명)",
                style:
                    TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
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

            const Divider(height: 40),

            // 승인제 스위치
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text("가입 승인제 사용",
                  style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text("운영진이 승인해야 회원이 될 수 있습니다."),
              value: _isApprovalRequired,
              activeColor: Colors.deepOrange,
              onChanged: (val) => setState(() => _isApprovalRequired = val),
            ),

            // 🔥 [추가] 인원수 공개 스위치
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text("참여 인원 수 공개",
                  style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text("현재 몇 명이 참여 중인지 공개합니다"),
              value: _isMemberCountPublic,
              activeColor: Colors.deepOrange,
              onChanged: (val) => setState(() => _isMemberCountPublic = val),
            ),

            const Divider(height: 40),

            // 태그 입력
            const Text("태그 (엔터로 추가)",
                style:
                    TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
            TextField(
                controller: _tagController,
                onSubmitted: (value) {
                  if (value.isNotEmpty) {
                    setState(() {
                      _tags.add(value);
                      _tagController.clear();
                    });
                  }
                }),
            const SizedBox(height: 8),
            Wrap(
                spacing: 8,
                children: _tags
                    .map((tag) => Chip(
                        label: Text(tag),
                        onDeleted: () => setState(() => _tags.remove(tag))))
                    .toList()),

            const SizedBox(height: 24),

            // 상세 내용
            const Text("상세 소개",
                style:
                    TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
            const SizedBox(height: 8),
            TextField(
                controller: _contentController,
                maxLines: 5,
                decoration: InputDecoration(
                    hintText: "동호회 소개와 규칙을 적어주세요.",
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)))),
            const SizedBox(height: 50),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField(
      String label, String hint, TextEditingController controller) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label,
          style:
              const TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
      TextField(
          controller: controller, decoration: InputDecoration(hintText: hint))
    ]);
  }
}

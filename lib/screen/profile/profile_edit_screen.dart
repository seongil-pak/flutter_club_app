import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../home_screen.dart'; // 👈 홈 스크린으로 이동해야 하니 import

class ProfileEditScreen extends StatefulWidget {
  final bool isFirstSetup; // 👈 처음인지 아닌지 구분하는 변수 추가

  // 기본값은 false (수정 모드), 처음일 때만 true로 넣음
  const ProfileEditScreen({super.key, this.isFirstSetup = false});

  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> {
  final _nameController = TextEditingController();
  final _ageController = TextEditingController();

  User? user;
  bool _isLoading = false;
  File? _imageFile;

  String _selectedGender = '';
  bool _isGenderPublic = true;
  bool _isAgePublic = true;

  @override
  void initState() {
    super.initState();
    user = FirebaseAuth.instance.currentUser;
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    if (user == null) return;
    _nameController.text = user!.displayName ?? "";

    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(user!.uid)
        .get();
    if (doc.exists) {
      final data = doc.data()!;
      if (mounted) {
        setState(() {
          _selectedGender = data['gender'] ?? '';
          _ageController.text = (data['age'] ?? '').toString();
          _isGenderPublic = data['isGenderPublic'] ?? true;
          _isAgePublic = data['isAgePublic'] ?? true;
        });
      }
    }
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final pickedFile =
        await picker.pickImage(source: ImageSource.gallery, imageQuality: 50);
    if (pickedFile != null) {
      setState(() => _imageFile = File(pickedFile.path));
    }
  }

  Future<void> _updateProfile() async {
    if (user == null) return;

    // 🚨 필수 입력 체크 (처음일 땐 더 엄격하게!)
    if (_nameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text("닉네임을 입력해주세요.")));
      return;
    }
    if (widget.isFirstSetup && _selectedGender.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text("성별을 선택해주세요.")));
      return;
    }

    setState(() => _isLoading = true);

    try {
      String? photoUrl = user!.photoURL;

      if (_imageFile != null) {
        final ref = FirebaseStorage.instance
            .ref()
            .child('user_profile')
            .child('${user!.uid}.jpg');
        await ref.putFile(_imageFile!);
        photoUrl = await ref.getDownloadURL();
      }

      await user!.updateDisplayName(_nameController.text.trim());
      if (photoUrl != null) await user!.updatePhotoURL(photoUrl);
      await user!.reload();

      await FirebaseFirestore.instance.collection('users').doc(user!.uid).set({
        'email': user!.email,
        'nickname': _nameController.text.trim(),
        'photoUrl': photoUrl,
        'gender': _selectedGender,
        'age': int.tryParse(_ageController.text.trim()) ?? 0,
        'isGenderPublic': _isGenderPublic,
        'isAgePublic': _isAgePublic,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text("저장되었습니다.")));

        // 🔥 [핵심 로직] 처음이면 홈으로, 아니면 뒤로가기
        if (widget.isFirstSetup) {
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (context) => const HomeScreen()),
            (route) => false, // 뒤로가기 다 지우고 홈으로!
          );
        } else {
          Navigator.pop(context);
        }
      }
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("오류: $e"), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        // 처음이면 "프로필 설정", 수정이면 "프로필 수정"
        title: Text(widget.isFirstSetup ? "프로필 설정" : "프로필 수정",
            style: const TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: Colors.black,
        // 🔥 처음이면 뒤로가기 버튼 없애기 (강제 설정)
        automaticallyImplyLeading: !widget.isFirstSetup,
        actions: [
          _isLoading
              ? const Center(
                  child: Padding(
                      padding: EdgeInsets.only(right: 16),
                      child:
                          CircularProgressIndicator(color: Colors.deepOrange)))
              : TextButton(
                  onPressed: _updateProfile,
                  child: Text(widget.isFirstSetup ? "시작하기" : "완료",
                      style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.deepOrange)),
                ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.isFirstSetup) ...[
              const Text("환영합니다! 👋",
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              const Text("원활한 활동을 위해 프로필을 설정해주세요.",
                  style: TextStyle(color: Colors.grey)),
              const SizedBox(height: 30),
            ],
            Center(
              child: Column(
                children: [
                  GestureDetector(
                    onTap: _pickImage,
                    child: Stack(
                      children: [
                        CircleAvatar(
                          radius: 50,
                          backgroundColor: Colors.grey[200],
                          backgroundImage: _imageFile != null
                              ? FileImage(_imageFile!) as ImageProvider
                              : (user?.photoURL != null
                                  ? NetworkImage(user!.photoURL!)
                                  : null),
                          child: (_imageFile == null && user?.photoURL == null)
                              ? const Icon(Icons.person,
                                  size: 50, color: Colors.grey)
                              : null,
                        ),
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: const BoxDecoration(
                                color: Colors.deepOrange,
                                shape: BoxShape.circle),
                            child: const Icon(Icons.camera_alt,
                                size: 18, color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text("사진 변경",
                      style: TextStyle(
                          color: Colors.deepOrange,
                          fontWeight: FontWeight.bold,
                          fontSize: 13)),
                ],
              ),
            ),
            const SizedBox(height: 30),
            _buildSectionLabel("닉네임"),
            TextField(
                controller: _nameController,
                decoration: _inputDecoration("닉네임을 입력하세요")),
            const SizedBox(height: 30),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              _buildSectionLabel("성별"),
              _buildPrivacySwitch(_isGenderPublic,
                  (val) => setState(() => _isGenderPublic = val))
            ]),
            const SizedBox(height: 10),
            Row(children: [
              _genderButton("남성"),
              const SizedBox(width: 10),
              _genderButton("여성")
            ]),
            const SizedBox(height: 30),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              _buildSectionLabel("나이"),
              _buildPrivacySwitch(
                  _isAgePublic, (val) => setState(() => _isAgePublic = val))
            ]),
            const SizedBox(height: 10),
            TextField(
                controller: _ageController,
                keyboardType: TextInputType.number,
                decoration:
                    _inputDecoration("예: 25").copyWith(suffixText: "세")),
            const SizedBox(height: 50),
          ],
        ),
      ),
    );
  }

  // (아래 UI 헬퍼 함수들은 기존과 동일)
  Widget _buildSectionLabel(String text) => Text(text,
      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16));
  Widget _buildPrivacySwitch(bool value, Function(bool) onChanged) =>
      Row(children: [
        Icon(value ? Icons.lock_open : Icons.lock,
            size: 14, color: value ? Colors.deepOrange : Colors.grey),
        const SizedBox(width: 4),
        Text(value ? "공개" : "비공개",
            style: TextStyle(
                fontSize: 12,
                color: value ? Colors.deepOrange : Colors.grey,
                fontWeight: FontWeight.bold)),
        Transform.scale(
            scale: 0.8,
            child: Switch(
                value: value,
                onChanged: onChanged,
                activeColor: Colors.deepOrange))
      ]);
  Widget _genderButton(String gender) {
    final isSelected = _selectedGender == gender;
    return Expanded(
        child: GestureDetector(
            onTap: () => setState(() => _selectedGender = gender),
            child: Container(
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                    color: isSelected ? Colors.deepOrange : Colors.grey[100],
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        color: isSelected
                            ? Colors.deepOrange
                            : Colors.transparent)),
                child: Center(
                    child: Text(gender,
                        style: TextStyle(
                            color: isSelected ? Colors.white : Colors.grey[600],
                            fontWeight: FontWeight.bold))))));
  }

  InputDecoration _inputDecoration(String hint) => InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: Colors.grey[50],
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none));
}

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_club_app/screen/profile/profile_edit_screen.dart';
import 'home_screen.dart';
import 'package:flutter_club_app/service/auth_service.dart';
import 'package:flutter_club_app/service/notification_service.dart'; // 👈 [추가] 알림 서비스

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isSignupMode = false;
  bool _isLoading = false;

  // 🔥 프로필 확인 및 이동 (토큰 저장은 그 전에 함)
  Future<void> _checkProfileAndNavigate(User user) async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();

      if (!mounted) return;

      if (doc.exists &&
          doc.data() != null &&
          (doc.data()!['nickname'] ?? '') != '') {
        // ✅ 프로필 있음 -> 홈으로
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const HomeScreen()),
        );
      } else {
        // ❌ 프로필 없음 -> 설정 화면으로
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
              builder: (context) =>
                  const ProfileEditScreen(isFirstSetup: true)),
        );
      }
    } catch (e) {
      print("프로필 확인 중 에러: $e");
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const HomeScreen()),
        );
      }
    }
  }

  // 이메일 로그인/가입
  void _submit() async {
    if (_emailController.text.isEmpty || _passwordController.text.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text("입력창을 확인해주세요.")));
      return;
    }
    setState(() => _isLoading = true);

    try {
      UserCredential credential;

      if (_isSignupMode) {
        credential = await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: _emailController.text,
          password: _passwordController.text,
        );
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text("가입 환영합니다! 프로필을 설정해주세요.")));
      } else {
        credential = await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: _emailController.text,
          password: _passwordController.text,
        );
      }

      if (credential.user != null) {
        // 🔥 [추가] 로그인 성공 시 토큰 저장!
        await NotificationService().init();
        // 그 다음 프로필 확인
        await _checkProfileAndNavigate(credential.user!);
      }
    } on FirebaseAuthException catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(e.message ?? "오류 발생"), backgroundColor: Colors.red));
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // 소셜 로그인 처리
  void _handleSocialLogin(Future<UserCredential?> Function() loginFunc) async {
    setState(() => _isLoading = true);
    try {
      final credential = await loginFunc();

      if (credential != null && credential.user != null) {
        // 🔥 [추가] 소셜 로그인 성공 시에도 토큰 저장!
        await NotificationService().init();
        // 그 다음 프로필 확인
        await _checkProfileAndNavigate(credential.user!);
      } else {
        if (mounted) setState(() => _isLoading = false);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text("로그인 실패")));
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.bolt_rounded,
                    size: 80, color: Colors.deepOrange),
                const SizedBox(height: 10),
                const Text("Flash Club",
                    style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: Colors.deepOrange)),
                const SizedBox(height: 50),
                _buildTextField(
                    _emailController, "이메일", Icons.email_outlined, false),
                const SizedBox(height: 16),
                _buildTextField(
                    _passwordController, "비밀번호", Icons.lock_outline, true),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _submit,
                    style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.deepOrange,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16))),
                    child: _isLoading
                        ? const CircularProgressIndicator(color: Colors.white)
                        : Text(_isSignupMode ? "이메일로 가입" : "이메일로 로그인",
                            style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.white)),
                  ),
                ),
                const SizedBox(height: 30),
                Row(children: [
                  Expanded(child: Divider(color: Colors.grey[300])),
                  Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text("간편 로그인",
                          style: TextStyle(color: Colors.grey[500]))),
                  Expanded(child: Divider(color: Colors.grey[300]))
                ]),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                        child: _socialButton(
                            label: "Google",
                            icon: Icons.g_mobiledata,
                            color: Colors.white,
                            textColor: Colors.black87,
                            onTap: () => _handleSocialLogin(
                                AuthService().signInWithGoogle))),
                    const SizedBox(width: 16),
                    Expanded(
                        child: _socialButton(
                            label: "Apple",
                            icon: Icons.apple,
                            color: Colors.black,
                            textColor: Colors.white,
                            onTap: () => _handleSocialLogin(
                                AuthService().signInWithApple))),
                  ],
                ),
                const SizedBox(height: 30),
                TextButton(
                  onPressed: () {
                    setState(() {
                      _isSignupMode = !_isSignupMode;
                      _emailController.clear();
                      _passwordController.clear();
                    });
                  },
                  child: Text(_isSignupMode ? "로그인하러 가기" : "이메일로 회원가입",
                      style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.deepOrange)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTextField(
      TextEditingController c, String h, IconData i, bool o) {
    return Container(
      decoration: BoxDecoration(
          color: Colors.grey[100], borderRadius: BorderRadius.circular(16)),
      child: TextField(
          controller: c,
          obscureText: o,
          decoration: InputDecoration(
              prefixIcon: Icon(i, color: Colors.grey),
              hintText: h,
              border: InputBorder.none,
              contentPadding: const EdgeInsets.all(16))),
    );
  }

  Widget _socialButton(
      {required String label,
      required IconData icon,
      required Color color,
      required Color textColor,
      required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      child: Container(
        height: 54,
        decoration: BoxDecoration(
            color: color,
            border: color == Colors.white
                ? Border.all(color: Colors.grey[300]!)
                : null,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 4,
                  offset: const Offset(0, 2))
            ]),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icon, color: textColor, size: 28),
          const SizedBox(width: 8),
          Text(label,
              style: TextStyle(
                  fontSize: 16, fontWeight: FontWeight.bold, color: textColor))
        ]),
      ),
    );
  }
}

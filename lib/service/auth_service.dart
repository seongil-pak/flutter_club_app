import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'dart:io'; // 플랫폼 확인용 (안드로이드/iOS 구분)

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // 1. 구글 로그인
  Future<UserCredential?> signInWithGoogle() async {
    try {
      // 구글 로그인 팝업
      final GoogleSignInAccount? googleUser = await GoogleSignIn().signIn();
      if (googleUser == null) return null; // 취소함

      // 인증 토큰 받기
      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;

      // 파이어베이스용 자격 증명 생성
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      // 로그인 실행
      return await _auth.signInWithCredential(credential);
    } catch (e) {
      print("Google Login Error: $e");
      return null;
    }
  }

  // 2. 애플 로그인
  Future<UserCredential?> signInWithApple() async {
    try {
      // 애플 로그인 팝업 (iOS에서만 네이티브 UI가 뜸)
      final AuthorizationCredentialAppleID appleCredential =
          await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
      );

      // 토큰과 인증 코드로 자격 증명 생성
      final OAuthProvider oAuthProvider = OAuthProvider('apple.com');
      final credential = oAuthProvider.credential(
        idToken: appleCredential.identityToken,
        accessToken: appleCredential.authorizationCode,
      );

      // 로그인 실행
      return await _auth.signInWithCredential(credential);
    } catch (e) {
      print("Apple Login Error: $e");
      return null;
    }
  }
}
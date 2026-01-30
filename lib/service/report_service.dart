import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ReportService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // 1. 🚫 유저 차단하기 (서브 컬렉션 사용)
  Future<void> blockUser(String targetUserId) async {
    final user = _auth.currentUser;
    if (user == null) return;

    try {
      // 내 정보 하위 컬렉션 'blocked_users'에 상대방 ID로 문서를 만듦
      // 이렇게 하면 나중에 '언제 차단했는지' 등 정보 추가도 쉬움
      await _firestore
          .collection('users')
          .doc(user.uid)
          .collection('blocked_users')
          .doc(targetUserId)
          .set({
        'blockedAt': FieldValue.serverTimestamp(), // 차단 시점 저장
      });
      print("🚫 유저 차단 완료: $targetUserId");
    } catch (e) {
      print("차단 실패: $e");
    }
  }

  // 2. ✅ 차단 해제하기 (NEW!)
  Future<void> unblockUser(String targetUserId) async {
    final user = _auth.currentUser;
    if (user == null) return;

    try {
      // 차단 목록에서 해당 유저 문서 삭제
      await _firestore
          .collection('users')
          .doc(user.uid)
          .collection('blocked_users')
          .doc(targetUserId)
          .delete();
      print("✅ 차단 해제 완료: $targetUserId");
    } catch (e) {
      print("차단 해제 실패: $e");
    }
  }

  // 3. 📋 내가 차단한 유저 목록 가져오기 (ID 리스트 반환)
  Future<List<String>> getBlockedUsers() async {
    final user = _auth.currentUser;
    if (user == null) return [];

    try {
      // blocked_users 컬렉션의 모든 문서를 가져옴
      final snapshot = await _firestore
          .collection('users')
          .doc(user.uid)
          .collection('blocked_users')
          .get();

      // 문서 ID(상대방 uid)만 뽑아서 리스트로 반환
      return snapshot.docs.map((doc) => doc.id).toList();
    } catch (e) {
      print("차단 목록 불러오기 실패: $e");
      return [];
    }
  }

  // 4. 🚨 신고하기 (기존 로직 유지 + Status 추가)
  Future<void> reportContent({
    required String targetUserId, // 신고 당하는 사람 ID
    required String contentId, // 신고하는 글/채팅 ID
    required String reason, // 신고 사유
    String? description, // 상세 내용
  }) async {
    final user = _auth.currentUser;
    if (user == null) return;

    try {
      await _firestore.collection('reports').add({
        'reporterId': user.uid, // 신고자
        'targetUserId': targetUserId, // 신고 대상
        'contentId': contentId, // 글 ID
        'reason': reason, // 사유
        'description': description ?? '',
        'timestamp': FieldValue.serverTimestamp(),
        'status': 'pending', // 처리 대기중
      });
      print("🚨 신고 접수 완료");
    } catch (e) {
      print("신고 실패: $e");
      throw e;
    }
  }
}

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_club_app/screen/write_screen.dart'; // 경로 확인
import '../chat_screen.dart'; // 경로 확인

class FlashDetailScreen extends StatefulWidget {
  final String docId;
  final Map<String, dynamic> data;

  const FlashDetailScreen({
    super.key,
    required this.docId,
    required this.data,
  });

  @override
  State<FlashDetailScreen> createState() => _FlashDetailScreenState();
}

class _FlashDetailScreenState extends State<FlashDetailScreen> {
  final _commentController = TextEditingController();
  final user = FirebaseAuth.instance.currentUser;
  bool _isLoading = false;

  bool _isAuthor = false;
  bool _isJoined = false;
  bool _isPending = false;
  bool _isFull = false;
  bool _isApprovalRequired = false;
  bool _isGenderRatioPublic = true;

  @override
  void initState() {
    super.initState();
    _initStatus(widget.data);
  }

  void _initStatus(Map<String, dynamic> data) {
    if (user == null) return;
    List<dynamic> members = data['members'] ?? [];
    List<dynamic> pendingMembers = data['pendingMembers'] ?? [];
    int current = data['currentMembers'] ?? data['current'] ?? 1;
    int max = data['maxMembers'] ?? data['max'] ?? 4;

    setState(() {
      _isAuthor = data['userId'] == user!.uid;
      _isJoined = members.contains(user!.uid);
      _isPending = pendingMembers.contains(user!.uid);
      _isFull = current >= max;
      _isApprovalRequired = data['isApprovalRequired'] ?? false;
      _isGenderRatioPublic = data['isGenderRatioPublic'] ?? true;
    });
  }

  // 👬 성비 계산 위젯
  Widget _buildGenderRatio(List<dynamic> memberIds, bool isPublic) {
    if (!isPublic) {
      return Row(
        children: [
          Icon(Icons.lock_outline, size: 16, color: Colors.grey[500]),
          const SizedBox(width: 4),
          Text("참여자 성비 비공개",
              style: TextStyle(
                  color: Colors.grey[500],
                  fontSize: 13,
                  fontWeight: FontWeight.bold)),
        ],
      );
    }

    return FutureBuilder<List<DocumentSnapshot>>(
      future: Future.wait(memberIds.map((id) =>
          FirebaseFirestore.instance.collection('users').doc(id).get())),
      builder: (context, snapshot) {
        if (!snapshot.hasData)
          return const SizedBox(
              height: 20,
              width: 20,
              child: CircularProgressIndicator(
                  strokeWidth: 2, color: Colors.grey));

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

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
              color: Colors.grey[100], borderRadius: BorderRadius.circular(12)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text("현재 성비: ",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(width: 8),
              const Icon(Icons.male, size: 16, color: Colors.blue),
              Text(" $maleCount명",
                  style: const TextStyle(
                      color: Colors.blue, fontWeight: FontWeight.bold)),
              const SizedBox(width: 12),
              const Icon(Icons.female, size: 16, color: Colors.pink),
              Text(" $femaleCount명",
                  style: const TextStyle(
                      color: Colors.pink, fontWeight: FontWeight.bold)),
            ],
          ),
        );
      },
    );
  }

  // 🏃‍♂️ 참여하기
  Future<void> _joinFlash(
      bool isApprovalRequired, bool isFull, bool isPending) async {
    if (user == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('로그인이 필요합니다.')));
      return;
    }
    if (isFull) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('인원이 마감되었습니다.')));
      return;
    }

    setState(() => _isLoading = true);

    try {
      final docRef = FirebaseFirestore.instance
          .collection('flash_meetups')
          .doc(widget.docId);

      if (isApprovalRequired) {
        if (!isPending) {
          await docRef.update({
            'pendingMembers': FieldValue.arrayUnion([user!.uid])
          });
          if (mounted)
            ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text("참여를 요청했습니다. 방장의 승인을 기다려주세요.")));
        }
      } else {
        await docRef.update({
          'current': FieldValue.increment(1),
          'currentMembers': FieldValue.increment(1),
          'members': FieldValue.arrayUnion([user!.uid]),
        });
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('참여 완료!')));
          _goToChat(widget.data['title'] ?? '채팅방');
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('오류가 발생했습니다.')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // 🚪 나가기
  Future<void> _leaveFlash(bool isAuthor, bool isJoined, bool isPending) async {
    if (isAuthor) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('방장은 모임을 나갈 수 없습니다. (삭제만 가능)')));
      return;
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("모임에서 나가시겠습니까?"),
        content: const Text("다시 참여하려면 자리가 남아있어야 합니다."),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context), child: const Text("취소")),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              try {
                final docRef = FirebaseFirestore.instance
                    .collection('flash_meetups')
                    .doc(widget.docId);

                if (isJoined) {
                  await docRef.update({
                    'current': FieldValue.increment(-1),
                    'currentMembers': FieldValue.increment(-1),
                    'members': FieldValue.arrayRemove([user!.uid]),
                  });
                } else if (isPending) {
                  await docRef.update({
                    'pendingMembers': FieldValue.arrayRemove([user!.uid]),
                  });
                }
                if (mounted)
                  ScaffoldMessenger.of(context)
                      .showSnackBar(const SnackBar(content: Text('나갔습니다.')));
              } catch (e) {
                ScaffoldMessenger.of(context)
                    .showSnackBar(const SnackBar(content: Text('오류가 발생했습니다.')));
              }
            },
            child: const Text("나가기", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  // 👑 [방장] 신청자 목록 팝업
  void _showApplicantDialog(List<dynamic> pendingList) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("가입 신청자 목록"),
          contentPadding: const EdgeInsets.symmetric(vertical: 20),
          content: SizedBox(
            width: double.maxFinite,
            child: pendingList.isEmpty
                ? const Center(
                    child: Text("대기 중인 신청자가 없습니다.",
                        style: TextStyle(color: Colors.grey)))
                : ListView.builder(
                    shrinkWrap: true,
                    itemCount: pendingList.length,
                    itemBuilder: (context, index) {
                      String applicantId = pendingList[index];
                      return FutureBuilder<DocumentSnapshot>(
                        future: FirebaseFirestore.instance
                            .collection('users')
                            .doc(applicantId)
                            .get(),
                        builder: (context, snapshot) {
                          if (!snapshot.hasData) return const SizedBox();
                          var userData =
                              snapshot.data!.data() as Map<String, dynamic>?;
                          if (userData == null) return const SizedBox();

                          String name = userData['nickname'] ?? '알 수 없음';
                          String? photoUrl = userData['photoUrl'];

                          String gender = userData['gender'] ?? '';
                          int age = userData['age'] ?? 0;
                          bool isGenderPublic =
                              userData['isGenderPublic'] ?? true;
                          bool isAgePublic = userData['isAgePublic'] ?? true;

                          String summary = "";
                          if (isGenderPublic && gender.isNotEmpty)
                            summary += gender;
                          if (isGenderPublic &&
                              gender.isNotEmpty &&
                              isAgePublic &&
                              age > 0) summary += " · ";
                          if (isAgePublic && age > 0) summary += "$age세";

                          return ListTile(
                            onTap: () {
                              Navigator.pop(context);
                              _showUserProfile(applicantId, pendingList);
                            },
                            leading: CircleAvatar(
                              backgroundImage: (photoUrl != null)
                                  ? NetworkImage(photoUrl)
                                  : null,
                              child: (photoUrl == null)
                                  ? const Icon(Icons.person)
                                  : null,
                            ),
                            title: Text(name),
                            subtitle: Text(
                                summary.isNotEmpty ? summary : "정보 비공개",
                                style: const TextStyle(
                                    fontSize: 12, color: Colors.grey)),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                    icon: const Icon(Icons.close,
                                        color: Colors.red),
                                    onPressed: () =>
                                        _handleApplicant(applicantId, false)),
                                IconButton(
                                    icon: const Icon(Icons.check,
                                        color: Colors.green),
                                    onPressed: () =>
                                        _handleApplicant(applicantId, true)),
                              ],
                            ),
                          );
                        },
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text("닫기"))
          ],
        );
      },
    );
  }

  // 👤 [방장] 신청자 프로필 상세 보기
  void _showUserProfile(String userId, List<dynamic> pendingList) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return Container(
          decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 40),
          child: SafeArea(
            child: FutureBuilder<DocumentSnapshot>(
              future: FirebaseFirestore.instance
                  .collection('users')
                  .doc(userId)
                  .get(),
              builder: (context, snapshot) {
                if (!snapshot.hasData)
                  return const SizedBox(
                      height: 200,
                      child: Center(child: CircularProgressIndicator()));
                final data = snapshot.data!.data() as Map<String, dynamic>?;
                if (data == null) return const Text("정보 없음");

                String nickname = data['nickname'] ?? '알 수 없음';
                String? photoUrl = data['photoUrl'];
                String gender = data['gender'] ?? '';
                int age = data['age'] ?? 0;
                bool isGenderPublic = data['isGenderPublic'] ?? true;
                bool isAgePublic = data['isAgePublic'] ?? true;

                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                        width: 40,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 24),
                        decoration: BoxDecoration(
                            color: Colors.grey[300],
                            borderRadius: BorderRadius.circular(10))),
                    CircleAvatar(
                        radius: 50,
                        backgroundColor: Colors.grey[200],
                        backgroundImage:
                            (photoUrl != null) ? NetworkImage(photoUrl) : null,
                        child: (photoUrl == null)
                            ? const Icon(Icons.person,
                                size: 50, color: Colors.grey)
                            : null),
                    const SizedBox(height: 16),
                    Text(nickname,
                        style: const TextStyle(
                            fontSize: 22, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (isGenderPublic && gender.isNotEmpty)
                          Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                  color: Colors.blue.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(20)),
                              child: Text(gender,
                                  style: const TextStyle(
                                      color: Colors.blue,
                                      fontWeight: FontWeight.bold))),
                        if (isGenderPublic &&
                            gender.isNotEmpty &&
                            isAgePublic &&
                            age > 0)
                          const SizedBox(width: 8),
                        if (isAgePublic && age > 0)
                          Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                  color: Colors.orange.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(20)),
                              child: Text("$age세",
                                  style: const TextStyle(
                                      color: Colors.orange,
                                      fontWeight: FontWeight.bold))),
                      ],
                    ),
                    const SizedBox(height: 30),
                    Row(
                      children: [
                        Expanded(
                            child: OutlinedButton.icon(
                                onPressed: () {
                                  Navigator.pop(context);
                                  _handleApplicant(userId, false);
                                },
                                icon:
                                    const Icon(Icons.close, color: Colors.red),
                                label: const Text("거절",
                                    style: TextStyle(color: Colors.red)),
                                style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 12),
                                    side:
                                        const BorderSide(color: Colors.red)))),
                        const SizedBox(width: 12),
                        Expanded(
                            child: ElevatedButton.icon(
                                onPressed: () {
                                  Navigator.pop(context);
                                  _handleApplicant(userId, true);
                                },
                                icon: const Icon(Icons.check,
                                    color: Colors.white),
                                label: const Text("승인",
                                    style: TextStyle(color: Colors.white)),
                                style: ElevatedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 12),
                                    backgroundColor: Colors.green))),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                        onPressed: () {
                          Navigator.pop(context);
                          _showApplicantDialog(pendingList);
                        },
                        child: const Text("목록으로 돌아가기",
                            style: TextStyle(color: Colors.grey))),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  // 승인/거절 처리
  void _handleApplicant(String applicantId, bool isAccepted) async {
    final docRef = FirebaseFirestore.instance
        .collection('flash_meetups')
        .doc(widget.docId);
    if (isAccepted) {
      await docRef.update({
        'pendingMembers': FieldValue.arrayRemove([applicantId]),
        'members': FieldValue.arrayUnion([applicantId]),
        'current': FieldValue.increment(1),
        'currentMembers': FieldValue.increment(1),
      });
    } else {
      await docRef.update({
        'pendingMembers': FieldValue.arrayRemove([applicantId])
      });
    }
    if (mounted) Navigator.pop(context);
  }

  // 채팅방 이동
  void _goToChat(String title) {
    Navigator.push(
        context,
        MaterialPageRoute(
            builder: (context) => ChatScreen(
                collectionName: 'flash_meetups',
                docId: widget.docId,
                title: title)));
  }

  // 삭제
  void _deleteFlash() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("삭제하시겠습니까?"),
        content: const Text("삭제하면 되돌릴 수 없습니다."),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context), child: const Text("취소")),
          TextButton(
              onPressed: () async {
                await FirebaseFirestore.instance
                    .collection('flash_meetups')
                    .doc(widget.docId)
                    .delete();
                if (mounted) {
                  Navigator.pop(context);
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context)
                      .showSnackBar(const SnackBar(content: Text('삭제되었습니다.')));
                }
              },
              child: const Text("삭제", style: TextStyle(color: Colors.red))),
        ],
      ),
    );
  }

  // 댓글
  void _addComment() async {
    if (_commentController.text.isEmpty) return;
    if (user == null) return;
    String nickname = user!.displayName ?? user!.email!.split('@')[0];
    try {
      await FirebaseFirestore.instance
          .collection('flash_meetups')
          .doc(widget.docId)
          .collection('comments')
          .add({
        'text': _commentController.text,
        'author': nickname,
        'userId': user!.uid,
        'created_at': Timestamp.now(),
      });
      _commentController.clear();
      FocusScope.of(context).unfocus();
    } catch (e) {/* 에러 처리 */}
  }

  void _deleteComment(String commentId) {
    FirebaseFirestore.instance
        .collection('flash_meetups')
        .doc(widget.docId)
        .collection('comments')
        .doc(commentId)
        .delete();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('flash_meetups')
          .doc(widget.docId)
          .snapshots(),
      builder: (context, snapshot) {
        // 1. 데이터 가져오기
        Map<String, dynamic> data = widget.data; // 기본값
        if (snapshot.hasData && snapshot.data!.exists) {
          data = snapshot.data!.data() as Map<String, dynamic>;
        }

        // 2. 변수 계산
        List<dynamic> members = data['members'] ?? [];
        List<dynamic> pendingMembers = data['pendingMembers'] ?? [];
        int current = data['currentMembers'] ?? data['current'] ?? 1;
        int max = data['maxMembers'] ?? data['max'] ?? 4;

        bool isAuthor = data['userId'] == user!.uid;
        bool isJoined = members.contains(user!.uid);
        bool isPending = pendingMembers.contains(user!.uid);
        bool isFull = current >= max;
        bool isApprovalRequired = data['isApprovalRequired'] ?? false;
        bool isGenderRatioPublic = data['isGenderRatioPublic'] ?? true;

        // 카테고리 처리
        List<dynamic> categoryList = [];
        if (data['categories'] != null && data['categories'] is List) {
          categoryList = data['categories'];
        } else {
          categoryList = [data['category'] ?? '기타'];
        }

        return Scaffold(
          backgroundColor: Colors.white,
          appBar: AppBar(
            title: const Text("모임 상세",
                style: TextStyle(fontWeight: FontWeight.bold)),
            actions: [
              if (isAuthor)
                PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'edit')
                      Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (context) => WriteScreen(
                                  // 🔥 [수정] 여기가 에러나던 부분입니다. isFlash: true 추가!
                                  isFlash: true,
                                  docId: widget.docId,
                                  initialData: data)));
                    else if (value == 'delete') _deleteFlash();
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(value: 'edit', child: Text("수정하기")),
                    const PopupMenuItem(
                        value: 'delete',
                        child:
                            Text("삭제하기", style: TextStyle(color: Colors.red)))
                  ],
                ),
            ],
          ),
          body: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 카테고리 & 승인제 칩
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          ...categoryList.map((cat) => Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                  color: Colors.deepOrange.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8)),
                              child: Text(cat.toString(),
                                  style: const TextStyle(
                                      color: Colors.deepOrange,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12)))),
                          if (isApprovalRequired)
                            Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                    border:
                                        Border.all(color: Colors.deepOrange),
                                    borderRadius: BorderRadius.circular(8)),
                                child: const Text("승인제",
                                    style: TextStyle(
                                        color: Colors.deepOrange,
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold))),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(data['title'] ?? '제목 없음',
                          style: const TextStyle(
                              fontSize: 24, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 12),
                      Row(children: [
                        const CircleAvatar(
                            radius: 16,
                            backgroundColor: Colors.grey,
                            child: Icon(Icons.person,
                                size: 20, color: Colors.white)),
                        const SizedBox(width: 8),
                        Text(data['author'] ?? '익명',
                            style: const TextStyle(fontWeight: FontWeight.bold))
                      ]),
                      const SizedBox(height: 24),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                            color: Colors.grey[50],
                            borderRadius: BorderRadius.circular(12)),
                        child: Column(children: [
                          _buildInfoRow(
                              Icons.calendar_today, "일시", data['time'] ?? '미정'),
                          const SizedBox(height: 12),
                          _buildInfoRow(Icons.location_on, "장소",
                              data['location'] ?? '미정'),
                          const SizedBox(height: 12),
                          _buildInfoRow(Icons.people, "인원", "$current / $max명")
                        ]),
                      ),

                      const SizedBox(height: 20),
                      _buildGenderRatio(members, isGenderRatioPublic),

                      const SizedBox(height: 24),
                      Text(data['content'] ?? '내용 없음',
                          style: const TextStyle(fontSize: 16, height: 1.6)),

                      // 방장 알림
                      if (isAuthor &&
                          isApprovalRequired &&
                          pendingMembers.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                                color: Colors.deepOrange.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(12)),
                            child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                      "📢 ${pendingMembers.length}명의 가입 신청이 있습니다!",
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: Colors.deepOrange)),
                                  TextButton(
                                      onPressed: () =>
                                          _showApplicantDialog(pendingMembers),
                                      child: const Text("확인하기"))
                                ])),
                      ],

                      const SizedBox(height: 40),

                      // 버튼 분기
                      if (isJoined)
                        Row(children: [
                          Expanded(
                              child: SizedBox(
                                  height: 50,
                                  child: ElevatedButton.icon(
                                      onPressed: () =>
                                          _goToChat(data['title'] ?? '채팅방'),
                                      icon: const Icon(Icons.chat,
                                          color: Colors.white),
                                      label: const Text("대화방 입장",
                                          style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 16,
                                              fontWeight: FontWeight.bold)),
                                      style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.green,
                                          shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(
                                                      12)))))),
                          if (!isAuthor) ...[
                            const SizedBox(width: 12),
                            SizedBox(
                                height: 50,
                                child: OutlinedButton(
                                    onPressed: () => _leaveFlash(
                                        isAuthor, isJoined, isPending),
                                    style: OutlinedButton.styleFrom(
                                        side:
                                            const BorderSide(color: Colors.red),
                                        shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(12))),
                                    child: const Text("나가기",
                                        style: TextStyle(
                                            color: Colors.red,
                                            fontWeight: FontWeight.bold))))
                          ]
                        ])
                      else if (isPending)
                        SizedBox(
                            width: double.infinity,
                            height: 50,
                            child: OutlinedButton(
                                onPressed: () =>
                                    _leaveFlash(isAuthor, isJoined, isPending),
                                style: OutlinedButton.styleFrom(
                                    side: const BorderSide(color: Colors.grey),
                                    shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(12))),
                                child: const Text("승인 대기중 (신청 취소)",
                                    style: TextStyle(
                                        color: Colors.grey,
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold))))
                      else
                        SizedBox(
                            width: double.infinity,
                            height: 50,
                            child: ElevatedButton.icon(
                                onPressed: (_isLoading || isFull)
                                    ? null
                                    : () => _joinFlash(
                                        isApprovalRequired, isFull, isPending),
                                icon: isFull
                                    ? const Icon(Icons.lock,
                                        color: Colors.white)
                                    : const Icon(Icons.check,
                                        color: Colors.white),
                                label:
                                    Text(isFull ? "마감되었습니다" : (isApprovalRequired ? "참여 신청하기" : "참여하고 대화하기"),
                                        style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold)),
                                style: ElevatedButton.styleFrom(
                                    backgroundColor: isFull
                                        ? Colors.grey
                                        : Colors.deepOrange,
                                    shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(12))))),

                      const SizedBox(height: 40), const Divider(thickness: 1),
                      const SizedBox(height: 20),
                      const Text("댓글 Q&A",
                          style: TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 18)),
                      const SizedBox(height: 10),

                      // 댓글 리스트
                      StreamBuilder<QuerySnapshot>(
                        stream: FirebaseFirestore.instance
                            .collection('flash_meetups')
                            .doc(widget.docId)
                            .collection('comments')
                            .orderBy('created_at', descending: false)
                            .snapshots(),
                        builder: (context, snapshot) {
                          if (!snapshot.hasData)
                            return const Center(
                                child: CircularProgressIndicator());
                          final comments = snapshot.data!.docs;
                          if (comments.isEmpty)
                            return const Padding(
                                padding: EdgeInsets.all(20.0),
                                child: Center(
                                    child: Text("댓글이 없습니다.",
                                        style: TextStyle(color: Colors.grey))));
                          return ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: comments.length,
                            separatorBuilder: (c, i) =>
                                const SizedBox(height: 16),
                            itemBuilder: (context, index) {
                              final cData = comments[index].data()
                                  as Map<String, dynamic>;
                              final bool isMyComment =
                                  user != null && cData['userId'] == user!.uid;
                              return Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    CircleAvatar(
                                        radius: 14,
                                        backgroundColor: Colors.grey[300],
                                        child: Text(
                                            (cData['author'] as String)
                                                    .isNotEmpty
                                                ? cData['author'][0]
                                                : '?',
                                            style: const TextStyle(
                                                fontSize: 12,
                                                color: Colors.white))),
                                    const SizedBox(width: 10),
                                    Expanded(
                                        child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                          Row(children: [
                                            Text(cData['author'],
                                                style: const TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 13)),
                                            const SizedBox(width: 6),
                                            Text("·",
                                                style: TextStyle(
                                                    color: Colors.grey[400])),
                                            if (isMyComment)
                                              GestureDetector(
                                                  onTap: () => _deleteComment(
                                                      comments[index].id),
                                                  child: const Padding(
                                                      padding: EdgeInsets.only(
                                                          left: 4),
                                                      child: Icon(Icons.close,
                                                          size: 14,
                                                          color: Colors.grey)))
                                          ]),
                                          const SizedBox(height: 4),
                                          Text(cData['text'],
                                              style:
                                                  const TextStyle(fontSize: 15))
                                        ]))
                                  ]);
                            },
                          );
                        },
                      ),
                      const SizedBox(height: 80),
                    ],
                  ),
                ),
              ),
              Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                      color: Colors.white,
                      border:
                          Border(top: BorderSide(color: Colors.grey[200]!))),
                  child: SafeArea(
                      child: Row(children: [
                    Expanded(
                        child: TextField(
                            controller: _commentController,
                            decoration: InputDecoration(
                                hintText: "댓글 입력...",
                                filled: true,
                                fillColor: Colors.grey[100],
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 10),
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(24),
                                    borderSide: BorderSide.none)))),
                    const SizedBox(width: 8),
                    CircleAvatar(
                        backgroundColor: Colors.deepOrange,
                        child: IconButton(
                            icon: const Icon(Icons.send,
                                color: Colors.white, size: 20),
                            onPressed: _addComment))
                  ]))),
            ],
          ),
        );
      },
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Row(children: [
      Icon(icon, size: 20, color: Colors.grey[500]),
      const SizedBox(width: 8),
      Text(label,
          style:
              TextStyle(color: Colors.grey[600], fontWeight: FontWeight.bold)),
      const SizedBox(width: 16),
      Expanded(
          child:
              Text(value, style: const TextStyle(fontWeight: FontWeight.w500)))
    ]);
  }
}

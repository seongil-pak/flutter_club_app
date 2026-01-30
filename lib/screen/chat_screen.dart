import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_club_app/service/report_service.dart';

class ChatScreen extends StatefulWidget {
  final String collectionName; // 'clubs' 또는 'flash_meetups'
  final String docId;
  final String title;

  const ChatScreen({
    super.key,
    required this.collectionName,
    required this.docId,
    required this.title,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _controller = TextEditingController();
  final user = FirebaseAuth.instance.currentUser;
  bool _isImageUploading = false;
  bool _isAuthor = false; // 🔥 내가 방장인지 여부

  @override
  void initState() {
    super.initState();
    _checkAuthority();
  }

  // 👮‍♂️ 방장 권한 확인 (UI 제어용)
  void _checkAuthority() async {
    if (user == null) return;
    try {
      final doc = await FirebaseFirestore.instance
          .collection(widget.collectionName)
          .doc(widget.docId)
          .get();
      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>;
        // flash_meetups는 userId, clubs는 leaderId를 주로 쓰지만 둘 다 체크
        final String ownerId = data['leaderId'] ?? data['userId'] ?? '';
        if (mounted) {
          setState(() {
            _isAuthor = (ownerId == user!.uid);
          });
        }
      }
    } catch (e) {
      print("권한 확인 실패: $e");
    }
  }

  // 💰 [그대로 유지] 호주 달러(AUD) 회비 계산기
  void _showCalcDialog() {
    final amountController = TextEditingController();
    final peopleController = TextEditingController();
    String resultText = "금액과 인원을 입력하세요";

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            void calculate() {
              if (amountController.text.isEmpty ||
                  peopleController.text.isEmpty) return;
              try {
                double amount =
                    double.parse(amountController.text.replaceAll(',', ''));
                int people = int.parse(peopleController.text);
                if (people > 0) {
                  double result = amount / people;
                  setState(() {
                    resultText = "인당 \$${result.toStringAsFixed(2)}";
                  });
                }
              } catch (e) {}
            }

            return AlertDialog(
              title: const Row(children: [
                Icon(Icons.calculate, color: Colors.deepOrange),
                SizedBox(width: 8),
                Text("Bill Splitter (N빵)",
                    style: TextStyle(fontWeight: FontWeight.bold))
              ]),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                      controller: amountController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                          labelText: "Total Amount (AUD)",
                          prefixText: "\$ ",
                          hintText: "0.00"),
                      onChanged: (_) => calculate()),
                  const SizedBox(height: 10),
                  TextField(
                      controller: peopleController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                          labelText: "People", suffixText: "명"),
                      onChanged: (_) => calculate()),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(15),
                    width: double.infinity,
                    decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(10)),
                    child: Text(resultText,
                        style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: Colors.deepOrange),
                        textAlign: TextAlign.center),
                  ),
                ],
              ),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text("Close",
                        style: TextStyle(color: Colors.grey))),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.deepOrange,
                      foregroundColor: Colors.white),
                  onPressed: () {
                    if (resultText.contains("\$")) {
                      double total =
                          double.tryParse(amountController.text) ?? 0;
                      _uploadMessageToDB(
                          text:
                              "💰 Bill Split (N빵)\n\nTotal: \$${total.toStringAsFixed(2)}\nPeople: ${peopleController.text}\n----------------\n👉 $resultText !");
                      Navigator.pop(context);
                    }
                  },
                  child: const Text("Share to Chat"),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // 📨 메시지 전송
  void _sendMessage() async {
    if (_controller.text.trim().isEmpty) return;
    final String message = _controller.text;
    _controller.clear();
    await _uploadMessageToDB(text: message);
  }

  // 📸 사진 전송
  Future<void> _sendImage() async {
    final picker = ImagePicker();
    final XFile? image =
        await picker.pickImage(source: ImageSource.gallery, imageQuality: 70);

    if (image != null) {
      setState(() => _isImageUploading = true);
      try {
        File file = File(image.path);
        String fileName =
            "${DateTime.now().millisecondsSinceEpoch}_${user!.uid}.jpg";
        Reference ref =
            FirebaseStorage.instance.ref().child('chat_images/$fileName');
        await ref.putFile(file);
        String imageUrl = await ref.getDownloadURL();
        await _uploadMessageToDB(imageUrl: imageUrl);
      } catch (e) {
        if (mounted)
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text("사진 전송 실패")));
      } finally {
        if (mounted) setState(() => _isImageUploading = false);
      }
    }
  }

  // DB 업로드 (채팅 메시지용)
  Future<void> _uploadMessageToDB({String? text, String? imageUrl}) async {
    if (user == null) return;
    String nickname = user!.displayName ?? user!.email!.split('@')[0];
    String? photoUrl = user!.photoURL;

    // 1. 메시지 저장 (chats_data 컬렉션 사용)
    await FirebaseFirestore.instance
        .collection('chats_data')
        .doc(widget.docId)
        .collection('messages')
        .add({
      'text': text ?? '',
      'imageUrl': imageUrl ?? '',
      'senderId': user!.uid,
      'senderName': nickname,
      'senderPhotoUrl': photoUrl ?? '',
      'timestamp': FieldValue.serverTimestamp(), // 서버 시간 사용 권장
    });

    // 2. 채팅방의 '최근 메시지 시간' 업데이트 (리스트 정렬용, 선택사항)
    await FirebaseFirestore.instance
        .collection(widget.collectionName)
        .doc(widget.docId)
        .update({
      'lastMessage': text ?? '사진',
      'lastMessageTime': FieldValue.serverTimestamp(),
    });
  }

  // 👢 [강퇴 기능] - 서버 알림 연동됨
  void _kickUser(String targetUserId, String targetUserName) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("$targetUserName 님을 강퇴하시겠습니까?"),
        content: const Text("강퇴된 멤버는 목록에서 삭제되며,\n자동으로 강퇴 알림이 전송됩니다."),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context), child: const Text("취소")),
          TextButton(
            onPressed: () async {
              Navigator.pop(context); // 다이얼로그 닫기
              Navigator.pop(context); // 드로어 닫기
              try {
                // 🔥 [핵심] DB 업데이트 -> Cloud Functions가 감지해서 알림 발송!
                await FirebaseFirestore.instance
                    .collection(widget.collectionName)
                    .doc(widget.docId)
                    .update({
                  'members': FieldValue.arrayRemove([targetUserId]), // 멤버 삭제
                  'memberCount': FieldValue.increment(-1), // 동호회용 카운트
                  'currentMembers': FieldValue.increment(-1), // 번개용 카운트
                  'current': FieldValue.increment(-1), // 번개용 (구버전 호환)
                });

                // 채팅방에 강퇴 메시지 남기기
                await _uploadMessageToDB(
                    text: "🚨 $targetUserName 님이 운영진에 의해 퇴장되었습니다.");

                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("강퇴 처리가 완료되었습니다.")));
                }
              } catch (e) {
                if (mounted)
                  ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("오류가 발생했습니다.")));
              }
            },
            child: const Text("강퇴",
                style:
                    TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  // 📢 [공지 등록] - 서버 알림 연동됨
  void _updateNotice(String currentNotice) {
    final noticeController = TextEditingController(text: currentNotice);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("📢 공지 등록"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text("공지사항을 등록하면\n모든 멤버에게 푸시 알림이 전송됩니다.",
                style: TextStyle(fontSize: 13, color: Colors.grey)),
            const SizedBox(height: 10),
            TextField(
              controller: noticeController,
              decoration: const InputDecoration(
                hintText: "예: 내일 모임 장소가 변경되었습니다.",
                border: OutlineInputBorder(),
              ),
              maxLines: 3,
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context), child: const Text("취소")),
          TextButton(
              onPressed: () async {
                if (noticeController.text.trim().isNotEmpty) {
                  // 🔥 [핵심] DB 업데이트 -> Cloud Functions가 감지해서 알림 발송!
                  await FirebaseFirestore.instance
                      .collection(widget.collectionName)
                      .doc(widget.docId)
                      .update({'notice': noticeController.text});

                  if (mounted) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text("공지가 등록되고 알림이 전송됩니다.")));
                  }
                }
              },
              child:
                  const Text("등록", style: TextStyle(color: Colors.deepOrange))),
        ],
      ),
    );
  }

  // ... (프로필, 신고, 차단, 날짜 포맷 함수들은 기존과 동일하게 유지)
  void _showUserProfile(String userId) {
    /* 기존 코드 유지 */
    if (userId == user!.uid) return;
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

                final bool isGenderPublic = data['isGenderPublic'] ?? true;
                final bool isAgePublic = data['isAgePublic'] ?? true;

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
                        backgroundImage: (data['photoUrl'] != null)
                            ? NetworkImage(data['photoUrl'])
                            : null,
                        child: data['photoUrl'] == null
                            ? const Icon(Icons.person,
                                size: 50, color: Colors.grey)
                            : null),
                    const SizedBox(height: 16),
                    Text(data['nickname'] ?? '알 수 없음',
                        style: const TextStyle(
                            fontSize: 22, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (isGenderPublic && data['gender'] != null)
                          Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                  color: Colors.blue.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(20)),
                              child: Text(data['gender'],
                                  style: const TextStyle(
                                      color: Colors.blue,
                                      fontWeight: FontWeight.bold))),
                        if (isGenderPublic &&
                            data['gender'] != null &&
                            isAgePublic &&
                            data['age'] != null)
                          const SizedBox(width: 8),
                        if (isAgePublic &&
                            data['age'] != null &&
                            data['age'] != 0)
                          Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                  color: Colors.orange.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(20)),
                              child: Text("${data['age']}세",
                                  style: const TextStyle(
                                      color: Colors.orange,
                                      fontWeight: FontWeight.bold))),
                      ],
                    ),
                    const SizedBox(height: 30),
                    const Divider(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        TextButton.icon(
                            onPressed: () {
                              Navigator.pop(context);
                              _showReportDialog(userId, isUserReport: true);
                            },
                            icon: const Icon(Icons.flag_outlined,
                                color: Colors.redAccent),
                            label: const Text("신고하기",
                                style: TextStyle(color: Colors.redAccent))),
                        Container(
                            width: 1, height: 20, color: Colors.grey[300]),
                        TextButton.icon(
                            onPressed: () {
                              Navigator.pop(context);
                              _showBlockUserDialog(userId);
                            },
                            icon: const Icon(Icons.block, color: Colors.grey),
                            label: const Text("차단하기",
                                style: TextStyle(color: Colors.grey))),
                      ],
                    )
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  void _showReportDialog(String targetId, {bool isUserReport = false}) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("신고하기"),
        content: const Text("신고하시겠습니까?"),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context), child: const Text("취소")),
          TextButton(
            onPressed: () async {
              await ReportService().reportContent(
                  targetUserId: targetId,
                  contentId: widget.docId,
                  reason: "신고");
              if (mounted) {
                Navigator.pop(context);
                ScaffoldMessenger.of(context)
                    .showSnackBar(const SnackBar(content: Text("접수되었습니다.")));
              }
            },
            child: const Text("신고", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _showBlockUserDialog(String userId) {
    showDialog(
        context: context,
        builder: (context) => AlertDialog(
                title: const Text("차단"),
                content: const Text("차단하시겠습니까?"),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text("취소")),
                  TextButton(
                      onPressed: () async {
                        await ReportService().blockUser(userId);
                        if (mounted) {
                          Navigator.pop(context);
                          setState(() {});
                        }
                      },
                      child:
                          const Text("차단", style: TextStyle(color: Colors.red)))
                ]));
  }

  void _showBlockRoomDialog() {
    showDialog(
        context: context,
        builder: (context) => AlertDialog(
                title: const Text("차단"),
                content: const Text("방을 차단하시겠습니까?"),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text("취소")),
                  TextButton(
                      onPressed: () async {
                        await ReportService().blockUser(widget.docId);
                        if (mounted) {
                          Navigator.pop(context);
                          Navigator.pop(context);
                        }
                      },
                      child:
                          const Text("차단", style: TextStyle(color: Colors.red)))
                ]));
  }

  String _formatDate(DateTime date) =>
      "${date.year}년 ${date.month}월 ${date.day}일";
  bool _isDifferentDate(Timestamp? t1, Timestamp t2) {
    if (t1 == null) return true;
    DateTime d1 = t1.toDate();
    DateTime d2 = t2.toDate();
    return d1.year != d2.year || d1.month != d2.month || d1.day != d2.day;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),

      // 🔥 [우측 서랍] 참여자 목록 & 강퇴 (방장 권한 적용됨)
      endDrawer: Drawer(
        backgroundColor: Colors.white,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
                padding: const EdgeInsets.only(top: 60, bottom: 20, left: 20),
                color: Colors.deepOrange,
                child: const Text("참여자 목록",
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.white))),
            Expanded(
              child: StreamBuilder<DocumentSnapshot>(
                stream: FirebaseFirestore.instance
                    .collection(widget.collectionName)
                    .doc(widget.docId)
                    .snapshots(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData)
                    return const Center(
                        child: CircularProgressIndicator(
                            color: Colors.deepOrange));
                  final roomData =
                      snapshot.data!.data() as Map<String, dynamic>;
                  final List<dynamic> memberIds = roomData['members'] ?? [];

                  // 여기서 다시 한번 체크 (실시간성)
                  final String ownerId =
                      roomData['leaderId'] ?? roomData['userId'] ?? '';
                  final bool amIOwner = user!.uid == ownerId;

                  return ListView.separated(
                    padding: EdgeInsets.zero,
                    itemCount: memberIds.length,
                    separatorBuilder: (c, i) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final String memberId = memberIds[index];
                      return FutureBuilder<DocumentSnapshot>(
                        future: FirebaseFirestore.instance
                            .collection('users')
                            .doc(memberId)
                            .get(),
                        builder: (context, userSnap) {
                          if (!userSnap.hasData) return const SizedBox();
                          final userData =
                              userSnap.data!.data() as Map<String, dynamic>?;
                          final String name = userData?['nickname'] ?? '알 수 없음';
                          final String? photo = userData?['photoUrl'];
                          final bool isOwner = memberId == ownerId;
                          final bool isMe = memberId == user!.uid;

                          return ListTile(
                            leading: Stack(children: [
                              CircleAvatar(
                                  backgroundColor: Colors.grey[200],
                                  backgroundImage: (photo != null)
                                      ? NetworkImage(photo)
                                      : null,
                                  child: (photo == null)
                                      ? const Icon(Icons.person,
                                          color: Colors.grey)
                                      : null),
                              if (isOwner)
                                const Positioned(
                                    bottom: 0,
                                    right: 0,
                                    child: Icon(Icons.stars,
                                        color: Colors.amber, size: 16))
                            ]),
                            title: Text(name + (isMe ? " (나)" : ""),
                                style: TextStyle(
                                    fontWeight: isMe
                                        ? FontWeight.bold
                                        : FontWeight.normal)),
                            // 🔥 [핵심] 방장이고, 내가 아니면 '강퇴' 버튼 표시
                            trailing: (amIOwner && !isMe)
                                ? IconButton(
                                    icon: const Icon(
                                        Icons.remove_circle_outline,
                                        color: Colors.red),
                                    onPressed: () => _kickUser(memberId, name))
                                : null,
                            onTap: () => _showUserProfile(memberId),
                          );
                        },
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),

      appBar: AppBar(
        title: Text(widget.title,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
        scrolledUnderElevation: 0,
        bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Container(color: Colors.grey[200], height: 1)),
        actions: [
          // 💰 회비 계산기
          IconButton(
              icon: const Icon(Icons.calculate_outlined,
                  color: Colors.deepOrange),
              onPressed: _showCalcDialog),

          // 🍔 메뉴 (공지 등록 메뉴 추가됨)
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, color: Colors.black87),
            onSelected: (String value) {
              if (value == 'notice' && _isAuthor) _updateNotice(''); // 방장만 가능
              if (value == 'report') _showReportDialog(widget.docId);
              if (value == 'block') _showBlockRoomDialog();
            },
            itemBuilder: (BuildContext context) => [
              // 🔥 [추가] 방장일 때만 보이는 '공지 등록' 메뉴
              if (_isAuthor)
                const PopupMenuItem(
                    value: 'notice',
                    child: Row(children: [
                      Icon(Icons.campaign, color: Colors.deepOrange, size: 20),
                      SizedBox(width: 8),
                      Text('공지 등록')
                    ])),
              const PopupMenuItem(value: 'report', child: Text('채팅방 신고')),
              const PopupMenuItem(value: 'block', child: Text('채팅방 차단'))
            ],
          ),

          // 우측 서랍 열기
          Builder(
              builder: (context) => IconButton(
                  icon: const Icon(Icons.menu, color: Colors.black87),
                  onPressed: () => Scaffold.of(context).openEndDrawer())),
        ],
      ),

      body: Column(
        children: [
          // 📢 공지바 (데이터가 있으면 표시)
          StreamBuilder<DocumentSnapshot>(
            stream: FirebaseFirestore.instance
                .collection(widget.collectionName)
                .doc(widget.docId)
                .snapshots(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const SizedBox();
              final data = snapshot.data!.data() as Map<String, dynamic>?;
              final String notice = data?['notice'] ?? '';

              // 공지도 없고 방장도 아니면 숨김
              if (notice.isEmpty && !_isAuthor) return const SizedBox();

              return Container(
                width: double.infinity,
                decoration: BoxDecoration(color: Colors.white, boxShadow: [
                  BoxShadow(
                      color: Colors.black.withOpacity(0.03),
                      blurRadius: 4,
                      offset: const Offset(0, 2))
                ]),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    const Icon(Icons.campaign_rounded,
                        color: Colors.deepOrange, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                        child: Text(notice.isEmpty ? "터치하여 공지를 등록하세요" : notice,
                            style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: Colors.grey[800],
                                fontSize: 14))),
                    // 방장이면 수정 버튼 표시
                    if (_isAuthor)
                      GestureDetector(
                          onTap: () => _updateNotice(notice),
                          child: const Text("수정",
                              style:
                                  TextStyle(fontSize: 12, color: Colors.grey))),
                  ],
                ),
              );
            },
          ),

          // 채팅 리스트
          Expanded(
            child: FutureBuilder<List<String>>(
              future: ReportService().getBlockedUsers(),
              builder: (context, blockedSnapshot) {
                final blockedUsers = blockedSnapshot.data ?? [];
                return StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('chats_data')
                      .doc(widget.docId)
                      .collection('messages')
                      .orderBy('timestamp', descending: true)
                      .snapshots(),
                  builder: (context, snapshot) {
                    if (!snapshot.hasData)
                      return const Center(
                          child: CircularProgressIndicator(
                              color: Colors.deepOrange));
                    final docs = snapshot.data!.docs;

                    return ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 20),
                      itemCount: docs.length,
                      itemBuilder: (context, index) {
                        final data = docs[index].data() as Map<String, dynamic>;
                        final String senderId = data['senderId'];
                        if (blockedUsers.contains(senderId))
                          return const SizedBox.shrink();

                        final bool isMe = senderId == user!.uid;
                        final String? imageUrl = data['imageUrl'];
                        final Timestamp timestamp =
                            data['timestamp'] ?? Timestamp.now();

                        bool showDate = false;
                        if (index == docs.length - 1) {
                          showDate = true;
                        } else {
                          final prevData =
                              docs[index + 1].data() as Map<String, dynamic>;
                          showDate = _isDifferentDate(
                              prevData['timestamp'] as Timestamp?, timestamp);
                        }

                        return Column(
                          children: [
                            if (showDate)
                              Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 20),
                                  child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 14, vertical: 6),
                                      decoration: BoxDecoration(
                                          color: Colors.grey[300],
                                          borderRadius:
                                              BorderRadius.circular(20)),
                                      child: Text(
                                          _formatDate(timestamp.toDate()),
                                          style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold)))),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Row(
                                mainAxisAlignment: isMe
                                    ? MainAxisAlignment.end
                                    : MainAxisAlignment.start,
                                children: [
                                  if (!isMe) ...[
                                    GestureDetector(
                                      onTap: () => _showUserProfile(senderId),
                                      child: CircleAvatar(
                                          radius: 18,
                                          backgroundColor: Colors.grey[200],
                                          backgroundImage:
                                              (data['senderPhotoUrl'] != null &&
                                                      data['senderPhotoUrl'] !=
                                                          '')
                                                  ? NetworkImage(
                                                      data['senderPhotoUrl'])
                                                  : null),
                                    ),
                                    const SizedBox(width: 10),
                                  ],
                                  Column(
                                    crossAxisAlignment: isMe
                                        ? CrossAxisAlignment.end
                                        : CrossAxisAlignment.start,
                                    children: [
                                      if (!isMe)
                                        Text(data['senderName'],
                                            style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.grey[600])),
                                      const SizedBox(height: 4),
                                      imageUrl != null && imageUrl.isNotEmpty
                                          ? GestureDetector(
                                              onTap: () => showDialog(
                                                  context: context,
                                                  builder: (c) => Dialog(
                                                      child: Image.network(
                                                          imageUrl))),
                                              child: ClipRRect(
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                  child: Image.network(imageUrl,
                                                      width: 200,
                                                      fit: BoxFit.cover)),
                                            )
                                          : Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 16,
                                                      vertical: 12),
                                              decoration: BoxDecoration(
                                                  color: isMe
                                                      ? Colors.deepOrange
                                                      : Colors.white,
                                                  borderRadius:
                                                      BorderRadius.circular(16),
                                                  boxShadow: [
                                                    if (!isMe)
                                                      BoxShadow(
                                                          color: Colors.black
                                                              .withOpacity(
                                                                  0.05),
                                                          blurRadius: 4,
                                                          offset: const Offset(
                                                              0, 2))
                                                  ]),
                                              child: ConstrainedBox(
                                                  constraints: BoxConstraints(
                                                      maxWidth:
                                                          MediaQuery.of(context)
                                                                  .size
                                                                  .width *
                                                              0.7),
                                                  child: Text(data['text'],
                                                      style: TextStyle(
                                                          fontSize: 15,
                                                          color: isMe
                                                              ? Colors.white
                                                              : Colors
                                                                  .black87))),
                                            ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),

          // 입력창
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            color: Colors.white,
            child: SafeArea(
              child: Column(
                children: [
                  if (_isImageUploading)
                    const LinearProgressIndicator(color: Colors.deepOrange),
                  Row(children: [
                    IconButton(
                        icon: const Icon(Icons.add_photo_alternate_outlined,
                            color: Colors.grey),
                        onPressed: _isImageUploading ? null : _sendImage),
                    Expanded(
                        child: Container(
                            decoration: BoxDecoration(
                                color: Colors.grey[100],
                                borderRadius: BorderRadius.circular(24)),
                            child: TextField(
                                controller: _controller,
                                decoration: const InputDecoration(
                                    hintText: "메시지 입력...",
                                    border: InputBorder.none,
                                    contentPadding: EdgeInsets.symmetric(
                                        horizontal: 16, vertical: 10))))),
                    IconButton(
                        icon: const Icon(Icons.send_rounded,
                            color: Colors.deepOrange),
                        onPressed: _sendMessage),
                  ]),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

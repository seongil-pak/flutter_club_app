import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_club_app/screen/chat_screen.dart';
import 'package:flutter_club_app/service/report_service.dart';
import 'package:flutter_club_app/screen/write_screen.dart'; // WriteScreen 경로 확인

class ClubDetailScreen extends StatefulWidget {
  final String docId;
  final Map<String, dynamic> data;

  const ClubDetailScreen({
    super.key,
    required this.docId,
    required this.data,
  });

  @override
  State<ClubDetailScreen> createState() => _ClubDetailScreenState();
}

class _ClubDetailScreenState extends State<ClubDetailScreen> {
  final user = FirebaseAuth.instance.currentUser;
  bool _isLoading = false;

  // 👑 가입 로직 (기존과 동일)
  Future<void> _joinClub(bool isApprovalRequired, bool isPending) async {
    if (user == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('로그인이 필요합니다.')));
      return;
    }
    setState(() => _isLoading = true);

    try {
      final docRef =
          FirebaseFirestore.instance.collection('clubs').doc(widget.docId);

      if (isApprovalRequired) {
        if (!isPending) {
          await docRef.update({
            'pendingMembers': FieldValue.arrayUnion([user!.uid])
          });
          if (mounted)
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                content: Text('가입 신청이 완료되었습니다. 운영진 승인을 기다려주세요.')));
        }
      } else {
        await docRef.update({
          'memberCount': FieldValue.increment(1),
          'members': FieldValue.arrayUnion([user!.uid]),
        });
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('동호회에 가입되었습니다!')));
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

  // 🚪 탈퇴 로직 (기존과 동일)
  Future<void> _leaveClub(bool isJoined, bool isPending, bool isAuthor) async {
    if (isAuthor) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('운영자는 탈퇴할 수 없습니다.')));
      return;
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isPending ? "신청을 취소하시겠습니까?" : "탈퇴하시겠습니까?"),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context), child: const Text("취소")),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              try {
                final docRef = FirebaseFirestore.instance
                    .collection('clubs')
                    .doc(widget.docId);
                if (isJoined) {
                  await docRef.update({
                    'memberCount': FieldValue.increment(-1),
                    'members': FieldValue.arrayRemove([user!.uid]),
                  });
                } else if (isPending) {
                  await docRef.update({
                    'pendingMembers': FieldValue.arrayRemove([user!.uid]),
                  });
                }
                if (mounted)
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text(isPending ? '신청이 취소되었습니다.' : '탈퇴되었습니다.')));
              } catch (e) {/* 에러 무시 */}
            },
            child: Text(isPending ? "취소" : "탈퇴",
                style: const TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  // 채팅 이동
  void _goToChat(String title) {
    Navigator.push(
        context,
        MaterialPageRoute(
            builder: (context) => ChatScreen(
                collectionName: 'clubs', docId: widget.docId, title: title)));
  }

  // 기타 다이얼로그 로직들 (기존 유지 - 생략 가능하지만 안전하게 포함)
  void _deleteClub() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("삭제하시겠습니까?"),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context), child: const Text("취소")),
          TextButton(
              onPressed: () async {
                await FirebaseFirestore.instance
                    .collection('clubs')
                    .doc(widget.docId)
                    .delete();
                if (mounted) {
                  Navigator.pop(context);
                  Navigator.pop(context);
                }
              },
              child: const Text("삭제", style: TextStyle(color: Colors.red))),
        ],
      ),
    );
  }

  // 메뉴 (수정/신고)
  void _showMenu(Map<String, dynamic> data) {
    final String leaderId = data['leaderId'] ?? data['userId'] ?? '';
    final bool isMyClub = leaderId == user!.uid;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 20),
              if (isMyClub) ...[
                ListTile(
                  leading: const Icon(Icons.edit, color: Colors.blueAccent),
                  title: const Text("수정하기"),
                  onTap: () {
                    Navigator.pop(context);
                    // 🔥 [수정] WriteScreen으로 이동 (isFlash: false)
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) => WriteScreen(
                                isFlash: false,
                                docId: widget.docId,
                                initialData: data)));
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.delete, color: Colors.redAccent),
                  title: const Text("삭제하기"),
                  onTap: () {
                    Navigator.pop(context);
                    _deleteClub();
                  },
                ),
              ] else ...[
                ListTile(
                  leading: const Icon(Icons.report_problem_rounded,
                      color: Colors.redAccent),
                  title: const Text("신고하기"),
                  onTap: () {
                    Navigator.pop(context);
                    ReportService().reportContent(
                        targetUserId: leaderId,
                        contentId: widget.docId,
                        reason: "동호회 신고");
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.block, color: Colors.grey),
                  title: const Text("차단하기"),
                  onTap: () {
                    Navigator.pop(context);
                    ReportService().blockUser(leaderId);
                  },
                ),
              ],
              const SizedBox(height: 20),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('clubs')
          .doc(widget.docId)
          .snapshots(),
      builder: (context, snapshot) {
        Map<String, dynamic> data = widget.data;
        if (snapshot.hasData && snapshot.data!.exists) {
          data = snapshot.data!.data() as Map<String, dynamic>;
        }

        // 데이터 파싱
        final Color clubColor =
            Color(data['colorCode'] ?? Colors.blue.value); // 기본 파란색
        final String imageUrl = data['imageUrl'] ?? '';
        final List<dynamic> members = data['members'] ?? [];
        final List<dynamic> pendingMembers = data['pendingMembers'] ?? [];
        final bool isApprovalRequired = data['isApprovalRequired'] ?? false;

        // 🔥 [핵심] 인원수 계산 및 공개 여부 체크
        int currentCount = members.length; // 실제 배열 길이 사용 (정확도 UP)
        int maxCount = data['maxMembers'] ?? data['max'] ?? 20;
        bool isMemberCountPublic = data['isMemberCountPublic'] ?? true;

        final bool isAuthor = (data['leaderId'] ?? data['userId']) == user!.uid;
        final bool isJoined = members.contains(user!.uid);
        final bool isPending = pendingMembers.contains(user!.uid);
        final bool isFull = currentCount >= maxCount;

        // 멤버 수 보여줄지 말지 결정 (공개설정 켜짐 OR 내가 방장 OR 내가 멤버)
        bool showMemberCount = isMemberCountPublic || isAuthor || isJoined;

        return Scaffold(
          backgroundColor: Colors.white,
          appBar: AppBar(
            title: Text(data['title'] ?? '동호회 상세',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            backgroundColor: Colors.white,
            foregroundColor: Colors.black,
            elevation: 0,
            actions: [
              IconButton(
                  icon: const Icon(Icons.more_horiz),
                  onPressed: () => _showMenu(data)),
              const SizedBox(width: 8),
            ],
          ),
          body: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 이미지 영역
                      Container(
                          width: double.infinity,
                          height: 200,
                          decoration: BoxDecoration(
                              color: clubColor.withOpacity(0.2),
                              image: (imageUrl.isNotEmpty)
                                  ? DecorationImage(
                                      image: NetworkImage(imageUrl),
                                      fit: BoxFit.cover)
                                  : null),
                          child: (imageUrl.isEmpty)
                              ? Center(
                                  child: Icon(Icons.groups,
                                      size: 80, color: clubColor))
                              : null),

                      Padding(
                        padding: const EdgeInsets.all(20.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // 태그 (카테고리)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                  color: clubColor.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8)),
                              child: Text(data['category'] ?? '기타',
                                  style: TextStyle(
                                      color: clubColor,
                                      fontWeight: FontWeight.bold)),
                            ),
                            const SizedBox(height: 16),

                            // 제목 & 설명
                            Text(data['title'] ?? '이름 없음',
                                style: const TextStyle(
                                    fontSize: 26, fontWeight: FontWeight.w900)),
                            const SizedBox(height: 8),
                            Text(data['desc'] ?? '',
                                style: TextStyle(
                                    fontSize: 16, color: Colors.grey[600])),

                            const SizedBox(height: 24),

                            // 정보 박스
                            Container(
                                padding: const EdgeInsets.all(20),
                                decoration: BoxDecoration(
                                    color: Colors.grey[50],
                                    borderRadius: BorderRadius.circular(16),
                                    border:
                                        Border.all(color: Colors.grey[200]!)),
                                child: Column(children: [
                                  // 🔥 [수정] 인원수 표시
                                  Row(children: [
                                    Icon(Icons.people,
                                        size: 20, color: Colors.grey[500]),
                                    const SizedBox(width: 12),
                                    const Text("멤버",
                                        style: TextStyle(
                                            color: Colors.grey,
                                            fontWeight: FontWeight.bold)),
                                    const SizedBox(width: 16),
                                    Expanded(
                                        child: Row(
                                      children: [
                                        Text(
                                            showMemberCount
                                                ? "$currentCount / $maxCount 명"
                                                : "인원 비공개",
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 15)),
                                        if (!showMemberCount) ...[
                                          const SizedBox(width: 6),
                                          const Icon(Icons.lock,
                                              size: 14, color: Colors.grey)
                                        ]
                                      ],
                                    ))
                                  ]),
                                  const SizedBox(height: 16),
                                  _buildInfoRow(Icons.calendar_today, "일정",
                                      data['time'] ?? '협의'),
                                  const SizedBox(height: 16),
                                  _buildInfoRow(Icons.location_on, "장소",
                                      "${data['state']} ${data['location'] ?? ''}")
                                ])),

                            const SizedBox(height: 30),
                            const Text("동호회 소개",
                                style: TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 18)),
                            const SizedBox(height: 12),
                            Text(data['content'] ?? '소개글이 없습니다.',
                                style: const TextStyle(
                                    fontSize: 16,
                                    height: 1.6,
                                    color: Colors.black87)),
                            const SizedBox(height: 50),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // 하단 버튼
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border(top: BorderSide(color: Colors.grey[200]!))),
                child: SafeArea(
                  child: isJoined
                      ? Row(children: [
                          Expanded(
                              child: SizedBox(
                                  height: 50,
                                  child: ElevatedButton.icon(
                                      onPressed: () => _goToChat(data['title']),
                                      icon: const Icon(Icons.chat,
                                          color: Colors.white),
                                      label: const Text("채팅방 입장",
                                          style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 16,
                                              fontWeight: FontWeight.bold)),
                                      style: ElevatedButton.styleFrom(
                                          backgroundColor: clubColor,
                                          shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(
                                                      12)))))),
                          if (!isAuthor) ...[
                            const SizedBox(width: 12),
                            SizedBox(
                                height: 50,
                                child: OutlinedButton(
                                    onPressed: () => _leaveClub(
                                        isJoined, isPending, isAuthor),
                                    style: OutlinedButton.styleFrom(
                                        side:
                                            const BorderSide(color: Colors.red),
                                        shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(12))),
                                    child: const Text("탈퇴",
                                        style: TextStyle(
                                            color: Colors.red,
                                            fontWeight: FontWeight.bold))))
                          ]
                        ])
                      : SizedBox(
                          width: double.infinity,
                          height: 54,
                          child: ElevatedButton.icon(
                              onPressed: (isFull && !isPending)
                                  ? null
                                  : () =>
                                      _joinClub(isApprovalRequired, isPending),
                              style: ElevatedButton.styleFrom(
                                  backgroundColor: (isFull && !isPending)
                                      ? Colors.grey
                                      : clubColor,
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16))),
                              icon: isPending
                                  ? const Icon(Icons.timelapse,
                                      color: Colors.white)
                                  : const Icon(Icons.person_add,
                                      color: Colors.white),
                              label: Text(
                                  isPending
                                      ? "승인 대기중 (취소하려면 클릭)"
                                      : (isFull
                                          ? "모집 마감"
                                          : (isApprovalRequired
                                              ? "가입 신청하기"
                                              : "가입하고 채팅방 입장")),
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold)))),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Row(children: [
      Icon(icon, size: 20, color: Colors.grey[500]),
      const SizedBox(width: 12),
      Text(label,
          style:
              TextStyle(color: Colors.grey[600], fontWeight: FontWeight.bold)),
      const SizedBox(width: 16),
      Expanded(
          child: Text(value,
              style:
                  const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)))
    ]);
  }
}

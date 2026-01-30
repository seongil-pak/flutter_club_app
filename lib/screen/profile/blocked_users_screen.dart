import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_club_app/service/report_service.dart';

class BlockedUsersScreen extends StatefulWidget {
  const BlockedUsersScreen({super.key});

  @override
  State<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends State<BlockedUsersScreen> {
  final ReportService _reportService = ReportService();
  List<String> _blockedUserIds = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadBlockedUsers();
  }

  Future<void> _loadBlockedUsers() async {
    final ids = await _reportService.getBlockedUsers();
    if (mounted) {
      setState(() {
        _blockedUserIds = ids;
        _isLoading = false;
      });
    }
  }

  void _unblock(String userId) async {
    await _reportService.unblockUser(userId);
    await _loadBlockedUsers(); // 목록 새로고침
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text("차단이 해제되었습니다.")));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("차단 관리",
            style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Colors.deepOrange))
          : _blockedUserIds.isEmpty
              ? const Center(child: Text("차단한 사용자가 없습니다."))
              : ListView.builder(
                  itemCount: _blockedUserIds.length,
                  itemBuilder: (context, index) {
                    final userId = _blockedUserIds[index];
                    return FutureBuilder<DocumentSnapshot>(
                      future: FirebaseFirestore.instance
                          .collection('users')
                          .doc(userId)
                          .get(),
                      builder: (context, snapshot) {
                        if (!snapshot.hasData) return const SizedBox();
                        final data =
                            snapshot.data!.data() as Map<String, dynamic>?;
                        final String name = data?['nickname'] ?? '알 수 없는 사용자';
                        final String? photoUrl = data?['photoUrl'];

                        return ListTile(
                          leading: CircleAvatar(
                            backgroundImage: photoUrl != null
                                ? NetworkImage(photoUrl)
                                : null,
                            child: photoUrl == null
                                ? const Icon(Icons.person)
                                : null,
                          ),
                          title: Text(name),
                          trailing: TextButton(
                            onPressed: () => _unblock(userId),
                            child: const Text("해제",
                                style: TextStyle(color: Colors.blue)),
                          ),
                        );
                      },
                    );
                  },
                ),
    );
  }
}

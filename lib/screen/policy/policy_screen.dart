import 'package:flutter/material.dart';

class PolicyScreen extends StatelessWidget {
  final String title;

  const PolicyScreen({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Text(
          _getPolicyContent(title),
          style:
              const TextStyle(fontSize: 14, height: 1.6, color: Colors.black87),
        ),
      ),
    );
  }

  String _getPolicyContent(String title) {
    if (title == "이용약관") {
      return """
[Flash Club 이용약관]

제1조 (목적) 본 약관은 Flash Club(이하 "서비스")이 제공하는 모임 및 커뮤니티 서비스의 이용과 관련하여, 서비스와 회원 간의 권리, 의무 및 책임사항을 규정함을 목적으로 합니다.

제2조 (용어의 정의)

"회원"이란 앱에 접속하여 본 약관에 따라 가입하고 서비스를 이용하는 자를 말합니다.

"번개/동호회"란 회원이 오프라인/온라인 활동을 위해 개설하는 모임을 말합니다.

제3조 (회원의 의무)

회원은 타인의 정보를 도용하거나 허위 내용을 등록해서는 안 됩니다.

회원은 타인을 비방하거나 욕설, 음란물 등 미풍양속을 해치는 내용을 게시해서는 안 됩니다.

중요: 본 서비스는 오프라인 모임을 중개하는 플랫폼일 뿐이며, 모임 중 발생하는 사고, 분쟁, 손해에 대해서는 회원이 책임을 집니다.

제4조 (서비스 이용 제한)

부적절한 게시물(욕설, 비방, 사기, 성적 수치심 유발 등)을 올린 경우 사전 통보 없이 삭제될 수 있습니다.

타인에게 불쾌감을 주어 신고가 누적된 회원은 서비스 이용이 영구 정지(차단)될 수 있습니다.

제5조 (게시물의 저작권) 회원이 작성한 게시물의 저작권은 회원에게 있으며, 서비스는 이를 앱 내 노출 및 홍보 목적으로 이용할 수 있습니다.

제6조 (계약 해지) 회원은 언제든지 마이페이지의 '회원 탈퇴' 기능을 통해 이용 계약을 해지할 수 있으며, 탈퇴 시 회원의 개인정보는 즉시 파기됩니다. (단, 법령에 의해 보존해야 하는 경우 제외)

부칙 본 약관은 2026년 1월 26일부터 시행됩니다.
      """;
    } else {
      return """
[Flash Club 개인정보처리방침]

1. 수집하는 개인정보 항목 회사는 회원가입 및 원활한 서비스 제공을 위해 아래와 같은 개인정보를 수집합니다.

필수항목: 이메일 주소, 닉네임, 프로필 사진 (Google/Apple 소셜 로그인 정보)

선택항목: 성별, 나이, 거주 지역

자동수집: 기기 정보, 앱 이용 기록, 접속 로그

2. 개인정보의 수집 및 이용 목적

회원 식별 및 가입 의사 확인

번개/동호회 개설 및 참여 관리

불량 회원의 부정 이용 방지

알림(Push Notification) 전송

3. 개인정보의 보유 및 이용 기간 회원은 원칙적으로 회원 탈퇴 시까지 개인정보를 보유·이용합니다. 탈퇴 요청 시 해당 정보를 지체 없이 파기합니다.

4. 제3자 제공 회사는 이용자의 동의 없이 개인정보를 외부에 제공하지 않습니다. 단, 법령에 의한 경우나 수사 목적으로 법령에 정해진 절차에 따른 경우는 예외로 합니다.

5. 권한 설정 (앱 권한) 서비스 이용을 위해 다음 권한을 요청할 수 있습니다.

카메라/갤러리 (선택): 프로필 사진 등록, 채팅방 이미지 전송

알림 (선택): 모임 참여, 공지사항 알림 수신

6. 개인정보 파기 절차 회원 탈퇴 시 DB에 저장된 이용자의 모든 개인정보는 즉시 영구 삭제되어 복구할 수 없습니다.

7. 문의처 개인정보 관련 문의는 아래 이메일로 연락 바랍니다.

이메일: (qkrtjddlf215@gmail.com.com)
      """;
    }
  }
}

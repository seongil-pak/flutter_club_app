// 👇 [핵심 수정] 여기에 '/v1'을 꼭 붙여야 에러가 안 납니다!
const functions = require("firebase-functions/v1");
const admin = require("firebase-admin");
admin.initializeApp();

// 📢 [공통] 알림 보내기 함수 (데이터 포함)
async function sendNotification(targetUserId, title, body, data = {}) {
  try {
    const userDoc = await admin.firestore().collection("users").doc(targetUserId).get();
    
    // 토큰이 없으면 전송 불가
    if (!userDoc.exists || !userDoc.data().fcmToken) {
      console.log(`❌ 토큰 없음: ${targetUserId}`);
      return;
    }

    const token = userDoc.data().fcmToken;

    // 🚀 메시지 구성
    const message = {
      token: token,
      notification: { title: title, body: body },
      data: {
        click_action: "FLUTTER_NOTIFICATION_CLICK", // 앱에서 알림 클릭 감지용
        ...data // docId, collection 이름 등 추가 정보
      },
      android: { priority: "high" },
      apns: {
        payload: {
          aps: { sound: "default", contentAvailable: true }
        }
      }
    };

    await admin.messaging().send(message);
    console.log(`✅ 알림 전송 성공: ${targetUserId}`);
  } catch (error) {
    console.error(`❌ 알림 전송 실패 (${targetUserId}):`, error);
  }
}

// 🤖 [공통] 모임 상태 변경 감지 (신청, 승인, 강퇴, 공지)
async function handleMeetingUpdate(change, context) {
  if (!change.after.exists) return null; // 삭제된 경우 무시

  const before = change.before.data(); 
  const after = change.after.data();
  const docId = context.params.docId; // 문서 ID
  
  // 컬렉션 이름 알아내기 (flash_meetups 또는 clubs)
  const collectionName = context.resource.name.split('/')[5]; 
  const title = after.title || "모임";

  const notiData = {
    docId: docId,
    title: title,
    collection: collectionName
  };

  // 1️⃣ [가입 신청] (pendingMembers 배열이 늘어난 경우)
  if (after.pendingMembers && (after.pendingMembers.length > (before.pendingMembers || []).length)) {
    const newApplicantId = after.pendingMembers.find(id => !(before.pendingMembers || []).includes(id));
    if (newApplicantId) {
      const user = await admin.firestore().collection("users").doc(newApplicantId).get();
      const nickname = user.data()?.nickname || "누군가";
      const leaderId = after.leaderId || after.userId;
      
      await sendNotification(
        leaderId, 
        "새로운 가입 신청! 🙋‍♂️", 
        `'${title}' 모임에 ${nickname}님이 가입을 신청했습니다.`,
        notiData
      );
    }
  }

  // 2️⃣ [가입 승인] (members 배열이 늘어난 경우)
  if (after.members.length > before.members.length) {
    const newMemberId = after.members.find(id => !before.members.includes(id));
    const leaderId = after.leaderId || after.userId;
    
    // 방장이 글 쓸 때 자동 추가되는 경우는 제외
    if (newMemberId && newMemberId !== leaderId) {
      await sendNotification(
        newMemberId, 
        "가입 승인 완료! 🎉", 
        `'${title}' 모임 가입이 승인되었습니다.`,
        notiData
      );
    }
  }

  // 3️⃣ [가입 거절] (pendingMembers에서 사라졌는데 members에는 없는 경우)
  if (after.pendingMembers && (before.pendingMembers || []).length > after.pendingMembers.length) {
     const removedId = before.pendingMembers.find(id => !after.pendingMembers.includes(id));
     if (removedId && !after.members.includes(removedId)) {
        await sendNotification(
          removedId, 
          "가입이 거절되었습니다 😢", 
          `'${title}' 모임 가입 신청이 거절되었습니다.`,
          notiData
        );
     }
  }

  // 4️⃣ [강퇴/탈퇴] (members 배열이 줄어든 경우)
  if (after.members.length < before.members.length) {
    const kickedId = before.members.find(id => !after.members.includes(id));
    if (kickedId) {
       await sendNotification(
         kickedId, 
         "모임에서 제외되었습니다 👋", 
         `'${title}' 모임 멤버 목록에서 제외되었습니다.`,
         notiData
       );
    }
  }

  // 5️⃣ [공지 사항] (notice 필드가 변경된 경우)
  if (after.notice !== before.notice && after.notice !== "") {
    const leaderId = after.leaderId || after.userId;
    const promises = after.members.map(memberId => {
      if (memberId !== leaderId) {
        return sendNotification(
          memberId, 
          "새로운 공지사항 📢", 
          `'${title}': ${after.notice}`,
          notiData
        );
      }
    });
    await Promise.all(promises);
  }
}

// 💬 [공통] 채팅 메시지 알림 로직
async function handleNewMessage(snapshot, context) {
  const messageData = snapshot.data();
  const docId = context.params.docId;
  
  // 경로에서 컬렉션 이름 추출 (flash_meetups 또는 clubs)
  const pathSegments = context.resource.name.split('/');
  // Firestore 트리거 경로 구조상 컬렉션 이름은 뒤에서 4번째 요소
  const collectionName = pathSegments[pathSegments.length - 4]; 

  // 부모 문서(모임 정보) 가져오기
  const meetingDoc = await admin.firestore().collection(collectionName).doc(docId).get();
  if (!meetingDoc.exists) return;

  const meetingData = meetingDoc.data();
  const members = meetingData.members || [];
  const senderId = messageData.userId;
  const title = meetingData.title || "모임";

  const notiData = {
    docId: docId,
    title: title,
    collection: collectionName
  };

  // 보낸 사람 제외하고 나머지 멤버들에게 알림 전송
  const promises = members.map(memberId => {
    if (memberId !== senderId) {
      return sendNotification(
        memberId,
        collectionName === 'flash_meetups' ? `⚡️ ${title}` : `👥 ${title}`, 
        `${messageData.author}: ${messageData.text}`,
        notiData
      );
    }
  });

  await Promise.all(promises);
}

// ================= EXPORTS (실제 배포되는 함수들) =================

// ⚡ 번개 모임
exports.onFlashUpdate = functions.firestore.document('flash_meetups/{docId}').onUpdate(handleMeetingUpdate);
exports.onFlashChat = functions.firestore.document('flash_meetups/{docId}/messages/{messageId}').onCreate(handleNewMessage);

// 👥 동호회
exports.onClubUpdate = functions.firestore.document('clubs/{docId}').onUpdate(handleMeetingUpdate);
exports.onClubChat = functions.firestore.document('clubs/{docId}/messages/{messageId}').onCreate(handleNewMessage);
// Push notifications for team messages (announcements/{id}).
//  - audienceAll: sent to the "all" topic every device subscribes to.
//  - otherwise:  sent to each recipient's devices (fcmTokens/{uid}.tokens).
// Dead tokens are removed automatically.
const { onDocumentCreated } = require("firebase-functions/v2/firestore");
const { initializeApp } = require("firebase-admin/app");
const { getFirestore, FieldValue } = require("firebase-admin/firestore");
const { getMessaging } = require("firebase-admin/messaging");

initializeApp();

exports.notifyTeamMessage = onDocumentCreated("announcements/{id}", async (event) => {
  const msg = event.data && event.data.data();
  if (!msg) return;

  const notification = {
    title: msg.title || "Message from Refuge",
    body: (msg.body || "").slice(0, 180),
  };
  const data = { type: "teamMessage", messageID: event.params.id };
  const apns = { payload: { aps: { sound: "default", "thread-id": "team-messages" } } };
  const messaging = getMessaging();

  if (msg.audienceAll) {
    await messaging.send({ topic: "all", notification, data, apns });
    return;
  }

  const db = getFirestore();
  const uids = [...new Set(msg.recipientIDs || [])];
  if (uids.length === 0) return;

  const snaps = await db.getAll(...uids.map((uid) => db.collection("fcmTokens").doc(uid)));
  const targets = [];
  for (const snap of snaps) {
    for (const token of snap.get("tokens") || []) targets.push({ uid: snap.id, token });
  }

  for (let i = 0; i < targets.length; i += 500) {
    const batch = targets.slice(i, i + 500);
    const result = await messaging.sendEachForMulticast({
      tokens: batch.map((t) => t.token), notification, data, apns,
    });
    const cleanup = [];
    result.responses.forEach((r, j) => {
      const code = r.error && r.error.code;
      if (code === "messaging/registration-token-not-registered" ||
          code === "messaging/invalid-registration-token") {
        cleanup.push(db.collection("fcmTokens").doc(batch[j].uid)
          .update({ tokens: FieldValue.arrayRemove(batch[j].token) }));
      }
    });
    await Promise.all(cleanup);
  }
});

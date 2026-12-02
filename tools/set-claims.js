const { initializeApp, cert } = require("firebase-admin/app");
const { getAuth } = require("firebase-admin/auth");

initializeApp({
  credential: cert(require("./serviceAccountKey.json")),
});

(async () => {
  const auth = getAuth();
  let pageToken;
  do {
    const result = await auth.listUsers(1000, pageToken);
    for (const u of result.users) {
      await auth.setCustomUserClaims(u.uid, { role: "authenticated" });
      console.log("updated", u.email);
    }
    pageToken = result.pageToken;
  } while (pageToken);
  console.log("done");
})();

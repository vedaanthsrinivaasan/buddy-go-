const admin = require("firebase-admin");
const serviceAccount = require("./serviceAccountKey.json");

admin.initializeApp({
  credential: admin.credential.cert(serviceAccount),
});

async function createUsers() {

  await admin.auth().createUser({
    uid: "mock_teen_user",
    email: "teen@teencabs.com",
    password: "Teen@12345",
  });

  await admin.auth().createUser({
    uid: "mock_parent_user",
    email: "parent@teencabs.com",
    password: "Parent@12345",
  });

  console.log("Auth users created");
}

createUsers();
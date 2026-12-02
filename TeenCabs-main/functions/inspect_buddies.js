const admin = require("firebase-admin");

// Set project ID env variable
process.env.GCLOUD_PROJECT = "teencabs";

admin.initializeApp();
const db = admin.firestore();

async function run() {
  console.log("Fetching buddy profiles...");
  const snapshot = await db.collection("buddy_profiles").get();
  console.log(`Found ${snapshot.size} buddy profiles.`);
  snapshot.forEach(doc => {
    console.log(`ID: ${doc.id}`);
    console.log(JSON.stringify(doc.data(), null, 2));
    console.log("-----------------------------------");
  });
}

run().catch(console.error);

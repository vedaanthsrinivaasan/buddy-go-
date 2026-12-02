const admin = require('firebase-admin');
const serviceAccount = require("./serviceAccountKey.json");

admin.initializeApp({
  credential: admin.credential.cert(serviceAccount),
  projectId: "teencabs",
});

const db = admin.firestore();

async function run() {
  // 1. Clear parent_notifications
  console.log("Fetching parent_notifications...");
  const notificationsSnapshot = await db.collection("parent_notifications").get();
  console.log(`Found ${notificationsSnapshot.size} notification documents to delete.`);
  
  const deletePromises = [];
  notificationsSnapshot.forEach(doc => {
    deletePromises.push(doc.ref.delete());
  });
  await Promise.all(deletePromises);
  console.log("Successfully cleared parent_notifications collection.");

  // 2. Adjust buddy_profiles age to be between 20-29
  console.log("Fetching buddy_profiles...");
  const buddySnapshot = await db.collection("buddy_profiles").get();
  console.log(`Found ${buddySnapshot.size} buddy profiles to inspect.`);

  let updateCount = 0;
  for (const doc of buddySnapshot.docs) {
    const data = doc.data();
    const age = data.age;
    
    if (age === undefined || age < 20 || age > 29) {
      // Pick a random age between 20 and 29 inclusive
      const newAge = Math.floor(Math.random() * 10) + 20; 
      console.log(`Buddy: ${data.name || doc.id} (Current Age: ${age}) -> Setting to new Age: ${newAge}`);
      await doc.ref.update({ age: newAge });
      updateCount++;
    } else {
      console.log(`Buddy: ${data.name || doc.id} (Current Age: ${age}) -> Within range [20-29], no change.`);
    }
  }
  console.log(`Successfully updated ${updateCount} buddy profiles.`);
}

run().catch(err => {
  console.error("Execution failed:", err);
  process.exit(1);
});

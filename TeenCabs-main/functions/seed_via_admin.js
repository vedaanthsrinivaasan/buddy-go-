/**
 * seed_via_admin.js — Uses firebase-admin with GOOGLE_APPLICATION_CREDENTIALS
 * or falls back to using a stored service account key.
 * 
 * USAGE:
 *   node seed_via_admin.js
 * 
 * Requires that you have run: firebase login (credentials stored locally)
 * OR that GOOGLE_APPLICATION_CREDENTIALS env var points to a service account JSON.
 */

const admin = require('firebase-admin');

// Try to initialize — if a service account key is present, use it; 
// otherwise, try application default credentials.
function initAdmin() {

  const serviceAccount = require("./serviceAccountKey.json");

  admin.initializeApp({
    credential: admin.credential.cert(serviceAccount),
    projectId: "teencabs",
  });

  console.log("Initialized with service account key.");
}

async function run() {
  initAdmin();
  const db = admin.firestore();
  console.log("Firestore client ready.");

  console.log("Seeding Auth users...");
  try {
    await admin.auth().createUser({
      uid: 'mock_teen_user',
      email: 'teen@teencabs.com',
      password: 'password123',
      displayName: 'Priya',
    });
    console.log("Successfully created Auth user: mock_teen_user");
  } catch (err) {
    if (err.code === 'auth/uid-already-exists' || err.code === 'auth/email-already-exists') {
      console.log("Auth user mock_teen_user already exists. Resetting password to password123...");
      try {
        await admin.auth().updateUser('mock_teen_user', { password: 'password123' });
      } catch (updateErr) {
        console.error("Error resetting password for mock_teen_user:", updateErr);
      }
    } else {
      console.error("Error creating Auth user mock_teen_user:", err);
    }
  }

  try {
    await admin.auth().createUser({
      uid: 'mock_parent_user',
      email: 'parent@teencabs.com',
      password: 'password123',
      displayName: "Arun (Priya's Parent)",
    });
    console.log("Successfully created Auth user: mock_parent_user");
  } catch (err) {
    if (err.code === 'auth/uid-already-exists' || err.code === 'auth/email-already-exists') {
      console.log("Auth user mock_parent_user already exists. Resetting password to password123...");
      try {
        await admin.auth().updateUser('mock_parent_user', { password: 'password123' });
      } catch (updateErr) {
        console.error("Error resetting password for mock_parent_user:", updateErr);
      }
    } else {
      console.error("Error creating Auth user mock_parent_user:", err);
    }
  }

  console.log("Fetching active interest cards...");
  const cardsSnapshot = await db.collection('interest_cards').where('active', '==', true).get();

  if (cardsSnapshot.empty) {
    throw new Error("No active interest cards found.");
  }

  const cardsByCategory = {
    interest: [],
    passion: [],
    career: [],
    personality: [],
    conversation_topic: []
  };

  cardsSnapshot.forEach(doc => {
    const data = doc.data();
    if (data.category && cardsByCategory[data.category] !== undefined) {
      cardsByCategory[data.category].push({ cardId: doc.id, label: data.label });
    }
  });

  for (const cat of Object.keys(cardsByCategory)) {
    if (cardsByCategory[cat].length === 0) {
      console.warn(`WARNING: Category '${cat}' has no active cards.`);
    }
  }

  function getRandomCategoryScores() {
    const scores = {};
    const completed = [];
    for (const cat in cardsByCategory) {
      const list = cardsByCategory[cat];
      if (list.length === 0) continue;
      const selected = list[Math.floor(Math.random() * list.length)];
      scores[cat] = { cardId: selected.cardId, label: selected.label };
      completed.push(cat);
    }
    return { scores, completed };
  }

  const batch = db.batch();

  // ── MOCK BUDDIES — Chennai, age 22–29 ────────────────────────────────────
  console.log("Preparing Chennai-based mock drivers...");

  const mockBuddies = [
    { id: 'mock_buddy_arjun',     name: 'Arjun',     age: 24, profession: 'Software Engineer',         rating: { average: 4.9, count: 36 }, vehicleType: 'Car',  vehicle: 'Honda City',                lat: 13.0418, lng: 80.2341, languages: ['Tamil', 'English'] },
    { id: 'mock_buddy_preethi',   name: 'Preethi',   age: 22, profession: 'B.Tech Student (Final Yr)', rating: { average: 4.7, count: 18 }, vehicleType: 'Bike', vehicle: 'Honda Activa',              lat: 13.0878, lng: 80.2099, languages: ['Tamil', 'English'] },
    { id: 'mock_buddy_karthik',   name: 'Karthik',   age: 27, profession: 'Marketing Executive',       rating: { average: 4.8, count: 51 }, vehicleType: 'Car',  vehicle: 'Maruti Swift',              lat: 12.9815, lng: 80.2180, languages: ['Tamil', 'English', 'Telugu'] },
    { id: 'mock_buddy_divya',     name: 'Divya',     age: 23, profession: 'MBA Student (2nd Year)',    rating: { average: 4.9, count: 12 }, vehicleType: 'Car',  vehicle: 'Hyundai i20',              lat: 13.0012, lng: 80.2565, languages: ['Tamil', 'English'] },
    { id: 'mock_buddy_rahul',     name: 'Rahul',     age: 26, profession: 'UI/UX Designer',            rating: { average: 4.6, count: 29 }, vehicleType: 'Bike', vehicle: 'Royal Enfield Classic 350', lat: 13.0358, lng: 80.1570, languages: ['Tamil', 'English'] },
    { id: 'mock_buddy_meenakshi', name: 'Meenakshi', age: 25, profession: 'Content Writer',            rating: { average: 4.8, count: 22 }, vehicleType: 'Car',  vehicle: 'Tata Nexon',               lat: 13.0569, lng: 80.2425, languages: ['Tamil', 'English'] },
    { id: 'mock_buddy_surya',     name: 'Surya',     age: 29, profession: 'Data Analyst',              rating: { average: 4.7, count: 44 }, vehicleType: 'SUV',  vehicle: 'Mahindra XUV700',           lat: 13.0735, lng: 80.2613, languages: ['Tamil', 'English'] },
    { id: 'mock_buddy_ananya',    name: 'Ananya',    age: 22, profession: 'BCA Student',               rating: { average: 4.9, count: 9  }, vehicleType: 'Bike', vehicle: 'TVS Jupiter',               lat: 13.0142, lng: 80.1960, languages: ['Tamil', 'English'] },
  ];

  mockBuddies.forEach(buddy => {
    const latOff = (Math.random() * 0.02) - 0.01;
    const lngOff = (Math.random() * 0.02) - 0.01;
    const { scores, completed } = getRandomCategoryScores();
    const ref = db.collection('buddy_profiles').doc(buddy.id);
    batch.set(ref, {
      name: buddy.name,
      age: buddy.age,
      profession: buddy.profession,
      rating: buddy.rating,
      vehicleType: buddy.vehicleType,
      vehicle: buddy.vehicle,
      languages: buddy.languages,
      isOnline: true,
      hasActiveTrip: false,
      location: new admin.firestore.GeoPoint(buddy.lat + latOff, buddy.lng + lngOff),
      categoryScores: scores,
      completedCategories: completed,
      verification: { status: 'verified' },
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });
  });

  // ── UPDATE EXISTING PROFILES ──────────────────────────────────────────────
  console.log("Updating existing profiles (Meera, Priya, Rohan)...");

  const existing = [
    { id: 'buddy_meera', vehicleType: 'Car',  lat: 13.0435, lng: 80.2690, age: 25, name: 'Meera', profession: 'B.E. Student (Final Year)', languages: ['Tamil', 'English'], vehicle: 'Maruti Alto' },
    { id: 'buddy_priya', vehicleType: 'Bike', lat: 13.0003, lng: 80.2668, age: 23, name: 'Priya', profession: 'MBA Student', languages: ['Tamil', 'English'], vehicle: 'TVS Scooty' },
    { id: 'buddy_rohan', vehicleType: 'SUV',  lat: 12.9857, lng: 80.2430, age: 27, name: 'Rohan', profession: 'Software Engineer', languages: ['Tamil', 'English', 'Hindi'], vehicle: 'Toyota Innova' },
  ];

  for (const b of existing) {
    const ref = db.collection('buddy_profiles').doc(b.id);
    const { scores, completed } = getRandomCategoryScores();
    batch.set(ref, {
      name: b.name, age: b.age, profession: b.profession,
      vehicle: b.vehicle, languages: b.languages,
      isOnline: true, hasActiveTrip: false,
      vehicleType: b.vehicleType,
      verification: { status: 'verified' },
      location: new admin.firestore.GeoPoint(b.lat, b.lng),
      categoryScores: scores,
      completedCategories: completed,
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    }, { merge: true });
  }

  // ── SEED MOCK PARENT-TEEN USERS ──────────────────────────────────────────
  console.log("Seeding mock parent and teen users...");
  const parentRef = db.collection('users').doc('mock_parent_user');
  batch.set(parentRef, {
    uid: 'mock_parent_user',
    email: 'parent@teencabs.com',
    displayName: "Arun (Priya's Parent)",
    role: 'parent',
    fcmToken: 'mock_fcm_token_parent_123',
    onboardingCompleted: true,
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
  }, { merge: true });

  const teenRef = db.collection('users').doc('mock_teen_user');
  batch.set(teenRef, {
    uid: 'mock_teen_user',
    email: 'teen@teencabs.com',
    displayName: 'Priya',
    role: 'teen',
    guardianId: 'mock_parent_user',
    onboardingCompleted: true,
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
  }, { merge: true });

  const { scores: teenScores, completed: teenCompleted } = getRandomCategoryScores();
  const teenProfileRef = db.collection('user_profiles').doc('mock_teen_user');
  batch.set(teenProfileRef, {
    userId: 'mock_teen_user',
    categoryScores: teenScores,
    completedCategories: teenCompleted,
    onboardingCompleted: true,
    lastUpdatedAt: admin.firestore.FieldValue.serverTimestamp(),
  }, { merge: true });

  await batch.commit();
  console.log("\nDone! All buddy profiles and mock users updated in Firestore:");
  console.log("  New: Arjun, Preethi, Karthik, Divya, Rahul, Meenakshi, Surya, Ananya");
  console.log("  Updated: buddy_meera, buddy_priya, buddy_rohan");
}

run().catch(err => {
  console.error("\nFatal error:", err.message || err);
  console.error("\nIf this is an auth error, try one of:");
  console.error("  1) Run: firebase login  (then re-run this script)");
  console.error("  2) Set GOOGLE_APPLICATION_CREDENTIALS to a service account key file");
  process.exit(1);
});

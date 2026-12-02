const fs = require('fs');
const path = require('path');
const { Firestore } = require('@google-cloud/firestore');
const { OAuth2Client } = require('google-auth-library');

// Refresh + get a valid access token
async function getFirestoreClient() {
  const configPath = path.join(process.env.HOME, '.config', 'configstore', 'firebase-tools.json');
  if (!fs.existsSync(configPath)) {
    throw new Error("firebase-tools.json not found. Run 'firebase login' first.");
  }
  const config = JSON.parse(fs.readFileSync(configPath, 'utf8'));
  const tokens  = config.tokens;

  if (!tokens || !tokens.refresh_token) {
    throw new Error("No refresh_token found in firebase-tools.json. Run 'firebase login' first.");
  }

  // Firebase CLI uses Google OAuth — use the standard Firebase CLI client credentials
  const CLIENT_ID     = '563584335869-fgrhgmd47bqnekij5i8b5pr03ho849e6.apps.googleusercontent.com';
  const CLIENT_SECRET = 'j9iVZfS8kkCEFUPaAeJV0sAi';

  const oauth2Client = new OAuth2Client(CLIENT_ID, CLIENT_SECRET);
  oauth2Client.setCredentials({
    refresh_token: tokens.refresh_token,
    access_token: tokens.access_token,
    token_type: 'Bearer',
  });

  // Force token refresh to get a valid access token
  console.log("Refreshing OAuth2 token...");
  try {
    const { credentials } = await oauth2Client.refreshAccessToken();
    oauth2Client.setCredentials(credentials);
    console.log("Token refreshed successfully.");
  } catch (e) {
    console.warn("Token refresh failed, trying with existing token:", e.message);
  }

  return new Firestore({
    projectId: 'teencabs',
    authClient: oauth2Client,
  });
}

async function run() {
  const db = await getFirestoreClient();
  console.log("Firestore client initialized.");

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
    if (data.category && cardsByCategory[data.category]) {
      cardsByCategory[data.category].push({ cardId: doc.id, label: data.label });
    }
  });

  for (const cat in cardsByCategory) {
    if (cardsByCategory[cat].length === 0) {
      throw new Error(`Category '${cat}' has no active cards.`);
    }
  }

  function getRandomCategoryScores() {
    const scores = {};
    const completed = [];
    for (const cat in cardsByCategory) {
      const list = cardsByCategory[cat];
      const selected = list[Math.floor(Math.random() * list.length)];
      scores[cat] = { cardId: selected.cardId, label: selected.label };
      completed.push(cat);
    }
    return { scores, completed };
  }

  const batch = db.batch();

  // ── MOCK BUDDIES — Chennai, age 22–29 ──────────────────────────────────────
  console.log("Seeding Chennai-based mock drivers...");

  const mockBuddies = [
    { id: 'mock_buddy_arjun',     name: 'Arjun',     age: 24, profession: 'Software Engineer',         rating: { average: 4.9, count: 36 }, vehicleType: 'Car',  vehicle: 'Honda City',                lat: 13.0418, lng: 80.2341, languages: ['Tamil', 'English'] },
    { id: 'mock_buddy_preethi',   name: 'Preethi',   age: 22, profession: 'B.Tech Student (Final Yr)', rating: { average: 4.7, count: 18 }, vehicleType: 'Bike', vehicle: 'Honda Activa',              lat: 13.0878, lng: 80.2099, languages: ['Tamil', 'English'] },
    { id: 'mock_buddy_karthik',   name: 'Karthik',   age: 27, profession: 'Marketing Executive',       rating: { average: 4.8, count: 51 }, vehicleType: 'Car',  vehicle: 'Maruti Swift',              lat: 12.9815, lng: 80.2180, languages: ['Tamil', 'English', 'Telugu'] },
    { id: 'mock_buddy_divya',     name: 'Divya',     age: 23, profession: 'MBA Student (2nd Year)',    rating: { average: 4.9, count: 12 }, vehicleType: 'Car',  vehicle: 'Hyundai i20',              lat: 13.0012, lng: 80.2565, languages: ['Tamil', 'English'] },
    { id: 'mock_buddy_rahul',     name: 'Rahul',     age: 26, profession: 'UI/UX Designer',            rating: { average: 4.6, count: 29 }, vehicleType: 'Bike', vehicle: 'Royal Enfield Classic 350', lat: 13.0358, lng: 80.1570, languages: ['Tamil', 'English'] },
    { id: 'mock_buddy_meenakshi', name: 'Meenakshi', age: 25, profession: 'Content Writer',            rating: { average: 4.8, count: 22 }, vehicleType: 'Car',  vehicle: 'Tata Nexon',               lat: 13.0569, lng: 80.2425, languages: ['Tamil', 'English'] },
    { id: 'mock_buddy_surya',     name: 'Surya',     age: 29, profession: 'Data Analyst',              rating: { average: 4.7, count: 44 }, vehicleType: 'SUV',  vehicle: 'Mahindra XUV700',           lat: 13.0735, lng: 80.2613, languages: ['Tamil', 'English'] },
    { id: 'mock_buddy_ananya',    name: 'Ananya',    age: 22, profession: 'BCA Student',               rating: { average: 4.9, count: 9  }, vehicleType: 'Bike', vehicle: 'TVS Jupiter',               lat: 13.0142, lng: 80.1960, languages: ['Tamil', 'English'] },
    { id: 'mock_buddy_suresh',    name: 'Suresh',    age: 28, profession: 'Delivery Partner',          rating: { average: 4.7, count: 64 }, vehicleType: 'Auto', vehicle: 'Bajaj RE Auto',             lat: 13.0500, lng: 80.2200, languages: ['Tamil'] },
    { id: 'mock_buddy_lakshmi',   name: 'Lakshmi',   age: 25, profession: 'Store Assistant',           rating: { average: 4.8, count: 19 }, vehicleType: 'Auto', vehicle: 'TVS King Auto',             lat: 13.0600, lng: 80.2400, languages: ['Tamil', 'English'] },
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
      location: new Firestore.GeoPoint(buddy.lat + latOff, buddy.lng + lngOff),
      categoryScores: scores,
      completedCategories: completed,
      verification: { status: 'verified' },
      updatedAt: Firestore.FieldValue.serverTimestamp(),
    });
  });

  // ── UPDATE EXISTING PROFILES ────────────────────────────────────────────────
  console.log("Updating existing profiles (Meera, Priya, Rohan)...");

  const existing = [
    { id: 'buddy_meera', vehicleType: 'Car',  lat: 13.0435, lng: 80.2690, age: 25, name: 'Meera',  profession: 'B.E. Student (Final Year)' },
    { id: 'buddy_priya', vehicleType: 'Bike', lat: 13.0003, lng: 80.2668, age: 23, name: 'Priya',  profession: 'MBA Student' },
    { id: 'buddy_rohan', vehicleType: 'SUV',  lat: 12.9857, lng: 80.2430, age: 27, name: 'Rohan',  profession: 'Software Engineer' },
  ];

  for (const b of existing) {
    const ref = db.collection('buddy_profiles').doc(b.id);
    const { scores, completed } = getRandomCategoryScores();
    batch.set(ref, {
      name: b.name, age: b.age, profession: b.profession,
      isOnline: true, hasActiveTrip: false,
      vehicleType: b.vehicleType,
      verification: { status: 'verified' },
      location: new Firestore.GeoPoint(b.lat, b.lng),
      categoryScores: scores,
      completedCategories: completed,
      updatedAt: Firestore.FieldValue.serverTimestamp(),
    }, { merge: true });
  }

  await batch.commit();
  console.log("Done! All driver profiles seeded and updated in Firestore.");
}

run().catch(err => {
  console.error("Fatal error:", err.message || err);
  process.exit(1);
});

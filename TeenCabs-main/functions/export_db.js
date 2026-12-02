const admin = require('firebase-admin');
const fs = require('fs');
const path = require('path');
const serviceAccount = require("./serviceAccountKey.json");

admin.initializeApp({
  credential: admin.credential.cert(serviceAccount),
  projectId: "teencabs",
});

const db = admin.firestore();

function serializeValue(val) {
  if (val === null || val === undefined) return val;
  
  // Handle Firestore Timestamp
  if (val instanceof admin.firestore.Timestamp || (val.seconds !== undefined && val.nanoseconds !== undefined && typeof val.toDate === 'function')) {
    return {
      _type: "timestamp",
      seconds: val.seconds,
      nanoseconds: val.nanoseconds,
      iso: val.toDate().toISOString()
    };
  }
  
  // Handle Firestore GeoPoint
  if (val instanceof admin.firestore.GeoPoint || (val.latitude !== undefined && val.longitude !== undefined)) {
    return {
      _type: "geopoint",
      latitude: val.latitude,
      longitude: val.longitude
    };
  }
  
  // Handle Firestore DocumentReference
  if (val instanceof admin.firestore.DocumentReference || (val.path !== undefined && typeof val.collection === 'function')) {
    return {
      _type: "document_reference",
      path: val.path
    };
  }
  
  if (Array.isArray(val)) {
    return val.map(serializeValue);
  }
  
  if (typeof val === 'object') {
    const serialized = {};
    for (const key in val) {
      if (Object.prototype.hasOwnProperty.call(val, key)) {
        serialized[key] = serializeValue(val[key]);
      }
    }
    return serialized;
  }
  
  return val;
}

async function run() {
  console.log("Retrieving root collections list from Firestore...");
  const collections = await db.listCollections();
  console.log(`Found ${collections.length} collections.`);
  
  const exportData = {};
  
  for (const collection of collections) {
    const colId = collection.id;
    console.log(`Exporting collection: ${colId}...`);
    
    const snapshot = await collection.get();
    exportData[colId] = {};
    
    snapshot.forEach(doc => {
      exportData[colId][doc.id] = serializeValue(doc.data());
    });
    
    console.log(`  -> Exported ${snapshot.size} documents from '${colId}'.`);
  }
  
  const exportPath = path.join(__dirname, '..', 'firestore_export.json');
  fs.writeFileSync(exportPath, JSON.stringify(exportData, null, 2), 'utf8');
  console.log(`\nSuccess! Entire Firestore database exported to: ${exportPath}`);
}

run().catch(err => {
  console.error("Export failed:", err);
  process.exit(1);
});

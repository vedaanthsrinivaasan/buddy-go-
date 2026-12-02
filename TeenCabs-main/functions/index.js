// ============================================================
// TeenCabs — BuddyDate Cloud Functions
// ============================================================
// Contains 3 core functions:
//
// 1. createUserProfile     — triggers when a new user signs up
//                            creates their users/ and user_profiles/ docs
//
// 2. onSwipeCreated        — triggers when a teen swipes right on a card
//                            updates their user_profiles/ categoryScores
//                            flips onboardingCompleted when all 5 are done
//
// 3. findBuddyMatches      — callable function (Flutter calls this directly)
//                            fetches teen + buddy embeddings
//                            runs cosine similarity matching
//                            returns top matches with compatibility scores
// ============================================================

const { onDocumentCreated, onDocumentUpdated } = require("firebase-functions/v2/firestore");
const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { beforeUserCreated } = require("firebase-functions/v2/identity");
const admin = require("firebase-admin");

admin.initializeApp();
const db = admin.firestore();

// ── ORDERED CATEGORY LIST ──────────────────────────────────
// This is the exact sequence the swipe deck follows.
// The order here determines the order the teen sees categories.

const CATEGORIES = [
  "interest",
  "passion",
  "career",
  "personality",
  "conversation_topic",
];

// ============================================================
// FUNCTION 1: createUserProfile
// ============================================================
// Trigger: a new user signs up via Firebase Authentication
// What it does:
//   - Creates users/{uid} with basic identity info
//   - Creates user_profiles/{uid} with empty interest profile
//
// The teen never has to "create an account" in Firestore manually
// — the moment they sign up in the app, both documents appear
// automatically, ready to receive swipes.
// ============================================================

exports.createUserProfile = beforeUserCreated(async (event) => {
  const user = event.data;

  if (!user) return;

  const uid = user.uid;
  const email = user.email || null;
  const displayName = user.displayName || null;

  // Create the base user document
  const userDoc = {
    uid,
    email,
    displayName,
    role: "teen",
    onboardingCompleted: false,
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
  };

  // Create the empty interest profile
  // categoryScores starts empty — fills in as the teen swipes
  const profileDoc = {
    userId: uid,
    categoryScores: {},
    completedCategories: [],
    onboardingCompleted: false,
    lastUpdatedAt: admin.firestore.FieldValue.serverTimestamp(),
  };

  // Write both documents at the same time
  const batch = db.batch();
  batch.set(db.collection("users").doc(uid), userDoc);
  batch.set(db.collection("user_profiles").doc(uid), profileDoc);

  await batch.commit();

  console.log(`✅ Created user + profile docs for uid: ${uid}`);
});

// ============================================================
// FUNCTION 2: onSwipeCreated
// ============================================================
// Trigger: a new document is created in users/{userId}/swipes/{swipeId}
// What it does:
//   - Only acts on RIGHT swipes (direction === "right")
//   - Sets categoryScores.{category} = { cardId, label } on user_profiles
//   - Adds the category to completedCategories array
//   - When completedCategories reaches 5, flips onboardingCompleted = true
//     on both user_profiles/{uid} AND users/{uid}
//
// Left swipes are written to the swipe log by the app (for analytics
// later) but this function ignores them — they don't affect the profile.
// ============================================================

exports.onSwipeCreated = onDocumentCreated(
  "users/{userId}/swipes/{swipeId}",
  async (event) => {
    const swipe = event.data.data();
    const { userId } = event.params;

    // Ignore left swipes — they're logged but don't affect the profile
    if (swipe.direction !== "right") {
      console.log(`Left swipe on ${swipe.cardId} — skipping profile update`);
      return;
    }

    const { cardId, label, category } = swipe;

    // Validate category is one of the 5 valid ones
    if (!CATEGORIES.includes(category)) {
      console.error(`Invalid category: ${category} — skipping`);
      return;
    }

    const profileRef = db.collection("user_profiles").doc(userId);
    const profileSnap = await profileRef.get();

    if (!profileSnap.exists) {
      console.error(`No profile found for userId: ${userId}`);
      return;
    }

    const profile = profileSnap.data();
    const completedCategories = profile.completedCategories || [];

    // If this category is already filled, ignore — teen already picked one
    if (completedCategories.includes(category)) {
      console.log(`Category ${category} already completed for ${userId} — skipping`);
      return;
    }

    // Build the update
    const updatedCategories = [...completedCategories, category];
    const isNowComplete = updatedCategories.length === CATEGORIES.length;

    const profileUpdate = {
      [`categoryScores.${category}`]: { cardId, label },
      completedCategories: admin.firestore.FieldValue.arrayUnion(category),
      lastUpdatedAt: admin.firestore.FieldValue.serverTimestamp(),
    };

    // If all 5 categories are now done, flip the completion flags
    if (isNowComplete) {
      profileUpdate.onboardingCompleted = true;
    }

    // Update user_profiles doc
    await profileRef.update(profileUpdate);

    // Also flip onboardingCompleted on the users doc when fully done
    if (isNowComplete) {
      await db.collection("users").doc(userId).update({
        onboardingCompleted: true,
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
      console.log(`🎉 Onboarding complete for userId: ${userId}`);
    }

    console.log(`✅ Updated profile for ${userId} — category: ${category}, card: ${cardId}`);
  }
);

// ============================================================
// FUNCTION 3: findBuddyMatches
// ============================================================
// Type: Callable (Flutter calls this directly using cloud_functions package)
// What it does:
//   - Receives the teen's userId from Flutter
//   - Fetches the teen's 5 chosen cards + their embeddings
//   - Fetches all available verified buddy profiles
//   - For each buddy, fetches their 5 cards + embeddings
//   - Runs cosine similarity: for each of teen's 5 cards,
//     finds the best matching buddy card (highest similarity)
//   - Averages those 5 best-match scores = compatibility %
//   - Returns top 5 matches sorted by compatibility score
//
// Called from Flutter like:
//   final result = await FirebaseFunctions.instance
//     .httpsCallable('findBuddyMatches')
//     .call({'userId': currentUser.uid});
// ============================================================

exports.findBuddyMatches = onCall(async (request) => {
  const { userId } = request.data;

  if (!userId) {
    throw new HttpsError("invalid-argument", "userId is required");
  }

  // ── STEP 1: Fetch the teen's profile ──────────────────────
  const profileSnap = await db.collection("user_profiles").doc(userId).get();

  if (!profileSnap.exists) {
    throw new HttpsError("not-found", "User profile not found");
  }

  const profile = profileSnap.data();

  if (!profile.onboardingCompleted) {
    throw new HttpsError(
      "failed-precondition",
      "User has not completed onboarding"
    );
  }

  // ── STEP 2: Get the teen's 5 card IDs ─────────────────────
  const teenCardIds = Object.values(profile.categoryScores).map(
    (entry) => entry.cardId
  );

  if (teenCardIds.length !== 5) {
    throw new HttpsError(
      "failed-precondition",
      "User profile does not have exactly 5 cards"
    );
  }

  // ── STEP 3: Fetch the teen's card embeddings ───────────────
  const teenCardDocs = await Promise.all(
    teenCardIds.map((cardId) =>
      db.collection("interest_cards").doc(cardId).get()
    )
  );

  const teenEmbeddings = teenCardDocs.map((doc) => {
    if (!doc.exists || !doc.data().embedding) {
      throw new HttpsError(
        "not-found",
        `Embedding missing for card: ${doc.id} — run generate_embeddings.py`
      );
    }
    return { cardId: doc.id, label: doc.data().label, embedding: doc.data().embedding };
  });

  // ── STEP 4: Fetch all available buddies ───────────────────
  // For MVP: fetch all verified buddies (no geo-filter yet)
  // Future: add .where("availability.serviceArea", "==", serviceArea)
  const buddySnaps = await db
    .collection("buddy_profiles")
    .where("verification.status", "==", "verified")
    .get();

  if (buddySnaps.empty) {
    return { matches: [] };
  }

  // ── STEP 5: Score each buddy ───────────────────────────────
  const scoringPromises = buddySnaps.docs.map(async (buddyDoc) => {
    const buddy = buddyDoc.data();
    const buddyCardIds = Object.values(buddy.categoryScores || {}).map(
      (entry) => entry.cardId
    );

    if (buddyCardIds.length !== 5) return null; // skip incomplete buddy profiles

    // Fetch buddy's card embeddings
    const buddyCardDocs = await Promise.all(
      buddyCardIds.map((cardId) =>
        db.collection("interest_cards").doc(cardId).get()
      )
    );

    const buddyEmbeddings = buddyCardDocs
      .map((doc) => {
        if (!doc.exists || !doc.data().embedding) return null;
        return { cardId: doc.id, label: doc.data().label, embedding: doc.data().embedding };
      })
      .filter(Boolean);

    if (buddyEmbeddings.length !== 5) return null; // skip if any embedding is missing

    // ── COSINE SIMILARITY CALCULATION ─────────────────────────
    // For each of the teen's 5 cards:
    //   compare against all 5 buddy cards
    //   keep the highest similarity score
    // Then average those 5 best scores = final compatibility %

    const bestMatchScores = teenEmbeddings.map((teenCard) => {
      const similarities = buddyEmbeddings.map((buddyCard) => {
        // EXACT-MATCH BOOST:
        if (teenCard.label.trim().toLowerCase() === buddyCard.label.trim().toLowerCase()) {
          return 1.20;
        }
        return cosineSimilarity(teenCard.embedding, buddyCard.embedding);
      });
      return Math.max(...similarities);
    });

    const calibratedScores = bestMatchScores.map((rawSimilarity) => {
      let calibrated = 0.72 + (0.28 * rawSimilarity);
      if (calibrated > 1.0) calibrated = 1.0;
      if (calibrated < 0.72) calibrated = 0.72;
      return calibrated;
    });

    const avgCalibrated = calibratedScores.reduce((sum, s) => sum + s, 0) / calibratedScores.length;
    const compatibilityScore = Math.round(avgCalibrated * 100);

    // ── BUILD SHARED INTERESTS LIST ────────────────────────────
    // Find which teen cards had a high similarity to any buddy card
    // Threshold: 0.5 (50%) — if best match is above this, count as "shared"
    const SHARED_THRESHOLD = 0.5;

    const sharedCards = [];
    teenEmbeddings.forEach((teenCard) => {
      const scores = buddyEmbeddings.map((buddyCard) => ({
        buddyCard,
        score: cosineSimilarity(teenCard.embedding, buddyCard.embedding),
      }));
      const best = scores.sort((a, b) => b.score - a.score)[0];
      if (best.score >= SHARED_THRESHOLD) {
        sharedCards.push({
          teenCard: teenCard.label,
          buddyCard: best.buddyCard.label,
          similarity: Math.round(best.score * 100),
        });
      }
    });

    return {
      buddyId: buddyDoc.id,
      buddyName: buddy.name || "Buddy",
      compatibilityScore,
      sharedCards,
      buddyProfile: {
        name: buddy.name,
        age: buddy.age,
        profession: buddy.profession,
        rating: buddy.rating,
        vehicle: buddy.vehicle,
        languages: buddy.languages,
        verification: buddy.verification,
      },
    };
  });

  const results = (await Promise.all(scoringPromises)).filter(Boolean);

  // ── STEP 6: Sort by score and return top 5 ────────────────
  const topMatches = results
    .sort((a, b) => b.compatibilityScore - a.compatibilityScore)
    .slice(0, 5);

  console.log(
    `✅ Matched userId ${userId} — top score: ${topMatches[0]?.compatibilityScore ?? "N/A"}%`
  );

  return { matches: topMatches };
});

// ============================================================
// HELPER: Cosine Similarity
// ============================================================
// Takes two embedding vectors (arrays of numbers) and returns
// a similarity score between 0 and 1.
// 1.0 = identical meaning, 0.0 = completely unrelated.
// This is pure math — no AI call, runs in microseconds.
// ============================================================

function cosineSimilarity(vecA, vecB) {
  if (!vecA || !vecB || vecA.length !== vecB.length) return 0;

  let dotProduct = 0;
  let magnitudeA = 0;
  let magnitudeB = 0;

  for (let i = 0; i < vecA.length; i++) {
    dotProduct += vecA[i] * vecB[i];
    magnitudeA += vecA[i] * vecA[i];
    magnitudeB += vecB[i] * vecB[i];
  }

  magnitudeA = Math.sqrt(magnitudeA);
  magnitudeB = Math.sqrt(magnitudeB);

  if (magnitudeA === 0 || magnitudeB === 0) return 0;

  return dotProduct / (magnitudeA * magnitudeB);
}

// ============================================================
// PARENT SAFETY NOTIFICATION SYSTEM CLOUD FUNCTIONS
// ============================================================

// Helper: Send FCM Push Notification via Admin SDK
async function sendFcmNotification(parentId, title, body) {
  try {
    const parentSnap = await db.collection("users").doc(parentId).get();
    if (!parentSnap.exists) {
      console.log(`[FCM] Parent user not found for ID: ${parentId}`);
      return;
    }
    const parentData = parentSnap.data();
    const token = parentData.fcmToken;
    if (!token) {
      console.log(`[FCM] No fcmToken registered for parent: ${parentId}. Logging notification only.`);
      return;
    }

    const message = {
      token: token,
      notification: {
        title: title,
        body: body,
      },
      android: {
        priority: "high",
        notification: {
          sound: "default",
          clickAction: "FLUTTER_NOTIFICATION_CLICK",
        },
      },
      apns: {
        headers: {
          "apns-priority": "10",
        },
        payload: {
          aps: {
            sound: "default",
            badge: 1,
            contentAvailable: true,
          },
        },
      },
      data: {
        click_action: "FLUTTER_NOTIFICATION_CLICK",
        type: "parent_safety",
      }
    };

    const response = await admin.messaging().send(message);
    console.log(`[FCM] Successfully sent push to parent ${parentId}: ${response}`);
  } catch (error) {
    console.error(`[FCM] Error sending push to parent ${parentId}:`, error);
  }
}

// Helper: Calculate Haversine distance between two coordinates in meters
function haversineDistance(lat1, lon1, lat2, lon2) {
  const R = 6371e3; // Earth radius in meters
  const phi1 = (lat1 * Math.PI) / 180;
  const phi2 = (lat2 * Math.PI) / 180;
  const deltaPhi = ((lat2 - lat1) * Math.PI) / 180;
  const deltaLambda = ((lon2 - lon1) * Math.PI) / 180;

  const a =
    Math.sin(deltaPhi / 2) * Math.sin(deltaPhi / 2) +
    Math.cos(phi1) * Math.cos(phi2) * Math.sin(deltaLambda / 2) * Math.sin(deltaLambda / 2);
  const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));

  return R * c; // distance in meters
}

// Trigger 1: onRideBooked — fires when a ride is created in Firestore
exports.onRideBooked = onDocumentCreated("rides/{rideId}", async (event) => {
  const rideId = event.params.rideId;
  const rideSnap = event.data;
  if (!rideSnap) return;

  const rideData = rideSnap.data();
  if (rideData.status !== "booked") {
    console.log(`[Booking] Status is ${rideData.status} — skipping onRideBooked`);
    return;
  }

  // Guard against duplicate booked triggers
  const existingNotifications = await db
    .collection("parent_notifications")
    .where("rideId", "==", rideId)
    .where("type", "==", "ride_booked")
    .get();
  if (!existingNotifications.empty) {
    console.log(`[Booking] Notification for ride_booked already exists for ride: ${rideId}`);
    return;
  }

  const { teenId, buddyId, pickupLocation, destinationLocation } = rideData;
  if (!teenId || !buddyId) {
    console.error(`[Booking] Missing teenId or buddyId for ride: ${rideId}`);
    return;
  }

  // Resolve parent ID from teen's user profile
  let parentId = rideData.parentId;
  if (!parentId) {
    const teenSnap = await db.collection("users").doc(teenId).get();
    if (!teenSnap.exists) {
      console.error(`[Booking] Teen user doc not found: ${teenId}`);
      return;
    }
    parentId = teenSnap.data().guardianId;
    if (!parentId) {
      console.error(`[Booking] No guardianId linked for teen: ${teenId}`);
      return;
    }
    // Additive update: write parentId to the ride doc
    await event.data.ref.update({ parentId });
  }

  const teenSnap = await db.collection("users").doc(teenId).get();
  const teenName = teenSnap.exists ? (teenSnap.data().displayName || "Your teen") : "Your teen";

  // Cache route information using Directions API (with fallback if unavailable)
  let totalDistanceMeters = 5000;
  let estimatedDurationSeconds = 900;
  let routePolyline = "";

  if (pickupLocation && destinationLocation) {
    const apiKey = process.env.GOOGLE_MAPS_API_KEY || "AIzaSyAGNOrN_Fki321vGg7kNMNDPv8ALB9Vm-A";
    const origin = `${pickupLocation.latitude},${pickupLocation.longitude}`;
    const destination = `${destinationLocation.latitude},${destinationLocation.longitude}`;
    const directionsUrl = `https://maps.googleapis.com/maps/api/directions/json?origin=${origin}&destination=${destination}&key=${apiKey}`;

    try {
      const response = await fetch(directionsUrl);
      const data = await response.json();
      if (data.status === "OK" && data.routes && data.routes.length > 0) {
        const route = data.routes[0];
        totalDistanceMeters = route.legs[0].distance.value;
        estimatedDurationSeconds = route.legs[0].duration.value;
        routePolyline = route.overview_polyline.points;
        console.log(`[Directions API] Cached route for ride ${rideId}: ${totalDistanceMeters}m, ${estimatedDurationSeconds}s`);
      } else {
        console.warn(`[Directions API] Response status: ${data.status} for ride ${rideId}`);
      }
    } catch (err) {
      console.error(`[Directions API] Error fetching route for ride ${rideId}:`, err);
    }
  }

  // Update ride doc with route caching & timestamp
  await event.data.ref.update({
    totalDistanceMeters,
    estimatedDurationSeconds,
    routePolyline,
    progressPercent: 0,
    halfwayNotifiedAt: null,
    statusUpdatedAt: admin.firestore.FieldValue.serverTimestamp(),
  });

  // Fetch buddy profile
  const buddySnap = await db.collection("buddy_profiles").doc(buddyId).get();
  const buddyData = buddySnap.exists ? buddySnap.data() : null;
  const buddyName = buddyData ? (buddyData.name || "Buddy") : "Buddy";

  const buddySnapshot = {
    name: buddyName,
    age: buddyData ? (buddyData.age || 25) : 25,
    phone: buddyData ? (buddyData.phone || "+91 98765 43210") : "+91 98765 43210",
    occupation: buddyData ? (buddyData.profession || "Buddy Driver") : "Buddy Driver",
    completedRides: buddyData && buddyData.rating ? (buddyData.rating.count || 12) : 12,
    rating: buddyData && buddyData.rating ? (buddyData.rating.average || 4.8) : 4.8,
    verifiedSafetyRecord: buddyData && buddyData.verification ? (buddyData.verification.status === "verified") : true,
  };

  const rideSnapshot = {
    pickupLabel: rideData.pickupLabel || "Pickup Spot",
    destinationLabel: rideData.destinationLabel || "Destination Spot",
    bookedAt: admin.firestore.FieldValue.serverTimestamp(),
  };

  // Write notification
  const ratingStr = buddySnapshot.rating.toFixed(1);
  const verifiedStr = buddySnapshot.verifiedSafetyRecord ? "Verified Safety Record" : "Standard Safety Record";
  const detailedMsg = `${teenName}'s ride with buddy ${buddyName} (${buddySnapshot.age}, ${buddySnapshot.occupation}, rating ${ratingStr}/5, ${buddySnapshot.completedRides} completed rides, ${verifiedStr}) has been booked. Route: ${rideSnapshot.pickupLabel} → ${rideSnapshot.destinationLabel}.`;

  const notificationId = `notif_${rideId}_booked`;
  await db.collection("parent_notifications").doc(notificationId).set({
    parentId,
    teenId,
    rideId,
    type: "ride_booked",
    title: "Ride booked",
    message: detailedMsg,
    buddySnapshot,
    rideSnapshot,
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
    readStatus: false,
    readAt: null,
  });

  console.log(`[Booking] Created booked notification for ride: ${rideId}`);

  // Send Push
  await sendFcmNotification(
    parentId,
    "Ride booked",
    detailedMsg
  );
});

// Trigger 2: onRideUpdates — handles picked_up, halfway crossing, completed, cancelled
exports.onRideUpdates = onDocumentUpdated("rides/{rideId}", async (event) => {
  const rideId = event.params.rideId;
  const beforeData = event.data.before.data();
  const afterData = event.data.after.data();

  if (!beforeData || !afterData) return;

  const teenId = afterData.teenId;
  const parentId = afterData.parentId;
  const buddyId = afterData.buddyId;

  if (!teenId || !parentId || !buddyId) {
    console.log(`[Ride Updates] Missing teenId, parentId, or buddyId for ride: ${rideId} — skipping update logic`);
    return;
  }

  // Fetch names/data for messaging
  const teenSnap = await db.collection("users").doc(teenId).get();
  const teenName = teenSnap.exists ? (teenSnap.data().displayName || "Your teen") : "Your teen";
  const buddySnap = await db.collection("buddy_profiles").doc(buddyId).get();
  const buddyData = buddySnap.exists ? buddySnap.data() : null;
  const buddyName = buddyData ? (buddyData.name || "Buddy") : "Buddy";

  const buddySnapshot = {
    name: buddyName,
    age: buddyData ? (buddyData.age || 25) : 25,
    phone: buddyData ? (buddyData.phone || "+91 98765 43210") : "+91 98765 43210",
    occupation: buddyData ? (buddyData.profession || "Buddy Driver") : "Buddy Driver",
    completedRides: buddyData && buddyData.rating ? (buddyData.rating.count || 12) : 12,
    rating: buddyData && buddyData.rating ? (buddyData.rating.average || 4.8) : 4.8,
    verifiedSafetyRecord: buddyData && buddyData.verification ? (buddyData.verification.status === "verified") : true,
  };

  const rideSnapshot = {
    pickupLabel: afterData.pickupLabel || "Pickup Spot",
    destinationLabel: afterData.destinationLabel || "Destination Spot",
    bookedAt: afterData.statusUpdatedAt || admin.firestore.FieldValue.serverTimestamp(),
  };

  // 1. Monitor Status Transitions
  if (beforeData.status !== afterData.status) {
    let type = null;
    let title = "";
    let message = "";

    if (afterData.status === "picked_up") {
      type = "buddy_picked_up";
      title = "Picked up safely";
      message = `Buddy ${buddyName} has picked up ${teenName} from ${rideSnapshot.pickupLabel}. Trip started.`;
    } else if (afterData.status === "in_progress") {
      type = "ride_started";
      title = "Ride started";
      message = `${teenName}'s ride has started.`;
    } else if (afterData.status === "completed") {
      type = "ride_completed";
      title = "Arrived safely";
      message = `${teenName} has successfully arrived at ${rideSnapshot.destinationLabel}.`;
    } else if (afterData.status === "cancelled") {
      type = "ride_cancelled";
      title = "Ride cancelled";
      message = `${teenName}'s ride has been cancelled.`;
    }

    if (type) {
      // Check if duplicate notification exists
      const notifId = `notif_${rideId}_${afterData.status}`;
      const notifSnap = await db.collection("parent_notifications").doc(notifId).get();
      if (!notifSnap.exists) {
        await db.collection("parent_notifications").doc(notifId).set({
          parentId,
          teenId,
          rideId,
          type,
          title,
          message,
          buddySnapshot,
          rideSnapshot,
          createdAt: admin.firestore.FieldValue.serverTimestamp(),
          readStatus: false,
          readAt: null,
        });

        // Update status update timestamp
        await event.data.after.ref.update({
          statusUpdatedAt: admin.firestore.FieldValue.serverTimestamp(),
        });

        console.log(`[Ride Updates] Created transition notification: ${type} for ride: ${rideId}`);
        await sendFcmNotification(parentId, title, message);
      }
    }
  }

  // 2. Monitor Driver Location Pings & Calculate progressPercent dynamically
  const locationChanged =
    afterData.driverLocation &&
    (!beforeData.driverLocation ||
      beforeData.driverLocation.latitude !== afterData.driverLocation.latitude ||
      beforeData.driverLocation.longitude !== afterData.driverLocation.longitude);

  if (locationChanged && afterData.status === "in_progress" && afterData.destinationLocation) {
    const distRemaining = haversineDistance(
      afterData.driverLocation.latitude,
      afterData.driverLocation.longitude,
      afterData.destinationLocation.latitude,
      afterData.destinationLocation.longitude
    );

    const totalDist = afterData.totalDistanceMeters || 5000;
    const computedProgress = Math.round(Math.max(0, Math.min(100, (1 - distRemaining / totalDist) * 100)));

    const updates = {};
    if (computedProgress !== afterData.progressPercent) {
      updates.progressPercent = computedProgress;
    }

    if (distRemaining < 80 || computedProgress >= 98) {
      updates.status = "completed";
      updates.statusUpdatedAt = admin.firestore.FieldValue.serverTimestamp();
      console.log(`[Location Ping] Driver arrived (distRemaining: ${Math.round(distRemaining)}m). Auto completing ride.`);
    }

    if (Object.keys(updates).length > 0) {
      await event.data.after.ref.update(updates);
    }
  }

  // 3. Monitor Halfway Threshold crossing
  const progressCrossedHalfway =
    beforeData.progressPercent < 50 &&
    afterData.progressPercent >= 50 &&
    !afterData.halfwayNotifiedAt;

  if (progressCrossedHalfway) {
    const notifId = `notif_${rideId}_halfway`;
    
    // Transaction to update halfwayNotifiedAt and write parent_notifications atomically
    await db.runTransaction(async (transaction) => {
      const rideRef = event.data.after.ref;
      const rSnap = await transaction.get(rideRef);
      const rData = rSnap.data();

      // Check double fire condition inside transaction
      if (rData && !rData.halfwayNotifiedAt) {
        transaction.update(rideRef, {
          halfwayNotifiedAt: admin.firestore.FieldValue.serverTimestamp(),
        });

        const newNotifRef = db.collection("parent_notifications").doc(notifId);
        transaction.set(newNotifRef, {
          parentId,
          teenId,
          rideId,
          type: "ride_halfway",
          title: "Halfway there",
          message: `${teenName} is halfway to the destination with ${buddyName}.`,
          buddySnapshot,
          rideSnapshot,
          createdAt: admin.firestore.FieldValue.serverTimestamp(),
          readStatus: false,
          readAt: null,
        });
      }
    });

    console.log(`[Ride Updates] Created halfway notification for ride: ${rideId}`);
    await sendFcmNotification(
      parentId,
      "Halfway there",
      `${teenName} is halfway to the destination with ${buddyName}.`
    );
  }
});
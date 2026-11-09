const functions = require("firebase-functions");
const admin = require("firebase-admin");

admin.initializeApp();

exports.onBookingDelete = functions.firestore
  .document("bookings/{bookingId}")
  .onDelete(async (snap, context) => {

    const deletedBooking = snap.data();

    const resourceId = deletedBooking.resourceId;

    const db = admin.firestore();

    try {
      // 🔍 Find first user in waitlist (FIFO)
      const waitlistSnapshot = await db
        .collection("waitlist")
        .where("resourceId", "==", resourceId)
        .orderBy("createdAt")
        .limit(1)
        .get();

      if (waitlistSnapshot.empty) {
        console.log("No waitlist users found");
        return null;
      }

      const waitlistDoc = waitlistSnapshot.docs[0];
      const waitlistData = waitlistDoc.data();

      // 🔥 Create new booking for that user
      await db.collection("bookings").add({
        userId: waitlistData.userId,
        resourceId: waitlistData.resourceId,
        resourceName: waitlistData.resourceName,
        startTime: waitlistData.requestedStart,
        endTime: waitlistData.requestedEnd,
        status: "active",
        createdAt: admin.firestore.Timestamp.now(),
        checkedIn: false,
      });

      // 🧹 Remove user from waitlist
      await db.collection("waitlist").doc(waitlistDoc.id).delete();

      console.log("Waitlist user promoted to booking");

      return null;

    } catch (error) {
      console.error("Error in function:", error);
      return null;
    }
  });
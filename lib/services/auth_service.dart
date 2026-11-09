import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // 🔐 SIGN UP
  Future<User?> signUp(String email, String password) async {
    try {
      UserCredential result = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      User? user = result.user;

      if (user != null) {
        await _firestore.collection('users').doc(user.uid).set({
          'email': email,
          'weeklyBookings': 0,
          'createdAt': Timestamp.now(),
        });
      }

      return user;
    } catch (e) {
      if (e is FirebaseAuthException) {
        print("SIGNUP ERROR CODE: ${e.code}");
        print("SIGNUP ERROR MESSAGE: ${e.message}");
      } else {
        print("SIGNUP ERROR: $e");
      }
      return null;
    }
  }

  // 🔑 LOGIN
  Future<User?> login(String email, String password) async {
    try {
      UserCredential result = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      return result.user;
    } catch (e) {
      if (e is FirebaseAuthException) {
        print("LOGIN ERROR CODE: ${e.code}");
        print("LOGIN ERROR MESSAGE: ${e.message}");
      } else {
        print("LOGIN ERROR: $e");
      }
      return null;
    }
  }

  // 🚪 LOGOUT
  Future<void> logout() async {
    await _auth.signOut();
  }

  // ❌ DELETE ACCOUNT + RELATED FIRESTORE DATA
  Future<String?> deleteAccount({
    required String email,
    required String password,
  }) async {
    try {
      final User? user = _auth.currentUser;

      if (user == null) {
        return "No logged in user found";
      }

      // Re-authenticate before delete
      final credential = EmailAuthProvider.credential(
        email: email,
        password: password,
      );

      await user.reauthenticateWithCredential(credential);

      final String uid = user.uid;

      // Delete user's bookings
      final bookingsSnapshot = await _firestore
          .collection('bookings')
          .where('userId', isEqualTo: uid)
          .get();

      WriteBatch batch = _firestore.batch();

      for (var doc in bookingsSnapshot.docs) {
        batch.delete(doc.reference);
      }

      // Delete user profile document
      final userDocRef = _firestore.collection('users').doc(uid);
      final userDoc = await userDocRef.get();
      if (userDoc.exists) {
        batch.delete(userDocRef);
      }

      // Optional: delete resources created by this user
      final resourcesSnapshot = await _firestore
          .collection('resources')
          .where('createdBy', isEqualTo: uid)
          .get();

      for (var doc in resourcesSnapshot.docs) {
        batch.delete(doc.reference);
      }

      await batch.commit();

      // Delete auth account
      await user.delete();

      return null;
    } on FirebaseAuthException catch (e) {
      print("DELETE ACCOUNT ERROR CODE: ${e.code}");
      print("DELETE ACCOUNT ERROR MESSAGE: ${e.message}");
      return e.message ?? "Failed to delete account";
    } catch (e) {
      print("DELETE ACCOUNT ERROR: $e");
      return e.toString();
    }
  }
}
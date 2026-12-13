import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../models/models.dart';
import '../repositories.dart';
import 'firestore_mappers.dart';

/// Sign up / sign in with Firebase Authentication. The role is stored in the
/// `users` collection and decides which home screen opens (FR1).
class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository(this._auth, this._db);

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  CollectionReference<JsonMap> get _users => _db.collection(Collections.users);

  @override
  Stream<AppUser?> authState() {
    return _auth.authStateChanges().asyncMap((firebaseUser) async {
      if (firebaseUser == null) return null;
      return _loadProfile(firebaseUser.uid);
    });
  }

  /// Reads `users/{uid}`. Right after sign-up the Auth account exists a moment
  /// before its profile document does, so a missing profile is retried.
  Future<AppUser?> _loadProfile(String uid) async {
    for (var attempt = 0; attempt < 5; attempt++) {
      final doc = await _users.doc(uid).get();
      if (doc.exists) return userFromDoc(doc);
      await Future<void>.delayed(const Duration(milliseconds: 400));
    }
    return null;
  }

  @override
  Future<AppUser> signIn({required String email, required String password}) {
    return guard(() async {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      final profile = await _loadProfile(credential.user!.uid);
      if (profile == null) {
        // An account without a profile cannot be given a role.
        await _auth.signOut();
        throw FirebaseAuthException(code: 'user-not-found');
      }
      return profile;
    });
  }

  @override
  Future<AppUser> signUp({
    required String name,
    required String email,
    required String password,
    required UserRole role,
    String? studentNumber,
  }) {
    return guard(() async {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      final firebaseUser = credential.user!;
      final user = AppUser(
        uid: firebaseUser.uid,
        name: name,
        email: email,
        role: role,
        studentNumber: studentNumber,
      );
      try {
        await _users.doc(user.uid).set(userToMap(user)).timeout(writeTimeout);
      } catch (_) {
        // Do not leave an account behind that has no role.
        await firebaseUser.delete();
        rethrow;
      }
      return user;
    });
  }

  @override
  Future<void> signOut() => guard(_auth.signOut);
}

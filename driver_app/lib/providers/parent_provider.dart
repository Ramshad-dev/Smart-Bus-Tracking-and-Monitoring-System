import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/student_model.dart';

class ParentProvider extends ChangeNotifier {
  StudentModel? _linkedStudent;
  bool _isLoading = false;

  StudentModel? get linkedStudent => _linkedStudent;
  bool get isLoading => _isLoading;

  /// Signs the parent in against the Firebase Auth account the admin web
  /// creates for every student's parent, then loads the linked student.
  ///
  /// Older records that only stored a local `parent_password` are still
  /// supported as a fallback.
  Future<bool> loginAndFetchData(String email, String password) async {
    _isLoading = true;
    _linkedStudent = null;
    notifyListeners();

    final trimmedEmail = email.trim();
    final trimmedPassword = password.trim();

    try {
      User? user;
      try {
        final credential = await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: trimmedEmail,
          password: trimmedPassword,
        );
        user = credential.user;
      } on FirebaseAuthException catch (e) {
        debugPrint('Parent Firebase Auth login failed: ${e.code}');
      }

      if (user != null) {
        // The admin stores the parent's Auth uid in the student document.
        QuerySnapshot? snapshot = await FirebaseFirestore.instance
            .collection('students')
            .where('pid', isEqualTo: user.uid)
            .limit(1)
            .get();

        if (snapshot.docs.isEmpty) {
          snapshot = await FirebaseFirestore.instance
              .collection('students')
              .where('parent_email', isEqualTo: trimmedEmail)
              .limit(1)
              .get();
        }

        if (snapshot.docs.isNotEmpty) {
          final doc = snapshot.docs.first;
          _linkedStudent = StudentModel.fromMap(doc.id, doc.data() as Map<String, dynamic>);
          return true;
        }
      }

      // Legacy fallback for student records created before parent Auth users.
      final legacy = await FirebaseFirestore.instance
          .collection('students')
          .where('parent_email', isEqualTo: trimmedEmail)
          .limit(1)
          .get();

      if (legacy.docs.isNotEmpty) {
        final doc = legacy.docs.first;
        final data = doc.data();
        if (data['parent_password'] == trimmedPassword ||
            data['password'] == trimmedPassword) {
          _linkedStudent = StudentModel.fromMap(doc.id, data);
          return true;
        }
      }

      // The Auth sign-in can leave a seeded session behind; clear it so the
      // driver portal cannot inherit it.
      if (user != null) {
        await FirebaseAuth.instance.signOut();
      }
      return false;
    } catch (e) {
      debugPrint("Error fetching parent data: $e");
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    await FirebaseAuth.instance.signOut();
    clearData();
  }

  void clearData() {
    _linkedStudent = null;
    notifyListeners();
  }
}

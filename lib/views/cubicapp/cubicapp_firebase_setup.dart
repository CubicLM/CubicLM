/// CubicApp Firebase Setup — Firebase Auth, Cloud Firestore, and FCM Push Notification assistant.
library;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../theme/design_tokens.dart';
import '../../utils/app_snackbar.dart';

class CubicAppFirebaseSetupSheet extends StatefulWidget {
  final ValueChanged<Map<String, String>> onFirebaseFilesGenerated;

  const CubicAppFirebaseSetupSheet({
    super.key,
    required this.onFirebaseFilesGenerated,
  });

  @override
  State<CubicAppFirebaseSetupSheet> createState() =>
      _CubicAppFirebaseSetupSheetState();
}

class _CubicAppFirebaseSetupSheetState
    extends State<CubicAppFirebaseSetupSheet> {
  bool _enableAuth = true;
  bool _enableFirestore = true;
  bool _enableFcm = true;

  String _generateAuthHelper() {
    return '''package com.cubicapp.generated.firebase

import com.google.firebase.auth.FirebaseAuth

class FirebaseAuthHelper {
    private val auth = FirebaseAuth.getInstance()

    val currentUser get() = auth.currentUser

    fun signIn(email: String, pass: String, onResult: (Boolean, String?) -> Unit) {
        auth.signInWithEmailAndPassword(email, pass)
            .addOnCompleteListener { task ->
                if (task.isSuccessful) {
                    onResult(true, null)
                } else {
                    onResult(false, task.exception?.message)
                }
            }
    }

    fun signOut() {
        auth.signOut()
    }
}
''';
  }

  String _generateFirestoreRepo() {
    return '''package com.cubicapp.generated.firebase

import com.google.firebase.firestore.FirebaseFirestore
import kotlinx.coroutines.tasks.await

class FirestoreRepository {
    private val db = FirebaseFirestore.getInstance()

    suspend fun saveData(collection: String, documentId: String, data: Map<String, Any>): Boolean {
        return try {
            db.collection(collection).document(documentId).set(data).await()
            true
        } catch (e: Exception) {
            false
        }
    }

    suspend fun fetchData(collection: String, documentId: String): Map<String, Any>? {
        return try {
            val snapshot = db.collection(collection).document(documentId).get().await()
            snapshot.data
        } catch (e: Exception) {
            null
        }
    }
}
''';
  }

  String _generateFcmService() {
    return '''package com.cubicapp.generated.firebase

import android.util.Log
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage

class MyFirebaseMessagingService : FirebaseMessagingService() {
    override fun onMessageReceived(remoteMessage: RemoteMessage) {
        super.onMessageReceived(remoteMessage)
        Log.d("FCM", "Message received from: \${remoteMessage.from}")
    }

    override fun onNewToken(token: String) {
        super.onNewToken(token)
        Log.d("FCM", "Refreshed FCM token: \$token")
    }
}
''';
  }

  void _generateAndApply() {
    final files = <String, String>{};
    if (_enableAuth) {
      files['app/src/main/java/com/cubicapp/generated/firebase/FirebaseAuthHelper.kt'] =
          _generateAuthHelper();
    }
    if (_enableFirestore) {
      files['app/src/main/java/com/cubicapp/generated/firebase/FirestoreRepository.kt'] =
          _generateFirestoreRepo();
    }
    if (_enableFcm) {
      files['app/src/main/java/com/cubicapp/generated/firebase/MyFirebaseMessagingService.kt'] =
          _generateFcmService();
    }

    widget.onFirebaseFilesGenerated(files);
    Navigator.pop(context);
    AppSnackbar.showTop('Firebase Setup Complete',
        'Added Firebase Auth, Firestore & FCM helpers to project!');
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      height: MediaQuery.of(context).size.height * 0.65,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(LucideIcons.flame, color: Colors.orange, size: 22),
              const SizedBox(width: 10),
              Text(
                'Firebase Cloud Backend Assistant',
                style: GoogleFonts.syne(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Select Firebase services to configure and generate helper classes for your Android project.',
            style: TextStyle(
              fontSize: 13,
              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 16),
          SwitchListTile(
            value: _enableAuth,
            onChanged: (val) => setState(() => _enableAuth = val),
            title: const Text('Firebase Authentication'),
            subtitle: const Text('Email/Password login & session helper'),
          ),
          SwitchListTile(
            value: _enableFirestore,
            onChanged: (val) => setState(() => _enableFirestore = val),
            title: const Text('Cloud Firestore Database'),
            subtitle: const Text('NoSQL cloud document storage repository'),
          ),
          SwitchListTile(
            value: _enableFcm,
            onChanged: (val) => setState(() => _enableFcm = val),
            title: const Text('Firebase Cloud Messaging (FCM)'),
            subtitle: const Text('Push notification background service'),
          ),
          const Spacer(),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              icon: const Icon(LucideIcons.sparkles),
              label: const Text('Generate Firebase Integration Helpers'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                backgroundColor: Dt.accent,
                foregroundColor: Colors.white,
              ),
              onPressed: _generateAndApply,
            ),
          ),
        ],
      ),
    );
  }
}

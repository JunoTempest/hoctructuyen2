import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../../domain/entities/ai_conversation.dart';
import '../models/ai_conversation_model.dart';

/// Persists conversations in Firestore under:
///   users/{uid}/ai_conversations/{convId}
///
/// Dùng đúng uid của user đang đăng nhập trong app.
/// KHÔNG sign in anonymous — tránh tạo uid mới mỗi lần reload.
class FirebaseAiDatasource {
  FirebaseAiDatasource({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _db   = firestore ?? FirebaseFirestore.instance,
        _auth = auth     ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth      _auth;

  String? get _uid => _auth.currentUser?.uid;

  CollectionReference<Map<String, dynamic>>? get _col {
    final uid = _uid;
    if (uid == null) return null;
    return _db.collection('users').doc(uid).collection('ai_conversations');
  }

  Future<List<AiConversation>> loadConversations() async {
    final col = _col;
    if (col == null) {
      debugPrint('[FirebaseAI] loadConversations — skipped (no user)');
      return [];
    }
    try {
      final snap = await col
          .orderBy('createdAt', descending: true)
          .limit(100)
          .get();
      debugPrint('[FirebaseAI] loaded ${snap.docs.length} conversations');
      return snap.docs
          .map((d) => AiConversationModel.fromJson(d.data()))
          .toList();
    } catch (e) {
      debugPrint('[FirebaseAI] loadConversations ERROR: $e');
      return [];
    }
  }

  Future<void> saveConversation(AiConversation conv) async {
    final col = _col;
    if (col == null) {
      debugPrint('[FirebaseAI] saveConversation — skipped (no user)');
      return;
    }
    try {
      await col.doc(conv.id).set(AiConversationModel.toJson(conv));
      debugPrint('[FirebaseAI] saved conv ${conv.id}');
    } catch (e) {
      debugPrint('[FirebaseAI] saveConversation ERROR: $e');
    }
  }

  Future<void> deleteConversation(String id) async {
    try {
      await _col?.doc(id).delete();
    } catch (e) {
      debugPrint('[FirebaseAI] deleteConversation ERROR: $e');
    }
  }

  Future<void> deleteAll() async {
    final col = _col;
    if (col == null) return;
    try {
      final snap  = await col.get();
      final batch = _db.batch();
      for (final doc in snap.docs) batch.delete(doc.reference);
      await batch.commit();
      debugPrint('[FirebaseAI] deleted all ${snap.docs.length} conversations');
    } catch (e) {
      debugPrint('[FirebaseAI] deleteAll ERROR: $e');
    }
  }
}
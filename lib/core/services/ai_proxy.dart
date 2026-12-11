import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import '../constants/ai_constants.dart';

/// Gọi Gemini qua Cloud Function `aiChat`.
/// API key Gemini chỉ nằm trên server; app gửi Firebase ID token để xác thực.
class AiProxy {
  const AiProxy._();

  static Uri get uri => Uri.parse(AiConstants.aiProxyUrl);

  static Future<Map<String, String>> authHeaders() async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) {
      throw Exception('Bạn cần đăng nhập để dùng trợ lý AI');
    }
    return {
      'Content-Type':  'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  /// Gọi một lần, không stream. Trả về text trả lời (hoặc null).
  static Future<String?> generateText(String prompt) async {
    final res = await http
        .post(
          uri,
          headers: await authHeaders(),
          body: jsonEncode({
            'stream': false,
            'contents': [
              {
                'role':  'user',
                'parts': [{'text': prompt}],
              }
            ],
          }),
        )
        .timeout(AiConstants.requestTimeout);
    if (res.statusCode != 200) {
      throw Exception('Lỗi server ${res.statusCode}: ${res.body}');
    }
    final j = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    return (j['candidates'] as List?)
        ?.first?['content']?['parts']
        ?.first?['text'] as String?;
  }
}

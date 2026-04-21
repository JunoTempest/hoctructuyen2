// lib/core/utils/agora_token_builder.dart
// Pure Dart implementation of Agora RTC Token Builder (Token version 1)
// Không cần package thêm, dùng dart:convert + dart:typed_data có sẵn trong Flutter

import 'dart:convert';
import 'dart:typed_data';
import 'package:crypto/crypto.dart'; // flutter built-in via package:crypto

class AgoraTokenBuilder {
  static const int _rolePublisher  = 1;
  static const int _kJoinChannel   = 1;
  static const int _kPublishAudio  = 2;
  static const int _kPublishVideo  = 3;

  /// Tạo Agora RTC token
  /// [isTest] = true  → không hết hạn (phòng test)
  /// [isTest] = false → hết hạn sau 2 giờ (phòng học)
  static String buildToken({
    required String appId,
    required String appCertificate,
    required String channelName,
    required int    uid,
    required bool   isTest,
  }) {
    final now      = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final expireTs = isTest ? 0 : now + 7200;
    final salt     = (DateTime.now().microsecondsSinceEpoch & 0xFFFFFFFF);

    // Privileges map
    final privileges = <int, int>{
      _kJoinChannel:  expireTs,
      _kPublishAudio: expireTs,
      _kPublishVideo: expireTs,
    };

    // Pack message
    final msg = _packMessage(salt, now, privileges);

    // Signature = HMAC-SHA256(appCertificate, appId + channelName + uidStr + msg)
    final uidStr    = uid == 0 ? '' : uid.toString();
    final sigSrc    = utf8.encode(appId + channelName + uidStr) +
                      msg; // raw bytes
    final key       = utf8.encode(appCertificate);
    final hmac      = Hmac(sha256, key);
    final sig       = hmac.convert(sigSrc).bytes;

    // Pack token
    final content   = _packContent(salt, now, privileges, Uint8List.fromList(sig));
    final b64       = base64Url.encode(content);
    return '006$appId$b64';
  }

  static Uint8List _packMessage(int salt, int ts, Map<int, int> privileges) {
    final buf = BytesBuilder();
    // salt (uint32 LE)
    buf.add(_uint32LE(salt));
    // ts   (uint32 LE)
    buf.add(_uint32LE(ts));
    // privileges map: count (uint16) + entries
    buf.add(_uint16LE(privileges.length));
    for (final e in privileges.entries) {
      buf.add(_uint16LE(e.key));
      buf.add(_uint32LE(e.value));
    }
    return buf.toBytes();
  }

  static Uint8List _packContent(
      int salt, int ts, Map<int, int> privileges, Uint8List sig) {
    final buf = BytesBuilder();
    // sig length (uint16) + sig bytes
    buf.add(_uint16LE(sig.length));
    buf.add(sig);
    // rest = _packMessage
    buf.add(_packMessage(salt, ts, privileges));
    return buf.toBytes();
  }

  static Uint8List _uint16LE(int v) {
    final b = Uint8List(2);
    b[0] = v & 0xFF;
    b[1] = (v >> 8) & 0xFF;
    return b;
  }

  static Uint8List _uint32LE(int v) {
    final b = Uint8List(4);
    b[0] = v & 0xFF;
    b[1] = (v >> 8)  & 0xFF;
    b[2] = (v >> 16) & 0xFF;
    b[3] = (v >> 24) & 0xFF;
    return b;
  }
}

// lib/features/classroom/presentation/providers/agora_web_interop_stub.dart
// Stub cho mobile/desktop — không làm gì cả
// Tất cả web path đã được guard bằng kIsWeb nên stub này không bao giờ được gọi

class AgoraWebInterop {
  static dynamic createClient(String appId) => null;
  static void onUserJoined(dynamic client, void Function(int) cb) {}
  static void onUserLeft(dynamic client, void Function(int) cb) {}
  static Future<void> join({
    required dynamic client,
    required String appId,
    required String channelName,
    required String? token,
    required int uid,
  }) async {}
  static Future<void> publishLocalTracks(dynamic client) async {}
  static void muteLocalVideo(dynamic client, bool muted) {}
  static void muteLocalAudio(dynamic client, bool muted) {}
  static Future<void> startScreenShare(dynamic client) async {}
  static void stopScreenShare(dynamic client) {}
  static Future<void> leave(dynamic client) async {}
}

abstract class AppConstants {
  // Agora App ID thật — từ Agora Console
  static const agoraAppId       = '5f6f0b6e69764359be124830ecfb51db';
  static const agoraCertificate = '';

  // Gemini API key: nằm trong Secret Manager, gọi qua Cloud Function aiChat

  // Pagination
  static const pageSize = 20;

  // Session timeout (phút)
  static const sessionTimeoutMinutes = 120;

  // App name
  static const appName = 'EduApp';
}

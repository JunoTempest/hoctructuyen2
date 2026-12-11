/// Central place for AI-related constants.
/// Swap model / base URL here when changing providers.
class AiConstants {
  AiConstants._();

  // ── Gemini (qua Cloud Function, key nằm trên server) ──────────
  // Model được chọn trong functions/src/ai.ts.
  static const aiProxyUrl =
      'https://us-central1-hoctructuyen-b340a.cloudfunctions.net/aiChat';

  // ── Timeouts ──────────────────────────────────────────────────
  static const requestTimeout = Duration(seconds: 90);

  // ── Conversation ──────────────────────────────────────────────
  static const maxConversationTitleLength = 40;
  static const maxPreviewLength = 60;

  // ── Supported MIME types for attachments ──────────────────────
  static const imageMimes = [
    'image/jpeg',
    'image/png',
    'image/gif',
    'image/webp',
  ];

  static const pdfMime =
      'application/pdf';

  static const docxMime =
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document';

  static const xlsxMime =
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

  static const pptxMime =
      'application/vnd.openxmlformats-officedocument.presentationml.presentation';

  static const txtMime = 'text/plain';
}
import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

import '../../../../core/constants/ai_constants.dart';
import '../../../../core/constants/ai_system_prompt.dart';
import '../../../../core/services/ai_proxy.dart';
import '../../domain/entities/ai_message.dart';
import '../../domain/entities/ai_stream_event.dart';
import '../models/ai_message_model.dart';

/// Gemini-specific remote datasource.
/// Gọi qua Cloud Function `aiChat`, API key chỉ nằm trên server.
class GeminiRemoteDatasource {
  GeminiRemoteDatasource();

  bool _cancelled = false;
  http.Client? _client;

  void cancel() {
    _cancelled = true;
    _client?.close();
    _client = null;
  }

  Stream<AiStreamEvent> streamResponse(List<AiMessage> history) async* {
    _cancelled = false;
    _client    = http.Client();

    try {
      yield const AiStarted();

      final contents = history
          .where((m) => !m.isLoading)
          .map((m) => {
        'role':  m.isUser ? 'user' : 'model',
        'parts': AiMessageModel.toGeminiParts(m),  // ← static method
      })
          .toList();

      final request = http.Request('POST', AiProxy.uri)
        ..headers.addAll(await AiProxy.authHeaders())
        ..body = jsonEncode({
          'stream': true,
          'system_instruction': {
            'parts': [{'text': kAiSystemPrompt}]
          },
          'contents':         contents,
          'generationConfig': {
            'thinkingConfig': {'thinkingLevel': 'LOW'},
          },
        });

      final response = await _client!
          .send(request)
          .timeout(AiConstants.requestTimeout);

      if (response.statusCode != 200) {
        final body = await response.stream.bytesToString();
        yield AiError('Lỗi server ${response.statusCode}: $body');
        return;
      }

      await for (final line in response.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter())) {
        if (_cancelled) break;
        if (!line.startsWith('data: ')) continue;
        final data = line.substring(6).trim();
        if (data == '[DONE]') break;
        try {
          final json  = jsonDecode(data) as Map<String, dynamic>;
          final chunk = (json['candidates'] as List?)
              ?.first?['content']?['parts']
              ?.first?['text'] as String?;
          if (chunk != null && chunk.isNotEmpty) {
            yield AiChunk(chunk);
          }
        } catch (_) {}
      }

      if (!_cancelled) yield const AiCompleted();
    } on TimeoutException {
      yield const AiError('Hết thời gian chờ, thử lại nhé.');
    } catch (e) {
      if (!_cancelled) yield AiError('Có lỗi: $e');
    } finally {
      _client?.close();
      _client = null;
    }
  }
}
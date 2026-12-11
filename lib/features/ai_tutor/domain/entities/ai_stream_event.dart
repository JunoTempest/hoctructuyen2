sealed class AiStreamEvent {
  const AiStreamEvent();
}

/// Gemini started responding
class AiStarted extends AiStreamEvent {
  const AiStarted();
}

/// A new text chunk
class AiChunk extends AiStreamEvent {
  const AiChunk(this.text);
  final String text;
}

/// Model is reasoning / thinking
class AiThinking extends AiStreamEvent {
  const AiThinking({this.message = 'Đang suy nghĩ...'});
  final String message;
}

/// Generation complete
class AiCompleted extends AiStreamEvent {
  const AiCompleted();
}

/// An error occurred
class AiError extends AiStreamEvent {
  const AiError(this.message);
  final String message;
}

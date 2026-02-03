/// Status of the translator service.
enum TranslatorStatus {
  /// Initial state, ready to start.
  ready('Ready'),

  /// Initializing the translation session.
  initializing('Initializing...'),

  /// Session created, waiting for partner.
  sessionCreated('Session created'),

  /// Live translation is active.
  translating('Live translation active'),

  /// Microphone is muted.
  muted('Muted'),

  /// Translation has ended.
  ended('Ended'),

  /// An error occurred.
  error('Error');

  final String displayName;

  const TranslatorStatus(this.displayName);

  @override
  String toString() => displayName;
}

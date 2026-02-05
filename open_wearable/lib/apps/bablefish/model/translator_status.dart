/// Status of the translator service.
enum TranslatorStatus {
  ready('Ready'),
  initializing('Initializing...'),
  sessionCreated('Session created'),
  translating('Live translation active'),
  muted('Muted'),
  ended('Ended'),
  error('Error');

  final String displayName;

  const TranslatorStatus(this.displayName);

  @override
  String toString() => displayName;
}

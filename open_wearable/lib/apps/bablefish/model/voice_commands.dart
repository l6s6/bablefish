/// The available voice commands with aliases for creating and joining rooms to
/// improve LT ASR consistency.
enum VoiceCommands {
  createRoom,
  joinRoom;

  // Aliases for "create"
  static const List<String> _createPrefixAliases = [
    'create', // canonical
    'great',
    'crate',
    'greed',
    'breed',
    'v8',
  ];

  // Aliases for "join"
  static const List<String> _joinPrefixAliases = [
    'join', // canonical
    'joy',
    'drain',
  ];

  // Aliases for "room"
  static const List<String> _roomSuffixAliases = [
    'room', // canonical
    'vroom',
    'zoom',
    'broom',
    'groom',
    'bloom',
    'roon',
    'ruum',
    'rum',
    'wroom',
    'boom',
    'voom',
  ];

  /// Get all keywords including aliases for this command
  List<String> get allKeywords {
    switch (this) {
      case VoiceCommands.createRoom:
        return _generateCombinations(_createPrefixAliases, _roomSuffixAliases);

      case VoiceCommands.joinRoom:
        return _generateCombinations(_joinPrefixAliases, _roomSuffixAliases);
    }
  }

  /// Generate all combinations of prefix and suffix Aliases
  static List<String> _generateCombinations(
    List<String> prefixes,
    List<String> suffixes,
  ) {
    final combinations = <String>[];
    for (final prefix in prefixes) {
      for (final suffix in suffixes) {
        combinations.add('$prefix $suffix');
      }
    }
    return combinations;
  }

  /// Get all keywords for all commands (static method)
  static List<String> getAllKeywords() {
    return VoiceCommands.values
        .expand((command) => command.allKeywords)
        .toList();
  }
}

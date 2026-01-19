/// This class represents a recording.
class Recording {
  final String _title;
  final String _partnerName;
  final DateTime _startTime;
  final DateTime _endTime;
  final bool _isFavourite;
  final String _transcript;
  final String _audioFilePath;
  final String _id;

  String get title => _title;
  String get partnerName => _partnerName;
  DateTime get startTime => _startTime;
  DateTime get endTime => _endTime;
  bool get isFavourite => _isFavourite;
  String get transcript => _transcript;
  String get audioFilePath => _audioFilePath;
  String get id => _id;

  const Recording({
    required String title,
    required String partnerName,
    required DateTime startTime,
    required DateTime endTime,
    required bool isFavourite,
    required String transcript,
    required String audioFilePath,
    required String id,
  })  : _title = title,
        _partnerName = partnerName,
        _startTime = startTime,
        _endTime = endTime,
        _isFavourite = isFavourite,
        _transcript = transcript,
        _audioFilePath = audioFilePath,
        _id = id;

  /// Create a copy of this object with the given values replaced.
  Recording copyWith({
    String? title,
    String? partnerName,
    DateTime? startTime,
    DateTime? endTime,
    bool? isFavourite,
    String? transcript,
    String? audioFilePath,
    String? id,
  }) {
    return Recording(
      title: title ?? _title,
      partnerName: partnerName ?? _partnerName,
      startTime: startTime ?? _startTime,
      endTime: endTime ?? _endTime,
      isFavourite: isFavourite ?? _isFavourite,
      transcript: transcript ?? _transcript,
      audioFilePath: audioFilePath ?? _audioFilePath,
      id: id ?? _id,
    );
  }

  /// Create a new Recording object from a JSON map.
  factory Recording.fromJson(Map<String, dynamic> json) {
  const ctx = "Invalid recording data from storage";

  // Local helpers
  String _optString(String key, {String fallback = ''}) {
    final v = json[key];
    return v is String ? v : fallback;
  }

  bool _optBool(String key, {bool fallback = false}) {
    final v = json[key];
    return v is bool ? v : fallback;
  }

  DateTime _parseDateField(String key) {
    final value = json[key];

    if (value == null) {
      throw FormatException("$ctx: Field '$key' is missing (null).");
    }
    if (value is! String) {
      throw FormatException(
        "$ctx: Field '$key' must be an ISO-8601 String, got ${value.runtimeType}.",
      );
    }

    try {
      return DateTime.parse(value);
    } on FormatException {
      throw FormatException(
        "$ctx: Field '$key' has invalid ISO-8601 date format: '$value'.",
      );
    }
  }

  // Abort early if essential fields are missing
  final idValue = json['id'];
  final audioFilePathValue = json['audioFilePath'];

  if (idValue is! String || idValue.isEmpty) {
    throw const FormatException("$ctx: Missing/invalid required field 'id'.");
  }
  if (audioFilePathValue is! String || audioFilePathValue.isEmpty) {
    throw const FormatException(
      "$ctx: Missing/invalid required field 'audioFilePath'.",
    );
  }

  // Parse dates with clear error localization
  final startTime = _parseDateField('startTime');
  final endTime = _parseDateField('endTime');

  if (endTime.isBefore(startTime)) {
    throw const FormatException("$ctx: endTime is before startTime.");
  }

  return Recording(
    id: idValue,
    audioFilePath: audioFilePathValue,

    // Optional fields: safe defaults to keep history loadable across versions
    title: _optString('title'),
    partnerName: _optString('partnerName'),
    transcript: _optString('transcript'),

    // Backward compatibility and robustness:
    // If the 'isFavourite' field is missing or invalid, treat as not a favourite.
    isFavourite: _optBool('isFavourite', fallback: false),

    startTime: startTime,
    endTime: endTime,
  );
}
   // TODO: Maybe revert to below if the method above is bad, eitherway remove one of them.
/*   factory Recording.fromJson(Map<String, dynamic> json) {
    return Recording(
      title: json['title'] as String,
      partnerName: json['partnerName'] as String,
      startTime: DateTime.parse(json['startTime'] as String),
      endTime: DateTime.parse(json['endTime'] as String),
      isFavourite: json['isFavourite'] as bool,
      transcript: json['transcript'] as String,
      audioFilePath: json['audioFilePath'] as String,
      id: json['id'] as String,
    );
  } */

  /// Convert this object to a JSON map.
  Map<String, dynamic> toJson() {
    return {
      'title': _title,
      'partnerName': _partnerName,
      'startTime': _startTime.toIso8601String(),
      'endTime': _endTime.toIso8601String(),
      'isFavourite': _isFavourite,
      'transcript': _transcript,
      'audioFilePath': _audioFilePath,
      'id': _id,
    };
  }
}

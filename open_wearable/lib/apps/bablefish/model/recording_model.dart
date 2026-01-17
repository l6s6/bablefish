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
  }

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

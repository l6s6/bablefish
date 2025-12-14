/// This class represents a recording.
class Recording {
  final String _title;
  final String _partnerName;
  final DateTime _date;
  final bool _isFavourite;
  final String _transcript;
  final String _audioFilePath;
  final int _duration; //in seconds

  String get title => _title;
  String get partnerName => _partnerName;
  DateTime get date => _date;
  bool get isFavourite => _isFavourite;
  String get transcript => _transcript;
  String get audioFilePath => _audioFilePath;
  int get duration => _duration;

  const Recording({
    required String title,
    required String partnerName,
    required DateTime date,
    required bool isFavourite,
    required String transcript,
    required String audioFilePath,
    required int duration,
  })  : _title = title,
        _partnerName = partnerName,
        _date = date,
        _isFavourite = isFavourite,
        _transcript = transcript,
        _audioFilePath = audioFilePath,
        _duration = duration;

  /// Create a copy of this object with the given values replaced.
  Recording copyWith({
    String? title,
    String? partnerName,
    DateTime? date,
    bool? isFavourite,
    String? transcript,
    String? audioFilePath,
    int? duration,
  }) {
    return Recording(
      title: title ?? _title,
      partnerName: partnerName ?? _partnerName,
      date: date ?? _date,
      isFavourite: isFavourite ?? _isFavourite,
      transcript: transcript ?? _transcript,
      audioFilePath: audioFilePath ?? _audioFilePath,
      duration: duration ?? _duration,
    );
  }

  /// Create a new Recording object from a JSON map.
  factory Recording.fromJson(Map<String, dynamic> json) {
    return Recording(
      title: json['title'] as String,
      partnerName: json['partnerName'] as String,
      date: DateTime.parse(json['date'] as String),
      isFavourite: json['isFavourite'] as bool,
      transcript: json['transcript'] as String,
      audioFilePath: json['audioFilePath'] as String,
      duration: json['duration'] as int,
    );
  }

  /// Convert this object to a JSON map.
  Map<String, dynamic> toJson() {
    return {
      'title': _title,
      'partnerName': _partnerName,
      'date': _date.toIso8601String(),
      'isFavourite': _isFavourite,
      'transcript': _transcript,
      'audioFilePath': _audioFilePath,
      'duration': _duration,
    };
  }
}

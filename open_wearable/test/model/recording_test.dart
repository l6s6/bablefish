import 'package:flutter_test/flutter_test.dart';
import 'package:open_wearable/apps/bablefish/model/recording.dart';

/// Unit tests for the [Recording] model class.
void main() {
  group('Recording Model', () {
    late Recording testRecording;
    late DateTime testStartTime;
    late DateTime testEndTime;

    setUp(() {
      testStartTime = DateTime(2024, 1, 15, 10, 30);
      testEndTime = DateTime(2024, 1, 15, 11, 0);
      testRecording = Recording(
        title: 'Test Recording',
        partnerName: 'John Doe',
        startTime: testStartTime,
        endTime: testEndTime,
        isFavourite: false,
        transcript: 'This is a test transcript.',
        audioFilePath: '/path/to/audio.mp3',
        id: 'test-id-123',
      );
    });

    group('Constructor and Getters', () {
      test('should create a Recording with all required fields', () {
        expect(testRecording.title, 'Test Recording');
        expect(testRecording.partnerName, 'John Doe');
        expect(testRecording.startTime, testStartTime);
        expect(testRecording.endTime, testEndTime);
        expect(testRecording.isFavourite, false);
        expect(testRecording.transcript, 'This is a test transcript.');
        expect(testRecording.audioFilePath, '/path/to/audio.mp3');
        expect(testRecording.id, 'test-id-123');
      });
    });

    group('copyWith', () {
      test('should create a copy with specified fields updated', () {
        final newStart = DateTime(2024, 2, 1, 9, 0);
        final updated = testRecording.copyWith(
          title: 'Updated Title',
          isFavourite: true,
          startTime: newStart,
        );

        expect(updated.title, 'Updated Title');
        expect(updated.isFavourite, true);
        expect(updated.startTime, newStart);
        // Unchanged fields preserved
        expect(updated.partnerName, testRecording.partnerName);
        expect(updated.endTime, testRecording.endTime);
        expect(updated.transcript, testRecording.transcript);
        expect(updated.audioFilePath, testRecording.audioFilePath);
        expect(updated.id, testRecording.id);
      });

      test('should return identical values when called with no parameters', () {
        final copy = testRecording.copyWith();

        expect(copy.title, testRecording.title);
        expect(copy.partnerName, testRecording.partnerName);
        expect(copy.startTime, testRecording.startTime);
        expect(copy.endTime, testRecording.endTime);
        expect(copy.isFavourite, testRecording.isFavourite);
        expect(copy.transcript, testRecording.transcript);
        expect(copy.audioFilePath, testRecording.audioFilePath);
        expect(copy.id, testRecording.id);
      });
    });

    group('JSON Serialization', () {
      test('toJson should return correct map', () {
        final json = testRecording.toJson();

        expect(json['title'], 'Test Recording');
        expect(json['partnerName'], 'John Doe');
        expect(json['startTime'], testStartTime.toIso8601String());
        expect(json['endTime'], testEndTime.toIso8601String());
        expect(json['isFavourite'], false);
        expect(json['transcript'], 'This is a test transcript.');
        expect(json['audioFilePath'], '/path/to/audio.mp3');
        expect(json['id'], 'test-id-123');
      });

      test('fromJson should create correct Recording object', () {
        final json = {
          'title': 'JSON Recording',
          'partnerName': 'JSON Partner',
          'startTime': '2024-03-01T14:30:00.000',
          'endTime': '2024-03-01T15:00:00.000',
          'isFavourite': true,
          'transcript': 'JSON transcript.',
          'audioFilePath': '/json/path/audio.mp3',
          'id': 'json-id-789',
        };

        final recording = Recording.fromJson(json);

        expect(recording.title, 'JSON Recording');
        expect(recording.partnerName, 'JSON Partner');
        expect(recording.startTime, DateTime(2024, 3, 1, 14, 30));
        expect(recording.endTime, DateTime(2024, 3, 1, 15, 0));
        expect(recording.isFavourite, true);
        expect(recording.transcript, 'JSON transcript.');
        expect(recording.audioFilePath, '/json/path/audio.mp3');
        expect(recording.id, 'json-id-789');
      });

      test('toJson and fromJson should be reversible', () {
        final json = testRecording.toJson();
        final reconstructed = Recording.fromJson(json);

        expect(reconstructed.title, testRecording.title);
        expect(reconstructed.partnerName, testRecording.partnerName);
        expect(reconstructed.startTime, testRecording.startTime);
        expect(reconstructed.endTime, testRecording.endTime);
        expect(reconstructed.isFavourite, testRecording.isFavourite);
        expect(reconstructed.transcript, testRecording.transcript);
        expect(reconstructed.audioFilePath, testRecording.audioFilePath);
        expect(reconstructed.id, testRecording.id);
      });
    });
  });
}

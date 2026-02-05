import 'package:flutter_test/flutter_test.dart';
import 'package:open_wearable/apps/bablefish/model/recording.dart';

/// Unit tests for the [Recording] model class.
///
/// These tests verify the correct behavior of:
/// - Object construction with required fields
/// - Getter methods for all properties
/// - The [copyWith] method for creating modified copies
/// - JSON serialization and deserialization (toJson/fromJson)
void main() {
  /// Test group for the Recording model class.
  group('Recording Model', () {
    late Recording testRecording;
    late DateTime testStartTime;
    late DateTime testEndTime;

    /// Sets up the test fixtures before each test.
    /// Creates a sample Recording object with predefined values.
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

    /// Tests for the constructor and getter methods.
    group('Constructor and Getters', () {
      /// Verifies that a Recording is created with all required fields
      /// and that all getters return the expected values.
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

      /// Verifies that a Recording can be created with isFavourite set to true.
      test('should create a Recording with favourite set to true', () {
        final favouriteRecording = Recording(
          title: 'Favourite Recording',
          partnerName: 'Jane Doe',
          startTime: testStartTime,
          endTime: testEndTime,
          isFavourite: true,
          transcript: 'Favourite transcript.',
          audioFilePath: '/path/to/favourite.mp3',
          id: 'fav-id-456',
        );

        expect(favouriteRecording.isFavourite, true);
      });
    });

    /// Tests for the copyWith method which creates modified copies of a Recording.
    group('copyWith', () {
      /// Verifies that copyWith creates a new Recording with only the title changed,
      /// keeping all other properties unchanged.
      test('should create a copy with updated title', () {
        final updatedRecording = testRecording.copyWith(title: 'Updated Title');

        expect(updatedRecording.title, 'Updated Title');
        expect(updatedRecording.partnerName, testRecording.partnerName);
        expect(updatedRecording.startTime, testRecording.startTime);
        expect(updatedRecording.endTime, testRecording.endTime);
        expect(updatedRecording.isFavourite, testRecording.isFavourite);
        expect(updatedRecording.transcript, testRecording.transcript);
        expect(updatedRecording.audioFilePath, testRecording.audioFilePath);
        expect(updatedRecording.id, testRecording.id);
      });

      /// Verifies that copyWith correctly updates the partnerName property.
      test('should create a copy with updated partnerName', () {
        final updatedRecording =
            testRecording.copyWith(partnerName: 'New Partner');

        expect(updatedRecording.partnerName, 'New Partner');
        expect(updatedRecording.title, testRecording.title);
      });

      /// Verifies that copyWith correctly updates the isFavourite property.
      test('should create a copy with updated isFavourite', () {
        final updatedRecording = testRecording.copyWith(isFavourite: true);

        expect(updatedRecording.isFavourite, true);
      });

      /// Verifies that copyWith correctly updates the transcript property.
      test('should create a copy with updated transcript', () {
        final updatedRecording =
            testRecording.copyWith(transcript: 'New transcript content.');

        expect(updatedRecording.transcript, 'New transcript content.');
      });

      /// Verifies that copyWith correctly updates both startTime and endTime.
      test('should create a copy with updated times', () {
        final newStartTime = DateTime(2024, 2, 1, 9, 0);
        final newEndTime = DateTime(2024, 2, 1, 10, 0);

        final updatedRecording = testRecording.copyWith(
          startTime: newStartTime,
          endTime: newEndTime,
        );

        expect(updatedRecording.startTime, newStartTime);
        expect(updatedRecording.endTime, newEndTime);
      });

      /// Verifies that copyWith can update multiple properties at once.
      test('should create a copy with multiple updated fields', () {
        final updatedRecording = testRecording.copyWith(
          title: 'New Title',
          isFavourite: true,
          transcript: 'New transcript',
        );

        expect(updatedRecording.title, 'New Title');
        expect(updatedRecording.isFavourite, true);
        expect(updatedRecording.transcript, 'New transcript');
        expect(updatedRecording.partnerName, testRecording.partnerName);
      });

      /// Verifies that calling copyWith without parameters returns
      /// a Recording with identical values to the original.
      test('should create an identical copy when no parameters are provided',
          () {
        final copiedRecording = testRecording.copyWith();

        expect(copiedRecording.title, testRecording.title);
        expect(copiedRecording.partnerName, testRecording.partnerName);
        expect(copiedRecording.startTime, testRecording.startTime);
        expect(copiedRecording.endTime, testRecording.endTime);
        expect(copiedRecording.isFavourite, testRecording.isFavourite);
        expect(copiedRecording.transcript, testRecording.transcript);
        expect(copiedRecording.audioFilePath, testRecording.audioFilePath);
        expect(copiedRecording.id, testRecording.id);
      });
    });

    /// Tests for JSON serialization (toJson) and deserialization (fromJson).
    group('JSON Serialization', () {
      /// Verifies that toJson returns a map with all properties correctly serialized,
      /// including DateTime objects converted to ISO 8601 strings.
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

      /// Verifies that fromJson correctly parses a JSON map and creates
      /// a Recording object with all properties set correctly.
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

      /// Verifies that serialization is reversible: toJson followed by fromJson
      /// should produce a Recording with identical values.
      test('toJson and fromJson should be reversible', () {
        final json = testRecording.toJson();
        final reconstructedRecording = Recording.fromJson(json);

        expect(reconstructedRecording.title, testRecording.title);
        expect(reconstructedRecording.partnerName, testRecording.partnerName);
        expect(reconstructedRecording.startTime, testRecording.startTime);
        expect(reconstructedRecording.endTime, testRecording.endTime);
        expect(reconstructedRecording.isFavourite, testRecording.isFavourite);
        expect(reconstructedRecording.transcript, testRecording.transcript);
        expect(
          reconstructedRecording.audioFilePath,
          testRecording.audioFilePath,
        );
        expect(reconstructedRecording.id, testRecording.id);
      });

      /// Verifies that fromJson handles edge cases with empty string values.
      test('fromJson should handle edge case with empty strings', () {
        final json = {
          'title': '',
          'partnerName': '',
          'startTime': '2024-01-01T00:00:00.000',
          'endTime': '2024-01-01T00:00:00.000',
          'isFavourite': false,
          'transcript': '',
          'audioFilePath': '',
          'id': '',
        };

        final recording = Recording.fromJson(json);

        expect(recording.title, '');
        expect(recording.partnerName, '');
        expect(recording.transcript, '');
        expect(recording.audioFilePath, '');
        expect(recording.id, '');
      });
    });
  });
}

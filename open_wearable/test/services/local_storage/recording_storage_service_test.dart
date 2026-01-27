import 'package:flutter_test/flutter_test.dart';
import 'package:open_wearable/apps/bablefish/model/recording.dart';
import 'package:open_wearable/apps/bablefish/services/local_storage/recording_storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('RecordingStorageService', () {
    late RecordingStorageService service;

    setUp(() {
      service = RecordingStorageService();
    });

    tearDown(() async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
    });

    group('loadRecordings', () {
      /// Tests that an empty list is returned when no recordings are saved
      test('should return empty list when no recordings are saved', () async {
        SharedPreferences.setMockInitialValues({});

        final recordings = await service.loadRecordings();

        expect(recordings, isEmpty);
        expect(recordings, isA<List<Recording>>());
      });

      /// Tests successful loading of a single recording from SharedPreferences
      test('should load single recording from SharedPreferences', () async {
        SharedPreferences.setMockInitialValues({
          'recordings_key': [
            '{"id":"1","title":"Test Recording","partnerName":"John Doe","startTime":"2024-01-01T10:00:00.000","endTime":"2024-01-01T10:05:00.000","isFavourite":false,"transcript":"Test transcript","audioFilePath":"/path/to/audio.mp3"}',
          ],
        });

        final recordings = await service.loadRecordings();

        expect(recordings.length, 1);
        expect(recordings[0].id, '1');
        expect(recordings[0].title, 'Test Recording');
        expect(recordings[0].partnerName, 'John Doe');
        expect(recordings[0].isFavourite, false);
        expect(recordings[0].transcript, 'Test transcript');
        expect(recordings[0].audioFilePath, '/path/to/audio.mp3');
      });

      /// Tests successful loading of multiple recordings from SharedPreferences
      test('should load multiple recordings from SharedPreferences', () async {
        SharedPreferences.setMockInitialValues({
          'recordings_key': [
            '{"id":"1","title":"Recording 1","partnerName":"Alice","startTime":"2024-01-01T10:00:00.000","endTime":"2024-01-01T10:05:00.000","isFavourite":true,"transcript":"Transcript 1","audioFilePath":"/path/1.mp3"}',
            '{"id":"2","title":"Recording 2","partnerName":"Bob","startTime":"2024-01-02T10:00:00.000","endTime":"2024-01-02T10:10:00.000","isFavourite":false,"transcript":"Transcript 2","audioFilePath":"/path/2.mp3"}',
            '{"id":"3","title":"Recording 3","partnerName":"Charlie","startTime":"2024-01-03T10:00:00.000","endTime":"2024-01-03T10:15:00.000","isFavourite":true,"transcript":"Transcript 3","audioFilePath":"/path/3.mp3"}',
          ],
        });

        final recordings = await service.loadRecordings();

        expect(recordings.length, 3);
        expect(recordings[0].id, '1');
        expect(recordings[1].id, '2');
        expect(recordings[2].id, '3');
        expect(recordings[0].title, 'Recording 1');
        expect(recordings[1].title, 'Recording 2');
        expect(recordings[2].title, 'Recording 3');
        expect(recordings[0].partnerName, 'Alice');
        expect(recordings[1].partnerName, 'Bob');
        expect(recordings[2].partnerName, 'Charlie');
      });

      /// Tests that favourite status is correctly loaded
      test('should correctly load favourite status', () async {
        SharedPreferences.setMockInitialValues({
          'recordings_key': [
            '{"id":"1","title":"Favourite Recording","partnerName":"John","startTime":"2024-01-01T10:00:00.000","endTime":"2024-01-01T10:05:00.000","isFavourite":true,"transcript":"Test","audioFilePath":"/path.mp3"}',
            '{"id":"2","title":"Non-Favourite Recording","partnerName":"Jane","startTime":"2024-01-01T11:00:00.000","endTime":"2024-01-01T11:05:00.000","isFavourite":false,"transcript":"Test","audioFilePath":"/path2.mp3"}',
          ],
        });

        final recordings = await service.loadRecordings();

        expect(recordings[0].isFavourite, true);
        expect(recordings[1].isFavourite, false);
      });

      /// Tests that DateTime objects are correctly parsed from ISO8601 strings
      test('should correctly parse start and end times', () async {
        final startTime = DateTime(2024, 1, 1, 10, 0, 0);
        final endTime = DateTime(2024, 1, 1, 10, 5, 30);

        SharedPreferences.setMockInitialValues({
          'recordings_key': [
            '{"id":"1","title":"Test","partnerName":"John","startTime":"${startTime.toIso8601String()}","endTime":"${endTime.toIso8601String()}","isFavourite":false,"transcript":"Test","audioFilePath":"/path.mp3"}',
          ],
        });

        final recordings = await service.loadRecordings();

        expect(recordings[0].startTime, startTime);
        expect(recordings[0].endTime, endTime);
      });

      /// Tests error handling for invalid JSON - should return empty list
      test('should return empty list when JSON parsing fails', () async {
        SharedPreferences.setMockInitialValues({
          'recordings_key': ['invalid json data', '{"incomplete": "json"'],
        });

        final recordings = await service.loadRecordings();

        expect(recordings, isEmpty);
      });

      /// Tests graceful handling of corrupted JSON data
      test('should handle corrupted JSON gracefully', () async {
        SharedPreferences.setMockInitialValues({
          'recordings_key': ['}{invalid}'],
        });

        final recordings = await service.loadRecordings();

        expect(recordings, isEmpty);
      });

      /// Tests handling of JSON with missing required fields
      test('should return empty list when JSON has missing fields', () async {
        SharedPreferences.setMockInitialValues({
          'recordings_key': [
            '{"id":"1","title":"Test"}', // Missing required fields
          ],
        });

        final recordings = await service.loadRecordings();

        expect(recordings, isEmpty);
      });
    });

    group('saveRecordings', () {
      /// Tests saving an empty list to SharedPreferences
      test('should save empty list to SharedPreferences', () async {
        SharedPreferences.setMockInitialValues({});
        final emptyList = <Recording>[];

        await service.saveRecordings(emptyList);

        final prefs = await SharedPreferences.getInstance();
        final saved = prefs.getStringList('recordings_key');
        expect(saved, isEmpty);
      });

      /// Tests saving a single recording to SharedPreferences
      test('should save single recording to SharedPreferences', () async {
        SharedPreferences.setMockInitialValues({});
        final recording = Recording(
          id: '1',
          title: 'Test Recording',
          partnerName: 'John Doe',
          startTime: DateTime(2024, 1, 1, 10, 0),
          endTime: DateTime(2024, 1, 1, 10, 5),
          isFavourite: false,
          transcript: 'Test transcript',
          audioFilePath: '/path/to/audio.mp3',
        );

        await service.saveRecordings([recording]);

        final prefs = await SharedPreferences.getInstance();
        final saved = prefs.getStringList('recordings_key');
        expect(saved, isNotNull);
        expect(saved!.length, 1);
        expect(saved[0], contains('"id":"1"'));
        expect(saved[0], contains('"title":"Test Recording"'));
        expect(saved[0], contains('"partnerName":"John Doe"'));
        expect(saved[0], contains('"transcript":"Test transcript"'));
        expect(saved[0], contains('"audioFilePath":"/path/to/audio.mp3"'));
      });

      /// Tests saving multiple recordings to SharedPreferences
      test('should save multiple recordings to SharedPreferences', () async {
        SharedPreferences.setMockInitialValues({});
        final recordings = [
          Recording(
            id: '1',
            title: 'Recording 1',
            partnerName: 'Alice',
            startTime: DateTime(2024, 1, 1, 10, 0),
            endTime: DateTime(2024, 1, 1, 10, 5),
            isFavourite: true,
            transcript: 'Transcript 1',
            audioFilePath: '/path/1.mp3',
          ),
          Recording(
            id: '2',
            title: 'Recording 2',
            partnerName: 'Bob',
            startTime: DateTime(2024, 1, 2, 10, 0),
            endTime: DateTime(2024, 1, 2, 10, 10),
            isFavourite: false,
            transcript: 'Transcript 2',
            audioFilePath: '/path/2.mp3',
          ),
          Recording(
            id: '3',
            title: 'Recording 3',
            partnerName: 'Charlie',
            startTime: DateTime(2024, 1, 3, 10, 0),
            endTime: DateTime(2024, 1, 3, 10, 15),
            isFavourite: true,
            transcript: 'Transcript 3',
            audioFilePath: '/path/3.mp3',
          ),
        ];

        await service.saveRecordings(recordings);

        final prefs = await SharedPreferences.getInstance();
        final saved = prefs.getStringList('recordings_key');
        expect(saved, isNotNull);
        expect(saved!.length, 3);
      });

      /// Tests that DateTime is correctly serialized to ISO8601 format
      test('should serialize DateTime to ISO8601 format', () async {
        SharedPreferences.setMockInitialValues({});
        final startTime = DateTime(2024, 1, 1, 10, 0, 0);
        final endTime = DateTime(2024, 1, 1, 10, 5, 30);

        final recording = Recording(
          id: '1',
          title: 'Test',
          partnerName: 'John',
          startTime: startTime,
          endTime: endTime,
          isFavourite: false,
          transcript: 'Test',
          audioFilePath: '/path.mp3',
        );

        await service.saveRecordings([recording]);

        final prefs = await SharedPreferences.getInstance();
        final saved = prefs.getStringList('recordings_key');
        expect(saved![0], contains(startTime.toIso8601String()));
        expect(saved[0], contains(endTime.toIso8601String()));
      });

      /// Tests that favourite status is correctly saved
      test('should correctly save favourite status', () async {
        SharedPreferences.setMockInitialValues({});
        final favouriteRecording = Recording(
          id: '1',
          title: 'Favourite',
          partnerName: 'John',
          startTime: DateTime(2024, 1, 1),
          endTime: DateTime(2024, 1, 1, 0, 5),
          isFavourite: true,
          transcript: 'Test',
          audioFilePath: '/path.mp3',
        );

        await service.saveRecordings([favouriteRecording]);

        final prefs = await SharedPreferences.getInstance();
        final saved = prefs.getStringList('recordings_key');
        expect(saved![0], contains('"isFavourite":true'));
      });

      /// Tests that existing recordings are overwritten when saving new ones
      test('should overwrite existing recordings when saving', () async {
        SharedPreferences.setMockInitialValues({
          'recordings_key': [
            '{"id":"old","title":"Old Recording","partnerName":"OldPerson","startTime":"2024-01-01T10:00:00.000","endTime":"2024-01-01T10:05:00.000","isFavourite":false,"transcript":"Old","audioFilePath":"/old.mp3"}',
          ],
        });

        final newRecordings = [
          Recording(
            id: 'new',
            title: 'New Recording',
            partnerName: 'NewPerson',
            startTime: DateTime(2024, 1, 2, 10, 0),
            endTime: DateTime(2024, 1, 2, 10, 5),
            isFavourite: true,
            transcript: 'New',
            audioFilePath: '/new.mp3',
          ),
        ];

        await service.saveRecordings(newRecordings);

        final prefs = await SharedPreferences.getInstance();
        final saved = prefs.getStringList('recordings_key');
        expect(saved!.length, 1);
        expect(saved[0], contains('"id":"new"'));
        expect(saved[0], isNot(contains('"id":"old"')));
      });
    });

    group('addRecording', () {
      /// Tests adding a recording to an empty list
      test('should add recording to empty list', () async {
        SharedPreferences.setMockInitialValues({});
        final newRecording = Recording(
          id: '1',
          title: 'First Recording',
          partnerName: 'Alice',
          startTime: DateTime(2024, 1, 1, 10, 0),
          endTime: DateTime(2024, 1, 1, 10, 5),
          isFavourite: false,
          transcript: 'First transcript',
          audioFilePath: '/path/first.mp3',
        );

        await service.addRecording(newRecording);

        final prefs = await SharedPreferences.getInstance();
        final saved = prefs.getStringList('recordings_key');
        expect(saved, isNotNull);
        expect(saved!.length, 1);
        expect(saved[0], contains('"id":"1"'));
        expect(saved[0], contains('"title":"First Recording"'));
      });

      /// Tests adding a recording to an existing list of recordings
      test('should add recording to existing list', () async {
        SharedPreferences.setMockInitialValues({
          'recordings_key': [
            '{"id":"1","title":"Existing Recording","partnerName":"Bob","startTime":"2024-01-01T10:00:00.000","endTime":"2024-01-01T10:05:00.000","isFavourite":false,"transcript":"Existing","audioFilePath":"/existing.mp3"}',
          ],
        });

        final newRecording = Recording(
          id: '2',
          title: 'New Recording',
          partnerName: 'Charlie',
          startTime: DateTime(2024, 1, 2, 10, 0),
          endTime: DateTime(2024, 1, 2, 10, 5),
          isFavourite: true,
          transcript: 'New',
          audioFilePath: '/new.mp3',
        );

        await service.addRecording(newRecording);

        final prefs = await SharedPreferences.getInstance();
        final saved = prefs.getStringList('recordings_key');
        expect(saved!.length, 2);
        expect(saved[0], contains('"id":"1"'));
        expect(saved[1], contains('"id":"2"'));
      });

      /// Tests that existing recordings are preserved when adding a new one
      test('should preserve existing recordings when adding new one', () async {
        final existingRecordings = [
          Recording(
            id: '1',
            title: 'Recording 1',
            partnerName: 'Alice',
            startTime: DateTime(2024, 1, 1, 10, 0),
            endTime: DateTime(2024, 1, 1, 10, 5),
            isFavourite: false,
            transcript: 'Transcript 1',
            audioFilePath: '/path/1.mp3',
          ),
          Recording(
            id: '2',
            title: 'Recording 2',
            partnerName: 'Bob',
            startTime: DateTime(2024, 1, 2, 10, 0),
            endTime: DateTime(2024, 1, 2, 10, 5),
            isFavourite: true,
            transcript: 'Transcript 2',
            audioFilePath: '/path/2.mp3',
          ),
        ];

        SharedPreferences.setMockInitialValues({});
        await service.saveRecordings(existingRecordings);

        final newRecording = Recording(
          id: '3',
          title: 'Recording 3',
          partnerName: 'Charlie',
          startTime: DateTime(2024, 1, 3, 10, 0),
          endTime: DateTime(2024, 1, 3, 10, 5),
          isFavourite: false,
          transcript: 'Transcript 3',
          audioFilePath: '/path/3.mp3',
        );

        await service.addRecording(newRecording);

        final loadedRecordings = await service.loadRecordings();
        expect(loadedRecordings.length, 3);
        expect(loadedRecordings[0].id, '1');
        expect(loadedRecordings[1].id, '2');
        expect(loadedRecordings[2].id, '3');
      });

      /// Tests adding multiple recordings sequentially
      test('should add multiple recordings sequentially', () async {
        SharedPreferences.setMockInitialValues({});

        final recording1 = Recording(
          id: '1',
          title: 'Recording 1',
          partnerName: 'Alice',
          startTime: DateTime(2024, 1, 1, 10, 0),
          endTime: DateTime(2024, 1, 1, 10, 5),
          isFavourite: false,
          transcript: 'Transcript 1',
          audioFilePath: '/path/1.mp3',
        );

        final recording2 = Recording(
          id: '2',
          title: 'Recording 2',
          partnerName: 'Bob',
          startTime: DateTime(2024, 1, 2, 10, 0),
          endTime: DateTime(2024, 1, 2, 10, 5),
          isFavourite: true,
          transcript: 'Transcript 2',
          audioFilePath: '/path/2.mp3',
        );

        final recording3 = Recording(
          id: '3',
          title: 'Recording 3',
          partnerName: 'Charlie',
          startTime: DateTime(2024, 1, 3, 10, 0),
          endTime: DateTime(2024, 1, 3, 10, 5),
          isFavourite: false,
          transcript: 'Transcript 3',
          audioFilePath: '/path/3.mp3',
        );

        await service.addRecording(recording1);
        await service.addRecording(recording2);
        await service.addRecording(recording3);

        final loadedRecordings = await service.loadRecordings();
        expect(loadedRecordings.length, 3);
        expect(loadedRecordings[0].id, '1');
        expect(loadedRecordings[1].id, '2');
        expect(loadedRecordings[2].id, '3');
      });
    });

    group('Integration Tests', () {
      /// Tests the complete save and load workflow
      test('should save and load recordings correctly', () async {
        SharedPreferences.setMockInitialValues({});
        final recordings = [
          Recording(
            id: '1',
            title: 'Recording 1',
            partnerName: 'Alice',
            startTime: DateTime(2024, 1, 1, 10, 0),
            endTime: DateTime(2024, 1, 1, 10, 5),
            isFavourite: true,
            transcript: 'Transcript 1',
            audioFilePath: '/path/1.mp3',
          ),
          Recording(
            id: '2',
            title: 'Recording 2',
            partnerName: 'Bob',
            startTime: DateTime(2024, 1, 2, 10, 0),
            endTime: DateTime(2024, 1, 2, 10, 5),
            isFavourite: false,
            transcript: 'Transcript 2',
            audioFilePath: '/path/2.mp3',
          ),
        ];

        await service.saveRecordings(recordings);
        final loadedRecordings = await service.loadRecordings();

        expect(loadedRecordings.length, 2);
        expect(loadedRecordings[0].id, recordings[0].id);
        expect(loadedRecordings[0].title, recordings[0].title);
        expect(loadedRecordings[0].partnerName, recordings[0].partnerName);
        expect(loadedRecordings[0].isFavourite, recordings[0].isFavourite);
        expect(loadedRecordings[1].id, recordings[1].id);
        expect(loadedRecordings[1].title, recordings[1].title);
      });

      /// Tests adding a recording after initial save and loading all recordings
      test('should add recording and then load all recordings', () async {
        SharedPreferences.setMockInitialValues({});
        final recording1 = Recording(
          id: '1',
          title: 'Recording 1',
          partnerName: 'Alice',
          startTime: DateTime(2024, 1, 1, 10, 0),
          endTime: DateTime(2024, 1, 1, 10, 5),
          isFavourite: false,
          transcript: 'Transcript 1',
          audioFilePath: '/path/1.mp3',
        );
        final recording2 = Recording(
          id: '2',
          title: 'Recording 2',
          partnerName: 'Bob',
          startTime: DateTime(2024, 1, 2, 10, 0),
          endTime: DateTime(2024, 1, 2, 10, 5),
          isFavourite: true,
          transcript: 'Transcript 2',
          audioFilePath: '/path/2.mp3',
        );

        await service.saveRecordings([recording1]);
        await service.addRecording(recording2);
        final loadedRecordings = await service.loadRecordings();

        expect(loadedRecordings.length, 2);
        expect(loadedRecordings[0].id, '1');
        expect(loadedRecordings[1].id, '2');
      });

      /// Tests the complete workflow: initial empty state, save, add, and load
      test('should handle complete workflow: save, add, load', () async {
        SharedPreferences.setMockInitialValues({});

        var recordings = await service.loadRecordings();
        expect(recordings, isEmpty);

        final initialRecordings = [
          Recording(
            id: '1',
            title: 'Initial Recording',
            partnerName: 'Alice',
            startTime: DateTime(2024, 1, 1, 10, 0),
            endTime: DateTime(2024, 1, 1, 10, 5),
            isFavourite: false,
            transcript: 'Initial transcript',
            audioFilePath: '/path/initial.mp3',
          ),
        ];
        await service.saveRecordings(initialRecordings);
        recordings = await service.loadRecordings();
        expect(recordings.length, 1);

        final newRecording = Recording(
          id: '2',
          title: 'Added Recording',
          partnerName: 'Bob',
          startTime: DateTime(2024, 1, 2, 10, 0),
          endTime: DateTime(2024, 1, 2, 10, 5),
          isFavourite: true,
          transcript: 'Added transcript',
          audioFilePath: '/path/added.mp3',
        );
        await service.addRecording(newRecording);
        recordings = await service.loadRecordings();
        expect(recordings.length, 2);
        expect(recordings[1].id, '2');
      });

      /// Tests that all fields are preserved through save/load cycle
      test('should preserve all recording fields through save and load',
          () async {
        SharedPreferences.setMockInitialValues({});
        final originalRecording = Recording(
          id: 'test-id-123',
          title: 'Test Title',
          partnerName: 'Test Partner',
          startTime: DateTime(2024, 1, 15, 14, 30, 45),
          endTime: DateTime(2024, 1, 15, 14, 35, 50),
          isFavourite: true,
          transcript: 'This is a test transcript with special chars: äöü',
          audioFilePath: '/storage/recordings/test_audio_123.mp3',
        );

        await service.saveRecordings([originalRecording]);
        final loadedRecordings = await service.loadRecordings();

        expect(loadedRecordings.length, 1);
        final loadedRecording = loadedRecordings[0];
        expect(loadedRecording.id, originalRecording.id);
        expect(loadedRecording.title, originalRecording.title);
        expect(loadedRecording.partnerName, originalRecording.partnerName);
        expect(loadedRecording.startTime, originalRecording.startTime);
        expect(loadedRecording.endTime, originalRecording.endTime);
        expect(loadedRecording.isFavourite, originalRecording.isFavourite);
        expect(loadedRecording.transcript, originalRecording.transcript);
        expect(loadedRecording.audioFilePath, originalRecording.audioFilePath);
      });
    });

    group('Edge Cases', () {
      /// Tests handling of recordings with special characters in various fields
      test('should handle recordings with special characters', () async {
        SharedPreferences.setMockInitialValues({});
        final recording = Recording(
          id: '1',
          title: 'Test "Recording" with \'quotes\' and émojis 🎵',
          partnerName: 'John "JD" O\'Brien',
          startTime: DateTime(2024, 1, 1, 10, 0),
          endTime: DateTime(2024, 1, 1, 10, 5),
          isFavourite: true,
          transcript: 'Transcript with special chars: äöü ßÄÖÜ €£¥',
          audioFilePath: '/path/to/audio file with spaces.mp3',
        );

        await service.addRecording(recording);
        final loadedRecordings = await service.loadRecordings();

        expect(loadedRecordings.length, 1);
        expect(loadedRecordings[0].title, recording.title);
        expect(loadedRecordings[0].partnerName, recording.partnerName);
        expect(loadedRecordings[0].transcript, recording.transcript);
        expect(loadedRecordings[0].audioFilePath, recording.audioFilePath);
      });

      /// Tests handling of a very long list of recordings (100 items)
      test('should handle very long recording list', () async {
        SharedPreferences.setMockInitialValues({});
        final recordings = List.generate(
          100,
          (index) => Recording(
            id: 'id_$index',
            title: 'Recording $index',
            partnerName: 'Partner $index',
            startTime: DateTime(2024, 1, 1, 10, 0).add(Duration(days: index)),
            endTime: DateTime(2024, 1, 1, 10, 5).add(Duration(days: index)),
            isFavourite: index % 2 == 0,
            transcript: 'Transcript $index',
            audioFilePath: '/path/$index.mp3',
          ),
        );

        await service.saveRecordings(recordings);
        final loadedRecordings = await service.loadRecordings();

        expect(loadedRecordings.length, 100);
        expect(loadedRecordings.first.id, 'id_0');
        expect(loadedRecordings.last.id, 'id_99');
      });

      /// Tests handling of recordings with empty strings
      test('should handle recordings with empty strings', () async {
        SharedPreferences.setMockInitialValues({});
        final recording = Recording(
          id: '1',
          title: '',
          partnerName: '',
          startTime: DateTime(2024, 1, 1, 10, 0),
          endTime: DateTime(2024, 1, 1, 10, 5),
          isFavourite: false,
          transcript: '',
          audioFilePath: '',
        );

        await service.addRecording(recording);
        final loadedRecordings = await service.loadRecordings();

        expect(loadedRecordings.length, 1);
        expect(loadedRecordings[0].title, '');
        expect(loadedRecordings[0].partnerName, '');
        expect(loadedRecordings[0].transcript, '');
        expect(loadedRecordings[0].audioFilePath, '');
      });

      /// Tests handling of recordings with very long text fields
      test('should handle recordings with very long text fields', () async {
        SharedPreferences.setMockInitialValues({});
        final longText = 'A' * 10000; // 10000 characters
        final recording = Recording(
          id: '1',
          title: longText,
          partnerName: 'John',
          startTime: DateTime(2024, 1, 1, 10, 0),
          endTime: DateTime(2024, 1, 1, 10, 5),
          isFavourite: false,
          transcript: longText,
          audioFilePath: '/path.mp3',
        );

        await service.addRecording(recording);
        final loadedRecordings = await service.loadRecordings();

        expect(loadedRecordings.length, 1);
        expect(loadedRecordings[0].title.length, 10000);
        expect(loadedRecordings[0].transcript.length, 10000);
      });

      /// Tests handling of recordings spanning across midnight
      test('should handle recordings spanning across midnight', () async {
        SharedPreferences.setMockInitialValues({});
        final recording = Recording(
          id: '1',
          title: 'Late Night Recording',
          partnerName: 'Alice',
          startTime: DateTime(2024, 1, 1, 23, 55),
          endTime: DateTime(2024, 1, 2, 0, 10),
          isFavourite: false,
          transcript: 'Midnight transcript',
          audioFilePath: '/path.mp3',
        );

        await service.addRecording(recording);
        final loadedRecordings = await service.loadRecordings();

        expect(loadedRecordings.length, 1);
        expect(loadedRecordings[0].startTime.day, 1);
        expect(loadedRecordings[0].endTime.day, 2);
      });
    });
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:open_wearable/apps/bablefish/model/recording.dart';
import 'package:open_wearable/apps/bablefish/services/local_storage/recording_storage_service.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/recording_view_model.dart';

/// Mock class for the RecordingStorageService
class MockRecordingStorageService extends Mock implements RecordingStorageService {}
class FakeRecording extends Fake implements Recording {}

void main() {
  setUpAll(() {
    registerFallbackValue(FakeRecording());
    registerFallbackValue(<Recording>[]); 
  });
  group('RecordingViewModel', () {
    late MockRecordingStorageService mockStorageService;
    late RecordingViewModel viewModel;

    // Helper method to create dummy recordings
    Recording createRecording({
      required String id,
      required String title,
      required DateTime startTime,
      bool isFavourite = false,
    }) {
      return Recording(
        id: id,
        title: title,
        partnerName: 'TestPartner',
        startTime: startTime,
        endTime: startTime.add(const Duration(minutes: 5)),
        isFavourite: isFavourite,
        transcript: 'Test Transcript',
        audioFilePath: '/path/to/audio/$id.wav',
      );
    }

    final now = DateTime.now();
    final recOlder = createRecording(id: '1', title: 'Older', startTime: now.subtract(const Duration(days: 2)));
    final recNewer = createRecording(id: '2', title: 'Newer', startTime: now);
    final recFav = createRecording(id: '3', title: 'Fav', startTime: now.subtract(const Duration(days: 5)), isFavourite: true);

    setUp(() {
      mockStorageService = MockRecordingStorageService();
      
      // Default stubbing for saveRecordings (used in almost every method)
      when(() => mockStorageService.saveRecordings(any())).thenAnswer((_) async {});

      viewModel = RecordingViewModel(storageService: mockStorageService);
    });

    group('Initialization', () {
      test('should initialize with an empty list', () {
        expect(viewModel.recordings, isEmpty);
      });
    });

    group('fetchRecordings', () {
      test('should fetch, sort (favourites first, then newest), and notify listeners', () async {
        var notified = false;
        viewModel.addListener(() => notified = true);

        // Mocking the storage service to return our unsorted dummy data
        when(() => mockStorageService.loadRecordings())
            .thenAnswer((_) async => [recOlder, recFav, recNewer]);

        await viewModel.fetchRecordings();

        // Check if list was updated
        expect(viewModel.recordings.length, 3);
        
        // Check sorting: 1. Fav, 2. Newer, 3. Older
        expect(viewModel.recordings[0].id, '3'); // Fav (oldest date, but isFavourite wins)
        expect(viewModel.recordings[1].id, '2'); // Newer
        expect(viewModel.recordings[2].id, '1'); // Older

        expect(notified, isTrue);
        verify(() => mockStorageService.loadRecordings()).called(1);
      });
    });

    group('addRecording', () {
      test('should add recording, sort, save, and notify listeners', () async {
        var notified = false;
        viewModel.addListener(() => notified = true);

        // Pre-fill with one recording
        when(() => mockStorageService.loadRecordings())
            .thenAnswer((_) async => [recOlder]);
        await viewModel.fetchRecordings();

        // Reset notification flag after fetch
        notified = false;

        // Add a newer recording
        await viewModel.addRecording(recNewer);

        expect(viewModel.recordings.length, 2);
        // recNewer should be first because it's newer
        expect(viewModel.recordings.first.id, '2');
        
        expect(notified, isTrue);
        verify(() => mockStorageService.saveRecordings(any())).called(1); // Once during addRecording
      });
    });

    group('toggleFavourite', () {
      setUp(() async {
        when(() => mockStorageService.loadRecordings())
            .thenAnswer((_) async => [recNewer]);
        await viewModel.fetchRecordings();
      });

      test('should toggle favourite status, resort, and save', () async {
        // Initially not a favourite
        expect(viewModel.recordings.first.isFavourite, isFalse);

        await viewModel.toggleFavourite('2');

        // Should now be a favourite
        expect(viewModel.recordings.first.isFavourite, isTrue);
        verify(() => mockStorageService.saveRecordings(any())).called(1);
      });

      test('should do nothing if id is not found', () async {
        await viewModel.toggleFavourite('non-existent-id');
        verifyNever(() => mockStorageService.saveRecordings(any()));
      });
    });

    group('renameRecording', () {
      setUp(() async {
        when(() => mockStorageService.loadRecordings())
            .thenAnswer((_) async => [recOlder]);
        await viewModel.fetchRecordings();
      });

      test('should rename recording, trim whitespace, and save', () async {
        await viewModel.renameRecording('1', '  New Title  ');

        expect(viewModel.recordings.first.title, 'New Title');
        verify(() => mockStorageService.saveRecordings(any())).called(1);
      });

      test('should do nothing if new title is empty or only whitespace', () async {
        await viewModel.renameRecording('1', '   ');

        // Title should remain unchanged
        expect(viewModel.recordings.first.title, 'Older');
        verifyNever(() => mockStorageService.saveRecordings(any()));
      });

      test('should do nothing if id is not found', () async {
        await viewModel.renameRecording('non-existent-id', 'New Title');
        verifyNever(() => mockStorageService.saveRecordings(any()));
      });
    });

    group('deleteRecording', () {
      setUp(() async {
        when(() => mockStorageService.loadRecordings())
            .thenAnswer((_) async => [recOlder, recFav]);
        await viewModel.fetchRecordings();
      });

      test('should delete recording if it is not a favourite and save', () async {
        expect(viewModel.recordings.length, 2);

        await viewModel.deleteRecording('1'); // recOlder is not a favourite

        expect(viewModel.recordings.length, 1);
        expect(viewModel.recordings.first.id, '3'); // Only recFav should remain
        verify(() => mockStorageService.saveRecordings(any())).called(1);
      });

      test('should refuse to delete a favourite recording', () async {
        expect(viewModel.recordings.length, 2);

        await viewModel.deleteRecording('3'); // recFav IS a favourite

        // Length should still be 2
        expect(viewModel.recordings.length, 2);
        verifyNever(() => mockStorageService.saveRecordings(any()));
      });

      test('should do nothing if id is not found', () async {
        await viewModel.deleteRecording('non-existent-id');
        verifyNever(() => mockStorageService.saveRecordings(any()));
      });
    });

    group('exportRecording', () {
      test('should call exportRecording on the storage service', () async {
        when(() => mockStorageService.exportRecording(any()))
            .thenAnswer((_) async {});

        await viewModel.exportRecording(recOlder);

        verify(() => mockStorageService.exportRecording(recOlder)).called(1);
      });
    });
  });
}

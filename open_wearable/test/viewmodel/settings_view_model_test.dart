import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:open_wearable/apps/bablefish/model/languages.dart';
import 'package:open_wearable/apps/bablefish/model/user.dart';
import 'package:open_wearable/apps/bablefish/services/local_storage/user_settings_storage_service.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/settings_view_model.dart';

/// Mock class for the Storage Service
class MockUserSettingsStorageService extends Mock implements UserSettingsStorageService{}

/// Unit tests for the [SettingsViewModel] class.
void main() {
  /// Test group for the Settings Viewmodel
  group('settings viewmodel', () {
    late SettingsViewModel settingsViewModel;
    late MockUserSettingsStorageService mockUserSettingsStorageService;
    late User initialUser;

    setUp(() {
      mockUserSettingsStorageService = MockUserSettingsStorageService();

      initialUser = const User(
        userId: 'user-123',
        username: 'TestUser',
        ltToken: 'testToken',
        language: Languages.english,
        allowRecording: true,
        ttsVolume: 80,
      );

      settingsViewModel = SettingsViewModel(
          storageService: mockUserSettingsStorageService,
          user: initialUser,
      );
    });
    
    /// Tests for the constructor and getter methods.
    group('Constructor and Getters', () {
      test('Should initialize with provided user' , () {
        expect(settingsViewModel.user, initialUser);
        expect(settingsViewModel.user.userId, 'user-123');
      });
    });

    /// Tests for the loadSettings method.
    group('loadSettings', () {
      test('should update user and notify listeners when loading from storage', () async {
        final storedUser = User(
          userId: 'stored-id',
          username: 'storedUser',
          ltToken: 'testToken',
          language: Languages.english,
          allowRecording: true,
          ttsVolume: 80,
        );
        when(() => mockUserSettingsStorageService.loadSettings())
            .thenAnswer((_) async => storedUser);
        bool notified = false;
        settingsViewModel.addListener(() => notified = true);

        await settingsViewModel.loadSettings();

        expect(settingsViewModel.user, storedUser);
        expect(notified, true);
        verify(() => mockUserSettingsStorageService.loadSettings()).called(1);
      });
    });
    
    /// Tests for updateSettings method
    group('updateSettings', () {
      test('should update local user, save to local storage and notify listeners', () async {
        final updatedUser = User(
          userId: initialUser.userId,
          username: 'NewName',
          ltToken: initialUser.ltToken,
          language: Languages.german,
          allowRecording: true,
          ttsVolume: 90,
        );

        when(() => mockUserSettingsStorageService.saveSettings(updatedUser))
            .thenAnswer((_) async => {});

        bool notified = false;
        settingsViewModel.addListener(() => notified = true);

        await settingsViewModel.updateSettings(updatedUser);

        expect(settingsViewModel.user, updatedUser);
        expect(settingsViewModel.user.username, 'NewName');
        expect(notified, isTrue);
        verify(() => mockUserSettingsStorageService.saveSettings(updatedUser)).called(1);
      });
    });

    /// Test for Error handling
    group('Error Handling', () {
      test('should propagate error if storage service fails during load', () async {
        when(() => mockUserSettingsStorageService.loadSettings())
            .thenThrow(Exception('Storage Error'));

        expect(() => settingsViewModel.loadSettings(), throwsException);
      });
    });
  });
}

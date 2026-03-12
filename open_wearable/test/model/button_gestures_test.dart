import 'package:flutter_test/flutter_test.dart';
import 'package:open_wearable/apps/bablefish/model/button_gestures.dart';

/// Unit tests for the [ButtonGestures] enum.
void main() {
  group('ButtonGestures Enum', () {
    group('Enum Values', () {
      test('should have exactly 3 gesture values', () {
        expect(ButtonGestures.values.length, 3);
      });

      test('should contain none, singleClick, and doubleClick', () {
        expect(ButtonGestures.values, contains(ButtonGestures.none));
        expect(ButtonGestures.values, contains(ButtonGestures.singleClick));
        expect(ButtonGestures.values, contains(ButtonGestures.doubleClick));
      });
    });

    group('Enum Names and Parsing', () {
      test('should have correct string names', () {
        expect(ButtonGestures.none.name, 'none');
        expect(ButtonGestures.singleClick.name, 'singleClick');
        expect(ButtonGestures.doubleClick.name, 'doubleClick');
      });

      test('should parse from string names', () {
        expect(ButtonGestures.values.byName('none'), ButtonGestures.none);
        expect(
          ButtonGestures.values.byName('singleClick'),
          ButtonGestures.singleClick,
        );
        expect(
          ButtonGestures.values.byName('doubleClick'),
          ButtonGestures.doubleClick,
        );
      });

      test('should throw ArgumentError for invalid gesture names', () {
        expect(
          () => ButtonGestures.values.byName('tripleClick'),
          throwsArgumentError,
        );
      });
    });

    group('Equality', () {
      test('same gesture values should be equal', () {
        expect(ButtonGestures.singleClick, equals(ButtonGestures.singleClick));
        expect(
          ButtonGestures.singleClick,
          isNot(equals(ButtonGestures.doubleClick)),
        );
      });
    });
  });
}

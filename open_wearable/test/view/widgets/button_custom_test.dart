import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_wearable/apps/bablefish/view/widgets/button_custom.dart';

void main() {
  Widget buildButton({
    required String text,
    required bool isPrimary,
    VoidCallback? onPressed,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: CustomButton(
          text: text,
          isPrimary: isPrimary,
          onPressed: onPressed ?? () {},
        ),
      ),
    );
  }

  group('CustomButton', () {
    testWidgets('renders text correctly', (WidgetTester tester) async {
      await tester.pumpWidget(buildButton(text: 'Hello', isPrimary: true));

      expect(find.text('Hello'), findsOneWidget);
    });

    testWidgets('renders as ElevatedButton', (WidgetTester tester) async {
      await tester.pumpWidget(buildButton(text: 'Test', isPrimary: true));

      expect(find.byType(ElevatedButton), findsOneWidget);
    });

    testWidgets('has correct fixed size', (WidgetTester tester) async {
      await tester.pumpWidget(buildButton(text: 'Test', isPrimary: true));

      final sizedBox = tester.widget<SizedBox>(find.byType(SizedBox).first);
      expect(sizedBox.height, equals(70.0));
      expect(sizedBox.width, equals(200.0));
    });

    testWidgets('primary button has dark background',
        (WidgetTester tester) async {
      await tester.pumpWidget(buildButton(text: 'Primary', isPrimary: true));

      final button = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
      final style = button.style!;
      final color = style.backgroundColor?.resolve({});
      expect(color, equals(Colors.grey[800]));
    });

    testWidgets('primary button has white text', (WidgetTester tester) async {
      await tester.pumpWidget(buildButton(text: 'Primary', isPrimary: true));

      final text = tester.widget<Text>(find.text('Primary'));
      expect(text.style?.color, equals(Colors.white));
    });

    testWidgets('secondary button has light background',
        (WidgetTester tester) async {
      await tester.pumpWidget(buildButton(text: 'Secondary', isPrimary: false));

      final button = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
      final style = button.style!;
      final color = style.backgroundColor?.resolve({});
      expect(color, equals(Colors.grey[200]));
    });

    testWidgets('secondary button has dark text', (WidgetTester tester) async {
      await tester.pumpWidget(buildButton(text: 'Secondary', isPrimary: false));

      final text = tester.widget<Text>(find.text('Secondary'));
      expect(text.style?.color, equals(Colors.grey[800]));
    });

    testWidgets('has correct font size', (WidgetTester tester) async {
      await tester.pumpWidget(buildButton(text: 'Test', isPrimary: true));

      final text = tester.widget<Text>(find.text('Test'));
      expect(text.style?.fontSize, equals(18.0));
    });

    testWidgets('calls onPressed when tapped', (WidgetTester tester) async {
      bool wasTapped = false;

      await tester.pumpWidget(
        buildButton(
          text: 'Tap me',
          isPrimary: true,
          onPressed: () => wasTapped = true,
        ),
      );

      await tester.tap(find.byType(ElevatedButton));
      await tester.pump();

      expect(wasTapped, isTrue);
    });

    testWidgets('onPressed can be called multiple times',
        (WidgetTester tester) async {
      int tapCount = 0;

      await tester.pumpWidget(
        buildButton(
          text: 'Tap me',
          isPrimary: true,
          onPressed: () => tapCount++,
        ),
      );

      await tester.tap(find.byType(ElevatedButton));
      await tester.tap(find.byType(ElevatedButton));
      await tester.tap(find.byType(ElevatedButton));
      await tester.pump();

      expect(tapCount, equals(3));
    });
  });
}

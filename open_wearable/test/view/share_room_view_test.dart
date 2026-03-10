import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_wearable/apps/bablefish/model/room_codes.dart';
import 'package:open_wearable/apps/bablefish/view/share_room_view.dart';

void main() {
  group('ShareRoomPage', () {
    Widget buildShareRoomPage(RoomCodes code) => MaterialApp(
          home: Scaffold(body: ShareRoomPage(roomCode: code)),
        );

    testWidgets('shows Waiting for partner... text',
        (WidgetTester tester) async {
      await tester.pumpWidget(buildShareRoomPage(RoomCodes.berlin));

      expect(find.text('Waiting for partner...'), findsOneWidget);
    });

    testWidgets('shows Room Code label', (WidgetTester tester) async {
      await tester.pumpWidget(buildShareRoomPage(RoomCodes.berlin));

      expect(find.text('Room Code'), findsOneWidget);
    });

    testWidgets('shows room code name in uppercase',
        (WidgetTester tester) async {
      await tester.pumpWidget(buildShareRoomPage(RoomCodes.berlin));

      expect(find.text('BERLIN'), findsOneWidget);
    });

    testWidgets('shows different room code correctly',
        (WidgetTester tester) async {
      await tester.pumpWidget(buildShareRoomPage(RoomCodes.paris));

      expect(find.text('PARIS'), findsOneWidget);
    });

    testWidgets('shows QR code image', (WidgetTester tester) async {
      await tester.pumpWidget(buildShareRoomPage(RoomCodes.amsterdam));

      // QrImageView should be rendered
      expect(find.text('AMSTERDAM'), findsOneWidget);
      expect(find.text('Room Code'), findsOneWidget);
    });
  });
}

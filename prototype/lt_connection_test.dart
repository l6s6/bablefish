import 'package:flutter_test/flutter_test.dart';
import 'package:open_wearable/apps/bablefish/model/services/translator/lt_connection.dart';

void main() {
  group('LTConnection (LIVE) - id retrieval', () {
    test(
      'contacts the real server and retrieves session/stream ids',
          () async {
        final conn = LTConnection();
        await conn.init();

        expect(conn.sessionId, isNotNull);
        expect(conn.streamId, isNotNull);

        expect(conn.sessionId!.trim(), isNotEmpty);
        expect(conn.streamId!.trim(), isNotEmpty);
      },
      timeout: const Timeout(Duration(seconds: 20)),
    );
  });
}

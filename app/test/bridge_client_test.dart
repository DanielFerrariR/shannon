import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shannon/api/bridge_client.dart';
import 'package:shannon/api/connection.dart';

const _conn = BridgeConnection(host: '127.0.0.1', port: 7801, token: 't');

http.Response _replay(String text, {String tag = '"a"'}) => http.Response(
  jsonEncode({
    'ok': true,
    'result': {'text': text},
  }),
  200,
  headers: {'etag': tag},
);

void main() {
  test(
    'an unchanged screen comes back as a 304 and reuses the last one',
    () async {
      final sent = <String?>[];
      final client = BridgeClient(
        _conn,
        client: MockClient((req) async {
          sent.add(req.headers['if-none-match']);
          return sent.length == 1 ? _replay('hello') : http.Response('', 304);
        }),
      );
      expect((await client.replay('S1'))['text'], 'hello');
      expect((await client.replay('S1'))['text'], 'hello');
      expect(sent, [null, '"a"']);
      expect(client.lastAnswer, isNotNull);
    },
  );

  test('each terminal has its own tag', () async {
    final sent = <String?>[];
    final client = BridgeClient(
      _conn,
      client: MockClient((req) async {
        sent.add(req.headers['if-none-match']);
        return _replay('x', tag: '"${sent.length}"');
      }),
    );
    await client.replay('S1');
    await client.replay('S2');
    await client.replay('S1');
    expect(sent, [null, null, '"1"']);
  });

  test('a changed screen replaces the one kept', () async {
    var n = 0;
    final client = BridgeClient(
      _conn,
      client: MockClient((req) async {
        n++;
        if (n == 3) return http.Response('', 304);
        return _replay('v$n', tag: '"$n"');
      }),
    );
    expect((await client.replay('S1'))['text'], 'v1');
    expect((await client.replay('S1'))['text'], 'v2');
    expect((await client.replay('S1'))['text'], 'v2');
  });

  test(
    'a network failure is a BridgeException, with no answer recorded',
    () async {
      final client = BridgeClient(
        _conn,
        client: MockClient((req) async => throw http.ClientException('down')),
      );
      await expectLater(client.replay('S1'), throwsA(isA<BridgeException>()));
      expect(client.lastAnswer, isNull);
    },
  );

  testWidgets('a connection that never opens times out instead of hanging', (
    tester,
  ) async {
    final client = BridgeClient(
      _conn,
      client: MockClient((req) => Completer<http.Response>().future),
    );
    Object? error;
    unawaited(client.state().then((_) {}, onError: (Object e) => error = e));
    await tester.pump(const Duration(seconds: 11));
    expect(error, isNull);
    await tester.pump(const Duration(seconds: 2));
    expect(error, isA<BridgeException>());
    expect((error! as BridgeException).message, contains('Timed out'));
  });
}

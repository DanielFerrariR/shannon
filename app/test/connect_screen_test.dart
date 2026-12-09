import 'package:flutter_test/flutter_test.dart';
import 'package:shannon/screens/connect_screen.dart';

void main() {
  group('pairingTarget', () {
    test('a setup link in the Mac field needs no token field', () {
      final c = pairingTarget(
        host: 'cmux-bridge://mac.example.ts.net:7801?token=abc123',
        port: '7799',
        token: '',
      )!;
      expect((c.host, c.port, c.token), ('mac.example.ts.net', 7801, 'abc123'));
    });

    test("a setup link's own token wins over the token field", () {
      final c = pairingTarget(
        host: 'cmux-bridge://mac:7799?token=fromlink',
        port: '7799',
        token: 'typed',
      )!;
      expect(c.token, 'fromlink');
    });

    test('a broken setup link is refused', () {
      expect(
        pairingTarget(host: 'cmux-bridge://mac:7799', port: '', token: 'x'),
        isNull,
      );
    });

    test('typed fields need both a Mac and a token', () {
      expect(pairingTarget(host: 'mac', port: '7799', token: ''), isNull);
      expect(pairingTarget(host: '', port: '7799', token: 't'), isNull);
      final c = pairingTarget(host: 'mac', port: 'x', token: 't')!;
      expect((c.host, c.port, c.token), ('mac', 7799, 't'));
    });
  });
}

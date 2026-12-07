import 'package:flutter_test/flutter_test.dart';
import 'package:shannon/views/browser_toolbar.dart';

void main() {
  group('the address field while reading', () {
    test('shows the site, without www', () {
      expect(addressLabel('https://www.example.com/a/b?c=1'), 'example.com');
      expect(
        addressLabel('https://en.wikipedia.org/wiki/Tide'),
        'en.wikipedia.org',
      );
    });

    test('keeps the port of a local server', () {
      expect(addressLabel('http://localhost:3000/app'), 'localhost:3000');
    });

    test('shows a URL without a host as it is', () {
      expect(addressLabel('about:blank'), 'about:blank');
      expect(addressLabel(null), '');
    });
  });

  group('a typed address', () {
    test('opens over https by default', () {
      expect(addressToUrl(' example.com '), 'https://example.com');
    });

    test('keeps a scheme that was typed', () {
      expect(addressToUrl('http://example.com'), 'http://example.com');
    });

    test('opens a server on the Mac over http', () {
      expect(addressToUrl('localhost:3000'), 'http://localhost:3000');
      expect(addressToUrl('127.0.0.1/x'), 'http://127.0.0.1/x');
      expect(addressToUrl('localhostel.com'), 'https://localhostel.com');
    });
  });
}

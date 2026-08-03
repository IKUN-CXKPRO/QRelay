import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('web CSP permits only same-origin and local blob connections', () async {
    final String html = await File('web/index.html').readAsString();
    final RegExpMatch? meta = RegExp(
      r'<meta\s+http-equiv="Content-Security-Policy"\s+content="([^"]+)"',
      caseSensitive: false,
    ).firstMatch(html);
    if (meta == null) {
      fail('web/index.html must declare a Content-Security-Policy meta tag.');
    }

    final List<String> connectDirectives = meta
        .group(1)!
        .split(';')
        .map((String directive) => directive.trim())
        .where((String directive) => directive.startsWith('connect-src '))
        .toList(growable: false);

    expect(connectDirectives, hasLength(1));
    final List<String> sources = connectDirectives.single
        .split(RegExp(r'\s+'))
        .skip(1)
        .toList(growable: false);
    expect(sources, unorderedEquals(<String>["'self'", 'blob:']));
  });
}

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_core/serenity_core.dart';
import 'package:serenity_core/testing.dart';

void main() {
  late FakeUrlLauncherPort port;
  late SafeLauncher launcher;

  setUp(() {
    Log.clear();
    port = FakeUrlLauncherPort();
    launcher = SafeLauncher(port: port);
  });

  LinkRefusal? refusalOf(Result<void> r) => switch (r) {
    Error(error: LinkRefused(:final reason)) => reason,
    _ => null,
  };

  group('schemes', () {
    test('defaults open: https, market, mailto', () async {
      for (final link in [
        'https://example.org/a?b=c',
        'HTTPS://EXAMPLE.ORG',
        'market://details?id=app.serenityapps.units',
        'mailto:hello@example.org',
      ]) {
        expect(
          await launcher.open(Uri.parse(link)),
          isA<Ok<void>>(),
          reason: link,
        );
      }
      expect(port.launched, hasLength(4));
    });

    test(
      'http, tel, sms and geo open only when the call allows them',
      () async {
        for (final link in [
          'http://example.org',
          'tel:+5541999990000',
          'sms:+5541999990000?body=Hi, there %231',
          'geo:-25.43,-49.27',
        ]) {
          final uri = Uri.parse(link);
          expect(
            refusalOf(await launcher.open(uri)),
            LinkRefusal.scheme,
            reason: link,
          );
          expect(
            await launcher.open(uri, allowedSchemes: {uri.scheme}),
            isA<Ok<void>>(),
            reason: link,
          );
        }
        expect(port.launched, hasLength(4));
      },
    );

    test('dangerous schemes are refused whatever the call allows', () async {
      for (final link in [
        'intent://scan/#Intent;scheme=zxing;end',
        'javascript:alert(1)',
        'file:///data/data/app/secret',
        'content://com.android.contacts/contacts',
        'data:text/html,<script>alert(1)</script>',
        'ftp://example.org',
        'smsto:123',
        'itms-services://?action=download-manifest',
      ]) {
        final uri = Uri.parse(link);
        final result = await launcher.open(
          uri,
          allowedSchemes: {uri.scheme, ...SafeLauncher.optionalSchemes},
        );
        expect(refusalOf(result), LinkRefusal.scheme, reason: link);
      }
      expect(port.launched, isEmpty);
      expect(Log.recent.last, 'INFO Link refused (scheme), scheme other');
    });

    test('a call can narrow the defaults', () async {
      expect(
        refusalOf(
          await launcher.open(
            Uri.parse('https://example.org'),
            allowedSchemes: {'mailto'},
          ),
        ),
        LinkRefusal.scheme,
      );
    });

    test('allowed schemes match in any case', () async {
      expect(
        await launcher.open(Uri.parse('tel:123'), allowedSchemes: {'TEL'}),
        isA<Ok<void>>(),
      );
    });

    test('no scheme or no host is malformed', () async {
      for (final uri in [
        Uri.parse('example.org/path'),
        Uri.parse('https:/path-only'),
        Uri(scheme: 'http', path: 'x'),
      ]) {
        expect(
          refusalOf(
            await launcher.open(uri, allowedSchemes: {'http', 'https'}),
          ),
          LinkRefusal.malformed,
          reason: '$uri',
        );
      }
    });
  });

  group('phone service codes', () {
    const both = {'tel', 'sms'};

    test('refused for tel and sms whatever the call allows', () async {
      for (final link in [
        'tel:*#06#',
        'tel:*%2306%23',
        'tel:%2A21%2A123%23',
        'tel:##002#',
        'tel:123,456',
        'tel:123;ext=9',
        'tel:123p456',
        'tel:123W456',
        'tel:123?x=*',
        'sms:*#21#',
        'sms:12%2C3',
        'sms:123p?body=hi',
      ]) {
        final uri = Uri.parse(link);
        expect(SafeLauncher.isServiceCode(uri), isTrue, reason: link);
        expect(
          refusalOf(await launcher.open(uri, allowedSchemes: both)),
          LinkRefusal.serviceCode,
          reason: link,
        );
      }
      expect(port.launched, isEmpty);
    });

    test('plain numbers pass, and an sms body may hold anything', () async {
      for (final link in [
        'tel:+55 41 99999-0000',
        'tel:(41)%2099999-0000',
        'sms:+5541999990000',
        'sms:123?body=*%23,;pw',
      ]) {
        final uri = Uri.parse(link);
        expect(SafeLauncher.isServiceCode(uri), isFalse, reason: link);
        expect(
          await launcher.open(uri, allowedSchemes: both),
          isA<Ok<void>>(),
          reason: link,
        );
      }
    });

    test('other schemes are never service codes', () {
      expect(
        SafeLauncher.isServiceCode(Uri.parse('https://a.b/*#,;pw')),
        isFalse,
      );
    });

    test('check gives the refusal without opening', () {
      expect(
        SafeLauncher.check(Uri.parse('tel:*#06#'), allowedSchemes: both),
        LinkRefusal.serviceCode,
      );
      expect(SafeLauncher.check(Uri.parse('https://a.b')), isNull);
    });
  });

  group('untrusted links', () {
    final link = Uri.parse('https://example.org/menu');

    test('refused without a confirm step', () async {
      expect(
        refusalOf(await launcher.open(link, untrusted: true)),
        LinkRefusal.unconfirmed,
      );
      expect(port.launched, isEmpty);
    });

    test('open after the user confirms, stay shut when they decline', () async {
      final asked = <Uri>[];
      var answer = true;
      final confirming = SafeLauncher(
        port: port,
        confirm: (uri) async {
          asked.add(uri);
          return answer;
        },
      );
      expect(await confirming.open(link, untrusted: true), isA<Ok<void>>());
      answer = false;
      expect(
        refusalOf(await confirming.open(link, untrusted: true)),
        LinkRefusal.declined,
      );
      expect(asked, [link, link]);
      expect(port.launched, [link]);
    });

    test(
      'confirmed: true skips the step (the caller showed its own)',
      () async {
        expect(
          await launcher.open(link, untrusted: true, confirmed: true),
          isA<Ok<void>>(),
        );
      },
    );

    test('policy is checked before asking', () async {
      var asked = false;
      final confirming = SafeLauncher(
        port: port,
        confirm: (_) async => asked = true,
      );
      await confirming.open(Uri.parse('javascript:x'), untrusted: true);
      expect(asked, isFalse);
    });
  });

  group('launch', () {
    test('no app to open it', () async {
      port.opens = false;
      final result = await launcher.open(Uri.parse('mailto:a@b.c'));
      expect((result as Error<void>).error, isA<LinkNotOpened>());
      expect(Log.recent.single, 'INFO No app opened a mailto link');
    });

    test(
      'a platform failure comes back as an error, logged without the address',
      () async {
        final failing = SafeLauncher(port: _ThrowingPort());
        final result = await failing.open(
          Uri.parse('https://secret.example/token'),
        );
        expect((result as Error<void>).error, isA<PlatformException>());
        expect(
          Log.recent.single,
          startsWith('WARN Opening a https link failed'),
        );
        expect(Log.recent.join(), isNot(contains('secret')));
      },
    );

    test('exceptions name their reason', () {
      expect(
        const LinkRefused(LinkRefusal.serviceCode).toString(),
        'LinkRefused(serviceCode)',
      );
      expect(const LinkNotOpened().toString(), 'LinkNotOpened()');
    });
  });
}

class _ThrowingPort implements UrlLauncherPort {
  @override
  Future<bool> launch(Uri uri) async =>
      throw PlatformException(code: 'ACTIVITY_NOT_FOUND');
}

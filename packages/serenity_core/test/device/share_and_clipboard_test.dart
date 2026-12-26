import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_core/serenity_core.dart';
import 'package:serenity_core/testing.dart';
import 'package:share_plus/share_plus.dart';

void main() {
  setUp(Log.clear);

  group('SystemShareService', () {
    late _FakeSharePort port;
    late SystemShareService service;

    setUp(() {
      port = _FakeSharePort();
      service = SystemShareService(port: port);
    });

    test('shares text with the iPad origin', () async {
      const origin = Rect.fromLTWH(10, 20, 48, 48);
      final result = await service.shareText('42 km = 26.1 mi', origin: origin);
      expect((result as Ok<ShareOutcome>).value, ShareOutcome.shared);
      expect(port.params.single.text, '42 km = 26.1 mi');
      expect(port.params.single.sharePositionOrigin, origin);
      expect(port.params.single.files, isNull);
    });

    test(
      'shares files from bytes and paths under their suggested names',
      () async {
        final bytes = Uint8List.fromList([1, 2, 3]);
        await service.shareFiles([
          ShareFile.bytes(bytes, mime: 'application/json', name: 'export.json'),
          const ShareFile.path(
            '/tmp/work/1/a.png',
            mime: 'image/png',
            name: 'code.png',
          ),
        ]);
        final params = port.params.single;
        expect(params.fileNameOverrides, ['export.json', 'code.png']);
        expect(params.files![0].mimeType, 'application/json');
        expect(await params.files![0].readAsBytes(), bytes);
        expect(params.files![1].path, '/tmp/work/1/a.png');
        expect(params.files![1].mimeType, 'image/png');
      },
    );

    test('shareFile shares one file', () async {
      final path = ['/tmp', 'a.csv'].join('/'); // built at run time: covered
      await service.shareFile(
        ShareFile.path(path, mime: 'text/csv', name: 'a.csv'),
      );
      expect(port.params.single.files, hasLength(1));
    });

    test('maps every share_plus status', () async {
      for (final (status, outcome) in [
        (ShareResultStatus.success, ShareOutcome.shared),
        (ShareResultStatus.dismissed, ShareOutcome.dismissed),
        (ShareResultStatus.unavailable, ShareOutcome.unknown),
      ]) {
        port.result = ShareResult('', status);
        expect(
          (await service.shareText('x') as Ok<ShareOutcome>).value,
          outcome,
        );
      }
    });

    test('a platform failure comes back as an error', () async {
      port.error = PlatformException(code: 'sharePositionOrigin');
      final result = await service.shareText('x');
      expect((result as Error<ShareOutcome>).error, port.error);
      expect(Log.recent.single, startsWith('WARN Share sheet failed'));
    });

    test('empty text or no files is a programming error', () {
      expect(() => service.shareText(''), throwsArgumentError);
      expect(() => service.shareFiles(const []), throwsArgumentError);
    });

    test('ShareFile.toString keeps names and paths out of logs', () {
      expect(
        const ShareFile.path(
          '/secret/path',
          mime: 'text/csv',
          name: 'Bob.csv',
        ).toString(),
        'ShareFile(text/csv)',
      );
    });
  });

  group('SystemClipboardService', () {
    late _FakeClipboardPort port;
    late SystemClipboardService service;

    setUp(() {
      port = _FakeClipboardPort();
      service = SystemClipboardService(port: port);
    });

    test('plain copy', () async {
      expect(await service.copy('26.1'), isA<Ok<void>>());
      expect(port.plain, ['26.1']);
      expect(port.sensitive, isEmpty);
    });

    test('sensitive copy goes through the native channel', () async {
      expect(await service.copy('hunter2', sensitive: true), isA<Ok<void>>());
      expect(port.sensitive, ['hunter2']);
      expect(port.plain, isEmpty);
    });

    test(
      'without the native handler, a sensitive copy falls back and logs it',
      () async {
        port.missingNative = true;
        expect(await service.copy('hunter2', sensitive: true), isA<Ok<void>>());
        expect(port.plain, ['hunter2']);
        expect(
          Log.recent.single,
          'WARN No native sensitive clipboard; copied as plain text',
        );
      },
    );

    test(
      'a platform failure comes back as an error, without the text in the log',
      () async {
        port.error = PlatformException(code: 'clipboard');
        for (final sensitive in [false, true]) {
          final result = await service.copy('hunter2', sensitive: sensitive);
          expect((result as Error<void>).error, port.error);
        }
        expect(Log.recent.join(), isNot(contains('hunter2')));
      },
    );
  });

  group('fakes', () {
    test('FakeShareService records and answers', () async {
      final fake = FakeShareService();
      await fake.shareText('a');
      await fake.shareFile(
        const ShareFile.path('/p', mime: 'text/plain', name: 'p'),
      );
      fake.result = const Result.ok(ShareOutcome.dismissed);
      expect(
        (await fake.shareText('b') as Ok<ShareOutcome>).value,
        ShareOutcome.dismissed,
      );
      expect(fake.shares.map((s) => s.text), ['a', null, 'b']);
      expect(fake.shares[1].files.single.mime, 'text/plain');
    });

    test('FakeClipboardService records and fails on demand', () async {
      final fake = FakeClipboardService();
      await fake.copy('a', sensitive: true);
      fake.error = const FormatException('no');
      expect(await fake.copy('b'), isA<Error<void>>());
      expect(fake.copies, [(text: 'a', sensitive: true)]);
    });
  });
}

class _FakeSharePort implements SharePort {
  final List<ShareParams> params = [];
  ShareResult result = const ShareResult('done', ShareResultStatus.success);
  PlatformException? error;

  @override
  Future<ShareResult> share(ShareParams p) async {
    final e = error;
    if (e != null) throw e;
    params.add(p);
    return result;
  }
}

class _FakeClipboardPort implements ClipboardPort {
  final List<String> plain = [];
  final List<String> sensitive = [];
  bool missingNative = false;
  PlatformException? error;

  @override
  Future<void> setText(String text) async {
    final e = error;
    if (e != null) throw e;
    plain.add(text);
  }

  @override
  Future<void> setSensitiveText(String text) async {
    if (missingNative) throw MissingPluginException();
    final e = error;
    if (e != null) throw e;
    sensitive.add(text);
  }
}

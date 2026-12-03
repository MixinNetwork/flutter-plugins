import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pasteboard/pasteboard.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('pasteboard');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  test('writeFiles returns true when native write succeeds', () async {
    MethodCall? received;
    messenger.setMockMethodCallHandler(channel, (call) async {
      received = call;
      return null;
    });

    final ok = await Pasteboard.writeFiles(const ['/tmp/a.png', '/tmp/b.txt']);
    expect(ok, isTrue);
    expect(received?.method, 'writeFiles');
    expect(received?.arguments, const ['/tmp/a.png', '/tmp/b.txt']);
  });

  test('writeFiles returns false when native write fails', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      throw PlatformException(
        code: 'FileProviderError',
        message: 'FileProvider not configured',
      );
    });

    final ok = await Pasteboard.writeFiles(const ['/tmp/missing.png']);
    expect(ok, isFalse);
  });

  test('files maps null native response to empty list', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'files');
      return null;
    });

    expect(await Pasteboard.files(), isEmpty);
  });

  test('files returns paths from native', () async {
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => <String>['content://example/a', '/tmp/b.png'],
    );

    expect(await Pasteboard.files(), const [
      'content://example/a',
      '/tmp/b.png',
    ]);
  });
}

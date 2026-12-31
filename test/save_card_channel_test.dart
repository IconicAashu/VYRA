import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vyra/core/platform/android_vyra_platform_bridge.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(AndroidVyraPlatformBridge.channelName);

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('saveImageToGallery sends non-empty PNG bytes & fileName to native MediaStore handler', () async {
    MethodCall? captured;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      captured = call;
      return {'status': 'saved', 'path': 'Pictures/VYRA/card.png'};
    });

    final bridge = AndroidVyraPlatformBridge();
    final samplePng = Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10]);
    final result = await bridge.saveImageToGallery(
      bytes: samplePng,
      fileName: 'VYRA_Soundprint_2026_overview_1.png',
    );

    expect(captured?.method, 'saveImageToGallery');
    final args = captured?.arguments as Map<Object?, Object?>;
    expect(args['fileName'], 'VYRA_Soundprint_2026_overview_1.png');
    expect((args['bytes'] as Uint8List).length, samplePng.length);
    expect(result['status'], 'saved');
    expect(result['path'], 'Pictures/VYRA/card.png');
  });

  test('saveImageToGallery surfaces PlatformException honestly without pretending success', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      throw PlatformException(code: 'IO_ERR', message: 'Disk full');
    });

    final bridge = AndroidVyraPlatformBridge();
    final result = await bridge.saveImageToGallery(
      bytes: Uint8List.fromList([1, 2, 3]),
      fileName: 'test.png',
    );

    expect(result['status'], 'error');
    expect(result['message'], 'Disk full');
  });
}

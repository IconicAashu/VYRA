import 'dart:io';

import 'android_vyra_platform_bridge.dart';
import 'ios_stub_vyra_platform_bridge.dart';
import 'vyra_platform_bridge.dart';

export 'vyra_platform_bridge.dart';

VyraPlatformBridge createDefaultVyraPlatformBridge() {
  if (Platform.isAndroid) {
    return AndroidVyraPlatformBridge();
  }
  return const StubVyraPlatformBridge();
}

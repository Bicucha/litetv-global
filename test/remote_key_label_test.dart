import 'package:flauncher/lite_tv/system/universal_dialogs.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('remoteKeyLabel', () {
    test('names known Android keys', () {
      expect(remoteKeyLabel(0x1100000000 + 183), 'RED');
      expect(remoteKeyLabel(0x1100000000 + 178), 'TV INPUT');
      expect(remoteKeyLabel(0x1100000000 + 4), 'BACK');
    });

    test('falls back to the bare Android key code', () {
      expect(remoteKeyLabel(0x1100000000 + 300), 'KEY 300');
    });

    test('names known HID usages', () {
      expect(remoteKeyLabel(0x000c00cd), 'PLAY/PAUSE');
      expect(remoteKeyLabel(0x000c0223), 'HOME');
    });

    test('prints unknown HID usages as hex', () {
      expect(remoteKeyLabel(0x00070004), 'HID 0x00070004');
      expect(remoteKeyLabel(0x0c), 'HID 0x0000000C');
    });

    test('keeps an empty code readable', () {
      expect(remoteKeyLabel(0), '-');
    });
  });
}

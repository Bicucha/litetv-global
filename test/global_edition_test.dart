import 'dart:convert';

import 'package:flauncher/lite_tv/edition.dart';
import 'package:flauncher/lite_tv/iptv/catalog.dart';
import 'package:flauncher/lite_tv/iptv/library.dart';
import 'package:flauncher/lite_tv/iptv/page.dart';
import 'package:flauncher/lite_tv/system/platform_system.dart';
import 'package:flauncher/providers/settings_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const iptv = MethodChannel('com.litetv.launcher/iptv');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  test('the edition controls the effective language independently of a saved preference', () async {
    SharedPreferences.setMockInitialValues({'interface_language': 'ru'});
    final settings = SettingsService(await SharedPreferences.getInstance());
    addTearDown(settings.dispose);

    expect(settings.interfaceLanguage, globalEdition ? 'en' : 'ru');
    await settings.setInterfaceLanguage('ru');
    expect(settings.interfaceLanguage, globalEdition ? 'en' : 'ru');
  });

  test('global TV keeps antenna channels and excludes YaOS from live and cached results', () async {
    const yaos = {'id': 'tif:yaos', 'name': 'Yandex channel', 'kind': 'yaos', 'number': '1', 'available': true};
    const antenna = {'id': 'tif:antenna', 'name': 'Local TV', 'kind': 'antenna', 'number': '2', 'available': true};
    SharedPreferences.setMockInitialValues({
      'tvBroadcastSnapshot': jsonEncode([yaos, antenna]),
      'tvBrowseSource': 'yaos',
    });
    final library = IptvLibrary(await SharedPreferences.getInstance(), includeYaos: false);
    addTearDown(library.dispose);
    final calls = <String>[];
    messenger.setMockMethodCallHandler(iptv, (call) async {
      calls.add(call.method);
      if (call.method == 'broadcastChannels') {
        return [
          yaos,
          {...antenna, 'name': 'Local TV HD'},
        ];
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(iptv, null));

    await library.prepare();
    expect(library.channels.map((channel) => channel.name), ['Local TV']);
    expect(library.browseSource, isNull);
    await library.refreshBroadcast();
    expect(library.channels.map((channel) => channel.name), ['Local TV HD']);
    await library.play(IptvChannel.fromBroadcast(yaos), true);
    expect(calls, isNot(contains('playBroadcast')));
  });

  testWidgets('empty global TV offers playlist import and the system TV app in English', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final library = IptvLibrary(await SharedPreferences.getInstance(), includeYaos: false);
    addTearDown(library.dispose);
    messenger.setMockMethodCallHandler(iptv, (_) async => null);
    final calls = <String>[];
    messenger.setMockMethodCallHandler(PlatformSystem.channel, (call) async {
      calls.add(call.method);
      return false;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(iptv, null));
    addTearDown(() => messenger.setMockMethodCallHandler(PlatformSystem.channel, null));

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: IptvPage(library: library, english: true)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Yandex TV'), findsNothing);
    expect(find.text('Antenna'), findsNothing);
    expect(find.text('Add playlist'), findsOneWidget);
    await tester.tap(find.text('Open TV app'));
    await tester.pumpAndSettle();
    expect(calls, ['openTvApp']);
    expect(find.text('No compatible TV app is available.'), findsOneWidget);
    await tester.tap(find.text('Add playlist'));
    await tester.pumpAndSettle();
    expect(find.text('Load from URL'), findsOneWidget);
    expect(find.text('Open file'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

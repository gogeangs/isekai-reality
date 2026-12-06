import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Element;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/features/act4/act4_screens.dart';
import 'package:isekai_reality/theme/top_notice.dart';

import 'batch52_test.dart' as b52;
import 'batch56_test.dart' as b56;
import 'batch59_test.dart' as b59;
import 'support/fake_arca.dart';

final _root = GlobalKey();

Future<void> _loadFonts() async {
  for (final family in ['Roboto', 'FlutterTest']) {
    final korean = FontLoader(family);
    for (final f in ['NanumGothic-Regular', 'NanumGothic-Bold', 'NanumGothic-ExtraBold']) {
      korean.addFont(File('test/fonts/$f.ttf').readAsBytes().then((b) => ByteData.view(b.buffer)));
    }
    await korean.load();
  }
  final manifest = jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final family in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(family['family'] as String);
    for (final font in (family['fonts'] as List).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

Future<void> _shot(WidgetTester tester, String name) async {
  await tester.runAsync(() async {
    for (final element in find.byType(Image).evaluate()) {
      final image = element.widget as Image;
      await precacheImage(image.image, element, onError: (_, __) {});
    }
  });
  await tester.pump();
  for (var i = 0; i < 2; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump();
  }
  final boundary = tester.renderObject(find.byKey(_root)) as RenderRepaintBoundary;
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1.5);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  });
  File('build/screenshots/b104_$name.png')
    ..createSync(recursive: true)
    ..writeAsBytesSync(bytes!);
}

const _devices = [
  ('SE', Size(750, 1334), 2.0, 40.0, 0.0),
  ('큰iPhone', Size(1290, 2796), 3.0, 177.0, 102.0),
];

void _device(WidgetTester tester, (String, Size, double, double, double) d) {
  tester.view.physicalSize = d.$2;
  tester.view.devicePixelRatio = d.$3;
  tester.view.padding = FakeViewPadding(top: d.$4, bottom: d.$5);
  tester.view.viewPadding = FakeViewPadding(top: d.$4, bottom: d.$5);
  addTearDown(tester.view.reset);
}

Future<void> _settle(WidgetTester tester, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

Future<void> _page(WidgetTester tester, Widget home) async {
  await tester.pumpWidget(RepaintBoundary(
    key: _root,
    child: MaterialApp(
        key: UniqueKey(),
        debugShowCheckedModeBanner: false,
        theme: ThemeData(brightness: Brightness.dark, fontFamily: 'Roboto'),
        builder: (context, child) => TopNoticeHost(child: child!),
        home: home),
  ));
  await _settle(tester);
}


Future<void> _done(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 9));
}

Future<void> _mid(WidgetTester tester, Finder f, [double a = 0.45]) async {
  if (f.evaluate().isEmpty) return;
  await tester.runAsync(() => Scrollable.ensureVisible(tester.element(f), alignment: a));
  await _settle(tester, 2);
}





void main() {
  setUpAll(_loadFonts);
  setUp(() => b56.now = DateTime(2026, 12, 7, 12));
  tearDown(() => b56.now = b52.t0);

  for (final d in _devices) {
    final n = d.$1;

    testWidgets('b104 $n: 길드 상점 겨울 눈사람 · 회관 꾸미기', (tester) async {
      _device(tester, d);
      late AppController g;
      late FakeArca fa;
      await tester.runAsync(() async {
        fa = FakeArca();
        (g, _) = await b59.act4(state: b59.ch2Done.copyWith(seals: 300), arca: fa);
        await g.createGuild('등불지기', emblem: 2, color: 4);
        fa.guildLevel = 8;
        fa.guildDecos.addAll(['fountain', 'lights']);
        fa.guildSlots[0] = 'lights';
        fa.guildSlots[1] = 'fountain';
        await g.refreshGuild();
      });
      await _page(tester, GuildHallScreen(key: ObjectKey('gh$n'), controller: g));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.tap(find.byKey(const Key('guildTab_3')));
      await _settle(tester, 3);
      final row = find.byKey(const Key('guildShopRow_decoWinter'));
      expect(row, findsOneWidget);
      expect(find.byKey(const Key('guildShopRow_decoSpring')), findsNothing);
      expect(find.byKey(const Key('guildSeason_decoWinter')), findsOneWidget);
      await _mid(tester, row);
      await _shot(tester, '${n}_01_길드상점_겨울눈사람_이계절에만');
      await tester.tap(find.byKey(const Key('guildBuy_decoWinter')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
      await _settle(tester, 4);
      await tester.runAsync(() async {
        fa.guildSlots[2] = 'winter';
        await g.refreshGuild();
      });
      await _done(tester);
      await _page(tester, GuildHallScreen(key: ObjectKey('gh2$n'), controller: g));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.tap(find.byKey(const Key('guildTab_1')));
      await _settle(tester, 4);
      await _shot(tester, '${n}_02_길드회관_눈사람');
      await _done(tester);
    });
  }
}

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Element;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/features/alchemy/alchemy_screen.dart';
import 'package:isekai_reality/features/alchemy/convert_panel.dart';
import 'package:isekai_reality/features/smithy/smithy_screen.dart';
import 'package:isekai_reality/theme/ornaments.dart';
import 'package:isekai_reality/theme/top_notice.dart';

import 'batch52_test.dart' as b52;
import 'batch56_test.dart' as b56;
import 'support/village_seed.dart';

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
  File('build/screenshots/b101_$name.png')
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

Future<void> _tapIf(WidgetTester tester, Finder f, [int settle = 4]) async {
  if (f.evaluate().isEmpty) return;
  await tester.tap(f.first, warnIfMissed: false);
  await _settle(tester, settle);
}


/// 시작 뒤 날아가는 중 한 장 · 카드 반짝 한 장
Future<void> _startShots(WidgetTester tester, Finder button, String flyName, String glowName) async {
  await _mid(tester, button, 0.75);
  await tester.tap(button);
  var shotFly = false, shotGlow = false;
  for (var i = 0; i < 60 && !(shotFly && shotGlow); i++) {
    await tester.pump(const Duration(milliseconds: 40));
    if (!shotFly && find.byKey(const Key('benchFlight')).evaluate().isNotEmpty) {
      await tester.pump(const Duration(milliseconds: 200));
      await _shot(tester, flyName);
      shotFly = true;
    }
    if (!shotGlow && find.byKey(const Key('benchPulseGlow')).evaluate().isNotEmpty) {
      await tester.pump(const Duration(milliseconds: 220));
      await _shot(tester, glowName);
      shotGlow = true;
    }
  }
  await tester.pump(const Duration(seconds: 2));
}

Future<void> _toPage(WidgetTester tester, double page) async {
  final pages = find.byKey(const Key('benchPages'));
  for (var k = 0; k < 8 && (tester.widget<PageView>(pages).controller?.page ?? 0) < page - 0.5; k++) {
    await tester.tap(find.byKey(const Key('benchNext')));
    await _settle(tester, 3);
  }
}

void main() {
  setUpAll(_loadFonts);
  setUp(() {
    b56.now = b52.t0;
    ConvertPanel.lastTab = 0;
  });

  for (final d in _devices) {
    final n = d.$1;

    testWidgets('b101 $n: 작업대 시작 · 흐린 칸 이유', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async => c = await startVillage(30,
          clock: () => b52.t0,
          gains: {'herb': 12, 'slimeJelly': 9, 'shadeMushroom': 6, 'gold': 5000, 'ironShard': 12, 'mithrilOre': 3}));
      await _page(tester, AlchemyScreen(key: UniqueKey(), controller: c));
      await _settle(tester, 4);
      // 증류기: 약초 진액
      await _toPage(tester, c.cauldronCount.toDouble());
      await _startShots(
          tester,
          find.descendant(of: find.byKey(const Key('processRow_extract')), matching: find.byType(GoldButton)),
          '${n}_01_증류기_재료날아감',
          '${n}_02_증류기_진행카드반짝');
      await _settle(tester, 2);
      await _shot(tester, '${n}_03_증류기_시작뒤');
      final other = find.descendant(of: find.byKey(const Key('processRow_essence')), matching: find.byType(GoldButton));
      await _mid(tester, other, 0.6);
      await tester.tap(other, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 250));

      await _shot(tester, '${n}_04_증류기_흐린칸_칸근처이유');
      await tester.pump(const Duration(seconds: 3));
      // 제단: 상위 변환
      await _toPage(tester, c.cauldronCount + 1.0);
      await _startShots(
          tester,
          find.descendant(of: find.byKey(const Key('convUp_slimeJelly')), matching: find.byType(GoldButton)),
          '${n}_05_제단_상위변환_재료날아감',
          '${n}_06_제단_변환대카드반짝');
      await _settle(tester, 2);
      await _tapIf(tester, find.byKey(const Key('convTab_1')), 2);
      final ex = find.descendant(of: find.byKey(const Key('convEx_shadeMushroom')), matching: find.byType(GoldButton));
      await _mid(tester, ex, 0.6);
      await tester.tap(ex, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 250));
      await _shot(tester, '${n}_07_제단_도는중_흐린칸_칸근처이유');
      await tester.pump(const Duration(seconds: 3));
      await _done(tester);

      // 교환 (변환대가 빈 계정)
      late AppController e;
      await tester.runAsync(() async =>
          e = await startVillage(14, clock: () => b52.t0, gains: {'shadeMushroom': 6, 'gold': 300}));
      ConvertPanel.lastTab = 1;
      await _page(tester, AlchemyScreen(key: UniqueKey(), controller: e));
      await _settle(tester, 4);
      await _toPage(tester, e.cauldronCount + 1.0);
      final ex2 = find.descendant(of: find.byKey(const Key('convEx_shadeMushroom')), matching: find.byType(GoldButton));
      await _mid(tester, ex2, 0.75);
      await tester.tap(ex2);
      await _settle(tester, 3);
      await _startShots(tester, find.byKey(const Key('convPick_springPetal')), '${n}_08_교환_재료날아감', '${n}_09_교환_변환대카드반짝');
      ConvertPanel.lastTab = 0;
      await _done(tester);

      // 대장간 가공 (무대 그림이 없어 진행 카드로)
      await _page(tester, SmithyScreen(key: UniqueKey(), controller: c));
      await tester.tap(find.byKey(const Key('smithyTab_4')));
      await _settle(tester, 4);
      await _startShots(
          tester,
          find.descendant(of: find.byKey(const Key('processRow_ingot')), matching: find.byType(GoldButton)),
          '${n}_10_대장간_재료날아감',
          '${n}_11_대장간_진행카드반짝');
      await _done(tester);
    });

    testWidgets('b101 $n: 바로 광고 하루 5번', (tester) async {
      _device(tester, d);
      var now = b52.t0;
      late AppController c;
      await tester.runAsync(() async {
        c = await startVillage(30, clock: () => now, gains: {'gold': 30000, 'mithrilOre': 30, 'runeStone': 0});
        c.watchAd = (_) async => true;
        final mi = ProcessRules.byId('mithrilIngot')!;
        for (var i = 0; i < 4; i++) {
          await c.process(mi);
          await c.rushProcess(true, byAd: true);
          await c.collectProcess(true);
        }
        await c.process(mi);
      });
      await _page(tester, SmithyScreen(key: UniqueKey(), controller: c));
      await tester.tap(find.byKey(const Key('smithyTab_4')));
      await _settle(tester, 4);
      await _tapIf(tester, find.byKey(const Key('processRush_smithy')), 3);
      await _shot(tester, '${n}_12_서두를까_광고1번남음');
      await _tapIf(tester, find.byKey(const Key('processRushAd')), 3);
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await _settle(tester, 3);
      await _shot(tester, '${n}_13_광고로바로_꺼내기');
      await _tapIf(tester, find.byKey(const Key('collectProcess_smithy')), 3);
      await tester.runAsync(() async => await c.process(ProcessRules.byId('mithrilIngot')!));
      await _settle(tester, 3);
      await _tapIf(tester, find.byKey(const Key('processRush_smithy')), 3);
      await _shot(tester, '${n}_14_서두를까_오늘광고다봄_마석없음');
      await _done(tester);
      // 룬석 30분 (바로 붙음)
      await _page(tester, SmithyScreen(key: UniqueKey(), controller: c));
      await tester.tap(find.byKey(const Key('smithyTab_4')));
      await _settle(tester, 4);
      await _mid(tester, find.byKey(const Key('processRow_runeStone')), 0.5);
      await _shot(tester, '${n}_15_대장간_룬석30분');
      await _done(tester);
    });
  }
}

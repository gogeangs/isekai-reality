// 묶음 115 #605 글자 규칙 전 · 후 (main 에서도 돌도록 그때 있던 것만 씀)
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Element;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/data/storage/record_store.dart';
import 'package:isekai_reality/features/village/tavern_screen.dart';
import 'package:isekai_reality/features/smithy/smithy_screen.dart';
import 'support/village_seed.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/features/alchemy/convert_panel.dart';
import 'package:isekai_reality/theme/ornaments.dart';
import 'package:isekai_reality/theme/top_notice.dart';

import 'batch52_test.dart' as b52;
import 'batch56_test.dart' as b56;
import 'batch95_test.dart' as t95;
import 'batch114_shots_test.dart' as s114;
import 'package:isekai_reality/features/village/village_screen.dart';
import 'package:isekai_reality/features/town/bag_tab.dart';
import 'package:isekai_reality/features/act3/act3_screen.dart';
import 'package:isekai_reality/features/alchemy/alchemy_screen.dart';
import 'package:isekai_reality/features/battle/field_battle_screen.dart';
import 'package:isekai_reality/features/battle/battle_view.dart';
import 'batch51_test.dart' as b51;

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
  File('build/screenshots/b115f_$name.png')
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









void main() {
  setUpAll(() async {
    AppText.bodyFamily = 'Roboto'; // 시험 화면에서 단추 글자도 한글 글꼴로
    await _loadFonts();
  });
  setUp(() {
    b56.now = b52.t0;
    ConvertPanel.lastTab = 0;
  });

  for (final d in _devices) {
    final n = d.$1;
    testWidgets('b115f $n: 마을 · 대장간 · 가방 · 조합 · 주점', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async => c = await s114.smithyAccount());
      await _page(tester, Scaffold(body: VillageScreen(key: UniqueKey(), controller: c)));
      await _shot(tester, '${n}_01_마을');
      await _page(tester, SmithyScreen(key: UniqueKey(), controller: c));
      await _shot(tester, '${n}_02_대장간');
      await _page(tester, SmithyFnScreen(key: UniqueKey(), controller: c, fn: SmithyFn.repair));
      await _shot(tester, '${n}_03_대장간_수리');
      await _page(tester, SmithyFnScreen(key: UniqueKey(), controller: c, fn: SmithyFn.craft));
      await _shot(tester, '${n}_04_대장간_제작');
      await _page(tester, Scaffold(body: BagTab(key: UniqueKey(), controller: c)));
      await _shot(tester, '${n}_05_가방');
      await _page(tester, AlchemyScreen(key: UniqueKey(), controller: c));
      await _shot(tester, '${n}_06_조합');
      late AppController t;
      await tester.runAsync(() async => t = await b51.start(b51.account(seen: ['meet'], mats: {'boarMeat': 2})));
      await _page(tester, TavernScreen(key: UniqueKey(), controller: t));
      await _shot(tester, '${n}_07_주점');
      await _done(tester);
    });

    testWidgets('b115f $n: 3막 · 전투 결과', (tester) async {
      _device(tester, d);
      late AppController a;
      await tester.runAsync(() async {
        final c0 = await t95.act3With();
        await c0.gainRawForTest({'gold': 20000});
        a = (await b52.start(c0.store as InMemoryRecordStore)).$1;
      });
      await _page(tester, Act3Screen(key: UniqueKey(), controller: a));
      await _settle(tester, 4);
      await _shot(tester, '${n}_10_3막');
      await _done(tester);
      late AppController c;
      late FieldSpawn spawn;
      await tester.runAsync(() async {
        c = await startVillage(14);
        spawn = c.todaySpawns.first;
      });
      await _page(tester, FieldBattleScreen(key: UniqueKey(), controller: c, spawn: spawn, tickInterval: const Duration(milliseconds: 100)));
      for (var i = 0; i < 60 && find.byType(BattleView).evaluate().isNotEmpty; i++) {
        final b = tester.widget<BattleView>(find.byType(BattleView)).battle;
        b.foeHp = 1;
        b.playerHp = b.playerMaxHp;
        await tester.pump(const Duration(milliseconds: 300));
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      }
      await _settle(tester, 8);
      await _shot(tester, '${n}_11_사냥결과');
      await _done(tester);
    });
  }
}

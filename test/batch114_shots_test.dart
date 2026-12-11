// 묶음 114 화면: 대장간 새 화면 · 납품 의뢰 · 요리 · 펫 간식 · 상점 칸 · 호위 · 펫 심부름
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Element;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/models/act3_state.dart';
import 'package:isekai_reality/data/storage/record_store.dart';
import 'package:isekai_reality/core/models/board_state.dart';
import 'package:isekai_reality/features/village/board_screen.dart';
import 'package:isekai_reality/features/smithy/smithy_screen.dart';
import 'package:isekai_reality/core/models/armory.dart';
import 'support/village_seed.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/features/alchemy/convert_panel.dart';
import 'package:isekai_reality/theme/top_notice.dart';

import 'batch52_test.dart' as b52;
import 'batch56_test.dart' as b56;
import 'batch95_test.dart' as t95;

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
  File('build/screenshots/b114_$name.png')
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

/// 3막 계정 (금화 넉넉 · [edit] 로 기록 바꿈)
Future<AppController> _a3({Act3State Function(Act3State)? edit}) async {
  final c0 = await t95.act3With();
  await c0.gainRawForTest({'gold': 20000});
  final s = edit?.call(c0.act3) ?? c0.act3;
  await c0.store.saveJson('act3', s.toJson());
  return (await b52.start(c0.store as InMemoryRecordStore)).$1;
}



/// 대장간 시험 계정: Lv.30 · 장비 여러 개 · 재료 · 금화
Future<AppController> smithyAccount({int level = 30}) async {
  EquipItem it(String uid, EquipBase b, EquipGrade g,
          {int enh = 0, int dur = 100, Map<String, int> ex = const {}, Map<String, int> used = const {}}) =>
      EquipItem(uid: uid, base: b, grade: g, enhance: enh, durability: dur, extras: ex, materialsUsed: used);
  final items = [
    it('w', EquipBase.hornDagger, EquipGrade.blue, enh: 3, dur: 60, ex: {'atkP': 4, 'critP': 2}, used: {'ironShard': 4, 'ratHide': 2}),
    it('h', EquipBase.cap, EquipGrade.green, dur: 0, ex: {'hpP': 3}, used: {'ratHide': 3}),
    it('b', EquipBase.armor, EquipGrade.purple, enh: 1, ex: {'defP': 3, 'hpP': 4, 'rShield': 1}),
    it('x1', EquipBase.dagger, EquipGrade.white, used: {'ironShard': 3, 'ratHide': 1}),
    it('x2', EquipBase.gloves, EquipGrade.white, used: {'ratHide': 2, 'smallHorn': 1}),
    it('x3', EquipBase.boots, EquipGrade.green, ex: {'walkP': 4}, used: {'ratHide': 2}),
    it('x4', EquipBase.staff, EquipGrade.orange, enh: 2, ex: {'atkP': 6, 'expP': 5, 'goldP': 7}, used: {'twig': 4}),
  ];
  final a = Armory(items: items, equipped: {EquipSlot.weapon: 'w', EquipSlot.head: 'h', EquipSlot.body: 'b'}, nextId: 20);
  final c = await startVillage(level, more: {'armory': a.toJson()}, gains: {
    'gold': 9000,
    'mana_stone': 60,
    'ironShard': 12,
    'ratHide': 9,
    'smallHorn': 3,
    'ironIngot': 3,
    'tannedLeather': 1,
    'gemFire': 2,
    'gemWater': 1,
    'goldOre': 1,
    'glowFireCore': 2,
  });
  return c;
}

void main() {
  setUpAll(_loadFonts);
  setUp(() {
    b56.now = b52.t0;
    ConvertPanel.lastTab = 0;
  });

  for (final d in _devices) {
    final n = d.$1;
    testWidgets('$n 대장간 첫 화면 · 기능 화면', (tester) async {
      _device(tester, d);
      final c = await smithyAccount();
      await _page(tester, SmithyScreen(key: UniqueKey(), controller: c));
      await _shot(tester, '${n}_01_대장간_첫화면');
      for (final fn in SmithyFn.values) {
        await _page(tester, SmithyFnScreen(key: UniqueKey(), controller: c, fn: fn));
        await _shot(tester, '${n}_02_${fn.label}');
      }
      await _done(tester);
    });
  }
}

// 묶음 113 화면: #584 가공 의뢰 쪽지 (도르군 · 엘리엘) · #583 수식어 몬스터 의뢰 (Lv.50+)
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
  File('build/screenshots/b113_$name.png')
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


void main() {
  setUpAll(_loadFonts);
  setUp(() {
    b56.now = b52.t0;
    ConvertPanel.lastTab = 0;
  });

  for (final d in _devices) {
    final n = d.$1;

    testWidgets('b113 $n: 가공 의뢰 쪽지 · 수식어 의뢰', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async {
        c = await _a3();
        final b = c.board;
        await c.store.saveJson('board', b.copyWith(slots: [
          const ErrandSlot(templateId: 'npc_dorgun_2'),
          const ErrandSlot(templateId: 'npc_eliel_2'),
          const ErrandSlot(templateId: 'modded2'),
        ]).toJson());
        c = (await b52.start(c.store as InMemoryRecordStore)).$1;
      });
      await _page(tester, BoardScreen(key: UniqueKey(), controller: c));
      await _settle(tester, 4);
      await _tapIf(tester, find.byKey(const Key('boardTab_errand')));
      await _mid(tester, find.byKey(const Key('errandNote_0')), 0.3);
      await _shot(tester, '${n}_01_조합_가공의뢰');
      await _tapIf(tester, find.byKey(const Key('errandNote_0')));
      await _shot(tester, '${n}_02_대장간가공_상세');
      await _done(tester);
      await _page(tester, BoardScreen(key: UniqueKey(), controller: c));
      await _settle(tester, 4);
      await _tapIf(tester, find.byKey(const Key('boardTab_errand')));
      await _tapIf(tester, find.byKey(const Key('errandNote_1')));
      await _shot(tester, '${n}_03_공방가공_상세');
      await _done(tester);
    });
    testWidgets('b113 $n: Lv.50 넘음: 수식어 3마리 · 가공 목표', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async {
        c = await _a3();
        await c.gainRawForTest({'exp': LevelRules.totalExpToReach(52)});
        final b = c.board;
        await c.store.saveJson('board', b.copyWith(slots: [
          const ErrandSlot(templateId: 'modded2'),
          const ErrandSlot(templateId: 'npc_dorgun_2'),
          const ErrandSlot(templateId: 'npc_eliel_2'),
        ]).toJson());
        c = (await b52.start(c.store as InMemoryRecordStore)).$1;
      });
      await _page(tester, BoardScreen(key: UniqueKey(), controller: c));
      await _settle(tester, 4);
      await _tapIf(tester, find.byKey(const Key('boardTab_errand')));
      await _mid(tester, find.byKey(const Key('errandNote_0')), 0.3);
      await _shot(tester, '${n}_04_Lv50이상_조합의뢰');
      await _done(tester);
    });
  }
}

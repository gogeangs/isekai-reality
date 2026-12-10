// 묶음 112 화면: #572-2 일일 · 주간 · 조합 의뢰 목표 · #580 호위 습격 알림 · 전투 · 결과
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
import 'package:isekai_reality/core/models/daily_record.dart';
import 'package:isekai_reality/features/village/board_screen.dart';
import 'package:isekai_reality/features/act3/act3_screen.dart';
import 'package:isekai_reality/features/battle/battle_view.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/features/alchemy/convert_panel.dart';
import 'package:isekai_reality/theme/ornaments.dart';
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
  File('build/screenshots/b112_$name.png')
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






Widget _opener(void Function(BuildContext) open, {Widget? behind}) => Scaffold(
    body: Builder(
        builder: (ctx) => Stack(children: [
              if (behind != null) Positioned.fill(child: behind),
              Center(child: TextButton(key: const Key('open'), onPressed: () => open(ctx), child: const Text(''))),
            ])));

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

AllyData _adv(String id, String name, int star, {int level = 20, List<int> stats = const [12, 12, 12, 12]}) =>
    AllyData(id: id, race: 'elf', job: 'archer', name: name, level: level, joinLevel: 1, star: star, stats: stats,
        traits: const ['brave']);


void main() {
  setUpAll(_loadFonts);
  setUp(() {
    b56.now = b52.t0;
    ConvertPanel.lastTab = 0;
  });

  for (final d in _devices) {
    final n = d.$1;

    testWidgets('b112 $n: 호위 습격 알림 · 게시판 습격 · 전투 · 결과', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async {
        c = await _a3(
            edit: (s) => s.copyWith(allies: [
                  ...s.allies,
                  _adv('a91', '토리', 3, level: 20),
                  AllyData(id: 'a92', race: 'human', job: 'warrior', name: '보라', level: 22, joinLevel: 1, star: 4, stats: const [12, 12, 12, 12], traits: const ['brave']),
                ]));
        // 호위에서 돌아온 쪽지를 받기 — 습격이 붙을 때까지 (25%)
        for (var seed = 1; seed < 60; seed++) {
          final b = c.board;
          await c.store.saveJson('board', b.copyWith(slots: [
            ErrandSlot(templateId: 'escort', accepted: true, level: 40, allies: const ['a91', 'a92'], until: DateTime(2026, 1, 1)),
            for (final x in b.slots.skip(1)) x.templateId == 'escort' ? const ErrandSlot(templateId: 'rat3') : x,
          ], ambushGold: 0, ambushAllies: const []).toJson());
          c = (await b52.start(c.store as InMemoryRecordStore, seed: seed)).$1;
          await c.claimErrand(0);
          if (c.escortAmbush) break;
        }
      });
      expect(c.escortAmbush, isTrue);
      await _page(tester, _opener((ctx) => showEscortResult(ctx, c), behind: BoardScreen(key: UniqueKey(), controller: c)));
      await _tapIf(tester, find.byKey(const Key('open')), 6);
      await _shot(tester, '${n}_01_호위결과_습격');
      await _tapIf(tester, find.byKey(const Key('escortFightLater')), 6);
      await _done(tester);
      await _page(tester, BoardScreen(key: UniqueKey(), controller: c));
      await _settle(tester, 4);
      await _tapIf(tester, find.byKey(const Key('boardTab_errand')));
      await _mid(tester, find.byKey(const Key('escortAmbushNote')), 0.35);
      await _shot(tester, '${n}_02_게시판_습격쪽지');
      await _done(tester);
      // 싸움 (주인공 + 호위 동료)
      final e = c.escortAmbushEncounter()!;
      await _page(tester, Act3BattleScreen(key: UniqueKey(), controller: c, encounter: e, tickInterval: const Duration(milliseconds: 300)));
      await _settle(tester, 10);
      await _shot(tester, '${n}_03_습격_전투');
      final bt = tester.widget<BattleView>(find.byType(BattleView)).battle;
      for (var i = 0; i < 60 && !bt.isOver; i++) {
        bt.foeHp = 1;
        bt.playerHp = bt.playerMaxHp;
        await tester.pump(const Duration(milliseconds: 350));
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      }
      for (var i = 0; i < 30 && find.byKey(const Key('act3Reward')).evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump(const Duration(milliseconds: 200));
      }
      await _settle(tester, 3);
      expect(find.byKey(const Key('act3Reward')), findsOneWidget);
      await _mid(tester, find.byKey(const Key('act3Reward')), 0.3);
      await _shot(tester, '${n}_04_습격_결과');
      expect(c.escortAmbush, isFalse);
      await _done(tester);
    });

    testWidgets('b112 $n: 일일 · 주간 의뢰 목표 (Lv.64)', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async {
        c = await _a3();
        final r = c.history.last;
        await c.store.upsert(r.copyWith(counters: {...r.counters, QuestRules.questLvKey: 64}));
        final week = c.history.where((x) => !x.date.isBefore(TownRules.weekStart(r.date))).first;
        if (week.dayKey != r.dayKey) {
          await c.store.upsert(week.copyWith(counters: {...week.counters, QuestRules.questLvKey: 64}));
        }
        c = (await b52.start(c.store as InMemoryRecordStore)).$1;
      });
      await _page(tester, BoardScreen(key: UniqueKey(), controller: c));
      await _settle(tester, 4);
      await _tapIf(tester, find.byKey(const Key('boardTab_today')));
      await _shot(tester, '${n}_05_일일의뢰_목표');
      await _tapIf(tester, find.byKey(const Key('boardTab_weekly')));
      await _shot(tester, '${n}_06_주간의뢰_목표');
      await _tapIf(tester, find.byKey(const Key('boardTab_errand')));
      await _shot(tester, '${n}_07_조합의뢰_목표');
      await _done(tester);
    });
  }
}

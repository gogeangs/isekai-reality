// 묶음 88 (build/screenshots/b88_*) — 큰 iPhone · SE

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Element;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/features/act3/lamp_turn_view.dart';
import 'package:isekai_reality/theme/app_colors.dart';
import 'package:isekai_reality/theme/top_notice.dart';

import 'batch52_test.dart' as b52;
import 'batch53_test.dart' as b53;
import 'batch57_regions_test.dart' as r57;
import 'batch85_test.dart' show awakened;
import 'package:isekai_reality/data/storage/record_store.dart';
import 'package:isekai_reality/features/act3/region_screens.dart';
import 'batch56_test.dart' as b56;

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
  File('build/screenshots/b88_$name.png')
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
  await tester.pump(const Duration(seconds: 3));
}


Future<void> _mid(WidgetTester tester, Finder f) async {
  await tester.runAsync(() => Scrollable.ensureVisible(tester.element(f), alignment: 0.45));
  await _settle(tester, 2);
}


LampAlly _ally(StoryAlly s, int lv, {int slot = 0}) {
  final st = Act3Rules.story(s);
  return LampAlly(
    name: st.name,
    story: s.name,
    maxHp: (BattleRules.baselineMaxHp(lv) * Act3Rules.allyHp).round(),
    attack: (BattleRules.baselineAttack(lv) * Act3Rules.allyAttack).round(),
    skill: st.skills[slot],
    light: st.element == Element.light,
  );
}

const _pairs = [
  [StoryAlly.lian, StoryAlly.garen],
  [StoryAlly.barkan, StoryAlly.nia],
  [StoryAlly.popo, StoryAlly.lian],
  [StoryAlly.sera, StoryAlly.garen],
  [StoryAlly.teo, StoryAlly.sera],
];

LampTurn _lamp(int r, {bool hints = true}) {
  final lv = Act3Rules.regions[r].level;
  return LampTurn(
    boss: LampBoss.values[r],
    level: lv,
    region: r,
    heroMaxHp: BattleRules.baselineMaxHp(lv),
    heroHp: BattleRules.baselineMaxHp(lv),
    heroAttack: BattleRules.baselineAttack(lv),
    mp: 60,
    mpMax: 60,
    skills: [
      const AshTurnSkill(key: 'bookDoubleSlash', name: '두 번 베기', mp: 20, attack: true),
      if (r == 2) const AshTurnSkill(key: 'bookPurify', name: '정화의 빛', mp: 15, attack: false)
      else const AshTurnSkill(key: 'warCry', name: '전투 함성', mp: 10, attack: false),
    ],
    allies: [for (final (i, s) in _pairs[r].indexed) _ally(s, lv, slot: r == 3 && i == 0 ? 1 : 0)],
    hasPet: true,
    potions: const [BattlePotion(key: 'p', name: '물약', count: 3, hpRatio: 0.4)],
    hints: hints,
    rng: math.Random(7),
  );
}

void _until(LampTurn t, bool Function() ok) {
  for (var i = 0; i < 40 && !ok() && !t.isOver; i++) {
    t.hp = t.heroMaxHp;
    t.act(t.bigNext ? LampCmd.guard : LampCmd.strike);
  }
  t.hp = (t.heroMaxHp * 0.8).round();
}

String _bg(int r) => r == 0 ? BaldrinRules.dungeonBg : RegionRules.all[r - 1].dungeonBg;

Widget _lampPage(AppController c, LampTurn t, int r) => Scaffold(
      backgroundColor: AppColors.deepNight,
      body: Builder(builder: (context) {
        final pad = MediaQuery.paddingOf(context);
        return Padding(
          padding: EdgeInsets.fromLTRB(14, pad.top + 6, 14, pad.bottom + 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('${r == 0 ? '문지기 지하 요새' : RegionRules.all[r - 1].dungeonName} 5층',
                textAlign: TextAlign.center, style: const TextStyle(color: AppColors.goldBright, fontSize: 18)),
            const SizedBox(height: 8),
            Expanded(
                child: LampTurnView(
                    key: ObjectKey(t), controller: c, turn: t, background: _bg(r), onFinished: () {}, fast: true)),
          ]),
        );
      }),
    );


Finder _has(String t) => find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText().replaceAll(RegExp('[\u2060\u200b\u00a0]'), '').contains(t));

Future<void> _pumpUntil(WidgetTester tester, Finder f, {int n = 60}) async {
  for (var i = 0; i < n && f.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

void main() {
  setUpAll(_loadFonts);
  setUp(() => b56.now = b52.t0);

  for (final d in _devices) {
    final n = d.$1;

    testWidgets('b88 $n: 1 셀레니아 마을 가게 흥정', (tester) async {
      _device(tester, d);
      final r = RegionRules.all.first;
      late AppController c;
      await tester.runAsync(() async {
        final c0 = await r57.inRegion(r, more: {'${r.prefix}:arrive', '${r.prefix}:first'});
        await c0.store.saveJson('jobs', awakened()['jobs'] as Map<String, dynamic>);
        c = (await b52.start(c0.store as InMemoryRecordStore)).$1;
      });
      Future<void> town(String name) async {
        await _page(tester, RegionTownScreen(key: UniqueKey(), controller: c, region: r));
        await tester.scrollUntilVisible(find.byKey(const Key('townStall')), 300, scrollable: find.byType(Scrollable).first);
        await _mid(tester, find.byKey(const Key('townStall')));
        await _shot(tester, '${n}_$name');
      }

      await town('01_셀레니아가게_흥정전');
      await tester.runAsync(() async {
        await c.buyBook(JobSkill.bookHaggle);
        await c.raiseSkill(JobSkill.bookHaggle);
        await c.raiseSkill(JobSkill.bookHaggle);
      });
      await town('02_셀레니아가게_흥정Lv3');
      final item = c.regionShopItems(r).first;
      await tester.tap(find.byKey(Key('stall_${item.name}')));
      await _settle(tester, 4);
      if (find.byKey(const Key('buyPlus')).evaluate().isNotEmpty) {
        await tester.tap(find.byKey(const Key('buyPlus')));
        await _settle(tester, 2);
      }
      await _shot(tester, '${n}_03_셀레니아가게_여러개_합계');
      await _done(tester);
    });

    testWidgets('b88 $n: 2 턴제 대사', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async => c = await b53.opened());
      var t = _lamp(3);
      _until(t, () => t.intent == LampIntent.counter);
      t.allies[0].wait = 0;
      await _page(tester, _lampPage(c, t, 3));
      await tester.tap(find.byKey(const Key('lampCmd_ally0')));
      await _pumpUntil(tester, _has('세라: 「대장님'));
      await _shot(tester, '${n}_04_근위대장_세라대사');
      await tester.pump(const Duration(seconds: 4));
      t = _lamp(4);
      t.foeHp = (t.foeMax * 0.6).round();
      t.act(LampCmd.guard);
      t.foeHp = (t.foeMax * 0.34).round();
      t.hp = t.heroMaxHp;
      await _page(tester, _lampPage(c, t, 4));
      await tester.tap(find.byKey(const Key('lampCmd_skill1')));
      await _pumpUntil(tester, _has('테오: 「문은'));
      await _shot(tester, '${n}_05_오르벤3단계_테오대사');
      await tester.pump(const Duration(seconds: 4));
      await _done(tester);
    });
  }
}

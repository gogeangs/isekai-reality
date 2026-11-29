// 묶음 87 (build/screenshots/b87_*) — 큰 iPhone · SE

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Element;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/models/act2_state.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/features/act3/ally_screens.dart';
import 'package:isekai_reality/features/act3/lamp_turn_view.dart';
import 'package:isekai_reality/features/battle/dungeon_screen.dart';
import 'package:isekai_reality/features/jobs/guild_screen.dart';
import 'package:isekai_reality/features/jobs/skill_screen.dart';
import 'package:isekai_reality/features/map/map_screen.dart';
import 'package:isekai_reality/features/town/bag_tab.dart';
import 'package:isekai_reality/features/town/shop_screen.dart';
import 'package:isekai_reality/theme/app_colors.dart';
import 'package:isekai_reality/theme/top_notice.dart';

import 'batch52_test.dart' as b52;
import 'batch53_test.dart' as b53;
import 'batch56_test.dart' as b56;
import 'batch86_test.dart' as t86;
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
  File('build/screenshots/b87_$name.png')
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

void main() {
  setUpAll(_loadFonts);
  setUp(() => b56.now = b52.t0);

  for (final d in _devices) {
    final n = d.$1;

    testWidgets('b87 $n: 1 증표 없음 · 흥정', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async => c = await t86.job(20, owned: ['warrior', 'mage'], gold: 3000));
      await _page(tester, GuildScreen(key: ObjectKey('g$n'), controller: c));
      await _shot(tester, '${n}_01_조합_직업_증표없음');
      await _page(tester, Scaffold(body: BagTab(key: ObjectKey('b$n'), controller: c)));
      await _shot(tester, '${n}_02_가방_증표없음');
      await _page(tester, ShopScreen(key: ObjectKey('s0$n'), controller: c));
      await _shot(tester, '${n}_03_잡화상_흥정전');
      await tester.runAsync(() async => c.buyBook(JobSkill.bookHaggle));
      await _page(tester, ShopScreen(key: ObjectKey('s1$n'), controller: c));
      await _shot(tester, '${n}_04_잡화상_흥정Lv1');
      await tester.runAsync(() async {
        await c.raiseSkill(JobSkill.bookHaggle);
        await c.raiseSkill(JobSkill.bookHaggle);
      });
      await _page(tester, ShopScreen(key: ObjectKey('s3$n'), controller: c));
      await _shot(tester, '${n}_05_잡화상_흥정Lv3');
      await tester.tap(find.byKey(const Key('shopItem_heal')));
      await _settle(tester, 4);
      if (find.byKey(const Key('buyPlus')).evaluate().isNotEmpty) {
        await tester.tap(find.byKey(const Key('buyPlus')));
        await _settle(tester, 2);
      }
      await _shot(tester, '${n}_06_여러개_합계_흥정값');
      await _done(tester);
      late AppController poor;
      await tester.runAsync(() async {
        poor = await t86.job(20, gold: 720);
        await poor.buyBook(JobSkill.bookHaggle);
        await poor.raiseSkill(JobSkill.bookHaggle);
        await poor.raiseSkill(JobSkill.bookHaggle);
      });
      await _page(tester, ShopScreen(key: ObjectKey('p$n'), controller: poor));
      await _shot(tester, '${n}_07_금화모자람_흥정값');
      await _done(tester);
    });

    testWidgets('b87 $n: 2 문 앞', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async => c = await startVillage(16,
          farewell: true, more: {'act2': const Act2State(beaten: 5).toJson()}));
      expect(c.kingOpen, isTrue);
      await _page(tester, Scaffold(body: MapScreen(key: ObjectKey('m$n'), controller: c)));
      await _shot(tester, '${n}_08_지도_문앞줄');
      await _page(tester, DungeonScreen(key: ObjectKey('d$n'), controller: c));
      await _shot(tester, '${n}_09_던전_문앞카드');
      await _done(tester);
      late AppController after;
      await tester.runAsync(() async => after = await startVillage(16,
          farewell: true, more: {'act2': const Act2State(beaten: 5, kingPhase: 5, kingDone: true).toJson()}));
      await _page(tester, Scaffold(body: MapScreen(key: ObjectKey('ma$n'), controller: after)));
      await _shot(tester, '${n}_10_본체뒤_지도_없음');
      await _page(tester, DungeonScreen(key: ObjectKey('da$n'), controller: after));
      await _shot(tester, '${n}_11_본체뒤_던전_없음');
      await _done(tester);
    });

    testWidgets('b87 $n: 3 공용 스킬 그림', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async {
        c = await t86.job(22, gold: 9000);
        for (final (s, _) in JobRules.books) {
          await c.buyBook(s);
        }
        await c.setLoadout(0, 'job:bookDoubleSlash');
      });
      await _page(tester, SkillScreen(key: ObjectKey('k$n'), controller: c));
      await tester.tap(find.byKey(const Key('skillChip_common')));
      await _settle(tester, 3);
      await _shot(tester, '${n}_12_스킬_공용칸_전투칸');
      await _done(tester);
      late AppController g;
      await tester.runAsync(() async {
        g = await t86.job(22, gold: 1000);
        await g.buyBook(JobSkill.bookFirstAid);
      });
      await _page(tester, GuildScreen(key: ObjectKey('gb$n'), controller: g));
      await tester.tap(find.byKey(const Key('guildTab_books')));
      await _settle(tester, 3);
      await _shot(tester, '${n}_13_조합_스킬북');
      await _done(tester);
    });

    testWidgets('b87 $n: 4 등불 보스 턴제', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async => c = await b53.opened());
      var k = 14;
      Future<void> snap(LampTurn t, int r, String name) async {
        await _page(tester, _lampPage(c, t, r));
        await _shot(tester, '${n}_${k++}_$name');
      }

      // 1 빈 갑주: 첫 화면(큰 기술 예고 + 초록 힌트) · 갑옷 굳음 · 깨짐
      var t = _lamp(0);
      await snap(t, 0, '빈갑주_첫화면');
      _until(t, () => t.intent == LampIntent.harden);
      t.act(LampCmd.guard);
      await snap(t, 0, '빈갑주_갑옷굳음');
      await tester.tap(find.byKey(const Key('lampCmd_skill1')));
      for (var i = 0; i < 20 && find.byKey(const Key('lampCrackFx')).evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
      await _shot(tester, '${n}_${k++}_빈갑주_갑옷깨짐');
      await tester.pump(const Duration(seconds: 3));
      t = _lamp(0);
      _until(t, () => t.intent == LampIntent.slam);
      await snap(t, 0, '빈갑주_큰기술_초록힌트');
      // 2 수레: 바퀴 조각
      t = _lamp(1);
      _until(t, () => t.liveAdds.isNotEmpty);
      await snap(t, 1, '수레_바퀴조각');
      // 3 고목: 뿌리 묶기
      t = _lamp(2);
      _until(t, () => t.intent == LampIntent.root);
      await snap(t, 2, '고목_뿌리예고');
      t.act(LampCmd.strike);
      t.hp = (t.heroMaxHp * 0.7).round();
      await snap(t, 2, '고목_뿌리묶임');
      // 4 근위대장: 반격 자세 · 세라
      t = _lamp(3);
      _until(t, () => t.intent == LampIntent.counter);
      t.allies[0].wait = 0;
      await snap(t, 3, '근위대장_반격자세_세라스킬');
      // 5 오르벤 1 · 2 · 3
      t = _lamp(4);
      await snap(t, 4, '오르벤1_사제');
      t.foeHp = (t.foeMax * 0.6).round();
      t.act(LampCmd.guard);
      _until(t, () => t.intent == LampIntent.steal);
      t.atkBuff = 2;
      await _page(tester, _lampPage(c, t, 4));
      await _shot(tester, '${n}_${k++}_오르벤2_빛을빼앗아요_예고');
      await tester.tap(find.byKey(const Key('lampCmd_guard')));
      for (var i = 0; i < 40 && find.byKey(const Key('lampStealFx')).evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
      await _shot(tester, '${n}_${k++}_오르벤2_빛을빼앗김');
      await tester.pump(const Duration(seconds: 3));
      t.foeHp = (t.foeMax * 0.3).round();
      t.hp = t.heroMaxHp;
      t.act(LampCmd.strike);
      t.allies[0].wait = 0;
      await snap(t, 4, '오르벤3_모든빛_세기_테오스킬');
      for (var i = 0; i < 6 && t.devour > 1 && !t.isOver; i++) {
        t.hp = t.heroMaxHp;
        t.foeHp = (t.foeMax * 0.3).round();
        t.act(LampCmd.guard);
      }
      t.hp = (t.heroMaxHp * 0.8).round();
      await snap(t, 4, '오르벤3_삼키기직전');
      await _done(tester);
    });

    testWidgets('b87 $n: 5 동료 포인트', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async => c = await b53.opened());
      await _page(tester, AllyDetailScreen(key: ObjectKey('a$n'), controller: c, allyId: c.partyAllies.first.id));
      await tester.scrollUntilVisible(find.byKey(const Key('allyPoints')), 200, scrollable: find.byType(Scrollable).first);
      await _mid(tester, find.byKey(const Key('allyPoints')));
      await _shot(tester, '${n}_30_동료포인트');
      await _done(tester);
    });
  }
}

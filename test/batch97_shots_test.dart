import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Element;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/models/daily_record.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/data/storage/record_store.dart';
import 'package:isekai_reality/features/act3/act3_screen.dart';
import 'package:isekai_reality/features/alchemy/alchemy_screen.dart';
import 'package:isekai_reality/features/battle/battle_view.dart';
import 'package:isekai_reality/features/harvest/harvest_games.dart';
import 'package:isekai_reality/features/jobs/guild_screen.dart';
import 'package:isekai_reality/features/jobs/skill_screen.dart';
import 'package:isekai_reality/features/smithy/smithy_screen.dart';
import 'package:isekai_reality/features/status/status_screen.dart';
import 'package:isekai_reality/features/town/sell_sheet.dart';
import 'package:isekai_reality/features/town/shop_screen.dart';
import 'package:isekai_reality/features/alchemy/convert_panel.dart';
import 'package:isekai_reality/features/smithy/boss_gear_tab.dart';
import 'package:isekai_reality/theme/ornaments.dart';
import 'package:isekai_reality/theme/top_notice.dart';

import 'batch52_test.dart' as b52;
import 'batch53_test.dart' as b53;
import 'batch56_test.dart' as b56;
import 'batch95_test.dart' as t95;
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
  File('build/screenshots/b97_$name.png')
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

/// 판 하나만 (밤 배경 위 · 스크롤)
Widget _panel(Widget child) => Scaffold(
      body: NightBackground(
        child: SafeArea(child: SingleChildScrollView(padding: const EdgeInsets.all(12), child: child)),
      ),
    );

Future<void> _done(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 3));
}

Future<void> _mid(WidgetTester tester, Finder f, [double a = 0.45]) async {
  await tester.runAsync(() => Scrollable.ensureVisible(tester.element(f), alignment: a));
  await _settle(tester, 2);
}

/// 각성한 3막 계정 (직업 [main])
Future<AppController> _awakened({String main = 'warrior', Map<String, int> bag = const {}}) async {
  final o = await b53.opened(level: 30);
  final store = o.store as InMemoryRecordStore;
  await store.saveJson('jobs', {
    'awakened': true,
    'main': main,
    'owned': [main],
    'v57': true,
    'v31': true,
  });
  await store.saveJson('act3', o.act3.copyWith(flags: {...o.act3.flags, 'lamp'}).toJson());
  final c = (await b52.start(store)).$1;
  if (bag.isNotEmpty) await c.admitBagForTest(bag);
  return c;
}

HarvestGameScreen _ore(String rock, int hard, {HarvestPlay? result, Map<MaterialId, int>? mats}) => HarvestGameScreen(
      key: UniqueKey(),
      kind: HarvestKind.ore,
      ease: 1,
      toolAsset: 'tool_${HarvestRules.info(HarvestKind.ore).tool.name}_iron',
      toolName: '철 ${HarvestRules.info(HarvestKind.ore).toolName}',
      base: HarvestRules.info(HarvestKind.ore).base,
      vibrate: false,
      sound: false,
      debugResult: result,
      debugMats: mats,
      debugHold: true,
      oreHard: hard,
      oreRock: rock,
    );

void main() {
  setUpAll(_loadFonts);
  setUp(() {
    b56.now = b52.t0;
    ConvertPanel.lastTab = 0;
    BossGearTab.lastTab = 'region';
  });

  for (final d in _devices) {
    final n = d.$1;

    testWidgets('b97 $n: 동료 레벨업 · 상태 경험치 막대', (tester) async {
      _device(tester, d);
      // 뒤처진 동료: 내 레벨보다 12 낮고 다음 레벨 바로 앞
      late AppController c;
      await tester.runAsync(() async {
        final c0 = await t95.act3With(choice: 'garen');
        var s = c0.act3;
        final hero = c0.player.level.level;
        for (final a in c0.partyAllies) {
          final lv = (hero - 12).clamp(1, 99);
          s = s.replaceAlly(a.copyWith(level: lv, exp: Act3Rules.allyExpToNext(lv) - 5));
        }
        await c0.store.saveJson('act3', s.toJson());
        c = (await b52.start(c0.store as InMemoryRecordStore)).$1;
      });
      await _page(tester, Act3BattleScreen(key: UniqueKey(), controller: c, placeId: 'baldrin_ashplain', tickInterval: const Duration(milliseconds: 200)));
      await _settle(tester, 4);
      final bt = tester.widget<BattleView>(find.byType(BattleView)).battle;
      for (var i = 0; i < 40 && !bt.isOver; i++) {
        bt.foeHp = 1;
        bt.playerHp = bt.playerMaxHp;
        await tester.pump(const Duration(milliseconds: 250));
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      }
      for (var i = 0; i < 30 && find.byKey(const Key('act3Reward')).evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump(const Duration(milliseconds: 200));
      }
      await _settle(tester, 3);
      if (find.byKey(const Key('act3Reward')).evaluate().isNotEmpty) await _mid(tester, find.byKey(const Key('act3Reward')), 0.3);
      await _shot(tester, '${n}_01_동료레벨업_알림');
      await _done(tester);

      // 예전 곡선 Lv.52 · 50% 계정 → 켤 때 한 번 옮긴 뒤
      late AppController m;
      await tester.runAsync(() async {
        final oldTotal = LevelRules.totalExpToReach(52, legacy: true) + LevelRules.expRequiredFor(52, legacy: true) ~/ 2;
        final store = InMemoryRecordStore(
          legacyLevel: true,
          profile: const PlayerProfile(name: '하루', spiritName: '불씨', spiritKind: SpiritKind.water, lastSeenLevel: 99),
          history: [
            DailyRecord(date: DateTime(2026, 11, 15), gains: {'exp': oldTotal}),
          ],
          json: {
            'tutorial': {'step': TutorialStep.done.index},
            'gates': {'legacy': false, 'v28': true, 'seen': [for (final f in Feature.values) f.name]},
          },
        );
        m = (await b52.start(store)).$1;
      });
      await _page(
          tester,
          Scaffold(
            body: NightBackground(
              child: StatusScreen(
                player: m.player,
                hp: m.hp,
                mp: m.mp,
                maxHp: m.maxHp,
                mpMax: m.mpMax,
                armory: m.armory,
                look: m.profile.look,
                now: m.now,
                requestPanel: const SizedBox(height: 600),
              ),
            ),
          ));
      await _shot(tester, '${n}_02_상태_경험치막대_옮긴뒤');
      await _done(tester);
    });

    testWidgets('b97 $n: 조합 스킬북 · 희귀 책 · 패시브 카드', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async => c = await _awakened(bag: {
            'oldPage': 23,
            'shardMeteor': 10,
            'shardGuardOath': 4,
            'shardWindRide': 7,
            'gold': 3000,
          }));
      await _page(tester, GuildScreen(key: UniqueKey(), controller: c));
      await tester.tap(find.byKey(const Key('guildTab_books')));
      await _settle(tester, 4);
      await _mid(tester, find.byKey(const Key('guildPages')), 0.15);
      await _shot(tester, '${n}_03_조합_스킬북_새보통책');
      await tester.scrollUntilVisible(find.byKey(const Key('guildRareBooks')), 300, scrollable: find.byType(Scrollable).last);
      await _mid(tester, find.byKey(const Key('guildRareBooks')), 0.1);
      await _shot(tester, '${n}_04_조합_희귀책칸');
      // 조각 10장 → 책으로 만들기 결과
      await tester.tap(find.byKey(const Key('rareBookMake_bookMeteor')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      await _shot(tester, '${n}_05_희귀책_만든결과');
      await _settle(tester, 12);
      // 책장 20장 → 보통 책
      await tester.drag(find.byType(Scrollable).last, const Offset(0, 4000));
      await _settle(tester, 3);
      final pageBtn = find.byKey(const Key('bookPages_bookPacking'));
      if (pageBtn.evaluate().isNotEmpty) {
        await _mid(tester, pageBtn);
        await tester.tap(pageBtn);
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));
        await _shot(tester, '${n}_06_책장20장_보통책결과');
      }
      await _done(tester);
      await _page(tester, SkillScreen(key: UniqueKey(), controller: c));
      await tester.tap(find.byKey(const Key('skillChip_common')));
      await _settle(tester, 6);
      await _shot(tester, '${n}_07_스킬_공용_패시브카드');
      await _done(tester);
    },
        // 묶음 99 #510 · #514: 펫 · 스킬 화면이 바뀌어 예전 캡처는 쉼 (새 화면은 batch99_shots)
        skip: true);

    testWidgets('b97 $n: 채집 광석 바위 · 결과', (tester) async {
      _device(tester, d);
      for (final (i, rock, label, hard, mats) in [
        (8, 'harvest_ore_rock_silver', '은', 1, {MaterialId.silverOre: 3, MaterialId.ironShard: 1}),
        (10, 'harvest_ore_rock_darkiron', '흑철', 2, {MaterialId.darkIronOre: 3, MaterialId.goldOre: 1, MaterialId.shardEarthBreath: 1}),
        (12, 'harvest_ore_rock_mithril', '미스릴', 3, {MaterialId.mithrilOre: 2, MaterialId.starIron: 1}),
      ]) {
        await _page(tester, _ore(rock, hard));
        await _settle(tester, 3);
        await _shot(tester, '${n}_${i.toString().padLeft(2, '0')}_채집_$label광석_멀쩡');
        await _done(tester);
        await _page(tester, _ore(rock, hard, result: const HarvestPlay(HarvestGrade.good), mats: mats));
        await _settle(tester, 14);
        await _shot(tester, '${n}_${(i + 1).toString().padLeft(2, '0')}_채집_$label광석_깨짐결과');
        await _done(tester);
      }
    });

    testWidgets('b97 $n: 대장간 가공 격자 · 작업대 격자 · 보스 장비', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async => c = await _awakened(bag: {
            'ironShard': 9,
            'silverOre': 4,
            'darkIronOre': 2,
            'wood': 6,
            'gold': 3000,
          }));
      await _page(tester, SmithyScreen(key: UniqueKey(), controller: c));
      await tester.tap(find.byKey(const Key('smithyTab_4')));
      await _settle(tester, 4);
      await _shot(tester, '${n}_14_대장간_가공격자');
      await _done(tester);
      await _page(tester, _panel(ProcessPanel(key: UniqueKey(), controller: c, smithy: true, focus: MaterialId.darkIronIngot)));
      await _settle(tester, 4);
      await _shot(tester, '${n}_15_대장간가공_강화에서온칸_금테');
      await _done(tester);
      // 공방 작업대 (되는 칸 · 모자란 칸)
      late AppController w;
      await tester.runAsync(() async =>
          w = await startVillage(14, gains: {'herb': 12, 'slimeJelly': 7, 'fireCore': 1, 'waterCore': 3, 'gold': 2000}));
      await _page(tester, _panel(ProcessPanel(key: UniqueKey(), controller: w)));
      await _settle(tester, 4);
      await _shot(tester, '${n}_16_작업대_가공격자');
      await _done(tester);
      // 보스 장비: 대장장이 아님 · 대장장이
      await _page(tester, SmithyScreen(key: UniqueKey(), controller: c));
      await tester.tap(find.byKey(const Key('smithyTab_5')));
      await _settle(tester, 4);
      await _shot(tester, '${n}_17_보스장비_대장장이아님');
      await _done(tester);
      late AppController s;
      await tester.runAsync(() async => s = await _awakened(main: 'blacksmith', bag: {'gold': 5000}));
      await _page(tester, SmithyScreen(key: UniqueKey(), controller: s));
      await tester.tap(find.byKey(const Key('smithyTab_5')));
      await _settle(tester, 4);
      await _shot(tester, '${n}_18_보스장비_대장장이_지역무기');
      final bossTab = find.byKey(const Key('bossGearTab_boss'));
      if (bossTab.evaluate().isNotEmpty) {
        await tester.tap(bossTab);
        await _settle(tester, 4);
        await _shot(tester, '${n}_19_보스장비_대장장이_보스세트');
      }
      final relicTab = find.byKey(const Key('bossGearTab_relic'));
      if (relicTab.evaluate().isNotEmpty) {
        await tester.tap(relicTab);
        await _settle(tester, 4);
        await _shot(tester, '${n}_20_보스장비_유품');
      }
      await _done(tester);
    });

    testWidgets('b97 $n: 변환 제단', (tester) async {
      _device(tester, d);
      var now = b52.t0;
      late AppController c;
      await tester.runAsync(() async => c = await startVillage(14,
          clock: () => now,
          gains: {'slimeJelly': 9, 'herb': 7, 'boarHide': 3, 'fireCore': 2, 'gold': 2000, 'manaStone': 30},
          more: {
            'alchemy': {
              'potions': {'heal': 3, 'resistFire*': 2, 'healBig**': 1, 'strength': 2},
            },
          }));
      Future<void> altar() async {
        await _page(tester, _panel(ConvertPanel(key: UniqueKey(), controller: c)));
        await _settle(tester, 3);
      }

      await altar();
      await _shot(tester, '${n}_21_변환제단_빈상태_상위변환');
      for (var i = 1; i < 4; i++) {
        await tester.tap(find.byKey(Key('convTab_$i')));
        await _settle(tester, 3);
        await _shot(tester, '${n}_${21 + i}_변환제단_탭${['', '교환', '정제', '분해'][i]}');
        if (i == 1) {
          final ex = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('convEx_'));
          if (ex.evaluate().isNotEmpty) {
            final b = find.descendant(of: ex.first, matching: find.byType(GestureDetector)).first;
            await tester.tap(b, warnIfMissed: false);
            await _settle(tester, 4);
            if (find.byKey(const Key('convExchangeSheet')).evaluate().isNotEmpty) await _shot(tester, '${n}_25_변환제단_교환고르기');
            await tester.tapAt(const Offset(10, 60));
            await _settle(tester, 3);
          }
        }
      }
      ConvertPanel.lastTab = 0;
      await tester.runAsync(() async => await c.startConvert(ConvertRules.upgrade(MaterialId.slimeJelly)!));
      await altar();
      await _shot(tester, '${n}_26_변환제단_변환중');
      now = now.add(const Duration(minutes: 15));
      await altar();
      await _shot(tester, '${n}_27_변환제단_다됨');
      await _done(tester);
    });

    testWidgets('b97 $n: 잡화상 물약 값 · 팔기', (tester) async {
      _device(tester, d);
      late AppController one;
      await tester.runAsync(() async => one = await startVillage(8, gains: {'gold': 900}));
      await _page(tester, ShopScreen(key: UniqueKey(), controller: one));
      final heal1 = find.byKey(const Key('shopItem_heal'));
      if (heal1.evaluate().isNotEmpty) await _mid(tester, heal1, 0.3);
      await _shot(tester, '${n}_28_잡화상_물약값_1막');
      await _done(tester);
      late AppController three;
      await tester.runAsync(() async {
        three = await b53.opened(level: 30);
        await three.store.saveJson('alchemy', {
          'potions': {'heal': 3, 'resistFire*': 2, 'healBig**': 1, 'strength': 2, 'healBig': 2},
        });
        three = (await b52.start(three.store as InMemoryRecordStore)).$1;
      });
      await _page(tester, ShopScreen(key: UniqueKey(), controller: three));
      final heal3 = find.byKey(const Key('shopItem_heal'));
      if (heal3.evaluate().isNotEmpty) await _mid(tester, heal3, 0.3);
      await _shot(tester, '${n}_29_잡화상_물약값_3막');
      await _done(tester);
      await _page(tester, ShopScreen(key: UniqueKey(), controller: three, sellGroup: SellGroup.item));
      await _settle(tester, 4);
      final row = find.byKey(const Key('sellRow_p:healBig**'));
      if (row.evaluate().isNotEmpty) await _mid(tester, row, 0.3);
      await _shot(tester, '${n}_30_팔기_만든물약값');
      await _done(tester);
    });
  }
}

// 묶음 98: #495 막 = 이야기 · #500 조각 하루 한도 · #501 희귀 스킬북 아이템 · #502 3막 경험치 · 곡선 0.06 ·
// #505 길 채우기 · #499 천막 여관 · #497 창 · #498 레시피 설명 · #503 펫 카드 · #504 야영지 · #506 고르는 칸

import 'dart:math' as math;

import 'package:flutter/material.dart' hide Element;
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/models/daily_record.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/data/health/health_source.dart';
import 'package:isekai_reality/data/storage/record_store.dart';
import 'package:isekai_reality/features/act3/act3_town.dart';
import 'package:isekai_reality/theme/game_sheet.dart';
import 'package:isekai_reality/theme/top_notice.dart';

import 'batch52_test.dart' as b52;
import 'batch53_test.dart' as b53;
import 'batch56_test.dart' as b56;
import 'batch95_test.dart' as t95;
import 'support/village_seed.dart';

/// 같은 저장소로 [at] 시각에 다시 켬 (다음 날 확인)
Future<AppController> restartAt(InMemoryRecordStore s, DateTime at) async {
  final c = AppController(
    store: s,
    health: FakeHealthSource(stepsByDay: {DailyRecord.dayKeyOf(at): 1000}),
    clock: () => at,
    random: math.Random(7),
  )..mailSources = const [];
  await c.init();
  return c;
}

void _phone(WidgetTester t, {double w = 390, double h = 844}) {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

/// 각성한 3막 계정 (가방 [bag])
Future<AppController> awakened({String main = 'warrior', Map<String, int> bag = const {}}) async {
  final o = await b53.opened(level: 30);
  final store = o.store as InMemoryRecordStore;
  await store.saveJson('jobs', {
    'awakened': true,
    'main': main,
    'owned': [main],
    'v57': true,
    'v31': true,
  });
  final c = (await b52.start(store)).$1;
  if (bag.isNotEmpty) await c.admitBagForTest(bag);
  return c;
}

void main() {
  setUp(() => b56.now = b52.t0);

  group('#495 「막」 = 그 막 이야기가 열린 뒤', () {
    test('정령과 헤어지기 전이면 Lv.14여도 1막 (물약 값 · 광석)', () async {
      final c = await startVillage(14, gains: {'gold': 500});
      expect(c.farewellDone, isFalse);
      expect(c.oreAct, 1);
      expect(c.listPrice(ShopItem.heal), 30);
      expect(HarvestRules.mainOre(c.oreAct), MaterialId.ironShard);
    });

    test('3막 계정은 3막 값 · 흑철', () async {
      final c = await b53.opened(level: 30);
      expect(c.oreAct, 3);
      expect(c.listPrice(ShopItem.heal), 60);
    });
  });

  group('#500 희귀 책 조각 하루 한도', () {
    test('확률은 묶음 97의 절반쯤 · 책장은 그대로', () {
      expect(BookDropRules.bossMeteor, 0.15);
      expect(BookDropRules.lampGuard, 0.25);
      expect(BookDropRules.nightShadow, 0.05);
      expect(BookDropRules.chestLucky, 0.25);
      expect(BookDropRules.guardianWind, 0.2);
      expect(BookDropRules.gardenEarth, 0.08);
      expect(BookDropRules.fieldPage, 0.06);
      expect(BookDropRules.shardPerDay, 1);
    });

    test('책마다 하루 1장 — 그날 이미 얻었으면 더 안 나옴 · 다음 날 다시', () async {
      final c = await awakened();
      expect(await c.debugShardRolls(MaterialId.shardMeteor, 5), 1);
      expect(await c.debugShardRolls(MaterialId.shardLuckyHand, 5), 1, reason: '다른 책 조각은 따로');
      expect(await c.debugShardRolls(MaterialId.shardMeteor, 5), 0);
      expect(await c.debugShardRolls(MaterialId.oldPage, 3), 3, reason: '책장은 한도 없음');
      final c2 = await restartAt(c.store as InMemoryRecordStore, b52.t0.add(const Duration(days: 1)));
      expect(await c2.debugShardRolls(MaterialId.shardMeteor, 5), 1);
      expect(c2.player.materialCount(MaterialId.shardMeteor), 2);
    });
  });

  group('#501 희귀 스킬북 아이템', () {
    test('조각 10장 → 가방에 책 (배우지 않음) · 읽으면 배움 · 또 읽으면 단계 +1 (포인트 밖)', () async {
      final c = await awakened(bag: {'shardMeteor': 30});
      expect(await c.makeRareBook(JobSkill.bookMeteor), isTrue);
      expect(c.hasBook(JobSkill.bookMeteor), isFalse);
      expect(c.rareBookCount(JobSkill.bookMeteor), 1);
      expect(c.player.materialCount(MaterialId.shardMeteor), 20);
      final spent = c.skillPointsSpentAll;
      expect(await c.readRareBook(JobSkill.bookMeteor), isTrue);
      expect(c.hasBook(JobSkill.bookMeteor), isTrue);
      expect(c.skillLevel(JobSkill.bookMeteor), 1);
      expect(c.rareBookCount(JobSkill.bookMeteor), 0);
      await c.makeRareBook(JobSkill.bookMeteor);
      await c.makeRareBook(JobSkill.bookMeteor);
      expect(await c.readRareBook(JobSkill.bookMeteor), isTrue);
      expect(c.skillLevel(JobSkill.bookMeteor), 2);
      expect(c.bookExtra(JobSkill.bookMeteor), 1);
      expect(c.skillPointsSpentAll, spent, reason: '책으로 올린 단계는 포인트를 쓰지 않음');
      // 다시 나누기: 책으로 올린 단계는 남음
      await c.resetSkills();
      expect(c.skillLevel(JobSkill.bookMeteor), 2);
      expect(c.skillPointsSpentAll, 0);
      expect(c.rareBookCount(JobSkill.bookMeteor), 1);
    });

    test('포인트로 올린 뒤 책으로 더 — 포인트 몫만 돌려받음 · 5단계면 읽기 흐림', () async {
      final c = await awakened(bag: {'shardGuardOath': 50});
      for (var i = 0; i < 5; i++) {
        await c.makeRareBook(JobSkill.bookGuardOath);
      }
      await c.readRareBook(JobSkill.bookGuardOath);
      expect(await c.raiseSkill(JobSkill.bookGuardOath), isTrue);
      final paid = c.skillPointsSpentAll;
      expect(paid, 1);
      await c.readRareBook(JobSkill.bookGuardOath); // 2 → 3
      expect(c.skillPointsSpentAll, paid);
      await c.readRareBook(JobSkill.bookGuardOath); // 3 → 4
      await c.readRareBook(JobSkill.bookGuardOath); // 4 → 5
      expect(c.skillLevel(JobSkill.bookGuardOath), 5);
      expect(c.skillPointsSpentAll, paid);
      expect(c.canReadRareBook(JobSkill.bookGuardOath), isFalse, reason: '최고 단계');
      expect(await c.readRareBook(JobSkill.bookGuardOath), isFalse);
      await c.resetSkills();
      // 책 3권 몫 (2 · 3 · 4단계 쪽) 은 남고, 포인트 1점만 돌려받음
      expect(c.skillLevel(JobSkill.bookGuardOath), 4);
      expect(c.skillPointsSpentAll, 0);
    });

    test('잡화상에 팔 수 있음 (거래소 기준 값보다 낮게) · 버리기 안 됨 · 조각은 사고팔 수 없음', () async {
      for (final (s, _, _) in JobRules.rareBooks) {
        final m = JobRules.rareItemOf(s)!;
        expect(JobRules.skillOfRareItem(m), s);
        expect(MarketRules.matTradable(m), isTrue);
        expect(BagRules.materialPrice(m), lessThan(MarketRules.rareBookBase(m)));
        expect(MarketRules.base(MarketKind.mat, m.name), MarketRules.rareBookBase(m));
        expect(BagRules.discardable(m), isFalse);
        final shard = JobRules.shardOf(s)!;
        expect(MarketRules.matTradable(shard), isFalse);
        expect(BagRules.sellable(shard), isFalse);
        expect(Materials.info(m).asset, 'assets/images/skill_book${s.name.substring(4)}.webp');
      }
      final c = await awakened(bag: {'rareBookWindRide': 1, 'shardWindRide': 3});
      expect(await c.discardMaterial(MaterialId.rareBookWindRide, 1), isFalse);
      expect(await c.sellMaterial(MaterialId.shardWindRide, 1), isFalse);
      final g = c.player.gold;
      expect(await c.sellMaterial(MaterialId.rareBookWindRide, 1), isTrue);
      expect(c.player.gold, greaterThan(g));
    });
  });

  group('#502 3막 경험치 · 곡선 0.06', () {
    test('필요 경험치: Lv.20까지 그대로 · 그 뒤 × (1 + 0.06 × (레벨 − 20))', () {
      for (final l in [1, 10, 20]) {
        expect(LevelRules.expRequiredFor(l), LevelRules.expRequiredFor(l, legacy: true));
      }
      expect(LevelRules.expRequiredFor(30), (LevelRules.expRequiredFor(30, legacy: true) * 1.6).round());
      expect(LevelRules.expRequiredFor(50), (LevelRules.expRequiredFor(50, legacy: true) * 2.8).round());
      expect(LevelRules.expRequiredFor(50, curve: 97), (LevelRules.expRequiredFor(50, legacy: true) * 2.2).round());
    });

    test('3막 기본 경험치 약 40% 낮춤 (레벨 배율 그대로)', () async {
      expect(Act3Rules.expCut, 0.6);
      expect(BaldrinRules.storyExp, 12);
      final c = await t95.act3With();
      final lv = c.player.level.level;
      final r = await t95.fieldWin(c);
      expect(r.exp, (Act3Rules.fieldExp * 2 * 0.6 * WalkRewardRules.huntMult(lv)).round()); // 두 마리
    });

    test('0.04 표 계정: 켤 때 한 번만 0.06 표로 — 레벨 · 진행 비율 그대로', () async {
      final total = LevelRules.totalExpToReach(45, curve: 97) + LevelRules.expRequiredFor(45, curve: 97) * 3 ~/ 10;
      final store = InMemoryRecordStore(
        level97Account: true,
        profile: const PlayerProfile(name: '하루', spiritName: '불씨', spiritKind: SpiritKind.water, lastSeenLevel: 99),
        history: [
          DailyRecord(date: DateTime(2026, 11, 15), gains: {'exp': total}),
        ],
        json: {
          'tutorial': {'step': TutorialStep.done.index},
          'gates': {'legacy': false, 'v28': true, 'seen': [for (final f in Feature.values) f.name]},
        },
      );
      final (c, _) = await b52.start(store);
      expect(c.player.level.level, 45);
      expect(c.player.level.ratio, closeTo(0.3, 0.01));
      final t = c.player.totalExp;
      final (c2, _) = await b52.start(store);
      expect(c2.player.totalExp, t, reason: '두 번 돌지 않음');
      expect(await store.loadJson('level98'), isNotNull);
    });

    test('묶음 96 표 계정은 두 번 옮겨도 레벨 · 비율 그대로', () async {
      final total = LevelRules.totalExpToReach(52, legacy: true) + LevelRules.expRequiredFor(52, legacy: true) ~/ 2;
      final store = InMemoryRecordStore(
        legacyLevel: true,
        profile: const PlayerProfile(name: '하루', spiritName: '불씨', spiritKind: SpiritKind.water, lastSeenLevel: 99),
        history: [
          DailyRecord(date: DateTime(2026, 11, 15), gains: {'exp': total}),
        ],
        json: {
          'tutorial': {'step': TutorialStep.done.index},
          'gates': {'legacy': false, 'v28': true, 'seen': [for (final f in Feature.values) f.name]},
        },
      );
      final (c, _) = await b52.start(store);
      expect(c.player.level.level, 52);
      expect(c.player.level.ratio, closeTo(0.5, 0.01));
    });
  });

  group('#505 길 채우기', () {
    test('싸움 이기면 길 +400 · 오늘 채운 길 기록', () async {
      final c = await t95.act3With();
      final before = c.road.steps;
      final r = await t95.fieldWin(c);
      expect(r.road, Act3Rules.roadFieldWin);
      expect(c.road.steps, before + Act3Rules.roadFieldWin);
      expect(c.roadToday[Act3Rules.srcFight], Act3Rules.roadFieldWin);
    });

    test('마차: 하루 한 번 금화 · 길 +1,500 · 다음 날 다시', () async {
      final c = await t95.act3With();
      await c.gainRawForTest({'gold': 2000});
      final g = c.player.gold;
      final s = c.road.steps;
      expect(c.canRideCart, isTrue);
      expect(await c.rideCart(), isTrue);
      expect(c.player.gold, g - c.cartGold);
      expect(c.road.steps, s + Act3Rules.roadCart);
      expect(c.cartRiddenToday, isTrue);
      expect(await c.rideCart(), isFalse);
      final c2 = await restartAt(c.store as InMemoryRecordStore, b52.t0.add(const Duration(days: 1)));
      expect(c2.cartRiddenToday, isFalse);
      expect(c2.roadToday[Act3Rules.srcCart], isNull);
    });

    test('펫 원정: 거리만큼 (나는 펫은 더) · 하루 한도', () {
      expect(Act3Rules.roadPet(1000, fly: false), 300);
      expect(Act3Rules.roadPet(1000, fly: true), 450);
      expect(Act3Rules.roadPetDay, 1000);
    });

    test('하루 3.5천 보 + 여정 기력 다 쓰는 사람: 지역마다 약 5~6일', () {
      // 걷기 3,500 · 기력 35 + 천막 30 = 싸움 6.5번 · 마차 · 펫 한도 · 등불 처음 한 번
      const day = 3500 + 6.5 * Act3Rules.roadFieldWin + Act3Rules.roadCart + Act3Rules.roadPetDay;
      final days = (Act3Rules.roadSteps - Act3Rules.roadLampFirst) / day;
      expect(days, inInclusiveRange(4.5, 6.5));
    });
  });

  group('#499 천막 여관', () {
    test('HP · MP는 채우지 않고 하루 한 번 여정 기력 +30', () async {
      final c = await t95.act3With(energy: 40);
      await c.store.saveVitals((await c.store.loadVitals()).copyWith(hp: 5));
      final c2 = (await b52.start(c.store as InMemoryRecordStore)).$1;
      final hp = c2.hp;
      expect(await c2.restAtTent(), 30);
      expect(c2.hp, hp);
      expect(c2.journeyEnergy, 70);
      expect(await c2.restAtTent(), 0);
      expect(c2.innEnergyToday, isFalse);
    });

    testWidgets('버튼: 받을 수 있으면 「쉬기 · 여정 기력 +30」 · 받았으면 흐리게', (t) async {
      _phone(t);
      late AppController c;
      await t.runAsync(() async => c = await t95.act3With(energy: 40));
      await t.pumpWidget(MaterialApp(
          builder: (context, child) => TopNoticeHost(child: child!), home: TownScreen(controller: c)));
      await t.pump(const Duration(milliseconds: 300));
      await t.scrollUntilVisible(find.byKey(const Key('innRest')), 200, scrollable: find.byType(Scrollable).first);
      expect(find.text('쉬기 · 여정 기력 +30'), findsOneWidget);
      await t.runAsync(() => c.restAtTent());
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('오늘은 쉬었어요 · 내일 또'), findsOneWidget);
      expect(find.byKey(const Key('innEnergy')), findsOneWidget);
    });
  });

  group('#504 야영지', () {
    testWidgets('배경 위에 한 사람 · 칩을 누르면 바뀜 · 카드를 누르면 맡은 사람', (t) async {
      _phone(t);
      late AppController c;
      await t.runAsync(() async => c = await t95.act3With());
      await t.pumpWidget(MaterialApp(
          builder: (context, child) => TopNoticeHost(child: child!), home: TownScreen(controller: c)));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('campStage')), findsOneWidget);
      expect(find.byKey(const Key('campBubble')), findsOneWidget);
      await t.tap(find.byKey(const Key('resident_orum')));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('campNpc_orum')), findsOneWidget);
      await t.scrollUntilVisible(find.byKey(const Key('cardStall')), 200, scrollable: find.byType(Scrollable).first);
      await t.tapAt(t.getTopLeft(find.byKey(const Key('cardStall'))) + const Offset(20, 14));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('campNpc_pipi'), skipOffstage: false), findsOneWidget);
    });
  });

  group('#497 창', () {
    testWidgets('긴 내용도 화면의 85%까지 · 손잡이 · ✕로 닫힘', (t) async {
      _phone(t, h: 667, w: 375);
      await t.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => showGameSheet<void>(
                  context: context,
                  builder: (_) => Column(children: [for (var i = 0; i < 80; i++) Text('줄 $i')]),
                ),
                child: const Text('열기'),
              ),
            ),
          ),
        ),
      ));
      await t.tap(find.text('열기'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('sheetHandle')), findsOneWidget);
      final sheet = t.getRect(find.byType(GameSheetFrame));
      expect(sheet.height, lessThanOrEqualTo(667 * 0.85 + 1));
      await t.tap(find.byKey(const Key('sheetClose')));
      await t.pumpAndSettle();
      expect(find.byType(GameSheetFrame), findsNothing);
    });
  });

  group('#498 레시피 설명', () {
    test('정령 물약: 헤어지기 전 · 후 (펫 간식) · 능력 · 저항 물약은 숫자 없이', () async {
      final c = await startVillage(14);
      expect(c.recipeName(PotionId.spiritPotion), '정령 물약');
      expect(c.recipeDescription(PotionId.spiritPotion), contains('스킬 게이지가 빨리'));
      final o = await b53.opened();
      expect(o.recipeName(PotionId.spiritPotion), '펫 간식');
      expect(o.recipeDescription(PotionId.spiritPotion), contains('펫 경험치가 올라요'));
      for (final p in AlchemyRules.all) {
        expect(p.description, isNot(contains('+5')));
        expect(p.description, isNot(contains('-30%')));
        expect(p.description, isNot('정령 물약.'));
      }
    });
  });
}

// 묶음 97: #485 뒤처진 동료 · #486 레벨 곡선 · #488 스킬북 · 책장 · 조각 · #489 광석 ·
// #490 가공 격자 · #491 변환 제단 · #493 보스 장비 탭 · #492 물약 효과 · #494 물약 값

import 'dart:math' as math;

import 'package:flutter/material.dart' hide Element;
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/models/daily_record.dart';
import 'package:isekai_reality/core/models/vitals.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/data/storage/record_store.dart';
import 'package:isekai_reality/features/alchemy/alchemy_screen.dart';
import 'package:isekai_reality/features/alchemy/convert_panel.dart';
import 'package:isekai_reality/features/smithy/smithy_screen.dart';
import 'package:isekai_reality/theme/top_notice.dart';

import 'batch52_test.dart' as b52;
import 'batch53_test.dart' as b53;
import 'support/village_seed.dart';

Widget _app(Widget home) => MaterialApp(
    theme: ThemeData(brightness: Brightness.dark),
    builder: (context, child) => TopNoticeHost(child: child!),
    home: Scaffold(body: SingleChildScrollView(padding: const EdgeInsets.all(12), child: home)));

void _phone(WidgetTester t, {double w = 390}) {
  t.view.physicalSize = Size(w * 3, 844 * 3);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

void main() {
  group('#485 뒤처진 동료', () {
    test('5 이상 ×2 · 10 이상 ×3 · 15 이상 ×4 · 가까우면 ×1', () {
      expect(Act3Rules.allyCatchUp(48, 52), 1);
      expect(Act3Rules.allyCatchUp(47, 52), 2);
      expect(Act3Rules.allyCatchUp(42, 52), 3);
      expect(Act3Rules.allyCatchUp(38, 52), 3);
      expect(Act3Rules.allyCatchUp(37, 52), 4);
    });

  });

  group('#486 레벨 곡선', () {
    test('Lv.20까지 그대로 · 그 뒤 × (1 + 0.04 × (레벨 − 20))', () {
      for (final l in [1, 10, 20]) {
        expect(LevelRules.expRequiredFor(l), LevelRules.expRequiredFor(l, legacy: true));
      }
      // 묶음 98 #502: 0.04 표는 curve: 97
      expect(LevelRules.expRequiredFor(30, curve: 97), (LevelRules.expRequiredFor(30, legacy: true) * 1.4).round());
      expect(LevelRules.expRequiredFor(50, curve: 97), (LevelRules.expRequiredFor(50, legacy: true) * 2.2).round());
      expect(LevelRules.expRequiredFor(30, curve: 97), 1343);
      expect(LevelRules.expRequiredFor(40, curve: 97), 2248);
      expect(LevelRules.expRequiredFor(50, curve: 97), 3386);
      expect(LevelRules.expRequiredFor(60, curve: 97), 4755);
    });

    test('예전 표 계정: 새 표로 다시 셈 (#553) · 두 번 돌지 않음', () async {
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
      final (c, _) = await b52.start(store);
      // 묶음 107 #553: 옮기기 경험치 없이 새 표로 다시 셈
      expect(c.player.level.level, LevelRules.fromTotalExp(oldTotal).level);
      final total = c.player.totalExp;
      final (c2, _) = await b52.start(store);
      expect(c2.player.totalExp, total, reason: '두 번 돌지 않음');
      expect(c2.player.level.level, c.player.level.level);
    });

    test('새 계정은 옮기지 않음', () async {
      final c = await startVillage(30);
      expect(c.player.level.level, 30);
      expect(c.player.level.expIntoLevel, 0);
    });
  });

  group('#488 스킬북', () {
    test('보통 책 14권 (그 막에 나옴) · 희귀 6권 · 조각 10장 · 책장 20장', () {
      expect(JobRules.books, hasLength(14));
      expect(JobRules.rareBooks, hasLength(6));
      expect(JobRules.bookAct(JobSkill.bookCalmMind), 1);
      expect(JobRules.bookAct(JobSkill.bookCareful), 2);
      expect(JobRules.bookAct(JobSkill.bookPacking), 3);
      expect(JobRules.isCommon(JobSkill.bookMeteor), isTrue);
      expect(JobRules.skill(JobSkill.bookMeteor).isBattle, isTrue);
      for (final (s, _, _) in JobRules.rareBooks.skip(1)) {
        expect(JobRules.skill(s).isBattle, isFalse, reason: s.name);
      }
      expect(JobRules.shardsPerBook, 10);
      expect(JobRules.pagesPerBook, 20);
    });

    test('희귀 책: 조각 10장 → 책으로 · 책장 20장 → 보통 책 · 짐 꾸리기 요령 → 가방 +2', () async {
      final o = await b53.opened();
      final store = o.store as InMemoryRecordStore;
      await store.saveJson('jobs', {'awakened': true, 'main': 'warrior', 'owned': ['warrior']});
      final (c0, _) = await b52.start(store);
      await c0.admitBagForTest({'shardMeteor': 10, 'oldPage': 20});
      expect(c0.player.materialCount(MaterialId.shardMeteor), 10);
      expect(await c0.makeRareBook(JobSkill.bookMeteor), isTrue);
      // 묶음 98 #501: 가방에 책 → 읽으면 배움
      expect(await c0.readRareBook(JobSkill.bookMeteor), isTrue);
      expect(c0.hasBook(JobSkill.bookMeteor), isTrue);
      expect(c0.player.materialCount(MaterialId.shardMeteor), 0);
      final cap = c0.bagCapacity;
      expect(await c0.pagesForBook(JobSkill.bookPacking), isTrue);
      expect(c0.player.materialCount(MaterialId.oldPage), 0);
      expect(c0.bagCapacity, cap + 2);
    });

    test('패시브 전투 효과: 단단한 방패 · 반격 · 수호의 맹세 · 그림자 걸음', () {
      Battle mk(Map<JobSkill, int> lv, {int seed = 1}) {
        final b = Battle.forPlayer(
          level: 30,
          stats: StatRules.evenShare(StatRules.pointsFor(30)),
          floors: [BattleRules.fieldFoe(level: 30, monster: MonsterId.babyBoar)],
          rng: math.Random(seed),
        );
        b.commonLevels.addAll(lv);
        return b;
      }

      var plain = 0, shield = 0;
      for (var i = 0; i < 40; i++) {
        final a = mk({}, seed: i)..runToEnd();
        final s = mk({JobSkill.bookSturdyShield: 5}, seed: i)..runToEnd();
        plain += a.playerMaxHp - a.playerHp;
        shield += s.playerMaxHp - s.playerHp;
      }
      expect(shield, lessThan(plain));
      expect(JobRules.guardOathBelow, 0.25);
      expect(JobRules.counterChance(1), greaterThan(0));
      expect(JobRules.shadowStepChance(5), greaterThan(JobRules.shadowStepChance(1)));
    });

    test('책장 · 조각 나오는 곳 확률', () {
      expect(BookDropRules.fieldPage, greaterThan(0));
      expect(BookDropRules.bossMeteor, greaterThan(0));
      expect(BookDropRules.isNight(DateTime(2026, 12, 4, 20)), isTrue);
      expect(BookDropRules.isNight(DateTime(2026, 12, 4, 4)), isTrue);
      expect(BookDropRules.isNight(DateTime(2026, 12, 4, 12)), isFalse);
    });
  });

  group('#489 광석', () {
    test('막마다 주 광석 · 앞 막 광석 가끔 · 드문 광석 · 곡괭이가 모자라면 단단하고 덜', () {
      expect(HarvestRules.mainOre(1), MaterialId.ironShard);
      expect(HarvestRules.mainOre(2), MaterialId.silverOre);
      expect(HarvestRules.mainOre(3), MaterialId.darkIronOre);
      expect(HarvestRules.mainOre(4), MaterialId.mithrilOre);
      final rng = math.Random(3);
      final seen = <MaterialId>{};
      for (var i = 0; i < 400; i++) {
        seen.addAll(HarvestRules.yieldOf(HarvestKind.ore, HarvestGrade.good, rng, oreAct: 4, tier: ToolTier.mithril).keys);
      }
      expect(seen, containsAll([MaterialId.mithrilOre, MaterialId.ironShard, MaterialId.goldOre]));
      expect(HarvestRules.oreHardness(3, ToolTier.stone), greaterThan(HarvestRules.oreHardness(3, ToolTier.silver)));
      expect(HarvestRules.orePerfectHits(3), greaterThan(HarvestRules.orePerfectHits(0)));
      expect(HarvestRules.oreGlowTicks(3), lessThan(HarvestRules.oreGlowTicks(0)));
      expect(HarvestRules.oreRock(3), 'harvest_ore_rock_darkiron');
    });

    test('주괴 가공 · 곡괭이 업그레이드 · 무기 강화 주괴 (등급 · 막)', () {
      final ids = [for (final r in ProcessRules.all) r.id];
      expect(ids, containsAll(['silverIngot', 'darkIronIngot', 'mithrilIngot']));
      expect(HarvestRules.upgradeCostFor(HarvestTool.pickaxe, ToolTier.iron)!.mats, contains(MaterialId.silverIngot));
      expect(HarvestRules.upgradeCostFor(HarvestTool.pickaxe, ToolTier.silver)!.mats, contains(MaterialId.mithrilIngot));
      expect(HarvestRules.upgradeCostFor(HarvestTool.sickle, ToolTier.iron)!.mats, HarvestRules.upgradeCost(ToolTier.iron)!.mats);
      expect(EquipmentRules.weaponIngot(EquipGrade.blue, 3), MaterialId.silverIngot);
      expect(EquipmentRules.weaponIngot(EquipGrade.purple, 3), MaterialId.darkIronIngot);
      expect(EquipmentRules.weaponIngot(EquipGrade.purple, 1), MaterialId.ironIngot, reason: '아직 못 캐는 광석은 안 씀');
      expect(EquipmentRules.weaponIngot(EquipGrade.orange, 4), MaterialId.mithrilIngot);
    });
  });

  group('#490 · #491 · #493 화면', () {
    testWidgets('가공 격자: 되는 칸 먼저 · 가진 / 필요', (t) async {
      _phone(t, w: 375);
      late AppController c;
      await t.runAsync(() async => c = await startVillage(14, gains: {'ironShard': 6, 'gold': 300}));
      await t.pumpWidget(_app(ProcessPanel(controller: c, smithy: true, focus: MaterialId.ironIngot)));
      await t.pump();
      expect(find.byKey(const Key('processRow_ingot')), findsOneWidget);
      expect(find.text('6 / 3'), findsWidgets);
      expect(t.takeException(), isNull);
    });

    testWidgets('변환 제단: 탭 4개 · 분해는 물약만', (t) async {
      _phone(t);
      late AppController c;
      await t.runAsync(() async => c = await startVillage(14, gains: {'slimeJelly': 9, 'gold': 300}));
      await t.pumpWidget(_app(ConvertPanel(controller: c)));
      await t.pump();
      expect(find.byKey(const Key('convertEmpty')), findsOneWidget);
      for (var i = 0; i < 4; i++) {
        expect(find.byKey(Key('convTab_$i')), findsOneWidget);
      }
      await t.tap(find.byKey(const Key('convTab_3')));
      await t.pump();
      expect(find.byKey(const Key('convGrid_3')).evaluate().isEmpty || find.textContaining('젤리').evaluate().isEmpty, isTrue);
      expect(ConvertPanel.lastTab, 3);
      ConvertPanel.lastTab = 0;
    });

    testWidgets('보스 장비: 대장장이가 아니면 보스 세트 · 잠금 칸 없음 · 한 줄', (t) async {
      _phone(t);
      late AppController c;
      await t.runAsync(() async => c = await startVillage(20));
      await t.pumpWidget(MaterialApp(home: BossSetScreen(controller: c)));
      await t.pump();
      expect(find.byKey(const Key('bossSmithLine')), findsOneWidget);
      expect(find.byKey(const Key('bossSet_warden')), findsNothing);
      expect(find.textContaining('???'), findsNothing);
    });
  });

  group('#492 · #494 물약', () {
    test('능력 물약 = 능력치의 12% (적어도 5) · 저항 45% · 속성 공격이 더 아픈 곳', () {
      expect(AlchemyRules.buffAmount(10), 5);
      expect(AlchemyRules.buffAmount(100), 12);
      expect(AlchemyRules.resistCut, 0.45);
      final base = BattleRules.fieldFoe(level: 30, monster: MonsterId.fireSlime);
      final f = Foe(monster: MonsterId.fireSlime, maxHp: 999999, attack: base.attack, defense: base.defense, speed: base.speed);
      int taken(double edge, Map<Element, double> resist) {
        var sum = 0;
        for (var i = 0; i < 30; i++) {
          final b = Battle.forPlayer(
              level: 30, stats: StatRules.evenShare(StatRules.pointsFor(30)), floors: [f], rng: math.Random(i), resist: resist);
          b.elementEdge = edge;
          for (var k = 0; k < 30 && !b.isOver; k++) {
            b.tick();
          }
          sum += b.playerMaxHp - b.playerHp;
        }
        return sum;
      }

      final plain = taken(0, const {});
      final edge = taken(AlchemyRules.edgeBoss, const {});
      final resisted = taken(AlchemyRules.edgeBoss, {Element.fire: AlchemyRules.resistCut});
      expect(edge, greaterThan(plain));
      expect(resisted, lessThan(edge));
    });

    test('사는 값: 막이 오를수록 비쌈 · 파는 값 ≥ 재료 값 · 산 값보다 낮음', () {
      for (final i in ShopItem.values.where(PotionPriceRules.isPotion)) {
        final made = AlchemyRules.all.where((p) => p.shopItem == i).firstOrNull;
        for (final a in [1, 2, 3, 4]) {
          expect(PotionPriceRules.buyPrice(i, a), greaterThan(BagRules.itemPrice(i)), reason: '${i.name} $a');
        }
        expect(PotionPriceRules.buyPrice(i, 3), greaterThanOrEqualTo(PotionPriceRules.buyPrice(i, 1)));
        if (made != null) expect(BagRules.itemPrice(i), greaterThanOrEqualTo(PotionPriceRules.craftValue(made)));
      }
      for (final p in AlchemyRules.all) {
        expect(PotionPriceRules.sellOf(p), greaterThanOrEqualTo(PotionPriceRules.craftValue(p)), reason: p.name);
        expect(PotionPriceRules.sellOf(p, quality: 2), greaterThan(PotionPriceRules.sellOf(p)));
      }
    });

    test('3막 잡화상 물약 값 · 공방 물약 팔기', () async {
      final c = await b53.opened();
      expect(c.oreAct, 3);
      expect(c.listPrice(ShopItem.heal), PotionPriceRules.buyPrice(ShopItem.heal, 3));
      final g0 = c.player.gold;
      expect(await c.buy(ShopItem.heal), PurchaseCheck.ok);
      expect(c.player.gold, g0 - c.shopPrice(ShopItem.heal));
    });
  });

  test('새 재료 모두 그림 · 이름', () {
    for (final m in [
      MaterialId.oldPage,
      MaterialId.shardMeteor,
      MaterialId.silverOre,
      MaterialId.silverIngot,
      MaterialId.darkIronOre,
      MaterialId.darkIronIngot,
      MaterialId.mithrilOre,
      MaterialId.mithrilIngot,
      MaterialId.goldOre,
      MaterialId.starIron,
    ]) {
      expect(Materials.info(m).name, isNotEmpty);
    }
    expect(const Vitals().hp, isNull);
    expect(EquipGrade.values, isNotEmpty);
  });
}

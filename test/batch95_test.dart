// 묶음 95: #475 하루 한 칸은 못 깬 섬 · #476 마르타 도시락 하루 1개 · #477 여정 기력 안내 ·
// #479 가방 가득 → 결과 창 팔기 / 버리기 · #480 영웅 · 전설 펫 그림 가운데 · #481 상태 내 펫 크게 ·
// #482 동료 장비 닳고 수리 · #483 동료 장비 비교

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Element;
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/format.dart';
import 'package:isekai_reality/core/models/act3_state.dart';
import 'package:isekai_reality/core/models/armory.dart';
import 'package:isekai_reality/core/models/daily_record.dart';
import 'package:isekai_reality/core/models/vitals.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/data/storage/record_store.dart';
import 'package:isekai_reality/features/act3/act3_screen.dart';
import 'package:isekai_reality/features/battle/bag_rest_block.dart';
import 'package:isekai_reality/features/pets/companion_pet_panel.dart';
import 'package:isekai_reality/features/pets/pet_art.dart';
import 'package:isekai_reality/features/town/inn_screen.dart';
import 'package:isekai_reality/theme/ornaments.dart';
import 'package:isekai_reality/theme/top_notice.dart';

import 'batch52_test.dart' as b52;
import 'batch53_test.dart' as b53;
import 'support/village_seed.dart';

Widget _app(Widget home) => MaterialApp(
    theme: ThemeData(brightness: Brightness.dark),
    builder: (context, child) => TopNoticeHost(child: child!),
    home: home);

void _phone(WidgetTester t, {double w = 390}) {
  t.view.physicalSize = Size(w * 3, 844 * 3);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

/// 3막 계정 (편지까지 끝냄 · 고른 쪽 [choice] · 도시락 [lunch] · 도시락을 받은 날 [lunchDay])
Future<AppController> act3With({String? choice = 'marta', int lunch = 0, String? lunchDay, int energy = 100}) async {
  final c0 = await b53.opened();
  await c0.store.saveJson(
      'act3',
      c0.act3
          .copyWith(
              energy: energy,
              firstFight: true,
              flags: {'volk', 'wallFought'},
              choice: choice,
              lunch: lunch,
              lunchDay: lunchDay)
          .toJson());
  return (await b52.start(c0.store as InMemoryRecordStore)).$1;
}

/// 가방 칸을 모두 99개 묶음으로 채운다 (어떤 재료가 와도 넘침). [first] 를 먼저
Map<String, int> fullStacks(AppController c, {List<MaterialId> first = const []}) {
  final free = c.bagCapacity - c.bagUsed;
  final order = [
    ...first,
    for (final m in MaterialId.values)
      if (!first.contains(m) && !Materials.isHerb(m) && c.player.materialExact(m) == 0) m,
  ];
  return {for (final m in order.take(free)) m.name: 99};
}

/// 가방이 꼭 가득한 마을 계정 (필드 사냥 · 원정)
Future<AppController> fullVillage({Vitals? vitals}) async {
  final c0 = await startVillage(14, farewell: true);
  return startVillage(14, farewell: true, vitals: vitals, gains: {...fullStacks(c0), 'gold': 500});
}

/// 3막 계정 가방을 가득 (99 묶음)
Future<void> fillAct3Bag(AppController c) async {
  await c.admitBagForTest(fullStacks(c));
}

Future<Act3FightResult> fieldWin(AppController c) async {
  final b = c.startAct3Fight('baldrin_ashplain')!;
  b53.win(b);
  return c.finishAct3Fight(b);
}

void main() {
  group('#475 하이랜드: 하루 한 칸은 아직 못 깬 섬', () {
    test('저녁: 아침 섬이 못 깬 섬이 아니었으면(아침을 못 봤어도) 못 깬 섬 중에서만', () {
      expect(HighlandRules.eveningMustUnbeaten(evening: true, amSameDay: true, amFresh: false), isTrue);
      expect(HighlandRules.eveningMustUnbeaten(evening: true, amSameDay: false, amFresh: false), isTrue);
      expect(HighlandRules.eveningMustUnbeaten(evening: true, amSameDay: true, amFresh: true), isFalse);
      expect(HighlandRules.eveningMustUnbeaten(evening: false, amSameDay: false, amFresh: false), isFalse);
      const beaten = {Isle.wind, Isle.light, Isle.ice};
      for (var i = 0; i < 200; i++) {
        final s = HighlandRules.pickIsle(slot: 'e$i', first: false, beaten: beaten, avoid: Isle.wind, mustUnbeaten: true);
        expect(s, isIn([Isle.thunder, Isle.water]));
      }
    });

    test('다섯 섬을 다 깼으면 지금처럼 무작위 · 첫 섬은 바람 그대로', () {
      final all = Isle.values.toSet();
      final seen = {
        for (var i = 0; i < 200; i++)
          HighlandRules.pickIsle(slot: 'z$i', first: false, beaten: all, mustUnbeaten: true),
      };
      expect(seen, hasLength(5));
      expect(HighlandRules.pickIsle(slot: 'x', first: true, beaten: const {}, mustUnbeaten: true), Isle.wind);
    });
  });

  group('#476 마르타의 도시락 하루 1개', () {
    test('마르타를 고른 사람: 하루 한 번 1개 · 3개면 「아직 남았잖니?」 · 다음 날 다시', () async {
      final c = await act3With(lunch: 1);
      expect(c.martaChosen, isTrue);
      expect(c.lunchRefillReady, isTrue);
      expect(await c.takeLunch(), 1);
      expect(c.lunchCount, 2);
      expect(c.lunchRefillReady, isFalse, reason: '오늘은 받음');
      expect(await c.takeLunch(), -1);
      final full = await act3With(lunch: 3);
      expect(await full.takeLunch(), 0);
      expect(full.lunchCount, 3);
      expect(full.lunchRefillReady, isTrue, reason: '가득이면 받은 것으로 세지 않음');
      final yesterday = DailyRecord.dayKeyOf(b52.t0.subtract(const Duration(days: 1)));
      final next = await act3With(lunch: 0, lunchDay: yesterday);
      expect(next.lunchRefillReady, isTrue);
      expect(await next.takeLunch(), 1);
      expect(next.lunchCount, 1);
    });

    test('가렌을 고른 사람 · 아직 안 고른 사람은 없음', () async {
      final g = await act3With(choice: 'garen');
      expect(g.lunchRefillReady, isFalse);
      expect(await g.takeLunch(), -1);
      final none = await act3With(choice: null);
      expect(none.lunchRefillReady, isFalse);
    });

    testWidgets('여관: 「도시락 받기」 → 알림 · 3개면 마르타가 「아직 남았잖니?」', (t) async {
      _phone(t);
      late AppController c;
      await t.runAsync(() async => c = await act3With(lunch: 3));
      await t.pumpWidget(_app(InnScreen(controller: c)));
      await t.pump();
      expect(find.byKey(const Key('innLunchTake')), findsOneWidget);
      await t.runAsync(() async {
        await t.tap(find.byKey(const Key('innLunchTake')));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await t.pump();
      expect(t.widget<KText>(find.byKey(const Key('npcLine_marta'))).data, BaldrinRules.lunchFullLine);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 6));
    });

    testWidgets('가렌을 고르면 여관에 버튼 없음', (t) async {
      _phone(t);
      late AppController c;
      await t.runAsync(() async => c = await act3With(choice: 'garen'));
      await t.pumpWidget(_app(InnScreen(controller: c)));
      await t.pump();
      expect(find.byKey(const Key('innLunchTake')), findsNothing);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 6));
    });
  });

  group('#477 여정 기력 안내 창', () {
    testWidgets('막대를 누르면: 채우는 법(걸음 · 천막 여관 · 도시락) · 쓰는 곳', (t) async {
      _phone(t);
      late AppController c;
      await t.runAsync(() async => c = await act3With(lunch: 2, energy: 20));
      await t.pumpWidget(_app(Act3Screen(controller: c)));
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(find.byKey(const Key('act3EnergyTap')));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('act3EnergyInfo')), findsOneWidget);
      expect(find.text('여정 기력 20 / 100'), findsWidgets);
      expect(find.byKey(const Key('energyInfoSteps')), findsOneWidget);
      expect(find.byKey(const Key('energyInfoInn')), findsOneWidget);
      expect(find.byKey(const Key('energyInfoLunch')), findsOneWidget);
      expect(find.byKey(const Key('energyInfoUse')), findsOneWidget);
      expect(find.text('아직'), findsOneWidget);
    });

    testWidgets('마르타를 안 골랐으면 도시락 줄 없음', (t) async {
      _phone(t);
      late AppController c;
      await t.runAsync(() async => c = await act3With(choice: 'garen'));
      await t.pumpWidget(_app(Act3Screen(controller: c)));
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(find.byKey(const Key('act3EnergyTap')));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('energyInfoLunch')), findsNothing);
    });
  });

  group('#479 가방이 가득할 때 전투 보상', () {
    test('보통 사냥: 우편함 대신 결과 창 팔기 · 칸은 넘지 않음', () async {
      final c = await fullVillage();
      expect(c.bagUsed, c.bagCapacity);
      final mails0 = c.giftMails.where((m) => m.id.startsWith('bag_')).length;
      BagRest? rest;
      for (final spawn in c.todaySpawns.take(4)) {
        final b = c.startFieldBattle(spawn)!..runToEnd();
        b.foeHp = 0;
        await c.finishFieldBattle(spawn, b);
        expect(c.bagUsed, lessThanOrEqualTo(c.bagCapacity));
        rest = c.battleRest;
        if (rest != null) break;
      }
      expect(rest, isNotNull);
      expect(c.giftMails.where((m) => m.id.startsWith('bag_')).length, mails0, reason: '우편함에 가지 않음');
      expect(rest!.gold, greaterThan(0));
      final g0 = c.player.gold;
      expect(await c.sellBattleRest(), rest.gold);
      expect(c.player.gold, g0 + rest.gold);
      expect(c.battleRest, isNull);
      expect(c.pendingBagSold, 0, reason: '직접 팔면 알림 없음');
    });

    test('버리기 · 고르지 않고 닫으면 팔기 + 위 알림', () async {
      final c = await fullVillage();
      Future<void> hunt() async {
        for (final spawn in c.todaySpawns) {
          if (c.battleRest != null) return;
          final b = c.startFieldBattle(spawn);
          if (b == null) continue;
          b.runToEnd();
          await c.finishFieldBattle(spawn, b);
        }
      }

      await hunt();
      expect(c.battleRest, isNotNull);
      final g0 = c.player.gold;
      await c.discardBattleRest();
      expect(c.battleRest, isNull);
      expect(c.player.gold, g0);
      await hunt();
      final r = c.battleRest;
      if (r != null) {
        final got = await c.settleBattleRest();
        expect(got, r.gold);
        final s = c.takeBagSold();
        expect(s.count, r.count);
        expect(s.gold, r.gold);
        expect(BagRest.soldNotice(s.count, s.gold), startsWith('가방이 가득해 ${s.count}개를 팔았어요 · 금화 '));
      }
    });

    test('3막 보통 싸움(장비) → 결과 창 · 숨은 보스(보스) → 우편함 그대로', () async {
      final c = await act3With(choice: 'garen');
      await fillAct3Bag(c);
      expect(c.bagFree, 0);
      final mails0 = c.giftMails.where((m) => m.id.startsWith('bag_')).length;
      var got = 0;
      for (var i = 0; i < 10 && (c.battleRest?.equips.isEmpty ?? true); i++) {
        final r = await fieldWin(c);
        got += r.items.length;
      }
      expect(got, greaterThan(0));
      expect(c.battleRest!.equips, isNotEmpty);
      expect(c.giftMails.where((m) => m.id.startsWith('bag_')).length, mails0);
      expect(c.bagUsed, lessThanOrEqualTo(c.bagCapacity));
      await c.sellBattleRest();
      // 보스 (바람의 굴) — 지금처럼 우편함
      final store = c.store as InMemoryRecordStore;
      await store.saveJson('act3', c.act3.copyWith(energy: 100, flags: {...c.act3.flags, 'den', 'lamp'}).toJson());
      final c2 = (await b52.start(store)).$1;
      final b = c2.startEncounter(c2.denFight)!;
      b53.win(b);
      await c2.finishAct3Fight(b);
      expect(c2.battleRest, isNull);
      expect(c2.giftMails.where((m) => m.id.startsWith('bag_')).length, greaterThan(mails0));
      expect(c2.bagUsed, lessThanOrEqualTo(c2.bagCapacity));
    });

    test('원정: 넘친 것은 원정 기록에 · 결과 창에서 팔기 / 버리기 · 넘기면 팔기', () async {
      final c0 = await startVillage(14, farewell: true);
      final t = vt0;
      Expedition ex(String id) => Expedition(
            spawnId: id,
            monster: MonsterId.giantRat.name,
            lat: 37.5,
            lng: 127.0,
            distanceM: 300,
            mpCost: 1,
            startedAt: t.subtract(const Duration(minutes: 30)),
            arriveAt: t.subtract(const Duration(minutes: 20)),
            returnAt: t.subtract(const Duration(minutes: 10)),
          );
      final c = await startVillage(14,
          farewell: true,
          vitals: Vitals(hp: 99999, expeditions: [ex('a1'), ex('a2')]),
          gains: {...fullStacks(c0), 'gold': 500});
      expect(c.bagUsed, lessThanOrEqualTo(c.bagCapacity));
      final done = c.finishedExpeditions;
      expect(done, hasLength(2));
      final withRest = [for (final e in done) if (c.expeditionRest(e) != null) e];
      expect(withRest, isNotEmpty, reason: '이긴 원정의 전리품이 넘침');
      // 묶음 111 #572: 의뢰 단계 재료가 넘친 우편은 따로
      expect(c.giftMails.where((m) => m.id.startsWith('bag_') && !m.title.contains('의뢰 보상 재료')), isEmpty);
      final e = withRest.first;
      final r = c.expeditionRest(e)!;
      final g0 = c.player.gold;
      expect(await c.settleExpeditionRest(e), r.gold);
      expect(c.player.gold, g0 + r.gold);
      expect(c.expeditionRest(e), isNull);
      // 나머지는 결과 창을 넘기면 팔기 + 위 알림
      final others = [for (final x in withRest.skip(1)) c.expeditionRest(x)!];
      await c.acknowledgeExpedition();
      expect(c.takeBagSold().count, others.fold<int>(0, (a, b) => a + b.count));
    });

    testWidgets('결과 덩어리: 팔기 금화 · 버리기는 한 번 더(3초)', (t) async {
      _phone(t);
      var sold = 0, dropped = 0;
      final rest = BagRest(mats: const {'ratHide': 3, 'slimeJelly': 2}, equips: const [], gold: 42);
      await t.pumpWidget(_app(Scaffold(
          body: Padding(
              padding: const EdgeInsets.all(16),
              child: BagRestBlock(
                  rest: rest,
                  onSell: () async {
                    sold++;
                    return 42;
                  },
                  onDiscard: () async => dropped++)))));
      expect(find.byKey(const Key('bagRestTitle')), findsOneWidget);
      expect(find.text('모두 팔기 · 금화 42'), findsOneWidget);
      await t.tap(find.byKey(const Key('bagRestDiscard')));
      await t.pump();
      expect(find.text(BagRestBlock.discardArm), findsOneWidget);
      expect(dropped, 0);
      await t.pump(const Duration(seconds: 4));
      expect(find.text('버리기'), findsOneWidget, reason: '3초 지나면 돌아옴');
      await t.tap(find.byKey(const Key('bagRestDiscard')));
      await t.pump();
      await t.tap(find.byKey(const Key('bagRestDiscard')));
      await t.pump();
      expect(dropped, 1);
      expect(find.text('버렸어요'), findsOneWidget);
      expect(sold, 0);
    });
  });

  group('#480 · #481 펫 그림', () {
    testWidgets('영웅 · 전설 36장: 가운데 · 위아래 여백이 같고 5% 이상 · 전투 무대는 발이 땅에', (t) async {
      const hero = [
        PetSpecies.wolf, PetSpecies.turtle, PetSpecies.panther, PetSpecies.whale, PetSpecies.phoenix, PetSpecies.stag,
        PetSpecies.pegasus, PetSpecies.behemoth, PetSpecies.nightmare, PetSpecies.leviathan, PetSpecies.dragon,
        PetSpecies.unicorn,
      ];
      await t.runAsync(() async {
        var n = 0;
        for (final s in hero) {
          for (final (adult, awake) in const [(false, false), (true, false), (true, true)]) {
            final path = PetRules.info(s).asset(adult: adult, awake: awake);
            final codec = await ui.instantiateImageCodec(File(path).readAsBytesSync());
            final im = (await codec.getNextFrame()).image;
            final px = (await im.toByteData(format: ui.ImageByteFormat.rawRgba))!;
            final w = im.width, h = im.height;
            var top = h, bottom = 0;
            for (var y = 0; y < h; y++) {
              for (var x = 0; x < w; x += 2) {
                if (px.getUint8((y * w + x) * 4 + 3) > 8) {
                  if (y < top) top = y;
                  if (y > bottom) bottom = y;
                  break;
                }
              }
            }
            final topGap = top / h, botGap = (h - 1 - bottom) / h;
            expect((topGap - botGap).abs(), lessThan(0.02), reason: path);
            expect(topGap, greaterThanOrEqualTo(0.045), reason: path);
            expect(petArtBottom[path], isNotNull, reason: path);
            expect((petArtBottom[path]! - botGap).abs(), lessThan(0.02), reason: path);
            n++;
          }
        }
        expect(n, 36);
      });
    });

    testWidgets('상태 「내 펫」: 그림이 칸 폭의 약 85% · 이름 · Lv가 칸 안에', (t) async {
      // 실제 상태 화면 폭 (큰 iPhone 칸 약 106 · SE 약 89)
      for (final (w, lo, hi) in const [(342.0, 86.0, 96.0), (291.0, 72.0, 80.0)]) {
        _phone(t);
        late AppController c;
        await t.runAsync(() async => c = await startVillage(14, farewell: true));
        await t.pumpWidget(_app(Scaffold(
            body: Align(
                alignment: Alignment.topCenter,
                child: SizedBox(width: w + 20, child: CompanionPetPanel(controller: c))))));
        await t.pump();
        final art = find.byWidgetPredicate((x) => x is KeyedSubtree && '${x.key}'.contains('statusPetArt_'));
        expect(art, findsWidgets);
        final size = t.getSize(art.first);
        expect(size.width, inInclusiveRange(lo, hi), reason: 'w=$w');
        final tile = t.getSize(find.byWidgetPredicate((x) => x is GestureDetector && '${x.key}'.contains('statusPet_')).first);
        expect(size.width / tile.width, closeTo(petTileArtRatio, 0.02));
        expect(t.takeException(), isNull);
      }
    });
  });

  group('#482 동료 장비 내구도 · 수리', () {
    Future<(AppController, AllyData)> withAllyGear({int durability = 100}) async {
      final c0 = await act3With(choice: 'garen');
      final store = c0.store as InMemoryRecordStore;
      await store.saveJson(
          'armory',
          c0.armory
              .copyWith(items: [
                ...c0.armory.items,
                EquipItem(uid: 'ag1', base: EquipBase.armor, grade: EquipGrade.blue, durability: durability),
              ])
              .toJson());
      final c = (await b52.start(store)).$1;
      final a = c.partyAllies.first;
      expect(await c.equipAlly(a.id, 'ag1'), isTrue);
      return (c, c.act3.ally(a.id)!);
    }

    test('함께 싸우면 동료 장비도 닳음 · 0이 되면 「리안의 ○○이 망가졌어요」 · 효과 절반', () async {
      final (c, a) = await withAllyGear(durability: 1);
      // 묶음 96 #484: 동료는 절반 → 필드 두 번에 1
      await fieldWin(c);
      expect(c.takeAllyBroken(), isEmpty);
      await fieldWin(c);
      final g = c.act3.ally(a.id)!.gear.firstWhere((g) => g.uid == 'ag1');
      expect(g.durability, 0);
      final lines = c.takeAllyBroken();
      expect(lines, hasLength(1));
      expect(lines.first, '${a.name}의 ${josa(EquipmentRules.info(EquipBase.armor).name, '이/가')} 망가졌어요 · 대장간에서 고쳐요');
      expect(c.takeAllyBroken(), isEmpty);
      expect(EquipmentRules.bonusOf([g]).reduce, lessThan(EquipmentRules.bonusOf([g.copyWith(durability: 100)]).reduce),
          reason: '0이면 효과 절반');
    });

    test('필드 1 · 요새 층 2 (내 장비의 필드 · 던전과 같게) · 동료는 그 절반', () async {
      final (c, a) = await withAllyGear();
      await fieldWin(c);
      await fieldWin(c);
      expect(c.act3.ally(a.id)!.gear.first.durability, 100 - EquipmentRules.fieldWear);
      expect(Act3Rules.fightWear(true), EquipmentRules.dungeonWear);
    });

    test('대장간: 동료 장비 수리 (같은 값) · 벗기면 내구도 그대로 가방으로', () async {
      final (c, a) = await withAllyGear(durability: 40);
      final rs = c.allyRepairs;
      expect(rs, hasLength(1));
      expect(rs.first.ally.id, a.id);
      final item = rs.first.gear.single;
      final cost = c.masteryRepairCost(item);
      expect(cost, greaterThan(0));
      final g0 = c.player.gold;
      expect(await c.repairAllyGear(a.id, 'ag1'), isTrue);
      expect(c.player.gold, g0 - cost);
      expect(c.act3.ally(a.id)!.gear.first.durability, EquipmentRules.maxDurability);
      expect(c.allyRepairs, isEmpty);
      // 다시 닳게 한 뒤 벗기기
      await fieldWin(c);
      await fieldWin(c);
      await c.unequipAlly(a.id, EquipSlot.body);
      expect(c.armory.byUid('ag1')!.durability, EquipmentRules.maxDurability - EquipmentRules.fieldWear);
    });
  });

  group('#483 동료 장비 비교', () {
    test('안 입었으면 모두 ↑ · 더 좋으면 ▲ · 같은 장비면 빈 목록 · 무기 「잘 맞아요」', () async {
      final c0 = await act3With(choice: 'garen');
      final store = c0.store as InMemoryRecordStore;
      await store.saveJson(
          'armory',
          c0.armory
              .copyWith(items: [
                ...c0.armory.items,
                const EquipItem(uid: 'q1', base: EquipBase.armor, grade: EquipGrade.white),
                const EquipItem(uid: 'q2', base: EquipBase.armor, grade: EquipGrade.purple),
                const EquipItem(uid: 'q3', base: EquipBase.armor, grade: EquipGrade.white),
              ])
              .toJson());
      final c = (await b52.start(store)).$1;
      final a = c.partyAllies.first;
      final w = c.armory.byUid('q1')!;
      final lines0 = c.allyGearLines(a, w);
      expect(lines0, isNotEmpty);
      expect(lines0.every((l) => l.$1), isTrue);
      expect(c.allyGearBetter(a, w), isTrue);
      await c.equipAlly(a.id, 'q1');
      final a1 = c.act3.ally(a.id)!;
      expect(c.allyGearBetter(a1, c.armory.byUid('q2')!), isTrue);
      expect(c.allyGearLines(a1, c.armory.byUid('q3')!), isEmpty, reason: '같은 장비');
      // 무기: 그 동료에게 맞는 무기 종류
      final fits = [
        for (final b in EquipBase.values)
          if (EquipmentRules.info(b).slot == EquipSlot.weapon && c.allyWeaponFitsBase(a1, b)) b
      ];
      expect(fits, isNotEmpty);
      final lines = c.allyGearLines(a1, EquipItem(uid: 'wz', base: fits.first, grade: EquipGrade.white));
      expect(lines.any((l) => l.$2 == '잘 맞아요' && l.$1), isTrue);
    });
  });
}

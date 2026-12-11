// 묶음 111 (1.0.3): #566 원정 기력 · #577 지역 재료 창 · #567 걸음 주머니 우편 · #568 골라서 버리기 없앰 ·
// #569 스킬 포인트 3 · #572 의뢰 보상 · 난도 · 레벨 표 · #570 3막 가게 · #571 진열 상세 · #573 등급 값 ·
// #574 구하기 난도 · #575 호위 의뢰 · #576 펫 가져오기 · #578 마차 동료 경험치 · #579 동료 카드

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/geo/geo.dart';
import 'package:isekai_reality/core/models/act3_state.dart';
import 'package:isekai_reality/core/models/board_state.dart';
import 'package:isekai_reality/core/models/gather_state.dart';
import 'package:isekai_reality/core/format.dart';
import 'package:isekai_reality/core/models/armory.dart';
import 'package:isekai_reality/core/models/daily_record.dart';
import 'package:isekai_reality/core/models/pet_state.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/data/health/health_source.dart';
import 'package:isekai_reality/data/storage/record_store.dart';

import 'batch52_test.dart' as b52;
import 'batch56_test.dart' as b56;
import 'batch95_test.dart' as b95;
import 'support/village_seed.dart';

const _here = GeoPoint(37.3219, 126.8309);

class _Clock {
  _Clock(this.now);
  DateTime now;
  DateTime call() => now;
}

Pet _pet(String uid, PetSpecies s, String name) => Pet(uid: uid, species: s, name: name, bornAt: DateTime(2026, 11, 1));

InMemoryRecordStore _store({int level = 64}) => InMemoryRecordStore(
      profile: const PlayerProfile(name: '하루', spiritName: '불씨', spiritKind: SpiritKind.water, lastSeenLevel: 99),
      history: [DailyRecord(date: DateTime(2026, 12, 4), gains: {'exp': LevelRules.totalExpToReach(level)})],
      json: {
        'tutorial': {'step': TutorialStep.done.index},
        'gates': {'legacy': false, 'v28': true, 'seen': [for (final f in Feature.values) f.name]},
        'level97': {'v': 97},
        'level98': {'v': 98},
        'level99': {'v': 99},
        'pets': PetState(
          pets: [
            _pet('p1', PetSpecies.owl, '부엉'),
            _pet('p2', PetSpecies.crow, '까치'),
            _pet('p3', PetSpecies.blackCat, '나비'),
          ],
          companion: 'p1',
          firstPet: 'p1',
          firstSpiritName: '불씨',
          farewellAt: DateTime(2026, 11, 2),
        ).toJson(),
      },
    );

Future<AppController> _open(InMemoryRecordStore s, _Clock t) async {
  final c = AppController(store: s, health: FakeHealthSource(stepsByDay: const {}), clock: t.call)
    ..mailSources = const [];
  await c.init();
  await c.handleFix(const LocationFix(point: _here));
  return c;
}

List<FieldSpawn> _near(AppController c) =>
    [...c.todaySpawns]..sort((a, b) => _here.distanceTo(a.point).compareTo(_here.distanceTo(b.point)));

/// 3막 계정 + 동료 (이야기 동료 리안 · 이름 없는 동료 둘)
Future<AppController> _act3({Act3State Function(Act3State)? edit, int gold = 20000}) async {
  final c0 = await b95.act3With();
  var s = c0.act3;
  s = edit?.call(s) ?? s;
  await c0.store.saveJson('act3', s.toJson());
  final t = c0.history.last;
  await c0.store.upsert(t.copyWith(gains: DailyRecord.addCounts(t.gains, {Wallet.gold: gold})));
  return (await b52.start(c0.store as InMemoryRecordStore)).$1;
}

Future<AppController> _startAt(InMemoryRecordStore s, DateTime Function() clock) async {
  final c = AppController(
      store: s, health: FakeHealthSource(stepsByDay: const {}), clock: clock, random: math.Random(7))
    ..mailSources = const [];
  await c.init();
  return c;
}


const _far = GeoPoint(37.3290, 126.8309); // 약 790m 북쪽

Future<void> _drop(AppController c, _Clock t, Duration d) async {
  t.now = t.now.add(d);
  await c.refreshVitals();
}

void main() {
  setUp(() => b56.now = b52.t0);

  // ───────────── #566
  group('#566 원정 기력: 여관에 있든 없든 보내면 바로 줄고 되돌아가지 않음', () {
    for (final inn in [true, false]) {
      for (final hours in [0.5, 4.0]) {
        test('펫 원정 · Lv.47 · 여관 $inn · ${hours}h 뒤 보냄 → 직후 · 1분 · 10분 · 다시 켬', () async {
          final t = _Clock(DateTime(2026, 12, 8, 13));
          final s = _store(level: 47);
          var c = await _open(s, t);
          if (inn) await c.restAtInn();
          t.now = t.now.add(Duration(minutes: (hours * 60).round()));
          final spawn = _near(c)[2];
          final shown = c.mpShown;
          final plan = c.planExpedition(spawn, petUid: 'p1');
          final r = c.refreshVitals();
          expect(await c.sendSpirit(spawn, petUid: 'p1'), ExpeditionCheck.ok);
          await r;
          final want = shown - plan.mpCost;
          expect(c.mpShown, lessThanOrEqualTo(want), reason: '보낸 직후');
          expect(c.mp, c.mpShown);
          await _drop(c, t, const Duration(minutes: 1));
          expect(c.mpShown, lessThanOrEqualTo(want + 1), reason: '1분');
          await _drop(c, t, const Duration(minutes: 9));
          // 자연 회복(시간당 최대의 1/6)만큼만
          final regen10 = (c.mpRegenPerHour / 6).ceil();
          expect(c.mpShown, lessThanOrEqualTo(want + regen10), reason: '10분');
          c = await _open(s, t);
          expect(c.mpShown, lessThanOrEqualTo(want + regen10), reason: '다시 켬');
          // 기력 기록이 남음 (백업에 올라감)
          final log = await s.loadJson('mpLog');
          expect([for (final e in (log?['list'] as List? ?? const [])) (e as Map)['why']], contains('spend:${plan.mpCost}'));
        });
      }
    }

    test('정령 원정 (이별 전) · 여관', () async {
      var now = DateTime(2026, 11, 16, 13);
      final c = await startVillage(30, clock: () => now);
      await c.handleFix(const LocationFix(point: _here));
      await c.restAtInn();
      now = now.add(const Duration(hours: 3));
      final spawn = _near(c)[1];
      final shown = c.mpShown;
      final plan = c.planExpedition(spawn);
      expect(await c.sendSpirit(spawn), ExpeditionCheck.ok);
      expect(c.mpShown, lessThanOrEqualTo(shown - plan.mpCost));
      now = now.add(const Duration(minutes: 1));
      await c.refreshVitals();
      expect(c.mpShown, lessThanOrEqualTo(shown - plan.mpCost + 1));
    });

    test('잿빛 틈 원정 · 여관', () async {
      var now = DateTime(2026, 11, 16, 20);
      final c = await startVillage(30, farewell: true, more: {
        'pets': PetState(
          pets: [_pet('p1', PetSpecies.owl, '부엉'), _pet('p2', PetSpecies.blackCat, '나비')],
          companion: 'p1',
          firstPet: 'p1',
          firstSpiritName: '불씨',
          farewellAt: DateTime(2026, 11, 2),
        ).toJson(),
      }, gains: const {'gold': 500}, clock: () => now);
      await c.handleFix(const LocationFix(point: _here));
      if (!c.canOfferTrip('rift')) return; // 잿빛 틈이 없는 날 (시험 날짜 · 레벨)
      await c.restAtInn();
      now = now.add(const Duration(hours: 2));
      final shown = c.mpShown;
      final plan = c.planTrip('rift', petUid: 'p2');
      expect(await c.sendTrip('rift', 'p2'), ExpeditionCheck.ok);
      expect(c.mpShown, lessThanOrEqualTo(shown - plan.mpCost));
      now = now.add(const Duration(minutes: 10));
      await c.refreshVitals();
      expect(c.mpShown, lessThanOrEqualTo(shown - plan.mpCost + (c.mpRegenPerHour / 6).ceil()));
    });

    test('#576 펫 가져오기도 같은 길 (원정의 절반쯤) · 여관', () async {
      final t = _Clock(DateTime(2026, 12, 8, 13));
      final s = _store(level: 47);
      final c = await _open(s, t);
      await c.restAtInn();
      t.now = t.now.add(const Duration(hours: 2));
      final day = DailyRecord.dayKeyOf(t.now);
      final spot = HarvestSpot(id: 'sky-chest-$day', kind: HarvestKind.relic, point: _far);
      final shown = c.mpShown;
      final plan = c.planFetch(spot, 'p2');
      expect(plan.ok, isTrue);
      expect(await c.sendFetch(spot, 'p2'), ExpeditionCheck.ok);
      expect(c.mpShown, lessThanOrEqualTo(shown - plan.mpCost));
      await _drop(c, t, const Duration(minutes: 1));
      expect(c.mpShown, lessThanOrEqualTo(shown - plan.mpCost + 1));
    });
  });

  // ───────────── #576
  group('#576 지도에 떨어진 물건을 펫이 가져오기', () {
    test('보내기 · 원정 중 · 돌아오면 보상 · 알림 · 지도에서 사라짐', () async {
      final t = _Clock(DateTime(2026, 12, 8, 13));
      final s = _store(level: 47);
      var c = await _open(s, t);
      final day = DailyRecord.dayKeyOf(t.now);
      final spot = HarvestSpot(id: 'sky-chest-$day', kind: HarvestKind.relic, point: _far);
      expect(c.isTreasure(spot), isTrue);
      final expCost = c.planExpedition(_near(c).last, petUid: 'p2').mpCost;
      final plan = c.planFetch(spot, 'p2');
      expect(plan.mpCost, greaterThan(0));
      expect(plan.time.inMinutes, greaterThan(0));
      expect(await c.sendFetch(spot, 'p2'), ExpeditionCheck.ok);
      expect(c.isAway('p2'), isTrue);
      expect(c.planFetch(spot, 'p3').check, ExpeditionCheck.busy, reason: '같은 자리는 한 번');
      expect(c.fetchFor(spot), isNotNull);
      expect(expCost, greaterThan(0));
      // 다시 켜도 이어짐
      c = await _open(s, t);
      expect(c.fetchFor(spot), isNotNull);
      final gold0 = c.player.gold;
      await _drop(c, t, plan.time + const Duration(seconds: 5));
      expect(c.fetchTrips, isEmpty);
      expect(c.isAway('p2'), isFalse);
      expect(c.player.gold, greaterThan(gold0));
      final n = c.takeFetchNotices();
      expect(n.single, contains('가져왔어요'));
      expect(c.takeFetchNotices(), isEmpty);
    });

    test('바로 돌아오기: 마석', () async {
      final t = _Clock(DateTime(2026, 12, 8, 13));
      final s = _store(level: 47);
      final c = await _open(s, t);
      final day = DailyRecord.dayKeyOf(t.now);
      final spot = HarvestSpot(id: 'sky-chest-$day', kind: HarvestKind.relic, point: _far);
      expect(await c.sendFetch(spot, 'p2'), ExpeditionCheck.ok);
      final f = c.fetchFor(spot)!;
      final cost = c.fetchRushCost(f);
      expect(cost, greaterThan(0));
      final rec = c.history.last;
      await c.store.upsert(rec.copyWith(gains: DailyRecord.addCounts(rec.gains, {'manaStone': 100})));
      final c2 = await _open(s, t);
      expect(await c2.rushFetch(c2.fetchTrips.single), isTrue);
      expect(c2.fetchTrips, isEmpty);
    });
  });

  // ───────────── #577
  test('#577 지역 재료 창: 재료 그림 · 조사', () {
    final src = File('lib/features/harvest/harvest_sheet.dart').readAsStringSync();
    expect(src, contains(r"'assets/images/mat_${reg.mapMat.name}.webp'"));
    // #598 설명은 한 문장으로 (조사 붙던 둘째 문장은 뺌)
    expect(src, contains('등불이 켜진 저쪽 세계에서 흘러온 재료예요.'));
    expect(src, isNot(contains('이(가) 반짝여요')));
    expect(josa('별가루', '이/가'), '별가루가');
  });

  // ───────────── #567
  group('#567 걸음 주머니는 우편으로', () {
    test('걸으면 가방이 아니라 우편 한 통 · 개수만 늘어남 · 하나 · 모두 열기', () async {
      final c0 = await startVillage(14);
      final (c, _) = await b52.start(c0.store as InMemoryRecordStore, steps: 3200);
      final m = c.mail.mails.where((x) => x.gifts['pouch'] != null).toList();
      expect(m.length, 1);
      expect(m.single.gifts['pouch'], 2);
      expect(c.gather.pouches, 0, reason: '가방 칸을 쓰지 않음');
      final id = m.single.id;
      final one = await c.openPouchMail(id);
      expect(one!.opened, 1);
      expect(c.mail.mails.firstWhere((x) => x.id == id).gifts['pouch'], 1);
      final all = await c.openPouchMail(id, all: true);
      expect(all!.opened, 1);
      expect(c.mail.mails.firstWhere((x) => x.id == id).hasGifts, isFalse);
    });

    test('가방에 있던 주머니도 우편으로 옮김 · 받기 = 모두 열기', () async {
      final c = await startVillage(14, more: {
        'gather': const GatherState(pouches: 3).toJson(),
      });
      await c.refreshVitals();
      expect(c.gather.pouches, 0);
      final m = c.mail.mails.firstWhere((x) => x.gifts['pouch'] != null);
      expect(m.gifts['pouch'], 3);
      final got = await c.claimMail(m.id);
      expect(got, contains('걸음 주머니 3개'));
    });
  });

  // ───────────── #568
  test('#568 골라서 버리기 없앰', () {
    final bag = File('lib/features/town/bag_tab.dart').readAsStringSync();
    expect(bag, isNot(contains('bagPickToggle')));
    expect(bag, isNot(contains('_picked')));
    final slot = File('lib/features/town/bag_tab/slot.dart').readAsStringSync();
    expect(slot, isNot(contains('picked')));
  });

  // ───────────── #569
  test('#569 스킬 포인트 Lv.15부터 레벨마다 3점', () {
    expect(JobRules.pointsPerLevel, 3);
    expect(JobRules.pointsFor(14), 0);
    expect(JobRules.pointsFor(30), 48);
    expect(JobRules.pointsFor(50), 108);
    expect(JobRules.pointsFor(65), 153);
  });

  // ───────────── #572
  group('#572 의뢰 보상 · 난도 · 레벨 표', () {
    test('배수 · 난도 (최대 ×2) · 걸음은 그대로', () {
      expect(QuestRules.expMult(30), closeTo(2.2, 1e-9));
      expect(QuestRules.goldMult(30), closeTo(1.8, 1e-9));
      expect(QuestRules.hardMult(10), 1);
      expect(QuestRules.hardMult(35), closeTo(1.5, 1e-9));
      expect(QuestRules.hardMult(80), 2);
      expect(QuestRules.hardTarget('huntAll', 5, 60), 10);
      expect(QuestRules.hardTarget('steps', 5000, 60), 5000);
      expect(QuestRules.hardTarget('dungeonClear', 2, 35), 3);
    });

    test('받는 때 레벨로 목표 수가 정해지고 받은 뒤엔 그대로', () async {
      final c = await startVillage(40);
      final b = c.board;
      var slot = -1;
      for (var i = 0; i < b.slots.length; i++) {
        final t = c.errandAt(i);
        if (t != null && QuestRules.hardCounter(t.counter) && t.npc == null) slot = i;
      }
      if (slot < 0) return; // 오늘 칸에 사냥 · 채집 · 던전이 없음
      final base = BoardRules.template(b.slots[slot].templateId)!;
      final t40 = c.errandAt(slot)!;
      expect(t40.target, QuestRules.hardTarget(base.counter, base.target, 40));
      await c.acceptErrand(slot);
      expect(c.board.slots[slot].level, 40);
      expect(c.errandAt(slot)!.target, t40.target);
    });

    test('마을 사람 쪽지 경험치 30 · 금화 30 · 작은 부탁 25 · 50', () {
      expect(NpcSmallRules.boardExp, 30);
      expect(NpcSmallRules.boardGold, 30);
      expect(NpcSmallRules.smallExp, 25);
      expect(NpcSmallRules.smallGold, 50);
      expect(NpcSmallRules.boardNotes.every((t) => t.gold == NpcSmallRules.boardGold), isTrue);
    });

    test('큰 부탁 선물은 레벨 단계에 맞게', () {
      expect(NpcRules.giftsAt(const {'item:healSmall': 2}, 1), {'item:healSmall': 2});
      expect(NpcRules.giftsAt(const {'item:healSmall': 2}, 2), {'item:heal': 2});
      expect(NpcRules.giftsAt(const {'item:heal': 2}, 3), {'item:heal': 4});
      expect(NpcRules.giftsAt(const {'item:heal': 2, 'egg': 1}, 5), {'item:heal': 6, 'egg': 1});
    });

    test('단계 재료 1~2', () {
      final r = math.Random(3);
      for (final lv in [5, 15, 25, 40, 60]) {
        final m = LootRules.questTier(lv, r);
        final n = m.values.fold<int>(0, (a, b) => a + b);
        expect(n, inInclusiveRange(1, 2));
      }
      expect(LootRules.questTier(60, math.Random(1)).keys,
          anyOf(contains(MaterialId.darkIronOre), contains(MaterialId.mithrilOre)));
    });

    test('일일 의뢰를 마치면 단계 재료를 한 번만', () async {
      final c = await startVillage(30);
      final r = c.history.last;
      await c.store.upsert(r.copyWith(counters: {...r.counters, QuestRules.matDueKey: 2}));
      final c2 = (await b52.start(c.store as InMemoryRecordStore)).$1;
      await c2.refreshVitals();
      int paid() => c2.history.fold<int>(0, (n, x) => n + (x.counters[QuestRules.matPaidKey] ?? 0));
      expect(paid(), 2);
      await c2.refreshVitals();
      expect(paid(), 2);
    });

    test('레벨 표 101: Lv.30 이하 그대로 · 30부터 더 가파름 · Lv.70 274일 이상 (하루 쪽지 하나)', () {
      expect(LevelRules.current, 101);
      expect(LevelRules.lateStep, 0.016);
      for (final l in [5, 20, 25, 30]) {
        expect(LevelRules.expRequiredFor(l), LevelRules.expRequiredFor(l, curve: 100));
      }
      expect(LevelRules.expRequiredFor(50), greaterThan(LevelRules.expRequiredFor(50, curve: 100)));
      expect(_days(70, note: true), greaterThanOrEqualTo(274));
      expect(_days(70, note: true, k: LevelRules.lateStep - 0.001), lessThan(274), reason: '가장 작은 값');
    });

    test('보고용 표', () {
      final lines = <String>[];
      for (final lv in [10, 30, 50, 64]) {
        lines.add('Lv.$lv 의뢰 경험치 ×${QuestRules.expMult(lv).toStringAsFixed(2)} 금화 ×${QuestRules.goldMult(lv).toStringAsFixed(2)} '
            '일일 ${QuestRules.rewardExpAt(lv)} 주간 ${BoardRules.weeklyExpAt(lv)}exp/${BoardRules.weeklyGoldAt(lv)}g '
            '사냥 5→${QuestRules.hardTarget('huntAll', 5, lv)} 채집 3→${QuestRules.hardTarget('harvest', 3, lv)} 던전 2→${QuestRules.hardTarget('dungeonClear', 2, lv)} '
            '쪽지 ${QuestRules.expAt(30, lv)}exp/${QuestRules.goldAt(30, lv)}g 작은부탁 ${QuestRules.expAt(25, lv)}exp/${QuestRules.goldAt(50, lv)}g');
      }
      for (final lv in [30, 40, 50, 64]) {
        lines.add('Lv.$lv 필요 ${LevelRules.expRequiredFor(lv)} (전 ${LevelRules.expRequiredFor(lv, curve: 100)})');
      }
      for (final lv in [35, 50, 60, 70]) {
        lines.add('Lv.$lv ${_days(lv, note: true)}일 (쪽지 없이 ${_days(lv)}일 · 예전 ${_days(lv, k: 0, old: true)}일)');
      }
      // ignore: avoid_print
      print(lines.join('\n'));
    });
  });

  // ───────────── #570 · #573 · #574
  group('#573 · #574 장비 값 · #570 3막 가게', () {
    test('등급 기준 값 · 난도 배수', () {
      expect([for (final g in EquipGrade.values) BagRules.gradeBase(g)], [30, 75, 200, 600, 1500]);
      expect(BagRules.rarityMult(EquipBase.dagger), 1);
      expect(BagRules.rarityMult(EquipBase.wardenCharm), 1);
      expect(BagRules.rarityMult(EquipBase.silverSword), 1.5);
      expect(BagRules.rarityMult(EquipBase.baldrinHead), 1.5);
      expect(BagRules.rarityMult(EquipBase.skyWeapon), 1.5);
      expect(BagRules.rarityMult(EquipBase.darkironSword), 2.5);
      expect(BagRules.rarityMult(EquipBase.flameWeapon), 2.5);
      expect(BagRules.rarityMult(EquipBase.ashCrown), 2.5);
      expect(BagRules.rarityMult(EquipBase.seleniaAxe), 2.5);
      expect(BagRules.rarityMult(EquipBase.mithrilBow), 4);
      expect(BagRules.rarityMult(EquipBase.lanternBody), 4);
      expect(BagRules.rarityMult(EquipBase.uniqStardustBoots), 4);
    });

    test('흰색만 만드는 값에서 자름 · 초록부터는 등급 차이 그대로', () {
      for (final b in EquipBase.values) {
        final make = BagRules.craftValue(b);
        if (make == null) continue;
        final w = BagRules.equipPrice(EquipItem(uid: 'x', base: b, grade: EquipGrade.white));
        expect(w, lessThanOrEqualTo(math.max(make - 1, BagRules.gradeBase(EquipGrade.white))), reason: b.name);
      }
      final g = BagRules.equipPrice(const EquipItem(uid: 'x', base: EquipBase.dagger, grade: EquipGrade.green));
      final p = BagRules.equipPrice(const EquipItem(uid: 'x', base: EquipBase.dagger, grade: EquipGrade.purple));
      expect(p / g, greaterThan(7));
    });

    test('보고: 만들어 팔기 기대값 (등급 뽑기 기준, 만드는 값 = 금화 + 재료 판 값)', () {
      final r = math.Random(5);
      final over = <String>[];
      for (final b in EquipBase.values) {
        final make = BagRules.craftValue(b);
        if (make == null) continue;
        var sum = 0;
        const n = 400;
        for (var i = 0; i < n; i++) {
          sum += BagRules.equipPrice(EquipItem(uid: 'x', base: b, grade: EquipmentRules.rollGrade(r, rare: false)));
        }
        if (sum / n >= make) over.add('${b.name} ${sum ~/ n}/$make');
      }
      // ignore: avoid_print
      print('만들어 팔면 남는 장비 (기대값/만드는 값): ${over.join(', ')}');
      // 은 · 흑철 · 미스릴 단계와 보스 장비는 남지 않음
      expect(over.where((x) => x.startsWith('silver') || x.startsWith('darkiron') || x.startsWith('mithril')), isEmpty);
    });

    test('3막 가게 = 파는 값 × 0.8 (되팔면 조금 이득)', () {
      for (var region = 0; region <= 4; region++) {
        for (final s in StockRules.build(regionNo: region, day: '2026-12-10')) {
          final sell = s.item != null ? BagRules.equipPrice(s.item!) : StockRules.matSell(s.recipe!);
          expect(s.price, lessThan(sell), reason: '$region ${s.slot}');
          expect(s.price, greaterThanOrEqualTo((sell * 0.8 - 10).floor()));
        }
      }
    });
  });

  // ───────────── #575 · #578
  group('#575 호위 의뢰 · #578 마차 동료 경험치', () {
    Future<AppController> withAllies(DateTime Function() clock) async {
      final c0 = await _act3(
          edit: (s) => s.copyWith(allies: [
                ...s.allies,
                const AllyData(id: 'a91', race: 'elf', job: 'archer', name: '토리', level: 20, joinLevel: 1, star: 2),
                const AllyData(id: 'a92', race: 'human', job: 'warrior', name: '보라', level: 22, joinLevel: 1, star: 3),
              ]));
      return _startAt(c0.store as InMemoryRecordStore, clock);
    }

    test('3막 · 동료가 있으면 조합 의뢰에 가끔 · 한 번에 하나', () {
      var seen = 0;
      for (var d = 1; d <= 30; d++) {
        final s = BoardRules.refresh(const BoardState(), DateTime(2026, 12, d, 9), escort: true);
        final n = s.slots.where((x) => x.templateId == BoardRules.escortErrand.id).length;
        expect(n, lessThanOrEqualTo(1));
        seen += n;
        final off = BoardRules.refresh(const BoardState(), DateTime(2026, 12, d, 9));
        expect(off.slots.any((x) => x.templateId == BoardRules.escortErrand.id), isFalse);
      }
      expect(seen, greaterThan(0));
    });

    test('동료 보내기 · 그동안 못 씀 · 60분 뒤 받기 · 경험치 · 금화', () async {
      var now = DateTime(2026, 12, 10, 9);
      final c = await withAllies(() => now);
      // 칸에 호위 의뢰를 붙임
      final b = c.board;
      await c.store.saveJson('board', b.copyWith(slots: [
        const ErrandSlot(templateId: 'escort'),
        ...b.slots.skip(1),
      ]).toJson());
      final c2 = await _startAt(c.store as InMemoryRecordStore, () => now);
      expect(c2.errandAt(0)?.id, 'escort');
      expect(await c2.acceptEscort(0, ['a91', 'a92', 'x']), isFalse, reason: '셋은 안 됨');
      expect(await c2.acceptEscort(0, ['a91', 'a92']), isTrue);
      expect(c2.cartAllies, containsAll(['a91', 'a92']));
      expect(c2.allyTrainBlock(c2.act3.ally('a91')!), startsWith('호위 중'));
      expect(c2.cartBlock('explore', ['a91']), isNotNull);
      expect(c2.errandProgress(0), 0);
      expect(await c2.claimErrand(0), isFalse);
      now = now.add(const Duration(minutes: 61));
      expect(c2.errandProgress(0), 1);
      final gold0 = c2.player.gold;
      final exp0 = c2.act3.ally('a91')!.exp + c2.act3.ally('a91')!.level * 1000;
      expect(await c2.claimErrand(0), isTrue);
      expect(c2.player.gold, greaterThan(gold0));
      expect(c2.act3.ally('a91')!.exp + c2.act3.ally('a91')!.level * 1000, greaterThan(exp0));
      expect(c2.lastEscortLines.any((l) => l.contains('조금 더 강해졌어요')), isTrue);
      expect(c2.cartAllies, isNot(contains('a91')));
    });

    test('#578 마차 임무에서 돌아온 동료도 경험치', () async {
      var now = DateTime(2026, 12, 10, 9);
      final c = await withAllies(() => now);
      final rec = c.history.last;
      await c.store.upsert(rec.copyWith(gains: DailyRecord.addCounts(rec.gains, {'gold': 5000})));
      final c2 = await _startAt(c.store as InMemoryRecordStore, () => now);
      final a0 = c2.act3.ally('a91')!;
      expect(await c2.sendCart('explore', ['a91']), isTrue);
      now = now.add(Act3Rules.cartExplore + const Duration(minutes: 1));
      final r = await c2.collectCart();
      expect(r, isNotNull);
      final a1 = c2.act3.ally('a91')!;
      expect(a1.level * 10000 + a1.exp, greaterThan(a0.level * 10000 + a0.exp));
      expect(r!.lines.any((l) => l.contains('토리가 조금 더 강해졌어요')), isTrue);
    });
  });

  // ───────────── #579
  test('#579 동료 카드: 별 줄 · 특성 줄은 늘 같은 자리 · 이야기 동료 작은 글', () {
    final src = File('lib/features/act3/ally_screens.dart').readAsStringSync();
    expect(src, contains("Key('allyStoryTag')"));
    expect(src, contains('allyTraitLine_'));
  });

  test('버전 1.0.3', () {
    expect(File('pubspec.yaml').readAsStringSync(), matches(RegExp(r'version: 1\.0\.([3-9]|\d\d)\+')));
  });
}

double _em(int lv, double a) => lv <= 10 ? 1 : 1 + a * (lv - 10);

int _req(int l, double k) {
  final base = RuleConstants.levelBaseExp + RuleConstants.levelStepExp * (l - 1);
  var v = l <= 20 ? base.toDouble() : base * (1 + 0.10 * (l - 20));
  if (l > 30) v = v * (1 + k * (l - 30));
  return v.round();
}

/// 7천 보 하루 ≈ 400 + 의뢰 몫 (#552 · #572), [note] 면 하루 마을 사람 쪽지 하나
int _days(int target, {bool note = false, double? k, bool old = false}) {
  final kk = k ?? LevelRules.lateStep;
  final a = old ? 0.04 : 0.06;
  final noteExp = note ? (old ? 12 : NpcSmallRules.boardExp) : 0;
  int lvOf(int exp) {
    var l = 1, r = exp;
    while (r >= _req(l, kk)) {
      r -= _req(l, kk);
      l++;
    }
    return l;
  }

  var exp = 0, d = 0;
  while (true) {
    final lv = lvOf(exp);
    if (lv >= target) return d;
    final q = RuleConstants.questExp, b = RuleConstants.questAllBonusExp;
    final more = (3 * q + b) * (_em(lv, a) - 1) + BoardRules.weeklyExp * (_em(lv, a) - 1) / 7 + noteExp * _em(lv, a);
    exp += ((400 + more) * WalkRewardRules.levelMult(lv)).round();
    d++;
  }
}

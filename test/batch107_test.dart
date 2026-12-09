// 묶음 107: #549 원정 기력 · #548 약관 · #550 공방 교환 · #551 장비 파는 값 · #552 의뢰 보상 · #553 레벨 표 ·
// #554 지난 지역 · #555 3막 하루 진열 · #556 동료 별 · #557 동료 훈련 · #547 출시 준비

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/geo/geo.dart';
import 'package:isekai_reality/core/models/act3_state.dart';
import 'package:isekai_reality/core/models/armory.dart';
import 'package:isekai_reality/core/models/daily_record.dart';
import 'package:isekai_reality/core/models/pet_state.dart';
import 'package:isekai_reality/core/models/training_state.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/data/health/health_source.dart';
import 'package:isekai_reality/data/storage/record_store.dart';

import 'batch52_test.dart' as b52;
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

/// 위 줄 · 상태 화면 · 원정 창이 같은 값 (보여 주는 값 = 저장된 값을 새로 고친 값)
Future<void> _same(AppController c) async {
  final shown = c.mpShown;
  await c.refreshVitals();
  expect(c.mp, shown, reason: '보여 준 값과 새로 고친 값이 같아야 해요');
}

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

void main() {
  // ───────────── #549
  group('#549 원정 기력이 보내면 바로 줄고 되돌아가지 않음', () {
    for (final n in [1, 2, 3]) {
      test('여관 체크인 + 원정 $n마리 + 새로 고침 겹침 · 앱 다시 켜기', () async {
        final t = _Clock(DateTime(2026, 12, 7, 20));
        final s = _store();
        var c = await _open(s, t);
        await c.restAtInn();
        t.now = t.now.add(const Duration(hours: 2));
        // 새로 고치지 않고 바로 보냄 (그동안 찬 여관 기력이 먼저 들어가야 함) · 기력이 모자라지 않게 가까운 곳부터
        final far = _near(c).skip(1).toList();
        final pets = ['p1', 'p2', 'p3'].take(n).toList();
        var sent = 0;
        for (final (i, p) in pets.indexed) {
          final shown = c.mpShown;
          final plan = c.planExpedition(far[i], petUid: p);
          final refresh = c.refreshVitals(); // 겹침
          final res = await c.sendSpirit(far[i], petUid: p);
          await refresh;
          if (res != ExpeditionCheck.ok) continue;
          sent++;
          expect(c.mp, lessThanOrEqualTo(shown - plan.mpCost + 1), reason: '보낸 만큼 줄어야 해요');
          await _same(c);
        }
        expect(sent, n, reason: '$n마리 모두 보냄');
        final after = c.mp;
        // 상태 화면 오가기 · 1분 뒤 새로 고침 · 앱 다시 켜기: 되돌아가지 않음
        t.now = t.now.add(const Duration(minutes: 1));
        await c.refreshVitals();
        expect(c.mp, lessThanOrEqualTo(after + 2));
        c = await _open(s, t);
        expect(c.mp, lessThanOrEqualTo(after + 2));
        await _same(c);
      });
    }

    test('잿빛 틈 원정: 여관에서 쉬는 중 오래 지나 바로 보내도 기력이 되돌아가지 않음', () async {
      var now = DateTime(2026, 11, 16, 20);
      final c = await startVillage(13, farewell: true, more: {
        'pets': PetState(
          pets: [_pet('p1', PetSpecies.owl, '부엉'), _pet('p2', PetSpecies.blackCat, '나비')],
          companion: 'p1',
          firstPet: 'p1',
          firstSpiritName: '불씨',
          farewellAt: DateTime(2026, 11, 2),
        ).toJson(),
      }, gains: const {'gold': 500}, clock: () => now);
      await c.handleFix(const LocationFix(point: _here));
      expect(c.canOfferTrip('rift'), isTrue);
      await c.restAtInn();
      now = now.add(const Duration(hours: 2));
      final shown = c.mpShown;
      final plan = c.planTrip('rift', petUid: 'p2');
      expect(await c.sendTrip('rift', 'p2'), ExpeditionCheck.ok);
      expect(c.mp, lessThanOrEqualTo(shown - plan.mpCost + 1));
      final after = c.mp;
      await c.refreshVitals();
      expect(c.mp, lessThanOrEqualTo(after + 1), reason: '보낸 뒤 여관 기력이 다시 더해지면 안 돼요');
      await _same(c);
    });

    test('1시간 넘게 꺼 둔 뒤 켜서 바로 보내기 (여관 밖)', () async {
      final t = _Clock(DateTime(2026, 12, 7, 9));
      final s = _store();
      var c = await _open(s, t);
      final far = _near(c).reversed.toList();
      expect(await c.sendSpirit(far[0], petUid: 'p3'), ExpeditionCheck.ok);
      t.now = t.now.add(const Duration(hours: 1, minutes: 20));
      c = await _open(s, t);
      final shown = c.mpShown;
      final plan = c.planExpedition(far[1], petUid: 'p1');
      expect(await c.sendSpirit(far[1], petUid: 'p1'), ExpeditionCheck.ok);
      expect(c.mp, lessThanOrEqualTo(shown - plan.mpCost + 1));
      await _same(c);
      c = await _open(s, t);
      expect(c.mp, lessThanOrEqualTo(shown - plan.mpCost + 1));
    });
  });

  // ───────────── #548
  group('#548 약관', () {
    test('알림 없이 시행 · 네 문서 판 · 앱 글 = 서버 글', () async {
      final day = LegalRules.v12Date;
      for (final k in LegalKind.values) {
        expect(LegalRules.current(k, day).noticeOnly, isTrue, reason: k.name);
        expect(LegalRules.current(k, day).effective, day);
      }
      expect(LegalRules.notices(day), isEmpty, reason: '시행일에 알림 없음');
      expect(LegalRules.current(LegalKind.privacy, day).version, 5);
      expect(LegalRules.current(LegalKind.location, day).version, 3);
      final server = jsonDecode(File('firebase/functions/src/legal_texts.json').readAsStringSync()) as Map;
      for (final (file, key) in [
        ('terms', 'terms'),
        ('privacy', 'privacy'),
        ('location_terms', 'location'),
        ('operation', 'policy'),
      ]) {
        final app = File('assets/legal/$file.txt').readAsStringSync();
        expect(server[key], app, reason: file);
        expect(app, isNot(contains('바뀌기 전 알림 중')));
      }
      final loc = File('assets/legal/location_terms.txt').readAsStringSync();
      expect(loc, contains('6개월'));
      final priv = File('assets/legal/privacy.txt').readAsStringSync();
      expect(priv, contains('세계 · 길드 · 연맹 · 친구 1:1'));
      expect(priv, isNot(contains('파티 · 1:1')));
    });
  });

  // ───────────── #550
  group('#550 공방 교환은 같은 종류끼리', () {
    test('8묶음 · 다른 묶음으로는 못 바꿈', () {
      expect(ConvertRules.exchangeGroups.length, 8);
      for (final g in ConvertRules.exchangeGroups.entries) {
        for (final m in g.value) {
          final to = ConvertRules.exchangeTargets(m);
          expect(to.every((x) => g.value.contains(x)), isTrue, reason: '${g.key} ${m.name}');
          expect(to, isNot(contains(m)));
        }
      }
    });
  });

  // ───────────── #551
  group('#551 잡화상 장비 파는 값', () {
    test('첫 장비 1배 ~ 가장 센 장비 약 3배 · 만드는 값을 넘지 않음', () {
      for (final base in EquipBase.values) {
        final m = BagRules.powerMult(base);
        expect(m, inInclusiveRange(1.0, 3.0001), reason: base.name);
        // 묶음 111 #573: 만드는 값에서 자르는 것은 흰색만
        final it = EquipItem(uid: 'x', base: base, grade: EquipGrade.white, enhance: 5);
        final make = BagRules.craftValue(base);
        final old = (BagRules.gradeBase(EquipGrade.white) * 1.5).round();
        final p = BagRules.equipPrice(it);
        expect(p, greaterThanOrEqualTo(old));
        if (make != null && p > old) expect(p, lessThan(make));
      }
    });
  });

  // ───────────── #552
  group('#552 의뢰 보상은 레벨 따라', () {
    test('Lv.10까지 그대로 · 경험치 +4% · 금화 +2% (레벨마다)', () {
      expect(QuestRules.expMult(5), 1.0);
      expect(QuestRules.expMult(10), 1.0);
      // 묶음 111 #572: 0.04 → 0.06 · 0.02 → 0.04
      expect(QuestRules.expMult(30), closeTo(2.2, 1e-9));
      expect(QuestRules.goldMult(30), closeTo(1.8, 1e-9));
      expect(QuestRules.expAt(100, 64), (100 * (1 + 0.06 * 54)).round());
    });

    test('받는 때의 레벨이 기록에 남아 다시 셈해도 그대로', () {
      final r = DailyRecord(date: DateTime(2026, 12, 8), counters: const {QuestRules.boardLvKey: 30});
      expect(QuestRules.boardLvOf(r), 30);
      final old = DailyRecord(date: DateTime(2026, 11, 1));
      expect(QuestRules.boardLvOf(old), lessThanOrEqualTo(10), reason: '지난 기록은 그대로');
    });
  });

  // ───────────── #553
  group('#553 레벨 표 99 (가팔라짐 0.08)', () {
    test('Lv.20 이하 그대로 · 높은 레벨은 더 많이', () {
      expect(LevelRules.current, greaterThanOrEqualTo(100)); // 묶음 108 #553-2: 0.10 · 묶음 111 101
      expect(LevelRules.expRequiredFor(20, curve: 99), LevelRules.expRequiredFor(20, curve: 98));
      expect(LevelRules.expRequiredFor(50, curve: 99), greaterThan(LevelRules.expRequiredFor(50, curve: 98)));
      expect(LevelRules.fixOf(const {LevelRules.fixKey: 500, LevelRules.fixKey98: 300}, 99), 0);
      expect(LevelRules.expRequiredFor(30, curve: 99), 1726);
    });
  });

  // ───────────── #554
  group('#554 지난 지역 다시 가기', () {
    Act3State far2(Act3State s) => s.copyWith(
          region: Region.elowin.index,
          flags: {...s.flags, 'lamp', 'selenia:lamp', 'reach:selenia', 'reach:elowin'},
        );

    test('등불 켠 지난 지역으로 · 돌아가기 · 기력이 차지 않음 · 쉬기 막힘', () async {
      final c = await _act3(edit: far2);
      expect(c.inPastRegion, isFalse);
      expect(c.canTravelTo(Region.selenia), isTrue);
      expect(c.canTravelTo(Region.baldrin), isTrue);
      expect(c.canTravelTo(Region.morval), isFalse);
      expect(await c.travelTo(Region.selenia), isTrue);
      expect(c.inPastRegion, isTrue);
      expect(c.canReturnFront, isTrue);
      expect(c.canEnterNext, isFalse);
      expect(c.frontRegion.id, Region.elowin);
      expect(await c.restAtTent(), 0);
      // 앱 다시 켜도 지역 그대로
      final c2 = (await b52.start(c.store as InMemoryRecordStore)).$1;
      expect(c2.currentRegion.id, Region.selenia);
      expect(c2.inPastRegion, isTrue);
      expect(await c2.travelTo(Region.elowin), isTrue);
      expect(c2.inPastRegion, isFalse);
      expect(c2.act3.far, isNull);
    });
  });

  // ───────────── #555
  group('#555 3막 상점 하루 진열', () {
    test('장비 2칸 + 재료 2칸 · 같은 날 같은 진열 · 다음 날 바뀜 · 물약 없음', () {
      for (var r = 0; r < 5; r++) {
        final a = StockRules.build(regionNo: r, day: '2026-12-08', salt: '하루');
        final b = StockRules.build(regionNo: r, day: '2026-12-08', salt: '하루');
        expect(a.length, 4);
        expect([for (final s in a) s.kind], [StockKind.equip, StockKind.equip, StockKind.mat, StockKind.mat]);
        expect([for (final s in a) '${s.item?.base}${s.item?.grade}${s.recipe?.id}'],
            [for (final s in b) '${s.item?.base}${s.item?.grade}${s.recipe?.id}']);
        for (final s in a.where((s) => s.kind == StockKind.equip)) {
          expect(StockRules.gearOf(r), contains(s.item!.base));
          // 묶음 111 #570: 여정 특가 — 되팔면 조금 이득
          expect(s.price, lessThan(BagRules.equipPrice(s.item!)), reason: '여정 특가');
        }
        for (final s in a.where((s) => s.kind == StockKind.mat)) {
          expect(s.recipe!.smithy, isTrue);
          expect(s.recipe!.id, isNot('mithrilIngot'));
          final sell = s.mats.entries.fold<int>(0, (t, e) => t + BagRules.materialPrice(e.key) * e.value);
          expect(s.price, lessThan(sell)); // 묶음 111 #570 여정 특가
        }
        final more = StockRules.build(regionNo: r, day: '2026-12-08', salt: '하루', more: true);
        expect(more.length, 5);
        expect(more[0].item!.base, a[0].item!.base, reason: '칸이 늘어도 앞 칸은 그대로');
        expect(more.last.recipe!.id, a.last.recipe!.id);
      }
      final days = {
        for (var d = 1; d <= 20; d++)
          StockRules.build(regionNo: 1, day: '2026-12-${d.toString().padLeft(2, '0')}', salt: '하루')
              .map((s) => '${s.item?.base}${s.recipe?.id}')
              .join()
      };
      expect(days.length, greaterThan(5));
    });

    test('등급 확률은 떨어뜨리는 것과 같음 (흰 60 · 초록 28 · 파랑 10 · 보라 1.8 · 주황 0.2)', () {
      final n = <EquipGrade, int>{};
      for (var d = 0; d < 4000; d++) {
        for (final s in StockRules.build(regionNo: d % 5, day: 'd$d', salt: 'x')) {
          if (s.item case final it?) n[it.grade] = (n[it.grade] ?? 0) + 1;
        }
      }
      final total = n.values.fold<int>(0, (a, b) => a + b);
      expect(n[EquipGrade.white]! / total, closeTo(0.60, 0.03));
      expect(n[EquipGrade.green]! / total, closeTo(0.28, 0.03));
      expect(n[EquipGrade.blue]! / total, closeTo(0.10, 0.02));
    });

    test('칸마다 하루 한 번 · 다 팔림 · 다음 날 다시', () async {
      final c = await _act3();
      final st = c.stockOf(null);
      final eq = st.first;
      final mat = st.last;
      final gold0 = c.player.gold;
      final bag0 = c.armory.items.length;
      expect(await c.stockBuy(null, eq), PurchaseCheck.ok);
      expect(c.player.gold, gold0 - c.stockPrice(null, eq));
      expect(c.armory.items.length, bag0 + 1);
      expect(c.armory.items.last.base, eq.item!.base);
      expect(c.armory.items.last.grade, eq.item!.grade);
      expect(c.stockSold(null, eq), isTrue);
      expect(await c.stockBuy(null, eq), PurchaseCheck.limitReached);
      final have = {for (final e in mat.mats.entries) e.key: c.player.materialExact(e.key)};
      expect(await c.stockBuy(null, mat), PurchaseCheck.ok);
      for (final e in mat.mats.entries) {
        expect(c.player.materialExact(e.key), have[e.key]! + e.value);
      }
      // 앱 다시 켜도 다 팔림
      final c2 = (await b52.start(c.store as InMemoryRecordStore)).$1;
      expect(c2.stockSold(null, c2.stockOf(null).first), isTrue);
      expect(c2.stockSold(null, c2.stockOf(null)[1]), isFalse);
    });

    test('진열대(피피) → 장비 칸 하나 더 · 지역 가게는 등불 뒤 하나 더', () async {
      final c = await _act3(edit: (s) => s.flag('stall'));
      expect(c.stockOf(null).where((s) => s.kind == StockKind.equip).length, 3);
      final sel = RegionRules.all.first;
      expect(c.stockOf(sel).where((s) => s.kind == StockKind.equip).length, 2);
      // 흑등 상회(등불 전 셀레니아)는 두 배
      final slot = c.stockOf(sel).first;
      expect(c.stockPrice(sel, slot), (slot.price * RegionRules.darkPrice).round());
    });
  });

  // ───────────── #556
  group('#556 동료 별 등급 뽑기', () {
    test('확률 · 능력치 폭 · ★5 특성 둘', () async {
      final r = math.Random(7);
      final n = List.filled(6, 0);
      for (var i = 0; i < 20000; i++) {
        n[Act3Rules.rollStar(r)]++;
      }
      expect(n[1] / 20000, closeTo(0.45, 0.02));
      expect(n[2] / 20000, closeTo(0.30, 0.02));
      expect(n[3] / 20000, closeTo(0.17, 0.015));
      expect(n[4] / 20000, closeTo(0.07, 0.01));
      expect(n[5] / 20000, closeTo(0.01, 0.004));
      final c = await _act3(edit: (s) => s.copyWith(tickets: 60));
      for (var i = 0; i < 3; i++) {
        final a = await c.recruit();
        if (a == null) break;
        expect(a.star, inInclusiveRange(1, 5));
        final (lo, hi) = Act3Rules.starRange[a.star - 1];
        for (var k = 0; k < 4; k++) {
          final race = Act3Rules.raceStat[AllyRace.values.byName(a.race!)] == k;
          expect(a.stats[k], inInclusiveRange(lo, race ? (hi * 1.1).round() : hi));
        }
        if (a.star == 5) expect(a.traits.length, 2);
        await c.releaseAlly(a.id);
      }
    });

    test('별 없는 예전 동료는 능력치 평균으로', () {
      expect(Act3Rules.starOfStats(const [9, 9, 9, 10]), 1);
      expect(Act3Rules.starOfStats(const [10, 10, 11, 10]), 2);
      expect(Act3Rules.starOfStats(const [11, 11, 12, 11]), 3);
      expect(Act3Rules.starOfStats(const [12, 12, 12, 12]), 4);
      final old = AllyData.fromJson({'id': 'a1', 'race': 'elf', 'job': 'archer', 'stats': [10, 10, 10, 10]})!;
      expect(old.star, 0);
      expect(AllyData.fromJson(old.copyWith(star: 4).toJson())!.star, 4);
    });
  });

  // ───────────── #557
  group('#557 동료 훈련', () {
    Future<AppController> trainee({int star = 1, int allyLevel = 20}) => _act3(
        edit: (s) => s.copyWith(
              allies: [
                ...s.allies,
                AllyData(id: 'a90', race: 'elf', job: 'archer', name: '미나', level: allyLevel, joinLevel: 1, star: star),
              ],
              party: ['a90'],
            ));

    test('하루 한 명 · 금화 · 파티에서 빠짐 · 싸움에 못 나감 · 8시간 뒤 데려오기', () async {
      var now = b52.t0;
      final c0 = await trainee();
      final c = await _startAt(c0.store as InMemoryRecordStore, () => now);
      expect(c.allyTrainingOpen, isTrue);
      final a = c.act3.ally('a90')!;
      final gold0 = c.player.gold;
      expect(c.allyTrainBlock(a), isNull);
      expect(await c.startAllyTraining('a90'), isTrue);
      expect(c.player.gold, gold0 - TrainingRules.allyGold(a.level));
      expect(c.act3.party, isNot(contains('a90')));
      expect(c.allyInTraining('a90'), isTrue);
      expect(c.fightAllies.map((x) => x.id), isNot(contains('a90')));
      await c.setParty(['a90']);
      expect(c.act3.party, isEmpty, reason: '훈련 중엔 데려갈 수 없음');
      expect(c.allyTrainLeftToday, 0);
      expect(await c.claimAllyTraining('a90'), isNull, reason: '아직');
      now = now.add(const Duration(hours: 8, minutes: 1));
      expect(c.allyTrainReady('a90'), isTrue);
      expect(c.takeAllyTrainedNotice(), ['미나']);
      expect(c.takeAllyTrainedNotice(), isEmpty);
      final r = (await c.claimAllyTraining('a90'))!;
      final b = c.act3.ally('a90')!;
      expect(b.level > a.level || b.exp > a.exp || b.bank > 0, isTrue);
      expect(r.name, '미나');
      expect(c.allyTrainIds, isEmpty);
    });

    test('동료 레벨은 내 레벨을 넘지 않고 넘치는 경험치는 쌓아 둠', () async {
      var now = b52.t0;
      final c0 = await trainee();
      final c1 = await _startAt(c0.store as InMemoryRecordStore, () => now);
      final hero = c1.player.level.level;
      final c0b = await _act3(
          edit: (s) => s.copyWith(allies: [
                ...s.allies,
                AllyData(id: 'a91', race: 'elf', job: 'archer', name: '토리', level: hero, joinLevel: 1, star: 2),
              ]));
      final c = await _startAt(c0b.store as InMemoryRecordStore, () => now);
      expect(await c.startAllyTraining('a91'), isTrue);
      now = now.add(const Duration(hours: 9));
      await c.claimAllyTraining('a91');
      final b = c.act3.ally('a91')!;
      expect(b.level, hero);
      expect(b.bank, greaterThan(0));
    });

    test('끝낼 때 능력치 · 스킬 칸 (합계 +6까지)', () async {
      var now = b52.t0;
      final c0 = await trainee();
      final c = await _startAt(c0.store as InMemoryRecordStore, () => now);
      var stats = 0, skills = 0;
      for (var d = 0; d < 400; d++) {
        if (!await c.startAllyTraining('a90')) {
          now = now.add(const Duration(days: 1));
          continue;
        }
        now = now.add(const Duration(hours: 8, minutes: 1));
        final r = (await c.claimAllyTraining('a90', rng: math.Random(d)))!;
        if (r.stat != null) stats++;
        if (r.skill != null) skills++;
        now = DateTime(now.year, now.month, now.day + 1, b52.t0.hour);
      }
      final a = c.act3.ally('a90')!;
      expect(a.plusTotal, lessThanOrEqualTo(TrainingRules.allyPlusMax));
      expect(stats, greaterThan(0));
      expect(skills, greaterThan(0));
      expect(c.allyPoints(a), greaterThanOrEqualTo(0), reason: '거저 연 칸은 포인트를 쓰지 않음');
      expect(a.statsNow[0], a.stats[0] + a.plus[0]);
    });

    test('훈련장 ★2 하루 두 명 · 3막 전엔 칸 없음 · 저장 모양', () {
      expect(BuildingRules.allyTrainPerDay(1), 1);
      expect(BuildingRules.allyTrainPerDay(2), 2);
      expect(BuildingRules.allyTrainPerDay(3), 2);
      final s = TrainingState(allyEnds: {'a1': DateTime(2026, 12, 8, 17)}, allyDay: '2026-12-08', allyStarts: 1);
      final back = TrainingState.fromJson(s.toJson());
      expect(back.allyEnds['a1'], DateTime(2026, 12, 8, 17));
      expect(back.allyStarts, 1);
    });

    test('3막 전엔 동료 훈련 칸이 안 보임', () async {
      final c = await startVillage(30);
      expect(c.allyTrainingOpen, isFalse);
    });
  });

  // ───────────── #547
  group('#547 출시 준비', () {
    test('버전 1.0.0 · 출시용 AAB 손 실행 · 결과물', () {
      expect(File('pubspec.yaml').readAsStringSync(), matches(RegExp(r'version: 1\.0\.\d+\+'))); // 묶음 109: 1.0.1
      final wf = File('.github/workflows/android-release.yml').readAsStringSync();
      expect(wf, contains('workflow_dispatch'));
      expect(wf, contains('appbundle'));
      expect(wf, contains('ADS_REAL=1'));
      expect(wf, contains('upload-artifact'));
      expect(wf, isNot(contains('push:')));
    });
  });
}

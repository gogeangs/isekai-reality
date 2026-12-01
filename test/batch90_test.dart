import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/models/tavern_state.dart';
import 'package:isekai_reality/core/models/vitals.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/data/storage/record_store.dart';

import 'batch52_test.dart' as b52;
import 'batch53_test.dart' as b53;

/// 묶음 90: 원정 광고 · 3막 기력 · 3막 타격감 · 주점 · 조합
void main() {
  test('#446 원정 두 배 광고는 하루 5번 · 못 본 광고는 세지 않음', () async {
    final c0 = await b53.opened();
    final t0 = b52.t0;
    Expedition ex(String id) => Expedition(
          spawnId: id,
          monster: MonsterId.giantRat.name,
          lat: 37.5,
          lng: 127.0,
          distanceM: 400,
          mpCost: 8,
          startedAt: t0,
          arriveAt: t0,
          returnAt: t0,
          petUid: 'p1',
        ).withResult(true, reward: const {'gold': 10}, baseReward: const {'gold': 10});
    await c0.store.saveVitals((await c0.store.loadVitals()).copyWith(expeditions: [for (var i = 0; i < 7; i++) ex('e$i')]));
    final c = (await b52.start(c0.store as InMemoryRecordStore)).$1;
    c.watchAd = (_) async => false;
    expect(await c.adDoubleExpedition(ex('e0')), isFalse);
    expect(c.expeditionDoublesToday, 0);
    c.watchAd = (_) async => true;
    for (var i = 0; i < 5; i++) {
      expect(await c.adDoubleExpedition(ex('e$i')), isTrue, reason: '$i');
    }
    expect(c.expeditionDoublesToday, 5);
    expect(c.canDoubleExpedition(ex('e5')), isFalse);
    expect(AppController.expeditionDoublePerDay, 5);
  });

  test('#447 3막 여정 기력 필드 10 · 층 20', () async {
    expect(Act3Rules.energyField, 10);
    expect(Act3Rules.energyFloor, 20);
    final c0 = await b53.opened();
    await c0.store.saveJson('act3',
        c0.act3.copyWith(energy: 100, firstFight: true, flags: {'volk', 'wallFought'}, choice: 'garen').toJson());
    final c = (await b52.start(c0.store as InMemoryRecordStore)).$1;
    c.enterFloor();
    expect(c.journeyEnergy, 80);
    c.startAct3Fight('baldrin_ashplain');
    expect(c.journeyEnergy, 70);
  });

  test('#448 무대 누르기 추가 일격 · 묶음 91: 보통 공격의 1/40 · 콤보 +2% (최대 +30%)', () {
    Battle b() => Battle(
          playerMaxHp: 1000,
          playerAttack: 100,
          floors: [const Foe(monster: MonsterId.giantRat, maxHp: 100000, attack: 1)],
          rng: math.Random(1),
        );
    final a = b();
    final d1 = a.tapStrike(1);
    expect(d1, inInclusiveRange(1, 4));
    final big = b();
    final d16 = big.tapStrike(16);
    expect(d16, inInclusiveRange(2, 5));
    expect(d16, greaterThanOrEqualTo(d1));
    expect(big.taps, 1);
    final end = b()..foeHp = 1;
    end.tapStrike(1);
    expect(end.phase, BattlePhase.cleared);
  });

  test('#449 이번 주 들은 소문 (오늘 것 맨 위)', () async {
    final c0 = await b53.opened();
    final day = DateTime(b52.t0.year, b52.t0.month, b52.t0.day);
    final mon = day.subtract(Duration(days: day.weekday - 1));
    final y = DailyKey.of(mon);
    await c0.store.saveJson('tavern', TavernState(rumorDays: [y]).toJson());
    final c = (await b52.start(c0.store as InMemoryRecordStore)).$1;
    final before = c.weekRumors.length;
    await c.hearRumor();
    expect(c.weekRumors.first, c.todayRumor);
    expect(c.weekRumors.length, day.weekday == 1 ? 1 : before + 1);
  });
}

/// 'yyyy-mm-dd'
class DailyKey {
  static String of(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

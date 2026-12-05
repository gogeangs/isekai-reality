// 묶음 100: #520 원정 기력 · #521 지역 +5% · #522 #524 직업 그림 · #525 교환 채집 재료 · #526 · #527 가공 시간

import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/geo/geo.dart';
import 'package:isekai_reality/core/models/daily_record.dart';
import 'package:isekai_reality/core/models/pet_state.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/data/health/health_source.dart';
import 'package:isekai_reality/data/storage/record_store.dart';
import 'package:isekai_reality/features/battle/dungeon_screen.dart' show victoryHeroAsset;

import 'batch95_test.dart' as t95;
import 'batch98_test.dart' as t98;
import 'support/village_seed.dart';

const _here = GeoPoint(37.3219, 126.8309);

InMemoryRecordStore _store({int level = 50}) => InMemoryRecordStore(
      profile: const PlayerProfile(name: '하루', spiritName: '불씨', spiritKind: SpiritKind.water, lastSeenLevel: 99),
      history: [DailyRecord(date: DateTime(2026, 12, 4), gains: {'exp': LevelRules.totalExpToReach(level)})],
      json: {
        'tutorial': {'step': TutorialStep.done.index},
        'gates': {'legacy': false, 'v28': true, 'seen': [for (final f in Feature.values) f.name]},
        'level97': {'v': 97},
        'level98': {'v': 98},
        'pets': PetState(
          pets: [
            Pet(uid: 'p1', species: PetSpecies.owl, name: '부엉', bornAt: DateTime(2026, 11, 1)),
            Pet(uid: 'p2', species: PetSpecies.crow, name: '까치', bornAt: DateTime(2026, 11, 1)),
            Pet(uid: 'p3', species: PetSpecies.blackCat, name: '나비', bornAt: DateTime(2026, 11, 1)),
          ],
          companion: 'p1',
          firstPet: 'p1',
          firstSpiritName: '불씨',
          farewellAt: DateTime(2026, 11, 2),
        ).toJson(),
      },
    );

class _Clock {
  _Clock(this.now);
  DateTime now;
  DateTime call() => now;
}

Future<AppController> _open(InMemoryRecordStore s, _Clock t) async {
  final c = AppController(store: s, health: FakeHealthSource(stepsByDay: const {}), clock: t.call)
    ..mailSources = const [];
  await c.init();
  await c.handleFix(const LocationFix(point: _here));
  return c;
}

List<FieldSpawn> _near(AppController c) =>
    [...c.todaySpawns]..sort((a, b) => _here.distanceTo(a.point).compareTo(_here.distanceTo(b.point)));

void main() {
  group('#520 원정을 보내면 기력이 바로 줄고 되돌아가지 않음', () {
    test('가득 → 보냄 → 바로 줄어듦 · 새로 고침 · 다시 켜도 그대로', () async {
      final t = _Clock(DateTime(2026, 12, 5, 10));
      final s = _store();
      final c = await _open(s, t);
      expect(c.mp, c.mpMax);
      final sp = _near(c).first;
      final cost = c.planExpedition(sp, petUid: 'p1').mpCost;
      expect(await c.sendSpirit(sp, petUid: 'p1'), ExpeditionCheck.ok);
      expect(c.mp, c.mpMax - cost);
      t.now = t.now.add(const Duration(seconds: 20));
      await c.refreshVitals();
      expect(c.mp, c.mpMax - cost);
      final c2 = await _open(s, t);
      expect(c2.mp, c.mpMax - cost);
    });

    test('여관 체크인 · 세 마리 연달아 · 새로 고침과 겹쳐도', () async {
      final t = _Clock(DateTime(2026, 12, 5, 10));
      final c = await _open(_store(), t);
      expect(await c.restAtInn(), isTrue);
      t.now = t.now.add(const Duration(minutes: 30));
      await c.refreshVitals();
      final sp = _near(c);
      var expected = c.mp;
      for (final (i, uid) in ['p1', 'p2', 'p3'].indexed) {
        final cost = c.planExpedition(sp[i], petUid: uid).mpCost;
        // 보내기와 시간 새로 고침을 한꺼번에
        final r = await Future.wait([c.sendSpirit(sp[i], petUid: uid), c.refreshVitals().then((_) => null)]);
        expect(r.first, ExpeditionCheck.ok);
        expected -= cost;
        expect(c.mp, expected, reason: '$uid 를 보낸 뒤');
      }
      expect(c.activeExpeditions.length, 3);
    });

    test('시간당 정해진 만큼 다시 참 (가득에서 쓴 뒤 1시간)', () async {
      final t = _Clock(DateTime(2026, 12, 5, 10));
      final c = await _open(_store(), t);
      final sp = _near(c).last;
      expect(await c.sendSpirit(sp, petUid: 'p1'), ExpeditionCheck.ok);
      final after = c.mp;
      t.now = t.now.add(const Duration(hours: 1));
      await c.refreshVitals();
      expect(c.mp - after, closeTo(c.mpRegenPerHour, 1.01));
    });

    test('레벨 업 회복은 원정 · 여관 진행을 지우지 않음 (HP · 기력만)', () async {
      final t = _Clock(DateTime(2026, 12, 5, 10));
      final c = await _open(_store(), t);
      await c.restAtInn();
      expect(await c.sendSpirit(_near(c).first, petUid: 'p1'), ExpeditionCheck.ok);
      await c.levelUpHeal();
      expect(c.activeExpeditions, hasLength(1));
      expect(c.resting, isTrue);
      expect(c.mp, c.mpMax);
      expect(c.hp, c.maxHp);
    });

    test('천막에서 쉬면 여정 기력만 참', () async {
      final c = await t95.act3With(energy: 10);
      final hp = c.hp, mp = c.mp;
      final got = await c.restAtTent();
      expect(got, greaterThan(0));
      expect(c.act3.energy, 10 + got);
      expect(c.hp, hp);
      expect(c.mp, mp);
    });
  });

  group('#521 지역마다 +5%', () {
    test('배율 1.05', () {
      expect(Act3Rules.stepPower, 1.05);
      expect(Act3Rules.regionPower(4), closeTo(1.2155, 1e-3));
    });
  });

  group('#522 · #524 직업 그림', () {
    test('숨은 8직업은 자기 그림 · 주 능력치는 예전 짝 그대로', () {
      for (final j in JobRules.hiddenArtJobs) {
        expect(JobRules.heroArtJob(j), j);
      }
      // 주 능력치 표는 그대로 (묶음 77 #341)
      const was = {
        JobId.adventurer: StatKind.strength, JobId.allCrafter: StatKind.strength,
        JobId.gateHeir: StatKind.vitality, JobId.pilgrim: StatKind.vitality,
        JobId.explorer: StatKind.agility, JobId.ashHunter: StatKind.agility,
        JobId.archaeologist: StatKind.intellect, JobId.nightWalker: StatKind.luck,
      };
      was.forEach((j, s) => expect(JobRules.mainStat(j), s, reason: j.name));
      expect(JobRules.heroArtJob(JobId.hunter), JobId.archer, reason: '그 밖 히든은 그대로');
    });

    test('승리 그림: 직업이 있으면 그 직업, 각성 전엔 성별', () {
      expect(victoryHeroAsset(HeroLook.female), 'assets/images/hero_victory_female.webp');
      expect(victoryHeroAsset(HeroLook.male, job: 'gateHeir'), 'assets/images/hero_victory_gateHeir_male.webp');
      expect(JobRules.heroArtJob(JobId.appraiser), JobId.appraiser);
    });
  });

  group('#525 변환 제단 교환에 채집 재료', () {
    test('들어간 것 · 빠진 것', () {
      expect(ConvertRules.commons, containsAll([MaterialId.shadeMushroom, MaterialId.springPetal, MaterialId.silvaFern]));
      expect(ConvertRules.rares, containsAll([MaterialId.moonMushroom, MaterialId.mandragora, MaterialId.riverPearl]));
      for (final no in [
        MaterialId.ironShard, MaterialId.silverOre, MaterialId.mithrilOre, MaterialId.manaOre, MaterialId.ironIngot,
        MaterialId.herbSeed, MaterialId.relicSeal, MaterialId.shardMeteor,
      ]) {
        expect([...ConvertRules.commons, ...ConvertRules.rares], isNot(contains(no)), reason: no.name);
      }
    });

    test('버섯 2 → 젤리 1 · 일반은 일반끼리', () {
      final p = ConvertRules.exchange(MaterialId.shadeMushroom, MaterialId.slimeJelly)!;
      expect(p.give, {MaterialId.shadeMushroom: 2});
      expect(p.get, {MaterialId.slimeJelly: 1});
      expect(ConvertRules.exchange(MaterialId.shadeMushroom, MaterialId.moonMushroom), isNull);
      expect(ConvertRules.exchange(MaterialId.moonMushroom, MaterialId.slimeCore), isNotNull);
      // 철 조각 상위 변환은 그대로
      expect(ConvertRules.upgrade(MaterialId.ironShard), isNotNull);
    });
  });

  group('#527 가공 시간 · 바로 완료', () {
    test('시간 표', () {
      int m(String id) => ProcessRules.minutesOf(ProcessRules.byId(id)!);
      expect(m('extract'), 5);
      expect(m('essence'), 5);
      expect(m('glowFire'), 30);
      expect(m('ingot'), 5);
      expect(m('wood'), 5);
      expect(m('leatherRat'), 5);
      expect(m('silverIngot'), 10);
      expect(m('darkIronIngot'), 30);
      expect(m('mithrilIngot'), 60);
    });

    test('재료 · 금화는 시작할 때 · 판마다 하나 · 시간이 지나면 꺼냄', () async {
      final t = _Clock(vt0);
      final c = await startVillage(14, gains: {'gold': 500, 'herb': 12, 'ironShard': 6}, clock: t.call);
      final ext = ProcessRules.byId('extract')!;
      final g0 = c.player.gold;
      expect(await c.process(ext), isTrue);
      expect(c.player.gold, g0 - ext.gold);
      expect(c.player.materialCount(MaterialId.herb), 7);
      expect(c.canProcess(ext), isFalse, reason: '공방 판은 하나씩');
      expect(c.canProcess(ProcessRules.byId('ingot')!), isTrue, reason: '대장간은 따로');
      expect(c.processReady(false), isFalse);
      expect(c.canRushProcess(false), isFalse, reason: '30분 아래는 기다리기만');
      t.now = t.now.add(const Duration(minutes: 5));
      expect(c.processReady(false), isTrue);
      expect(c.alchemyReady, isTrue);
      expect(await c.collectProcess(false), isNotNull);
      expect(c.player.materialCount(MaterialId.herbExtract), 1);
    });

    test('30분 이상만 「바로」 · 마석 1개 · 대장장이는 절반', () async {
      final t = _Clock(vt0);
      final c = await startVillage(30, gains: {'gold': 1000, 'mithrilOre': 3, 'manaStone': 3}, clock: t.call);
      final mi = ProcessRules.byId('mithrilIngot')!;
      expect(c.processMinutes(mi), 60);
      expect(await c.process(mi), isTrue);
      expect(c.canRushProcess(true), isTrue);
      final s0 = c.player.manaStones;
      expect(await c.rushProcess(true), isTrue);
      expect(c.player.manaStones, s0 - 1);
      expect(c.processReady(true), isTrue);
      expect(c.smithyProcessReady, isTrue);
      await c.collectProcess(true);
      expect(c.player.materialCount(MaterialId.mithrilIngot), 1);
      final b = await t98.awakened(main: 'blacksmith');
      expect(b.processMinutes(mi), 30);
      expect(b.processMinutes(ProcessRules.byId('darkIronIngot')!), 15);
      final a = await t98.awakened(main: 'alchemist');
      expect(a.processMinutes(ProcessRules.byId('glowFire')!), 15);
    });
  });
}

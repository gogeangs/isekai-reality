// 묶음 92: #459 펫 진화 · #460 스킬 「칸에」 버튼 · #461 전투 펫 방향

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Element;
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/models/act3_state.dart';
import 'package:isekai_reality/core/models/highland_state.dart';
import 'package:isekai_reality/core/models/pet_state.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/data/storage/record_store.dart';

import 'batch52_test.dart' as b52;
import 'batch53_test.dart' as b53;
import 'batch83_test.dart' as b83;
import 'support/village_seed.dart';

/// Lv.20 경험치
final int lv20 = [for (var l = 1; l < 20; l++) PetRules.expToNext(l)].fold(0, (a, b) => a + b);

/// [species] Lv.[level] 펫 한 마리 + 재료
Future<AppController> withPet(PetSpecies species,
    {int exp = -1, Map<String, int> mats = const {}, String? evo, DateTime Function()? clock}) async {
  return startVillage(22, clock: clock, gains: mats, more: {
    'pets': PetState(
      pets: [
        Pet(
            uid: 'p1',
            species: species,
            name: '콩이',
            exp: exp < 0 ? lv20 : exp,
            bornAt: DateTime(2026, 11, 1),
            evoElement: evo),
      ],
      companion: 'p1',
      firstPet: 'p1',
      firstSpiritName: '불씨',
      farewellAt: DateTime(2026, 11, 2),
    ).toJson(),
  });
}

Map<String, int> richMats() => {
      MaterialId.evoStone.name: 3,
      for (final g in Element.values) Materials.elementGem(g).name: 6,
    };

void main() {
  group('#459 펫 진화', () {
    test('24갈래 표: 12종 두 갈래 · 그림 · 같은 속성은 원정 · 다른 속성은 스킬', () {
      expect(PetRules.evos, hasLength(24));
      final evolvable = [...PetRules.commonSpecies, ...PetRules.rareSpecies];
      for (final s in evolvable) {
        final two = PetRules.evosOf(s);
        expect(two, hasLength(2), reason: s.name);
        expect(two.where((e) => e.expedition), hasLength(1), reason: s.name);
        expect(two.where((e) => !e.expedition), hasLength(1), reason: s.name);
        for (final e in two) {
          expect(File(e.asset).existsSync(), isTrue, reason: e.asset);
          expect(e.text.contains(RegExp(r'\d')), isFalse);
          // 같은 속성 갈래 = 그 펫 속성(현자는 무속성 호문쿨루스)
          if (e.expedition && e.element != null) expect(e.element, PetRules.info(s).element, reason: e.name);
        }
      }
      for (final s in [...PetRules.heroSpecies, ...PetRules.legendSpecies]) {
        expect(PetRules.canEvolve(s), isFalse);
        expect(PetRules.evosOf(s), isEmpty);
      }
      expect(File('assets/images/mat_evoStone.webp').existsSync(), isTrue);
      expect(File('assets/images/fx_pet_evolve.webp').existsSync(), isTrue);
      expect(Materials.info(MaterialId.evoStone).rare, isTrue);
    });

    test('24갈래 모두 진화 → 이름 · 그림 · 문장 · 스킬 · 재료 · 저장 후 다시 켜도 그대로', () async {
      for (final e in PetRules.evos) {
        final c = await withPet(e.species, mats: richMats());
        final before = {for (final g in Element.values) g: c.player.materialExact(Materials.elementGem(g))};
        expect(c.pets.byUid('p1')!.canEvolve, isTrue);
        expect(c.canEvolveNow(c.pets.byUid('p1')!), isTrue);
        expect(await c.evolvePet('p1', e.code), isTrue, reason: e.name);
        var p = c.pets.byUid('p1')!;
        expect(p.evolved, isTrue);
        expect(p.kindName, e.name);
        expect(p.name, '콩이');
        expect(p.canEvolve, isFalse);
        if (e.expedition) {
          expect(p.evoBoost, isTrue);
          expect(p.specialText, e.text);
          expect(p.skill, PetRules.info(e.species).skill);
        } else {
          expect(p.skill, e.skill);
          expect(p.skillName, e.skillName);
          expect(p.skillText, e.text);
        }
        expect(c.player.materialExact(MaterialId.evoStone), 2);
        final spent = [for (final g in Element.values) before[g]! - c.player.materialExact(Materials.elementGem(g))];
        expect(spent.fold<int>(0, (a, b) => a + b), PetRules.evoGems);
        if (e.element != null) expect(before[e.element]! - c.player.materialExact(Materials.elementGem(e.element!)), 5);
        // 한 번 고르면 끝
        expect(await c.evolvePet('p1', PetRules.evosOf(e.species).firstWhere((x) => x != e).code), isFalse);
        final again = await b52.start(c.store as InMemoryRecordStore);
        p = again.$1.pets.byUid('p1')!;
        expect(p.evo, e);
      }
    });

    test('현자의 호문쿨루스: 아무 보석 5개(많이 가진 것부터 섞어서)', () async {
      final c = await withPet(PetSpecies.homunculus, mats: {
        MaterialId.evoStone.name: 1,
        MaterialId.gemFire.name: 3,
        MaterialId.gemWater.name: 1,
        MaterialId.gemIce.name: 2,
      });
      expect(c.evoCost(PetRules.evoOf(PetSpecies.homunculus, 'sage')!).gems, 6);
      expect(c.evoCost(PetRules.evoOf(PetSpecies.homunculus, 'metal')!).ok, isFalse);
      expect(await c.evolvePet('p1', 'sage'), isTrue);
      expect(c.player.materialExact(MaterialId.gemFire), 0);
      expect(c.player.materialExact(MaterialId.gemIce), 0);
      expect(c.player.materialExact(MaterialId.gemWater), 1);
    });

    test('재료 · 레벨이 모자라면 못 함 · Lv.20 전 · 영웅은 진화 없음', () async {
      final none = await withPet(PetSpecies.crow, mats: {MaterialId.gemWind.name: 5});
      expect(none.canEvolveNow(none.pets.byUid('p1')!), isFalse);
      expect(await none.evolvePet('p1', 'wind'), isFalse);
      final few = await withPet(PetSpecies.crow, mats: {MaterialId.evoStone.name: 1, MaterialId.gemWind.name: 4});
      expect(await few.evolvePet('p1', 'wind'), isFalse);
      expect(few.player.materialExact(MaterialId.evoStone), 1);
      final young = await withPet(PetSpecies.crow, exp: lv20 - 1, mats: richMats());
      expect(young.pets.byUid('p1')!.canEvolve, isFalse);
      expect(await young.evolvePet('p1', 'wind'), isFalse);
      final hero = await withPet(PetSpecies.wolf, mats: richMats());
      expect(hero.pets.byUid('p1')!.canEvolve, isFalse);
    });

    test('빨간 점: 진화할 수 있으면 · 펫 화면을 열면 그날은 사라짐 · 다음 날 다시', () async {
      var now = vt0;
      final c = await withPet(PetSpecies.owl, mats: richMats(), clock: () => now);
      expect(c.evoDot, isTrue);
      await c.seeEvoDot();
      expect(c.evoDot, isFalse);
      now = vt0.add(const Duration(days: 1));
      expect(c.evoDot, isTrue);
      final no = await withPet(PetSpecies.owl, mats: {MaterialId.gemLight.name: 5});
      expect(no.evoDot, isFalse);
    });

    test('원정 갈래 효과: 성체보다 세게 (숫자 · 시간 · 기력 · 힘 · 재료)', () {
      double t(PetSpecies s, bool e, {bool night = false}) =>
          PetRules.travelTimeFactor(s, adult: true, evo: e, night: night);
      expect(t(PetSpecies.crow, true), lessThan(t(PetSpecies.crow, false)));
      expect(t(PetSpecies.griffin, true), lessThan(t(PetSpecies.griffin, false)));
      expect(t(PetSpecies.blackCat, true, night: true), lessThan(1));
      expect(PetRules.mpFactor(PetSpecies.lizard, adult: true, evo: true),
          lessThan(PetRules.mpFactor(PetSpecies.lizard, adult: true)));
      expect(PetRules.mpFactor(PetSpecies.kelpie, adult: true, evo: true), lessThan(1));
      expect(PetRules.mpFactor(PetSpecies.kelpie, adult: true), 1);
      expect(PetRules.powerFactor(PetSpecies.owl, adult: true, evo: true),
          greaterThan(PetRules.powerFactor(PetSpecies.owl, adult: true)));
      expect(PetRules.powerFactor(PetSpecies.blackCat, adult: true, night: true, evo: true),
          greaterThan(PetRules.powerFactor(PetSpecies.blackCat, adult: true, night: true)));
      final r = math.Random(1);
      expect(PetRules.extraMaterials(PetSpecies.toad, r, adult: true, evo: true, waterside: true), 1);
      expect(PetRules.extraMaterials(PetSpecies.toad, r, adult: true), 0);
      expect(PetRules.extraMaterials(PetSpecies.direwolf, math.Random(2), adult: true, evo: true),
          greaterThan(PetRules.extraMaterials(PetSpecies.direwolf, math.Random(2), adult: true)));
      expect(PetRules.mimicChance(adult: true, evo: true), greaterThan(PetRules.mimicChance(adult: true)));
      expect(PetRules.homunculusBrew(adult: true, evo: true), greaterThan(PetRules.homunculusBrew(adult: true)));
    });

    test('스킬 갈래: 새 스킬 12종이 전투에서 쓰이고 성체보다 셈', () {
      for (final e in PetRules.evos.where((e) => !e.expedition)) {
        final old = PetRules.info(e.species).skill;
        expect(PetRules.skillMultiplier(e.skill!, adult: true),
            greaterThanOrEqualTo(PetRules.skillMultiplier(old, adult: true)),
            reason: e.name);
        final b = Battle(
          playerMaxHp: 1000,
          playerAttack: 100,
          skillDamage: 400,
          petSkill: e.skill,
          petAdult: true,
          floors: [const Foe(monster: MonsterId.giantRat, maxHp: 100000, attack: 50)],
          rng: math.Random(3),
          skillChargeTicks: 1,
        );
        b.tick();
        expect(b.useSkill(), isTrue, reason: e.name);
        expect(b.lastEvent, isNotNull, reason: e.name);
      }
      // 저주 쪼기: 몬스터 공격이 약해짐 · 강철 방벽: 돌려줌
      final curse = Battle(
          playerMaxHp: 1000,
          playerAttack: 1,
          skillDamage: 1,
          petSkill: PetSkill.cursePeck,
          petAdult: true,
          floors: [const Foe(monster: MonsterId.giantRat, maxHp: 100000, attack: 100)],
          rng: math.Random(3),
          skillChargeTicks: 1);
      curse.tick();
      curse.useSkill();
      expect(curse.foeWeakHits, PetRules.curseHits);
      final wall = Battle(
          playerMaxHp: 1000,
          playerAttack: 1,
          skillDamage: 1,
          petSkill: PetSkill.steelBulwark,
          petAdult: true,
          floors: [const Foe(monster: MonsterId.giantRat, maxHp: 100000, attack: 100)],
          rng: math.Random(3),
          skillChargeTicks: 1);
      wall.tick();
      wall.useSkill();
      expect(wall.thornHits, PetRules.bulwarkHits);
    });

    test('진화의 돌: 하이랜드 수호자 1개 확정', () async {
      final b3 = SkyBoard.generate(4, 3);
      final c = await b83.onIsland(
          climb: SkyClimb(slot: b83.slotNowAm(), seed: 4, floor: 3, wind: 1, opened: [b3.entrance, b3.goal], hero: b3.goal, shards: 3));
      final t = (await c.startGuardianTurn())!;
      t.foeHp = 0;
      final r = await c.finishGuardianTurn(t);
      expect(r.won, isTrue);
      expect(r.mats[MaterialId.evoStone], 1);
      expect(c.player.materialExact(MaterialId.evoStone), 1);
    });

    test('진화의 돌: 3막 등불 보스 처음 1개 확정', () async {
      final c0 = await b53.opened();
      await c0.store.saveJson(
          'act3',
          c0.act3
              .copyWith(
                  energy: 100, firstFight: true, flags: {'volk', 'wallFought'}, choice: 'garen', floorNow: 5, floorBest: 4)
              .toJson());
      final c = (await b52.start(c0.store as InMemoryRecordStore)).$1;
      final t = c.startLampTurn(c.enterFloor()!.first)!;
      while (!t.isOver) {
        t.foeHp = 1;
        t.hp = t.heroMaxHp;
        t.act(LampCmd.strike);
      }
      final r = await c.finishLampTurn(t);
      expect(r.won, isTrue);
      expect(r.lines, contains('진화의 돌을 얻었어요'));
      expect(c.player.materialExact(MaterialId.evoStone), 1);
      expect(c.act3.has('evoLamp:baldrin'), isTrue);
    });
  });

  group('#461 전투 펫 방향', () {
    test('성체: 그리핀 · 녹턴 · 고르 뒤집기 · 아기 17종도 · 고양이 · 정면 · 거북 아기는 그대로', () {
      for (final s in [PetSpecies.griffin, PetSpecies.panther, PetSpecies.behemoth]) {
        expect(PetRules.flipInBattle(s, adult: true), isTrue, reason: s.name);
      }
      expect(PetRules.flipInBattle(PetSpecies.behemoth, adult: true, awake: true), isTrue);
      expect(PetRules.babyFacesLeft, hasLength(17));
      for (final s in PetRules.babyFacesLeft) {
        expect(PetRules.flipInBattle(s, adult: false), isTrue, reason: s.name);
      }
      for (final s in [
        PetSpecies.blackCat,
        PetSpecies.toad,
        PetSpecies.owl,
        PetSpecies.homunculus,
        PetSpecies.mimic,
        PetSpecies.golem,
        PetSpecies.turtle,
      ]) {
        expect(PetRules.flipInBattle(s, adult: false), isFalse, reason: s.name);
      }
      expect(PetRules.flipInBattle(PetSpecies.turtle, adult: true), isFalse);
    });
  });

  test('Act3State 그대로 읽힘', () {
    expect(const Act3State().flags, isEmpty);
    expect(const Key('x'), isNotNull);
  });
}

import 'package:isekai_reality/app_controller.dart';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/core/models/highland_state.dart';
import 'package:isekai_reality/core/rules/rules.dart';

import 'batch50_test.dart' as b50;
import 'batch83_test.dart' show onIsland, walkTo;

/// 묶음 115 (1.0.7)
void main() {
  group('#609 구름 미로: 판', () {
    // 0-1 길: 걷는 칸 0 · 문 1 → 계단까지 문을 몇 번 지나는지
    int doorsTo(SkyBoard b, int target) {
      final cost = List<int>.filled(b.cells.length, 1 << 20);
      cost[b.entrance] = 0;
      final dq = <int>[b.entrance];
      while (dq.isNotEmpty) {
        final i = dq.removeAt(0);
        for (final j in b.neighbors4(i)) {
          if (cost[i] < cost[j]) {
            cost[j] = cost[i];
            dq.insert(0, j);
          }
        }
        final d = b.doors[i];
        if (d != null && cost[i] + 1 < cost[d]) {
          cost[d] = cost[i] + 1;
          dq.add(d);
        }
      }
      return cost[target];
    }

    test('판을 많이 만들어도 계단(제단)에 늘 닿고 · 표의 수 그대로 · 문 · 섬 종류', () {
      for (var seed = 0; seed < 1500; seed++) {
        final isle = Isle.values[seed % 5];
        for (final f in SkyWalkRules.floors) {
          final b = SkyBoard.generate(seed, f.floor, isle: isle);
          final why = 'seed $seed floor ${f.floor}';
          expect(b.isletCount, f.islets, reason: why);
          expect(b.doors.length, f.doors * 2, reason: why);
          for (var s = 0; s < b.isletCount; s++) {
            expect(b.cellsOf(s).length, 21, reason: why);
          }
          int n(SkyCell k) => b.cells.where((c) => c == k).length;
          expect(n(SkyCell.crystal), f.crystals, reason: why);
          expect(n(SkyCell.stone), f.stones, reason: why);
          expect(n(SkyCell.spring), f.springs, reason: why);
          expect(n(SkyCell.soldier), f.monsters, reason: why);
          expect(b.monsters.length, f.monsters, reason: why);
          expect(b.monsters.values.where((m) => m == MonsterId.stoneSoldier).length, f.soldiers, reason: why);
          for (final m in b.monsters.values) {
            if (m != MonsterId.stoneSoldier) expect(HighlandRules.cloudMonsters(isle), contains(m), reason: why);
          }
          expect(n(SkyCell.shard), 1, reason: why);
          expect(n(SkyCell.door), f.doors * 2, reason: why);
          expect(n(f.top ? SkyCell.altar : SkyCell.stair), 1, reason: why);
          // 모든 칸에 닿는다 (갇히는 판 없음)
          for (var i = 0; i < b.cells.length; i++) {
            if (b.inside(i)) expect(b.dist[i], greaterThanOrEqualTo(0), reason: '$why cell $i');
          }
          // 문은 쌍 · 서로 다른 섬
          for (final e in b.doors.entries) {
            expect(b.doors[e.value], e.key);
            expect(b.isletOf(e.key), isNot(b.isletOf(e.value)));
          }
          // 들어온 섬: 문 하나 · 입구에서 세 걸음 넘게
          final startDoors = [for (final d in b.doors.keys) if (b.isletOf(d) == 0) d];
          expect(startDoors.length, 1, reason: why);
          expect(b.distFrom(b.entrance)[startDoors.single], greaterThan(3), reason: why);
          // 계단 섬은 들어온 섬이 아님 · 2 · 3층은 문을 두 번 이상
          expect(b.isletOf(b.goal), isNot(0));
          expect(b.kinds[b.isletOf(b.goal)], SkyIslet.stair);
          expect(doorsTo(b, b.goal), f.floor == 1 ? greaterThanOrEqualTo(1) : greaterThanOrEqualTo(2), reason: why);
          // 섬 종류
          expect(b.kinds.where((k) => k == SkyIslet.treasure).length, f.floor >= 2 ? 1 : 0);
          expect(b.kinds.where((k) => k == SkyIslet.nest).length, f.floor == 3 ? 1 : 0);
          int doorsOf(int s) => b.doors.keys.where((d) => b.isletOf(d) == s).length;
          final t = b.kinds.indexOf(SkyIslet.treasure);
          if (t >= 0) {
            expect(doorsOf(t), 1, reason: '$why 보물 섬은 막다른 섬');
            int loot(int s) => b.cellsOf(s).where((i) => b.at(i) == SkyCell.crystal || b.at(i) == SkyCell.stone).length;
            for (var s = 0; s < b.isletCount; s++) {
              if (s != t) expect(loot(t), greaterThan(loot(s)), reason: '$why 보물 섬이 더 많음');
            }
          }
          final nest = b.nest;
          if (nest != null) {
            expect(doorsOf(nest), 1, reason: '$why 둥지 섬은 막다른 섬');
            final nm = [for (final e in b.monsters.entries) if (b.isletOf(e.key) == nest) e.value];
            expect(nm.length, SkyWalkRules.nestMonsters, reason: why);
            for (final m in nm) {
              expect(HighlandRules.cloudMonsters(isle), contains(m));
            }
            expect(b.chest, b.cellAt(nest, 2, 2));
          }
          // 유물 조각은 들어온 섬 · 둥지 섬이 아님
          expect(b.isletOf(b.shard), isNot(0));
          expect(b.isletOf(b.shard), isNot(nest ?? -1));
          // 작은 지도 자리는 섬마다 다름
          expect(b.pos.toSet().length, b.isletCount);
          // 1층 줄기 · 2 · 3층 돌아가는 길 하나 (같은 두 섬 사이 문 두 쌍)
          final pairs = [for (final (d, e) in b.doorPairs) (b.isletOf(d), b.isletOf(e))];
          expect(pairs.length, f.doors);
        }
      }
    });

    test('숫자 단서에 문은 세지 않음 · 문 칸은 밝혀야 보임 (판에 그대로)', () {
      final b = SkyBoard.generate(3, 2);
      for (final d in b.doors.keys) {
        for (final j in b.neighbors8(d)) {
          if (b.at(j) == SkyCell.empty) {
            expect(b.hint(j, {j}), b.neighbors8(j).where((k) => b.at(k) == SkyCell.shard).length);
          }
        }
      }
    });

    test('바람 샘 +5 · 오를 때 바람 28 · 30 · 32', () {
      expect(SkyWalkRules.springWind, 5);
      expect([for (final f in SkyWalkRules.floors) f.wind], [28, 30, 32]);
      expect([for (final f in SkyWalkRules.floors) f.islets], [3, 4, 5]);
      expect([for (final f in SkyWalkRules.floors) f.doors], [2, 4, 5]);
    });
  });

  group('#609 구름 미로: 걷기', () {
    test('문을 밝히면 처음 한 번 안내 · 다시 누르면 짝 문 앞으로 (바람 안 듦) · 오갈 수 있음', () async {
      final c = await onIsland(mats: const {'skyFeather': 9});
      expect(await c.climbIsland(), isTrue);
      final b = c.skyBoard!;
      final door = b.doors.keys.firstWhere((d) => b.isletOf(d) == 0);
      // 문 바로 앞까지
      final before = b.neighbors4(door).reduce((p, q) => b.dist[p] < b.dist[q] ? p : q);
      expect(await walkTo(c, before), isTrue);
      c.debugSetSkyWind(20);
      final step = await c.revealSkyCell(door);
      expect(step!.kind, SkyCell.door);
      expect(step.firstDoor, isTrue);
      expect(c.highland.doorSeen, isTrue);
      final w = c.skyClimb!.wind;
      expect(await c.enterSkyDoor(door), isTrue);
      final to = b.doors[door]!;
      expect(c.skyClimb!.hero, to);
      expect(c.skyClimb!.opened, contains(to));
      expect(c.skyIslet, b.isletOf(to));
      expect(c.skyClimb!.wind, w);
      // 다른 섬의 구름은 못 걷음 (지금 섬만)
      final back = b.neighbors4(door).firstWhere((i) => !c.skyClimb!.opened.contains(i), orElse: () => -1);
      if (back >= 0) expect(await c.revealSkyCell(back), isNull);
      // 되돌아가기
      expect(await c.enterSkyDoor(to), isTrue);
      expect(c.skyClimb!.hero, door);
      // 다음 문은 안내 없음
      final other = b.doors.keys.firstWhere((d) => b.isletOf(d) == b.isletOf(to) && d != to, orElse: () => -1);
      if (other >= 0) {
        await c.enterSkyDoor(door);
        expect(await walkTo(c, other), isTrue);
        expect(c.skyClimb!.opened, contains(other));
      }
    });

    test('밝히지 않은 문 · 다른 섬의 문으로는 못 들어감', () async {
      final c = await onIsland();
      await c.climbIsland();
      final b = c.skyBoard!;
      final door = b.doors.keys.firstWhere((d) => b.isletOf(d) == 0);
      expect(await c.enterSkyDoor(door), isFalse);
      expect(await c.enterSkyDoor(b.doors[door]!), isFalse);
    });

    test('하늘 깃털로 언제든 바람 채우기 (남은 바람에 더함 · 그 층 바람만큼) · 깃털이 없으면 안 됨', () async {
      final c = await onIsland(mats: const {'skyFeather': 2});
      await c.climbIsland();
      expect(c.skyFeathers, 1);
      c.debugSetSkyWind(7);
      expect(await c.refillSkyWithFeather(), isTrue);
      expect(c.skyClimb!.wind, 7 + 28);
      expect(c.skyFeathers, 0);
      expect(await c.refillSkyWithFeather(), isFalse);
      expect(c.skyClimb!.wind, 35);
    });

    test('바람이 다했을 때 이어하기 (깃털)도 그 층 바람만큼 더함', () async {
      final b2 = SkyBoard.generate(5, 2);
      final c = await onIsland(
          mats: const {'skyFeather': 3},
          climb: SkyClimb(slot: slotNowAm(), seed: 5, floor: 2, wind: 0, opened: [b2.entrance], hero: b2.entrance));
      expect(c.canContinueSky, isTrue);
      expect(await c.continueSkyWithFeather(), isTrue);
      expect(c.skyClimb!.wind, 30);
    });

    test('구름 속 몬스터: 섬 속성 · 석상 병사 배수 · 이기면 젤리 1 + 하늘 돌 반쯤', () async {
      // 석상 병사가 아닌 몬스터가 입구 섬에서 가까운 판
      for (var seed = 0; seed < 400; seed++) {
        final b = SkyBoard.generate(seed, 1, isle: Isle.thunder);
        final m = b.monsters.entries.where((e) => e.value != MonsterId.stoneSoldier && b.isletOf(e.key) == 0).firstOrNull;
        if (m == null) continue;
        final c = await onIsland(
            isle: Isle.thunder,
            mats: const {'skyFeather': 2},
            climb: SkyClimb(slot: slotNowAm(), seed: seed, wind: 40, opened: [b.entrance], hero: b.entrance));
        expect(c.skyBoard!.monsters, b.monsters);
        final before = b.neighbors4(m.key).reduce((p, q) => b.dist[p] < b.dist[q] ? p : q);
        expect(await walkTo(c, before), isTrue);
        final step = await c.revealSkyCell(m.key);
        expect(step!.kind, SkyCell.soldier);
        expect(step.monster, m.value);
        final bt = c.startSoldierBattle()!;
        expect(bt.foe.monster, m.value);
        expect(bt.foe.element, Element.thunder);
        final base = BattleRules.fieldFoe(level: c.player.level.level, monster: m.value);
        expect(bt.foe.maxHp, (base.maxHp * HighlandRules.soldierHp).round());
        expect(bt.foe.mods, isEmpty);
        expect(bt.foe.name, Monsters.info(m.value).name);
        if (m.value == MonsterId.thunderRam) expect(bt.foe.has(ModifierId.charging), isTrue);
        b50.win(bt);
        final jelly0 = c.player.materialCount(MaterialId.thunderJelly);
        final r = await c.finishSoldierBattle(bt);
        expect(r.won, isTrue);
        expect(r.mats[MaterialId.thunderJelly], 1);
        expect(r.mats[MaterialId.skyStone] ?? 0, inInclusiveRange(0, 1));
        expect(c.player.materialCount(MaterialId.thunderJelly), jelly0 + 1);
        expect(c.skyClimb!.soldier, isNull);
        return;
      }
      fail('판이 없음');
    });

    test('뇌운 숫양은 첫 공격 두 배 (수식어 없이)', () {
      final f = HighlandRules.cloudFoe(Isle.thunder, 20, MonsterId.thunderRam);
      expect(f.has(ModifierId.charging), isTrue);
      expect(f.mods, isEmpty);
      expect(HighlandRules.cloudFoe(Isle.thunder, 20, MonsterId.sparkWisp).has(ModifierId.charging), isFalse);
      expect(HighlandRules.cloudFoe(Isle.wind, 20, MonsterId.stoneSoldier).monster, MonsterId.stoneSoldier);
    });

    test('둥지 섬: 셋을 모두 이기면 가운데 상자 (하늘 돌 2 + 그 섬 결정 1)', () async {
      final b = SkyBoard.generate(4, 3, isle: Isle.ice);
      final nest = b.nest!;
      final mons = [for (final i in b.monsters.keys) if (b.isletOf(i) == nest) i];
      final last = mons.last;
      final opened = [for (final i in b.cellsOf(nest)) if (i != last) i];
      // 마지막 몬스터 칸이 밝힌 칸과 맞닿게 (섬 전체를 밝혀 둠)
      final c = await onIsland(
          isle: Isle.ice,
          climb: SkyClimb(
              slot: slotNowAm(), seed: 4, floor: 3, wind: 10, opened: [b.entrance, ...opened], hero: b.chest!));
      expect(c.skyClimb, isNotNull);
      expect(c.skyNestBeaten, isFalse);
      final step = await c.revealSkyCell(last);
      expect(step!.monster, isNotNull);
      final bt = c.startSoldierBattle()!;
      b50.win(bt);
      final crystal0 = c.player.materialCount(MaterialId.frostCrystal);
      final r = await c.finishSoldierBattle(bt);
      expect(r.won, isTrue);
      expect(c.skyClimb!.chest, isTrue);
      expect(r.mats[MaterialId.frostCrystal], 1);
      expect(r.mats[MaterialId.skyStone], greaterThanOrEqualTo(2));
      expect(c.player.materialCount(MaterialId.frostCrystal), crystal0 + 1);
    });

    test('상자를 먼저 밝히면 닫힌 채 · 둥지를 다 이긴 뒤 밝히면 열림', () async {
      final b = SkyBoard.generate(4, 3, isle: Isle.ice);
      final nest = b.nest!;
      final chest = b.chest!;
      final near = b.neighbors4(chest).first;
      final mons = [for (final i in b.monsters.keys) if (b.isletOf(i) == nest) i];
      final c = await onIsland(
          isle: Isle.ice,
          climb: SkyClimb(
              slot: slotNowAm(), seed: 4, floor: 3, wind: 10, opened: [b.entrance, near, ...mons], hero: near));
      expect(c.skyNestBeaten, isTrue);
      final step = await c.revealSkyCell(chest);
      expect(step!.chest, isTrue);
      expect(c.skyClimb!.chest, isTrue);
      final c2 = await onIsland(
          isle: Isle.ice,
          climb: SkyClimb(slot: slotNowAm(), seed: 4, floor: 3, wind: 10, opened: [b.entrance, near], hero: near));
      final s2 = await c2.revealSkyCell(chest);
      expect(s2!.chest, isFalse);
      expect(c2.skyClimb!.chest, isFalse);
    });

    test('예전 판(묶음 114까지) 기록은 버림 · 새 기록은 이어짐', () {
      expect(SkyClimb.fromJson({'slot': 'a', 'seed': 1, 'floor': 1, 'opened': [1], 'hero': 1}), isNull);
      final c = SkyClimb(slot: 'a', seed: 1, opened: const [3], hero: 3, chest: true);
      final back = SkyClimb.fromJson(c.toJson())!;
      expect(back.chest, isTrue);
      expect(back.hero, 3);
    });
  });

  group('1.0.7', () {
    test('버전 1.0.7 · 납품 기본 금화 60 · 알 광고 1시간 × 3', () {
      expect(File('pubspec.yaml').readAsStringSync(), contains(RegExp(r'version: 1\.0\.([7-9]|\d\d)\+')));
      expect(DeliverRules.baseGold, 60);
      expect(PetRules.eggAdCut, const Duration(hours: 1));
      expect(PetRules.eggAdMax, 3);
    });
  });
}

String slotNowAm() {
  b50.now = b50.am.add(const Duration(minutes: 5));
  return HighlandRules.slotAt(b50.now)!.slot;
}

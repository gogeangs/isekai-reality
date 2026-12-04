import 'dart:math' as math;

import 'package:flutter/material.dart' hide Element;
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/data/storage/record_store.dart';
import 'package:isekai_reality/features/act3/lamp_turn_view.dart';
import 'package:isekai_reality/features/jobs/skill_icon.dart';

import 'batch52_test.dart' as b52;
import 'batch53_test.dart' as b53;
import 'batch86_test.dart' show job;

/// 묶음 87: 전직의 증표 없앰 · 흥정 값 · 문 앞 · 공용 스킬 그림 · 3막 등불 보스 턴제 · 3막 난이도
LampTurn lamp(LampBoss boss,
    {List<LampAlly> allies = const [], int seed = 1, bool hints = true, List<AshTurnSkill> skills = const []}) =>
    LampTurn(
      boss: boss,
      level: 25,
      region: boss.index,
      heroMaxHp: BattleRules.baselineMaxHp(25) * 3,
      heroHp: BattleRules.baselineMaxHp(25) * 3,
      heroAttack: BattleRules.baselineAttack(25),
      mp: 60,
      mpMax: 60,
      skills: skills.isEmpty ? const [AshTurnSkill(key: 'x', name: '내려베기', mp: 20, attack: true)] : skills,
      allies: allies,
      potions: const [BattlePotion(key: 'p', name: '물약', count: 3, hpRatio: 0.4)],
      hints: hints,
      rng: math.Random(seed),
    );

LampAlly storyAlly(StoryAlly s) {
  final st = Act3Rules.story(s);
  return LampAlly(name: st.name, story: s.name, maxHp: BattleRules.baselineMaxHp(25) * 3, attack: BattleRules.baselineAttack(25) ~/ 2, skill: st.skills[s == StoryAlly.sera ? 1 : 0]);
}

/// [want] 가 나올 때까지 보통 공격 (방어로 버팀)
void until(LampTurn t, LampIntent want) {
  for (var i = 0; i < 40 && t.intent != want && !t.isOver; i++) {
    t.hp = t.heroMaxHp;
    t.act(t.bigNext ? LampCmd.guard : LampCmd.strike);
  }
}

void main() {
  group('#434 전직의 증표', () {
    test('증표 규칙 · 그림이 없음', () {
      expect(JobChange.values.map((e) => e.name), isNot(contains('noToken')));
    });
  });

  group('#435 흥정', () {
    test('배우면 잡화상 값이 깎이고 깎인 값만 냄 (돌려받기 없음) · 금화 확인도 깎인 값', () async {
      final c = await job(20, gold: 5000);
      // 묶음 97 #494: Lv.20은 2막 값 (× 1.5)
      expect(c.shopPrice(ShopItem.heal), 45);
      expect(await c.buyBook(JobSkill.bookHaggle), isTrue);
      expect(c.haggleLevel, 1);
      expect(c.shopPrice(ShopItem.heal), 43); // 45 × 0.97 = 43.65 → 43
      expect(c.shopPrice(ShopItem.healSmall), 14);
      final g = c.player.gold;
      expect(await c.buy(ShopItem.heal), PurchaseCheck.ok);
      expect(c.player.gold, g - 43);
      await c.raiseSkill(JobSkill.bookHaggle);
      await c.raiseSkill(JobSkill.bookHaggle);
      expect(c.haggleLevel, 3);
      expect(c.shopPrice(ShopItem.heal), 40); // 45 × 0.91 = 40.95 → 40
    });

    test('각성 전 · 책 없음은 그대로', () async {
      final c = await job(20, gold: 100);
      expect(c.haggleLevel, 0);
      expect(c.shopPrice(ShopItem.heal), c.listPrice(ShopItem.heal));
    });
  });

  group('#437 공용 스킬 그림', () {
    test('스킬북 8권은 skill_book* 그림', () {
      for (final (s, _) in JobRules.books) {
        expect(SkillArt.job(s).$2, 'skill_${s.name}');
      }
    });
  });

  group('#439 등불 보스 턴제', () {
    test('보스 다섯 · 오르벤은 사제 둘과 시작 · 첫 판 초록 힌트', () {
      expect([for (final m in [MonsterId.ashArmor, MonsterId.ashCart, MonsterId.ashElder, MonsterId.ashCaptain, MonsterId.orben]) LampTurnRules.of(m)],
          LampBoss.values);
      final o = lamp(LampBoss.orben);
      expect(o.liveAdds.where((a) => a.priest), hasLength(2));
      final t = lamp(LampBoss.armor);
      until(t, LampIntent.slam);
      expect(t.bigNext, isTrue);
      expect(t.hinted, contains(LampCmd.guard));
      expect(lamp(LampBoss.armor, hints: false).hinted, isEmpty);
    });

    test('굳은 갑옷: 보통 공격은 거의 안 들어가고 스킬 칸 공격이면 깨지고 한 턴 멈춤', () {
      final t = lamp(LampBoss.armor);
      until(t, LampIntent.harden);
      t.act(LampCmd.guard);
      expect(t.armor, greaterThan(0));
      final before = t.foeHp;
      final ev = t.act(LampCmd.strike);
      expect(ev.any((e) => e.kind == LampEventKind.armorBlock), isTrue);
      expect(before - t.foeHp, lessThan(t.heroAttack * 0.3));
      final ev2 = t.act(LampCmd.skill1);
      expect(ev2.any((e) => e.kind == LampEventKind.armorBreak), isTrue);
      expect(ev2.any((e) => e.kind == LampEventKind.foeStunned), isTrue);
      expect(t.armor, 0);
    });

    test('수레 돌진 뒤 바퀴 조각 둘 · 남은 바퀴만큼 다음 돌진이 셈 · 방어로 크게 줄임', () {
      final t = lamp(LampBoss.cart);
      until(t, LampIntent.charge);
      final hp = t.hp;
      t.act(LampCmd.guard);
      final guarded = hp - t.hp;
      expect(t.liveAdds, hasLength(2));
      final u = lamp(LampBoss.cart);
      until(u, LampIntent.charge);
      final hp2 = u.hp;
      u.act(LampCmd.strike);
      expect(hp2 - u.hp, greaterThan(guarded * 2));
    });

    test('뿌리 묶기: 막지 않으면 다음 턴 물약 · 정화만 · 포포 스킬로 풀림', () {
      final t = lamp(LampBoss.elder, allies: [storyAlly(StoryAlly.popo), storyAlly(StoryAlly.lian)]);
      until(t, LampIntent.root);
      t.act(LampCmd.strike);
      expect(t.bound, isTrue);
      expect(t.can(LampCmd.strike), isFalse);
      t.allies[0].wait = 0;
      expect(t.can(LampCmd.ally0), isTrue);
      expect(t.can(LampCmd.ally1), isFalse, reason: '리안 스킬은 정화가 아님');
      final ev = t.act(LampCmd.ally0);
      expect(ev.any((e) => e.kind == LampEventKind.freed), isTrue);
      expect(t.bound, isFalse);
      // 공용 「정화의 빛」 도 풀어 줌
      final u = lamp(LampBoss.elder,
          skills: const [AshTurnSkill(key: 'bookPurify', name: '정화의 빛', mp: 10, attack: false)]);
      until(u, LampIntent.root);
      u.act(LampCmd.strike);
      expect(u.bound, isTrue);
      expect(u.can(LampCmd.skill1), isTrue);
      // 막으면 안 묶임
      final g = lamp(LampBoss.elder);
      until(g, LampIntent.root);
      g.act(LampCmd.guard);
      expect(g.bound, isFalse);
    });

    test('반격 자세: 공격하면 크게 되받아침 · 방어는 괜찮음 · 세라 대사', () {
      final t = lamp(LampBoss.captain, allies: [storyAlly(StoryAlly.sera)]);
      until(t, LampIntent.counter);
      final ev = t.act(LampCmd.strike);
      expect(ev.any((e) => e.kind == LampEventKind.counterHit), isTrue);
      final u = lamp(LampBoss.captain, allies: [storyAlly(StoryAlly.sera)]);
      until(u, LampIntent.counter);
      u.allies[0].wait = 0;
      expect(u.hinted, containsAll([LampCmd.guard, LampCmd.ally0]));
      final ev2 = u.act(LampCmd.ally0);
      expect(ev2.any((e) => e.kind == LampEventKind.counterHit), isFalse);
      expect(ev2.any((e) => e.kind == LampEventKind.story && e.text.startsWith('세라')), isTrue);
    });

    test('오르벤 3단계: 사제 → 빛을 빼앗아요 → 모든 빛을 삼켜요 (세라 맹세의 방패)', () {
      final t = lamp(LampBoss.orben, allies: [storyAlly(StoryAlly.sera), storyAlly(StoryAlly.teo)]);
      expect(t.phase, 1);
      t.foeHp = (t.foeMax * 0.6).round();
      t.act(LampCmd.guard);
      // 다음 피해에서 2단계
      t.act(LampCmd.strike);
      expect(t.phase, greaterThanOrEqualTo(2));
      expect(t.liveAdds, isEmpty);
      t.foeHp = (t.foeMax * 0.3).round();
      t.hp = t.heroMaxHp;
      final ev = t.act(LampCmd.strike);
      expect(t.phase, 3);
      expect(ev.any((e) => e.kind == LampEventKind.story && e.text.startsWith('테오')), isTrue);
      expect(t.intent, LampIntent.devour);
      var shield = false;
      for (var i = 0; i < 6 && !t.isOver; i++) {
        t.hp = t.heroMaxHp;
        t.foeHp = t.foeMax ~/ 4;
        for (final a in t.allies) {
          a.hp = a.maxHp;
        }
        final e = t.act(LampCmd.guard);
        if (e.any((x) => x.kind == LampEventKind.story && x.text.contains('맹세의 방패'))) shield = true;
      }
      expect(shield, isTrue);
    });

    test('빛을 빼앗아요: 버프를 훔쳐 감', () {
      final t = lamp(LampBoss.orben, allies: [storyAlly(StoryAlly.garen)]);
      t.foeHp = (t.foeMax * 0.6).round();
      t.act(LampCmd.strike);
      until(t, LampIntent.steal);
      t.atkBuff = 2;
      final ev = t.act(LampCmd.guard);
      expect(ev.any((e) => e.kind == LampEventKind.stolen), isTrue);
      expect(t.atkBuff, 0);
    });

    test('동료가 쓰러지면 그 싸움은 쉼 · 스킬은 몇 턴마다 참', () {
      final a = storyAlly(StoryAlly.lian);
      final t = lamp(LampBoss.armor, allies: [a]);
      expect(t.allyReady(0), isFalse);
      t.act(LampCmd.guard);
      t.act(LampCmd.guard);
      expect(t.allyReady(0), isTrue);
      t.act(LampCmd.ally0);
      expect(t.allyReady(0), isFalse);
      a.hp = 0;
      expect(t.can(LampCmd.ally0), isFalse);
    });

    test('컨트롤러: 등불 층은 턴제로 시작 · 이기면 등불 보상 그대로 · 지면 마을로(얻은 건 그대로)', () async {
      final c0 = await b53.opened();
      await c0.store.saveJson(
          'act3',
          c0.act3
              .copyWith(
                  energy: 100, firstFight: true, flags: {'volk', 'wallFought'}, choice: 'garen', floorNow: 5, floorBest: 4)
              .toJson());
      final c = (await b52.start(c0.store as InMemoryRecordStore)).$1;
      final boss = c.enterFloor()!;
      expect(c.isLampTurn(boss.first), isTrue);
      final t = c.startLampTurn(boss.first)!;
      expect(t.boss, LampBoss.armor);
      expect(t.hints, isTrue);
      while (!t.isOver) {
        t.foeHp = 1;
        t.hp = t.heroMaxHp;
        t.act(LampCmd.strike);
      }
      final r = await c.finishLampTurn(t);
      expect(r.won, isTrue);
      expect(r.lamp, isTrue);
      expect(c.baldrinLit, isTrue);
      // 두 번째는 힌트 없음
      await c.store.saveJson('act3', c.act3.copyWith(floorNow: 5, energy: 100).toJson());
      final c2 = (await b52.start(c.store as InMemoryRecordStore)).$1;
      final t2 = c2.startLampTurn(c2.enterFloor()!.first)!;
      expect(t2.hints, isFalse);
      t2.hp = 1;
      while (!t2.isOver) {
        t2.hp = 1;
        t2.act(LampCmd.strike);
      }
      final r2 = await c2.finishLampTurn(t2);
      expect(r2.won, isFalse);
    });

    testWidgets('화면: 말풍선 · 명령 · 금색 동료 스킬', (tester) async {
      tester.view.physicalSize = const Size(1179, 2556);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      late AppController c;
      await tester.runAsync(() async {
        c = await b53.opened();
      });
      final t = lamp(LampBoss.armor, allies: [storyAlly(StoryAlly.lian), storyAlly(StoryAlly.garen)]);
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: LampTurnView(controller: c, turn: t, onFinished: () {}, stepDelay: const Duration(milliseconds: 10)))));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('lampSay')), findsOneWidget);
      expect(find.byKey(const Key('lampCmd_ally0')), findsOneWidget);
      expect(find.text('리안 스킬'), findsOneWidget);
      await tester.tap(find.byKey(const Key('lampCmd_guard')));
      await tester.pump(const Duration(seconds: 2));
      expect(t.turn, 2);
      await tester.pump(const Duration(seconds: 3));
    });
  });

  group('#438 3막 난이도', () {
    test('요새 층 · 중간 · 숨은 보스 배수 (지역 다섯)', () {
      expect(Act3Rules.floorTune, hasLength(5));
      expect(Act3Rules.midTune, hasLength(5));
      expect(Act3Rules.hiddenTune, hasLength(5));
    });
  });
}

// 묶음 112 (1.0.4): #572-2 의뢰 난도를 만들기 · 원정 · 일일 · 주간 · 작은 부탁까지 ·
// #580 게시판 호위 습격을 주인공 + 호위 동료가 직접 싸우기

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/models/act3_state.dart';
import 'package:isekai_reality/core/models/board_state.dart';
import 'package:isekai_reality/core/models/daily_record.dart';
import 'package:isekai_reality/core/models/npc_state.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/data/health/health_source.dart';
import 'package:isekai_reality/data/storage/record_store.dart';

import 'batch52_test.dart' as b52;
import 'batch53_test.dart' as b53;
import 'batch56_test.dart' as b56;
import 'batch95_test.dart' as b95;
import 'support/village_seed.dart';

DailyRecord _day(int d, {int lv = 0, int clears = 0, int field = 0, int steps = 0, int runs = 0}) => DailyRecord(
      date: DateTime(2026, 12, d),
      steps: steps,
      fieldMonstersPurified: field,
      dungeonRuns: [
        for (var i = 0; i < runs; i++) DungeonRun(cleared: i < clears),
      ],
      counters: {if (lv > 0) QuestRules.questLvKey: lv},
    );

Future<AppController> _startAt(InMemoryRecordStore s, DateTime Function() clock, {int seed = 7}) async {
  final c = AppController(
      store: s, health: FakeHealthSource(stepsByDay: const {}), clock: clock, random: math.Random(seed))
    ..mailSources = const [];
  await c.init();
  return c;
}

/// 3막 계정 + 이름 없는 동료 둘 (토리 · 보라)
Future<AppController> _withAllies(DateTime Function() clock) async {
  final c0 = await b95.act3With();
  final s = c0.act3.copyWith(allies: [
    ...c0.act3.allies,
    const AllyData(id: 'a91', race: 'elf', job: 'archer', name: '토리', level: 20, joinLevel: 1, star: 2),
    const AllyData(id: 'a92', race: 'human', job: 'warrior', name: '보라', level: 22, joinLevel: 1, star: 3),
  ]);
  await c0.store.saveJson('act3', s.toJson());
  final c1 = (await b52.start(c0.store as InMemoryRecordStore)).$1;
  return _startAt(c1.store as InMemoryRecordStore, clock);
}

/// 게시판에 호위 습격을 남겨 둔 계정
Future<AppController> _ambushAt(DateTime Function() clock, {int gold = 450}) async {
  final c = await _withAllies(clock);
  final b = c.board;
  await c.store.saveJson('board', b.copyWith(ambushGold: gold, ambushAllies: const ['a91', 'a92']).toJson());
  return _startAt(c.store as InMemoryRecordStore, clock);
}

void main() {
  setUp(() => b56.now = b52.t0);

  // ───────────── #572-2
  group('#572-2 의뢰 난도: 만들기 · 원정 · 일일 · 주간 · 작은 부탁', () {
    test('만들기(물약) · 원정 목표도 레벨 따라 · 걸음 · 거래 · 3막은 그대로', () {
      expect(QuestRules.hardTarget('brew', 1, 60), 2);
      expect(QuestRules.hardTarget('expedition', 2, 50), 4);
      expect(QuestRules.hardTarget('expedition', 2, 30), 3);
      expect(QuestRules.hardTarget('steps', 3000, 60), 3000);
      expect(QuestRules.hardTarget('shopTrade', 2, 60), 2);
      expect(QuestRules.hardTarget('act3Fight', 3, 60), 3);
      final t = BoardRules.template('expedition2', level: 50)!;
      expect(t.target, 4);
      expect(t.title, '원정 4번');
    });

    test('일일 의뢰: 받은 날 레벨로 던전 · 사냥 목표 (걸음은 그대로) · 예전 기록은 1', () {
      final lv60 = QuestRules.forDay(_day(10, lv: 60));
      expect(lv60[1].target, 2);
      expect(lv60[1].title, '던전 2번 열기');
      expect(lv60[2].target, 2);
      expect(lv60[2].title, '필드 몬스터 2마리 사냥');
      final old = QuestRules.forDay(_day(10));
      expect(old[1].target, 1);
      expect(old[1].title, '던전 1번 열기');
      expect(old[2].title, '필드 몬스터 1마리 사냥');
      expect(lv60[0].target, old[0].target, reason: '걸음은 그대로');
    });

    test('주간 의뢰: 그 주 첫 기록의 레벨로 고정', () {
      final week = [_day(7, lv: 50, clears: 3, runs: 3, field: 10), _day(8, lv: 64, clears: 6, runs: 6, field: 17)];
      final q = BoardRules.weekly(week);
      expect(q[0].target, 20000);
      expect(q[1].target, 9);
      expect(q[1].title, '던전 9번 클리어');
      expect(q[1].completed, isTrue);
      expect(q[2].target, 27);
      expect(q[2].completed, isTrue);
      final old = BoardRules.weekly([_day(7, clears: 5, runs: 5)]);
      expect(old[1].target, 5);
      expect(old[2].target, 15);
    });

    test('하루 첫 저장 때 그날 레벨을 남김 · 이미 의뢰를 마친 날(업데이트한 날)은 1', () async {
      final c = await startVillage(40, clock: () => DateTime(2026, 12, 10, 9));
      expect(QuestRules.questLvOf(c.history.last), 40);
      expect(QuestRules.forDay(c.history.last)[1].target, 2);

      // 업데이트 전부터 이미 의뢰를 마친 오늘 기록
      final c2 = await startVillage(40, clock: () => DateTime(2026, 12, 10, 9));
      final r = c2.history.last;
      await c2.store.upsert(r.copyWith(
          counters: {...r.counters}..remove(QuestRules.questLvKey), questsCompleted: 2, fieldMonstersPurified: 1));
      final c3 = await _startAt(c2.store as InMemoryRecordStore, () => DateTime(2026, 12, 10, 9, 30));
      expect(QuestRules.questLvOf(c3.history.last), 1);
      expect(c3.history.last.questsCompleted, greaterThanOrEqualTo(1));
    });

    test('작은 부탁: 받을 때 레벨로 수 · 말 · 할 일 글이 같이 · 걸음 · 가져오기는 그대로', () {
      final hart = NpcSmallRules.smallsOf(Npc.hart);
      final five = hart.firstWhere((s) => s.say.contains('다섯'));
      final s60 = NpcSmallRules.smallAt(five, 60);
      expect(s60.steps.first.need, 10);
      expect(s60.steps.first.label, '필드 몬스터 10마리 잡기');
      expect(s60.say, contains('몬스터 열만'));
      final dungeon = NpcSmallRules.smallAt(hart.firstWhere((s) => s.say.startsWith('던전')), 50);
      expect(dungeon.steps.first.need, 2);
      expect(dungeon.say, startsWith('던전 두 번'));
      final walk = hart.firstWhere((s) => s.steps.first.kind == RequestStepKind.stepsSince);
      expect(identical(NpcSmallRules.smallAt(walk, 60), walk), isTrue);
      final marta = NpcSmallRules.smallsOf(Npc.marta);
      final deliver = marta.firstWhere((s) => s.steps.first.kind == RequestStepKind.deliver);
      expect(identical(NpcSmallRules.smallAt(deliver, 60), deliver), isTrue);
      final slime = NpcSmallRules.smallAt(marta.firstWhere((s) => s.say.contains('슬라임')), 64);
      expect(slime.steps.first.need, 6);
      expect(slime.say, contains('여섯 마리만'));
      final eliel = NpcSmallRules.smallAt(NpcSmallRules.smallsOf(Npc.eliel).first, 60);
      expect(eliel.steps.first.need, 2);
      expect(eliel.say, startsWith('물약 둘만'));
      // Lv.10 이하 그대로
      expect(identical(NpcSmallRules.smallAt(five, 10), five), isTrue);
    });

    test('작은 부탁 레벨은 받을 때 저장 · 예전에 받은 부탁(레벨 없음)은 그대로', () {
      const a = ActiveRequest(index: 1, day: '2026-12-10', lv: 52);
      expect(ActiveRequest.fromJson(a.toJson())!.lv, 52);
      expect(ActiveRequest.fromJson(const {'i': 1, 'day': '2026-12-10'})!.lv, 1);
      expect(NpcSmallRules.small(Npc.hart, 2, lv: 1)!.steps.first.need, 5);
      expect(NpcSmallRules.small(Npc.hart, 2, lv: 52)!.steps.first.need, 9);
    });

    test('다 하기 어려운 목표가 없음: 던전 목표는 하루 열쇠 한도 안 · Lv.101까지 ×2', () {
      final keys = RuleConstants.maxKeysEarnedPerDay + RuleConstants.goalBonusKeys;
      for (final lv in [10, 30, 50, 64, 101]) {
        for (final t in [...BoardRules.errands, ...BoardRules.urgents, ...NpcSmallRules.boardNotes]) {
          final x = BoardRules.forLevel(t, lv);
          expect(x.target, lessThanOrEqualTo(t.target * 2), reason: '${t.id} Lv.$lv');
          if (t.counter == 'dungeonClear') expect(x.target, lessThanOrEqualTo(keys), reason: '${t.id} Lv.$lv');
        }
        expect(QuestRules.forDay(_day(10, lv: lv))[1].target, lessThanOrEqualTo(keys));
        // 원정 4번 · 물약 2번 (원정은 짧으면 몇 분 · 하루 기력 안)
        expect(BoardRules.forLevel(BoardRules.template('expedition2')!, lv).target, lessThanOrEqualTo(4));
      }
    });

    test('보고용 표: 레벨별 일일 · 주간 · 조합 의뢰 목표 수', () {
      final lines = <String>[];
      for (final lv in [10, 30, 50, 64]) {
        final d = QuestRules.forDay(_day(10, lv: lv));
        final w = BoardRules.weekly([_day(7, lv: lv)]);
        final e = [
          for (final t in BoardRules.errands)
            if (t.counter != 'steps') '${BoardRules.forLevel(t, lv).title}',
        ];
        lines.add('Lv.$lv 일일 [${d.skip(1).map((q) => q.title).join(' / ')}] '
            '주간 [${w.skip(1).map((q) => q.title).join(' / ')}] 조합 [${e.join(' / ')}] '
            '긴급 던전 ${BoardRules.forLevel(BoardRules.urgents[2], lv).target}');
      }
      // ignore: avoid_print
      print(lines.join('\n'));
    });
  });

  // ───────────── #580
  group('#580 게시판 호위 습격 → 직접 싸우기', () {
    test('호위에서 돌아오면 기본 보상 · 습격이면 게시판에 남김 (자동 싸움 없음)', () async {
      var now = DateTime(2026, 12, 10, 9);
      final c = await _withAllies(() => now);
      var ambushes = 0;
      for (var k = 0; k < 12; k++) {
        final b = c.board;
        await c.store.saveJson('board', b.copyWith(slots: [const ErrandSlot(templateId: 'escort'), ...b.slots.skip(1)]).toJson());
        final c2 = await _startAt(c.store as InMemoryRecordStore, () => now, seed: 100 + k);
        expect(await c2.acceptEscort(0, ['a91', 'a92']), isTrue);
        now = now.add(const Duration(minutes: 61));
        final gold0 = c2.player.gold;
        expect(await c2.claimErrand(0), isTrue);
        expect(c2.player.gold, greaterThan(gold0), reason: '기본 보상은 늘 그대로');
        expect(c2.lastEscortLines.any((l) => l.contains('습격')), isFalse, reason: '자동 싸움 결과 없음');
        if (c2.escortAmbush) {
          ambushes++;
          expect(c2.board.ambushAllies, ['a91', 'a92']);
          expect(c2.board.ambushGold, greaterThan(0));
          await c2.dropEscortAmbush();
        }
        now = DateTime(2026, 12, 10, 9).add(Duration(minutes: 5 * (k + 1)));
      }
      expect(ambushes, greaterThan(0), reason: "25%: 12번 중 한 번 이상");
    });

    test('이기면 금화 더 · 호위 동료 경험치 +10% · 습격은 사라짐 · 3막 지역 싸움으로 세지 않음', () async {
      final now = DateTime(2026, 12, 10, 10);
      final c = await _ambushAt(() => now);
      expect(c.escortAmbush, isTrue);
      final e = c.escortAmbushEncounter()!;
      expect(e.kind, A3Kind.escort);
      expect(e.foes, hasLength(2));
      final tier = FieldMonsterRules.tierOf(c.player.level.level);
      expect(FieldMonsterRules.tierLand(tier, null), containsAll(e.foes));
      final energy0 = c.journeyEnergy;
      final b = c.startEncounter(e)!;
      expect(b.allies.map((a) => a.name), ['토리', '보라'], reason: '호위에 간 동료와 함께');
      expect(c.journeyEnergy, energy0, reason: '여정 기력은 안 씀');
      final gold0 = c.player.gold;
      final a0 = c.act3.ally('a91')!;
      final fight0 = c.history.last.counters['act3Fight'] ?? 0;
      b53.win(b);
      final r = await c.finishAct3Fight(b);
      expect(r.won, isTrue);
      expect(c.player.gold, greaterThanOrEqualTo(gold0 + 450));
      expect(r.lines.any((l) => l.contains('수레를 지켜 냈어요')), isTrue);
      final a1 = c.act3.ally('a91')!;
      expect(a1.level * 100000 + a1.exp, greaterThan(a0.level * 100000 + a0.exp));
      expect(c.escortAmbush, isFalse);
      expect(c.history.last.counters['act3Fight'] ?? 0, fight0);
    });

    test('지면 그 몫만 없음 · 습격이 사라짐', () async {
      final now = DateTime(2026, 12, 10, 10);
      final c = await _ambushAt(() => now);
      final b = c.startEncounter(c.escortAmbushEncounter()!)!;
      final gold0 = c.player.gold;
      b53.lose(b);
      final r = await c.finishAct3Fight(b);
      expect(r.won, isFalse);
      expect(c.player.gold, gold0);
      expect(c.escortAmbush, isFalse);
    });

    test('나중에: 게시판에 남아 있다가 자정에 사라짐 · 저장 후 다시 열어도 남음', () async {
      var now = DateTime(2026, 12, 10, 22);
      final c = await _ambushAt(() => now);
      final c2 = await _startAt(c.store as InMemoryRecordStore, () => now);
      expect(c2.escortAmbush, isTrue);
      now = DateTime(2026, 12, 11, 0, 1);
      expect(c2.escortAmbush, isFalse);
      expect(c2.escortAmbushEncounter(), isNull);
    });

    test('보통 3막 싸움은 파티 동료 그대로', () async {
      final now = DateTime(2026, 12, 10, 10);
      final c = await _ambushAt(() => now);
      expect(c.fightAllies.map((a) => a.id), c.partyAllies.map((a) => a.id));
    });

    test('화면: 결과 창 「지금 싸우기 / 나중에」 · 게시판 습격 쪽지 · 자동 싸움 없음', () {
      final src = File('lib/features/village/board_screen/errands.dart').readAsStringSync();
      expect(src, contains("Key('escortFightNow')"));
      expect(src, contains("Key('escortFightLater')"));
      expect(src, contains("Key('escortAmbushNote')"));
      final board = File('lib/controller/board.dart').readAsStringSync();
      expect(board, isNot(contains('chance = (0.55')));
    });
  });

  test('버전 1.0.4', () {
    expect(File('pubspec.yaml').readAsStringSync(), matches(RegExp(r'version: 1\.0\.([4-9]|\d\d)\+')));
  });
}

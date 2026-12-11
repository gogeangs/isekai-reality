// 묶음 113 (1.0.5 · 첫 심사 제출): #581 원정 기력 (마음 다잡기) · #582 코드 정리 ·
// #583 수식어 몬스터 의뢰 목표 · #584 가공 의뢰

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/geo/geo.dart';
import 'package:isekai_reality/core/models/board_state.dart';
import 'package:isekai_reality/core/models/daily_record.dart';
import 'package:isekai_reality/core/models/pet_state.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/data/health/health_source.dart';
import 'package:isekai_reality/data/storage/record_store.dart';

import 'batch52_test.dart' as b52;
import 'batch56_test.dart' as b56;
import 'support/village_seed.dart';

const _here = GeoPoint(37.3219, 126.8309);
final _day = DateTime(2026, 12, 10, 10);

Pet _pet(String uid, PetSpecies s, String name) => Pet(uid: uid, species: s, name: name, bornAt: DateTime(2026, 11, 1));

/// Lv.40 · 각성(전사) · 펫 셋 · [calm] 이면 「마음 다잡기」를 배운 계정
InMemoryRecordStore _store({bool calm = true, int jobMp = 10}) => InMemoryRecordStore(
      profile: const PlayerProfile(name: '하루', spiritName: '불씨', spiritKind: SpiritKind.water, lastSeenLevel: 99),
      history: [DailyRecord(date: DateTime(2026, 12, 4), gains: {'exp': LevelRules.totalExpToReach(40)})],
      json: {
        'tutorial': {'step': TutorialStep.done.index},
        'gates': {'legacy': false, 'v28': true, 'seen': [for (final f in Feature.values) f.name]},
        'level97': {'v': 97},
        'level98': {'v': 98},
        'level99': {'v': 99},
        'jobs': {
          'awakened': true,
          'v31': true,
          'v57': true,
          'main': 'warrior',
          'owned': ['warrior'],
          'mp': jobMp,
          if (calm) 'books': ['bookCalmMind'],
        },
        'pets': PetState(
          pets: [_pet('p1', PetSpecies.owl, '부엉'), _pet('p2', PetSpecies.crow, '까치')],
          companion: 'p1',
          firstPet: 'p1',
          firstSpiritName: '불씨',
          farewellAt: DateTime(2026, 11, 2),
        ).toJson(),
      },
    );

Future<AppController> _open(InMemoryRecordStore s, {int steps = 0, DateTime Function()? clock}) async {
  final c = AppController(
      store: s,
      health: FakeHealthSource(stepsByDay: {DailyRecord.dayKeyOf(_day): steps}),
      clock: clock ?? () => _day,
      random: math.Random(5))
    ..mailSources = const [];
  await c.init();
  await c.handleFix(const LocationFix(point: _here));
  return c;
}

List<FieldSpawn> _near(AppController c) =>
    [...c.todaySpawns]..sort((a, b) => _here.distanceTo(a.point).compareTo(_here.distanceTo(b.point)));

void main() {
  setUp(() => b56.now = b52.t0);

  // ───────────── #581
  group('#581 마음 다잡기: 모의 전투는 아무것도 안 바꿈 · 진짜 싸움에 한 번 · 직업 MP', () {
    test('원정 창을 여러 번 열고 펫을 바꿔도 기력 · 직업 MP 그대로', () async {
      final s = _store();
      final c = await _open(s);
      expect(c.hasBook(JobSkill.bookCalmMind), isTrue);
      // 기력을 조금 비워 둠
      final spawn = _near(c).first;
      expect(await c.sendSpirit(spawn, petUid: 'p2'), ExpeditionCheck.ok);
      final mp0 = c.mp;
      final job0 = c.jobMp;
      expect(mp0, lessThan(c.mpMax));
      final other = _near(c)[1];
      for (var i = 0; i < 5; i++) {
        c.expeditionOdds(other, petUid: 'p1');
        c.expeditionOdds(other);
        c.planExpedition(other, petUid: 'p1');
      }
      expect(c.mp, mp0, reason: '원정 기력은 그대로');
      expect(c.jobMp, job0, reason: '직업 MP도 그대로');
      // 저장된 값도 그대로 (다시 열어도)
      final c2 = await _open(s);
      expect(c2.jobMp, job0);
    });

    test('원정을 보내면 쓴 만큼 줄고, 창을 다시 열어도 도로 차지 않음', () async {
      final c = await _open(_store());
      final spawn = _near(c).first;
      final plan = c.planExpedition(spawn, petUid: 'p1');
      final mp0 = c.mp;
      c.expeditionOdds(spawn, petUid: 'p1');
      expect(await c.sendSpirit(spawn, petUid: 'p1'), ExpeditionCheck.ok);
      expect(c.mp, mp0 - plan.mpCost);
      for (var i = 0; i < 6; i++) {
        c.expeditionOdds(_near(c)[1], petUid: 'p2');
      }
      expect(c.mp, mp0 - plan.mpCost);
    });

    test('진짜 싸움을 시작할 때 한 번 · 직업 MP가 참 (기력은 그대로)', () async {
      final c = await _open(_store(jobMp: 5), steps: 6000);
      final mp0 = c.mp;
      final j0 = c.jobMp;
      expect(j0, lessThan(c.jobMpMax - 10));
      final b = c.startDungeon();
      expect(b, isNotNull);
      final gain = math.max(1, (c.jobMpMax * JobRules.calmMindMp(1)).round());
      expect(c.jobMp, j0 + gain);
      expect(c.mp, mp0);
      await Future<void>.delayed(Duration.zero);
      final c2 = await _open(c.store as InMemoryRecordStore, steps: 6000);
      expect(c2.jobMp, j0 + gain, reason: '저장됨');
    });

    test('배우지 않았으면 차지 않음 · 허수아비 연습도 차지 않음', () async {
      final c = await _open(_store(calm: false, jobMp: 5), steps: 6000);
      final j0 = c.jobMp;
      expect(j0, lessThan(c.jobMpMax));
      expect(c.startDungeon(), isNotNull);
      expect(c.jobMp, j0);
      final t = await _open(_store(jobMp: 5), steps: 3000);
      final t0 = t.jobMp;
      expect(t0, lessThan(t.jobMpMax));
      expect(t.startPractice(DummyKind.values.first), isNotNull);
      expect(t.jobMp, t0, reason: '연습은 HP · MP · 기력 모두 그대로');
    });

    test('_withJob 부르는 곳 — 모의 전투 표시 확인', () {
      final exp = File('lib/controller/expedition.dart').readAsStringSync();
      expect(exp, contains('_withJob(sim: true,'));
      final tr = File('lib/controller/training.dart').readAsStringSync();
      expect(tr, contains('sim: true);'));
      final jb = File('lib/controller/jobs_battle.dart').readAsStringSync();
      expect(jb, isNot(contains('_vitals = _vitals.copyWith(mp:')), reason: '전투 만들기는 원정 기력을 바꾸지 않음');
    });
  });

  // ───────────── #582
  test('#582 주석 +5% · 등불 자동 전투 값 지움', () {
    expect(File('lib/core/rules/act3_rules.dart').readAsStringSync(), isNot(contains('+7%')));
    expect(File('lib/controller/act3_fights.dart').readAsStringSync(), isNot(contains('+7%')));
    expect(File('lib/controller/act5.dart').readAsStringSync(), isNot(contains('+7%')));
    expect(File('lib/controller/act4.dart').readAsStringSync(), isNot(contains('+7%')));
    expect(Act3Rules.stepPower, 1.05);
    for (final dir in ['lib', 'test']) {
      for (final f in Directory(dir).listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
        if (f.path.endsWith('batch113_test.dart')) continue;
        expect(f.readAsStringSync(), isNot(contains('BaldrinRules.lampHp')), reason: f.path);
      }
    }
    // 등불 보스는 다섯 모두 턴제
    for (final m in [MonsterId.ashArmor, MonsterId.ashCart, MonsterId.ashElder, MonsterId.ashCaptain, MonsterId.orben]) {
      expect(LampTurnRules.of(m), isNotNull, reason: m.name);
    }
  });

  // ───────────── #583
  test('#583 수식어 붙은 몬스터: Lv.49 까지 2 · Lv.50 부터 3 · 그 위 그대로 · 제목도', () {
    final t = BoardRules.template('modded2')!;
    expect(BoardRules.forLevel(t, 10).target, 2);
    expect(BoardRules.forLevel(t, 49).target, 2);
    expect(BoardRules.forLevel(t, 50).target, 3);
    expect(BoardRules.forLevel(t, 64).target, 3);
    expect(BoardRules.forLevel(t, 101).target, 3);
    expect(BoardRules.forLevel(t, 50).title, '수식어 붙은 몬스터 3마리 사냥');
  });

  // ───────────── #584
  group('#584 가공 의뢰', () {
    test('도르군 · 엘리엘 쪽지 · 기본 3번 · 난도 식 · 물약 쪽지와 같은 보상', () {
      final smithy = NpcSmallRules.notesOf('dorgun').firstWhere((t) => t.counter == QuestRules.smithyProcKey);
      final shop = NpcSmallRules.notesOf('eliel').firstWhere((t) => t.counter == QuestRules.workshopProcKey);
      final brew = NpcSmallRules.notesOf('eliel').firstWhere((t) => t.counter == 'brew');
      for (final t in [smithy, shop]) {
        expect(t.target, 3);
        expect(t.exp, brew.exp);
        expect(t.gold, brew.gold);
        expect(BoardRules.forLevel(t, 30).target, 4);
        expect(BoardRules.forLevel(t, 50).target, 5);
        expect(BoardRules.forLevel(t, 64).target, 6);
      }
      expect(smithy.title, '대장간에서 가공 3번');
      expect(BoardRules.forLevel(shop, 64).title, '공방에서 가공 6번');
      // 일일 · 주간에는 없음
      expect(QuestRules.forDay(DailyRecord(date: DateTime(2026, 12, 10))).map((q) => q.title).join(), isNot(contains('가공')));
      expect(BoardRules.weekly(const []).map((q) => q.title).join(), isNot(contains('가공')));
    });

    test('다 된 것을 받은 때 한 번 셈 (맡길 때는 안 셈) · 바로 완료도', () async {
      var now = DateTime(2026, 12, 10, 9);
      final c = await startVillage(30, clock: () => now, gains: {'gold': 5000});
      await c.admitBagForTest({'ironShard': 12, 'herb': 10, 'labyrinthStone': 4});
      int n(String k) => c.history.last.counters[k] ?? 0;
      final ingot = ProcessRules.all.firstWhere((r) => r.id == 'ingot');
      final extract = ProcessRules.all.firstWhere((r) => r.id == 'extract');
      expect(await c.process(ingot), isTrue);
      expect(n(QuestRules.smithyProcKey), 0, reason: '맡길 때는 안 셈');
      now = now.add(const Duration(minutes: 6));
      expect(await c.collectProcess(true), isNotNull);
      expect(n(QuestRules.smithyProcKey), 1);
      expect(await c.process(extract), isTrue);
      now = now.add(const Duration(minutes: 6));
      expect(await c.collectProcess(false), isNotNull);
      expect(n(QuestRules.workshopProcKey), 1);
      expect(n(QuestRules.smithyProcKey), 1);
      // 바로 완료 (30분 넘는 룬석)
      final rune = ProcessRules.all.firstWhere((r) => r.id == 'runeStone');
      await c.gainRawForTest({'manaStone': 5});
      expect(await c.process(rune), isTrue);
      expect(await c.rushProcess(true), isTrue);
      expect(n(QuestRules.smithyProcKey), 1, reason: '바로 완료를 누른 때가 아니라');
      expect(await c.collectProcess(true), isNotNull);
      expect(n(QuestRules.smithyProcKey), 2, reason: '받은 때');
    });

    test('받은 뒤부터 셈 · 받을 때 레벨로 목표 고정', () async {
      final now = DateTime(2026, 12, 10, 9);
      final c = await startVillage(30, clock: () => now, gains: {'gold': 5000});
      await c.store.saveJson('board', c.board.copyWith(slots: [const ErrandSlot(templateId: 'npc_dorgun_2'), ...c.board.slots.skip(1)]).toJson());
      final c2 = AppController(store: c.store, health: FakeHealthSource(stepsByDay: const {}), clock: () => now)
        ..mailSources = const [];
      await c2.init();
      final t = c2.errandAt(0)!;
      expect(t.id, 'npc_dorgun_2');
      expect(t.target, 4);
      expect(t.title, '대장간에서 가공 4번');
      await c2.acceptErrand(0);
      expect(c2.board.slots[0].level, 30);
      expect(c2.errandProgress(0), 0);
    });
  });

  test('버전 1.0.5 이후', () {
    expect(File('pubspec.yaml').readAsStringSync(), contains(RegExp(r'version: 1\.0\.([5-9]|\d\d)\+')));
  });
}

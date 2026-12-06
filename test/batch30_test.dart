import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/models/daily_record.dart';
import 'package:isekai_reality/core/models/job_state.dart';
import 'package:isekai_reality/core/models/pet_state.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/data/health/health_source.dart';
import 'package:isekai_reality/data/storage/record_store.dart';

void main() {
  final t0 = DateTime(2026, 11, 15, 10);

  Future<AppController> start(InMemoryRecordStore store,
      {int steps = 0, int night = 0}) async {
    final c = AppController(
      store: store,
      health: FakeHealthSource(
          stepsByDay: {if (steps > 0) '2026-11-15': steps},
          stepsAfter8pmByDay: {if (night > 0) '2026-11-01': night}),
      clock: () => t0,
    )..mailSources = const [];
    await c.init();
    return c;
  }

  final born = DateTime(2026, 11, 1);
  final pets = PetState(
    farewellAt: born,
    firstSpiritName: '불씨',
    firstSpiritKind: 'fire',
    pets: [Pet(uid: 'pet1', species: PetSpecies.owl, name: '부엉', bornAt: born)],
    companion: 'pet1',
    firstPet: 'pet1',
    nextId: 2,
  );

  InMemoryRecordStore account(int level,
          {Map<String, double> big = const {},
          JobState? jobs,
          int steps = 0,
          int night = 0}) =>
      InMemoryRecordStore(
        profile: const PlayerProfile(name: '하루', lastSeenLevel: 99),
        history: [
          DailyRecord(date: DateTime(2026, 11, 1), stepsAfter8pm: night),
          DailyRecord(
            date: DateTime(2026, 11, 14),
            gains: {'exp': LevelRules.totalExpToReach(level)},
          ),
          if (steps > 0)
            DailyRecord(date: DateTime(2026, 11, 15), steps: steps),
        ],
        json: {
          'tutorial': {'step': TutorialStep.done.index},
          'pets': pets.toJson(),
          'mastery': {'big': big},
          if (jobs != null) 'jobs': jobs.toJson(),
        },
      );

  group('직업 규칙', () {
    test('MP·슬롯·비용', () {
      expect(JobRules.maxMp(10), 50);
      expect(JobRules.maxMp(25), 80);
      expect(JobRules.maxMp(40), 110);
      // 묶음 77 #357: 보조 직업은 Lv.20에 한 칸 (묶음 79: subSlots 는 지워 JobPairRules.subJobLevel 로)
      expect(JobPairRules.subJobLevel, 20);
      expect(JobRules.skillCost(JobSkill.rush), 20);
      expect(JobRules.skillCost(JobSkill.rush, sub: true), 30);
      expect(JobRules.skillCost(JobSkill.focusForge, sub: true), 45);
      expect(JobRules.skillCost(JobSkill.runeCarve, sub: true), 60);
      expect(JobRules.skillCost(JobSkill.focusForge, half: true), 15);
    });

    test('마나 물약 레시피는 다른 물약과 겹치지 않음', () {
      final seen = <String>{};
      for (final p in AlchemyRules.all) {
        final k = (p.counts.entries.map((e) => '${e.key.name}${e.value}').toList()
              ..sort())
            .join('+');
        expect(seen.add(k), isTrue, reason: p.name);
      }
      expect(AlchemyRules.info(PotionId.jobManaSmall).shopItem,
          ShopItem.jobManaSmall);
      expect(TownRules.info(ShopItem.jobManaSmall).name, '작은 마나 물약');
      expect(TownRules.info(ShopItem.jobMana).name, '마나 물약');
      expect(TownRules.info(ShopItem.manaSmall).name, '작은 기력 물약');
    });
  });

  group('Lv.15 직업 각성', () {
    test('Lv.14: 직업·MP·길드·마나 물약 없음', () async {
      final c = await start(account(14, big: {'smith': 50}));
      expect(c.jobAwakenPending, isFalse);
      expect(c.jobsOpen, isFalse);
      expect(c.jobSkills, isEmpty);
      expect(c.shopItems.any((i) => i.item == ShopItem.jobManaSmall), isFalse);
      expect(c.knownRecipes.contains(PotionId.jobManaSmall), isFalse);
      expect(c.mainJobLabel, isNull);
    });

    // 묶음 77 #345: 조건이 저녁 걸음 50만 보로
    test('숨은 직업: 저녁 걸음 → 밤의 산책자', () async {
      final c = await start(account(15, night: JobRules.nightWalkerSteps), night: JobRules.nightWalkerSteps);
      expect(c.unlockedJobs, contains(JobId.nightWalker));
    });

    test('스킬: MP 깎임, 보조 1.5배, 모자라면 notEnoughMp, 써 둔 상태는 다시 열어도 유지',
        () async {
      final store = account(15, big: {'combat': 50, 'harvest': 50});
      final c = await start(store);
      await c.awakenJob(JobId.herbalist, subs: [JobId.warrior]);
      final max = c.jobMpMax;
      // 묶음 31: 처음엔 ①만. 포인트로 풍요의 손길을 배운다
      expect(c.skillsAt(const [SkillPlace.harvest]), isEmpty);
      expect(await c.raiseSkill(JobSkill.bountyTouch), isTrue);
      expect(c.skillsAt(const [SkillPlace.harvest]).single.$1,
          JobSkill.bountyTouch);
      expect(await c.useJobSkill(JobSkill.bountyTouch), SkillUse.ok);
      expect(c.jobMp, max - 20);
      expect(c.skillPending(JobSkill.bountyTouch), isTrue);
      expect(await c.useJobSkill(JobSkill.bountyTouch), SkillUse.already);
      expect(c.skillCost(JobSkill.rush, sub: true), 30);
      expect(await c.payBattleSkill(JobSkill.rush), isTrue);
      expect(c.jobMp, max - 50);
      final again = await start(store);
      expect(again.skillPending(JobSkill.bountyTouch), isTrue);
      expect(again.jobMp, max - 50);
      while (again.jobMp >= 30) {
        await again.payBattleSkill(JobSkill.rush);
      }
    });

    test('걸음 1,000보마다 MP 10%, 레벨업 가득', () async {
      final store = account(15, big: {'combat': 50});
      final c = await start(store);
      await c.awakenJob(JobId.warrior);
      while (c.jobMp >= 20) {
        await c.payBattleSkill(JobSkill.rush);
      }
      final low = c.jobMp;
      final walked = await start(account(15,
          big: {'combat': 50},
          steps: 3000,
          jobs: c.jobState.copyWith(stepsDay: '2026-11-15', stepsCounted: 0)),
          steps: 3000);
      await walked.refreshVitals();
      expect(walked.jobMp, low + (walked.jobMpMax * 0.3).round());
      await walked.levelUpHeal();
      expect(walked.jobMp, walked.jobMpMax);
    });

    test('전투 스킬: 돌진·급소 사격·치유의 빛·철벽', () {
      final b = Battle.forPlayer(
        level: 15,
        stats: Stats.all(10),
        floors: const [
          Foe(monster: MonsterId.slime, maxHp: 100000, attack: 1),
        ],
        startHp: 100,
      );
      expect(b.useJobSkill(JobSkill.rush), isTrue);
      expect(b.lastDealt, greaterThan(0));
      expect(b.useJobSkill(JobSkill.vitalStrike), isTrue);
      expect(b.lastCrit, isTrue);
      expect(b.useJobSkill(JobSkill.healingLight), isTrue);
      expect(b.playerHp, greaterThan(100));
      expect(b.useJobSkill(JobSkill.ironWall), isTrue);
      expect(b.useJobSkill(JobSkill.ironWall), isFalse);
      expect(b.useJobSkill(JobSkill.focusForge), isFalse);
    });
  });
}

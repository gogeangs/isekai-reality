// 묶음 102: #530 숨긴 기능 · AR 렌즈 지우기 · #531 에르바르드 연대기 · #532 배경음악 · #533 화로 · #534 노점

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/models/act5_state.dart';
import 'package:isekai_reality/core/models/chronicle_state.dart';
import 'package:isekai_reality/core/models/daily_record.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/data/sound/bgm.dart';
import 'package:isekai_reality/data/sound/sfx.dart';
import 'package:isekai_reality/data/storage/record_store.dart';

import 'batch52_test.dart' as b52;
import 'batch56_test.dart' as b56;
import 'batch60_test.dart' as t60;
import 'support/fake_arca.dart';

/// 5막 첫 편을 끝낸 계정 (연대기 기록 [chron] · 열린 편 [open])
Future<AppController> chronAccount({ChronicleState? chron, Set<int>? open}) async {
  final (c0, _) = await t60.act5(
      login: false,
      state: const Act5State(
          opened: true,
          chapter: 3,
          seen: {'e1a', 'e1b', 'e1c', 'e2a', 'e2b', 'e3a', 'e3b'},
          ticketAt: -40000,
          pioneered: true,
          done: true));
  final s = c0.store as InMemoryRecordStore;
  // 앞 계정이 이미 1편을 열어 둔 기록을 덮어씀
  await s.saveJson('chron', (chron ?? const ChronicleState()).toJson());
  await s.saveSide('chronOpen', (open ?? ChronicleRules.defaultOpen).join(','));
  return (await b56.start(store: s, login: false, arca: FakeArca())).$1;
}

/// 걸음을 넉넉히 걸은 것으로 (장을 연 때를 한참 앞으로)
Future<AppController> walked(AppController c) async {
  final s = c.store as InMemoryRecordStore;
  await s.saveJson('chron', c.chronicle.copyWith(chapterSteps: -200000).toJson());
  return (await b56.start(store: s, login: false, arca: FakeArca())).$1;
}

Future<void> seeChron(AppController c) async {
  for (var i = 0; i < 4; i++) {
    final s = c.pendingChronScene;
    if (s == null) return;
    await c.markChronScene(s);
  }
}

Future<void> winAll(AppController c, ChronFight f) async {
  for (var i = 0; i < f.slots; i++) {
    final b = c.startChronFight(f);
    expect(b, isNotNull, reason: '${f.key} $i');
    t60.win(b!);
    await c.finishChronFight(b);
  }
}

void main() {
  setUp(() => b56.now = b52.t0);

  group('#530 숨긴 기능 · AR 렌즈 지우기', () {
    test('직업 · 숨은 직업 5 · 짝 · 숙련 · 스킬', () {
      final names = JobId.values.map((j) => j.name).toSet();
      for (final gone in JobPairRules.removedJobs) {
        expect(names, isNot(contains(gone)), reason: gone);
      }
      expect(JobPairRules.hidden.map((j) => j.name),
          ['adventurer', 'nightWalker', 'gateHeir', 'ashHunter', 'allCrafter']);
      expect(JobPairRules.all.length, 16);
      for (final p in JobPairRules.removedPairs) {
        expect(JobPairRules.specials.any((x) => x.id == p), isFalse, reason: p);
      }
      expect(Mastery.values.map((m) => m.name), isNot(contains('appraise')));
      for (final s in ['galeSlash', 'pathFind', 'farSight', 'windWalk', 'weakStab', 'trueEye', 'wideView', 'memoryRead',
        'polish', 'gemShard', 'relicLight', 'excavate', 'blessedStrike', 'blessedSteps', 'bundleSwing', 'longRoad',
        'sageStrike', 'dazzleLens']) {
        expect(JobRules.parseSkill(s), isNull, reason: s);
      }
      expect(TitleRules.parse('appraiseMaster'), isNull);
      expect(TitleRules.parse('pairSage'), isNull);
      expect(Feature.values.map((f) => f.name), isNot(contains('lens')));
      expect(TownRules.items.any((i) => i.item.name == 'raceLens'), isFalse);
    });

    test('파일 · 그림 · 패키지 · 권한', () {
      expect(Directory('lib/features/lens').existsSync(), isFalse);
      expect(File('lib/core/rules/lens_rules.dart').existsSync(), isFalse);
      for (final f in ['hero_explorer_male', 'hero_pilgrim_female', 'hero_archaeologist_attack_male', 'hero_victory_appraiser_male',
        'job_appraiser', 'filter_elf', 'skill_trueEye', 'title_pair_sage', 'mastery_appraise']) {
        expect(File('assets/images/$f.webp').existsSync(), isFalse, reason: f);
      }
      // 빛나는 씨앗 · 옛 안개 돋보기 그림은 다른 곳에서 써서 남김
      expect(File('assets/images/icon_lens.webp').existsSync(), isTrue);
      final pub = File('pubspec.yaml').readAsStringSync();
      for (final p in ['camera:', 'google_mlkit_face_detection', 'gal:']) {
        expect(pub, isNot(contains(p)), reason: p);
      }
      expect(pub, contains('share_plus'));
      // #538: 문의 사진 첨부(image_picker) 때문에 설명은 남김 — 문구는 마법 돋보기가 아니라 문의용
      final ios = File('tool/prepare_ios.py').readAsStringSync();
      expect(ios, contains('NSCameraUsageDescription'));
      expect(ios, isNot(contains('마법 돋보기')));
      expect(File('tool/prepare_android.py').readAsStringSync(), isNot(contains('permission.CAMERA')));
      final privacy = File('assets/legal/privacy.txt').readAsStringSync();
      expect(privacy, isNot(contains('마법 돋보기')));
      expect(privacy, isNot(contains('카메라')));
    });

    test('감정사였던 시험 계정: 각성 전으로 · 쓴 포인트 돌려줌 · 렌즈는 금화 · 감정 숙련 없앰 · 다시 켜도 그대로', () async {
      final s = b52.account(level: 30);
      await s.saveJson('jobs', {
        'awakened': true,
        'main': 'appraiser',
        'subs': ['warrior'],
        'owned': ['appraiser', 'warrior', 'explorer'],
        'learned': {'trueEye': 3, 'weakStab': 2, 'rush': 2},
        'drill': {'appraiser': 4},
        'loadout': ['job:weakStab', 'job:rush'],
        'pairs': ['sage', 'paladin'],
        'v57': true,
        'v31': true,
      });
      await s.saveJson('mastery', {'big': {'appraise': 500.0, 'combat': 10.0}});
      await s.saveJson('lens', {'album': [{'id': 'p1', 'races': ['elf']}]});
      final day = DateTime(b52.t0.year, b52.t0.month, b52.t0.day - 2);
      await s.upsert(DailyRecord(date: day, shopPurchases: const ['raceLens', 'raceLens', 'raceLens'],
          itemsUsed: const ['raceLens']));
      final (c, _) = await b52.start(s);
      expect(c.jobState.awakened, isFalse);
      expect(c.mainJob, isNull);
      expect(c.jobState.subs, isEmpty);
      expect(c.jobState.owned, isNot(contains('appraiser')));
      expect(c.jobState.owned, isNot(contains('explorer')));
      expect(c.jobState.drill, isEmpty);
      expect(c.jobState.learned, isEmpty);
      expect(c.jobState.loadout, isEmpty);
      expect(c.jobState.pairs, ['paladin']);
      expect(c.skillPointsSpentAll, 0, reason: '쓴 포인트를 모두 돌려받음');
      expect(c.masteryOf(Mastery.combat), greaterThan(0));
      expect((await s.loadJson('mastery'))!['big'], isNot(contains('appraise')));
      expect(await s.loadJson('lens'), isEmpty);
      final today = c.player.today!;
      expect(today.gains['gold'], greaterThanOrEqualTo(2 * TownRules.removedRaceLensPrice), reason: '남은 렌즈 2개 값');
      expect(TownRules.bagCountByName(c.history, 'raceLens'), 0);
      final gold = c.player.gold;
      // 다시 켜도 또 주지 않음
      final (c2, _) = await b52.start(s);
      expect(c2.player.gold, gold);
      expect(c2.jobState.awakened, isFalse);
    });

    test('보조만 지운 직업이면 보조만 빼고 각성은 그대로', () async {
      final s = b52.account(level: 30);
      await s.saveJson('jobs', {
        'awakened': true,
        'main': 'warrior',
        'subs': ['pilgrim'],
        'owned': ['warrior', 'pilgrim'],
        'learned': {'rush': 2, 'blessedStrike': 2},
        'drill': {'warrior': 1, 'pilgrim': 2},
        'v57': true,
        'v31': true,
      });
      final (c, _) = await b52.start(s);
      expect(c.jobState.awakened, isTrue);
      expect(c.mainJob, JobId.warrior);
      expect(c.jobState.subs, isEmpty);
      expect(c.jobState.learned.keys, ['rush']);
      expect(c.jobState.drill, {'warrior': 1});
    });
  });

  group('#534 3막 노점', () {
    test('기력 물약 없이 4칸', () {
      final all = [...BaldrinRules.stall, ...BaldrinRules.stallMore];
      expect(all, [ShopItem.healSmall, ShopItem.herb, ShopItem.heal, ShopItem.purifyIncense]);
      expect(all, isNot(contains(ShopItem.mana)));
      expect(all, isNot(contains(ShopItem.manaSmall)));
    });
  });

  group('#532 배경음악', () {
    setUp(() => Bgm.instance.resetForTest());

    test('탭 바탕 · 쌓인 화면 · 보스 유지', () {
      final bgm = Bgm.instance;
      var tab = BgmTrack.field;
      bgm.setBase(() => tab);
      expect(bgm.wanted, BgmTrack.field);
      tab = BgmTrack.town;
      expect(bgm.wanted, BgmTrack.town);
      final raid = Object(), battle = Object(), story = Object();
      bgm.push(raid, BgmTrack.boss);
      expect(bgm.wanted, BgmTrack.boss);
      expect(bgm.topExcept(battle), BgmTrack.boss);
      bgm.push(story, BgmTrack.story);
      expect(bgm.wanted, BgmTrack.story);
      bgm.pop(story);
      bgm.pop(raid);
      expect(bgm.wanted, BgmTrack.town);
      expect(BgmTrack.values.map((t) => t.file).toSet().length, 6);
      for (final t in BgmTrack.values) {
        expect(File('assets/${t.file}').existsSync(), isTrue, reason: t.file);
      }
    });

    test('설정: 처음 켬 · 60% · 효과음 크기 · 저장', () async {
      final (c, _) = await b52.start(b52.account(level: 10));
      expect(c.bgmOn, isTrue);
      expect(c.bgmVolume, 0.6);
      expect(c.sfxVolume, 1.0);
      await c.setBgm(false);
      await c.setBgmVolume(0.3);
      await c.setSfxVolume(0.5);
      expect(Bgm.instance.enabled, isFalse);
      expect(Bgm.instance.volume, 0.3);
      expect(Sfx.master, 0.5);
      final (c2, _) = await b52.start(c.store as InMemoryRecordStore);
      expect(c2.bgmOn, isFalse);
      expect(c2.bgmVolume, closeTo(0.3, 1e-9));
      expect(c2.sfxVolume, closeTo(0.5, 1e-9));
      await c2.setBgm(true);
      await c2.setSfxVolume(1);
    });

    test('출처 표기', () {
      expect(File('assets/legal/credits.txt').readAsStringSync(), contains(Bgm.credit));
      expect(File('pubspec.yaml').readAsStringSync(), contains('assets/bgm/'));
    });
  });

  group('#531 에르바르드 연대기', () {
    test('표: 편 · 장 · 걸음 · 걸리는 날 (하루 3,500보)', () {
      for (final p in ChronicleRules.parts) {
        expect(p.chapters.length, 3);
        expect(ChronicleRules.partSteps(p.n), 35000);
        final days = (ChronicleRules.partSteps(p.n) / ChronicleRules.typicalDaySteps).ceil();
        expect(days, 10, reason: '걸음만 10일 · 부탁 · 싸움 · 가공을 더하면 약 2주');
      }
      expect(ChronicleRules.c11.gives.map((g) => g.count), [3, 2, 5]);
      expect(ChronicleRules.c12.fights.single.foes, [MonsterId.blackGuard, MonsterId.blackGuard, MonsterId.blackCaptain]);
      expect(ChronicleRules.c22.fights.length, 3);
      expect(ChronicleRules.c33.gives.single.material, MaterialId.darkIronIngot);
    });

    test('1편: 첫 편 뒤 바로 → 장면 → 걷기 · 부탁 → 끝 장면 → 2장 … 3장 끝 종소리 → 칭호 · 인장 · 금화', () async {
      var c = await chronAccount();
      expect(c.chronPart, 1);
      expect(c.pendingChronScene, ChronicleRules.c11.opening);
      await seeChron(c);
      expect(c.chronGoal, ChronicleRules.c11.goal);
      expect(c.chronGoalMet, isFalse);
      // 부탁
      await c.admitBagForTest({'hardWood': 3, 'herbExtract': 2, 'slimeJelly': 3, 'fireJelly': 2});
      for (final g in ChronicleRules.c11.gives) {
        expect(await c.chronGive(g), ChronGiveResult.ok, reason: g.key);
      }
      expect(c.player.materialExact(MaterialId.hardWood), 0);
      expect(c.player.materialExact(MaterialId.slimeJelly) + c.player.materialExact(MaterialId.fireJelly), 0);
      expect(c.chronGoalMet, isFalse, reason: '걸음이 모자람');
      c = await walked(c);
      expect(c.chronStepProgress, 1);
      expect(c.chronGoalMet, isTrue);
      expect(c.pendingChronScene, ChronicleRules.c11.ending);
      await seeChron(c);
      expect(c.chronicle.chapter, 2);
      // 2장 다리 검문소 세 자리
      expect(c.pendingChronScene, isNull);
      c = await walked(c);
      expect(c.chronGoalMet, isFalse);
      await winAll(c, ChronicleRules.c12.fights.single);
      expect(c.pendingChronScene, ChronicleRules.c12.ending);
      await seeChron(c);
      // 3장 철 주괴
      c = await walked(c);
      await c.admitBagForTest({'ironIngot': 3});
      expect(await c.chronGive(ChronicleRules.c13.gives.single), ChronGiveResult.ok);
      final seals = c.act4.seals, gold = c.player.gold;
      expect(c.pendingChronScene!.image, ChronicleRules.sceneBell);
      await seeChron(c);
      expect(c.chronicle.partDone(1), isTrue);
      expect(c.titlesNewestFirst, contains(TitleId.chronBell));
      expect(c.act4.seals, seals + 20);
      expect(c.player.gold, greaterThan(gold));
      // 2편은 닫혀 있음 → 업데이트 때
      expect(c.chronWaiting, isTrue);
      expect(c.chronGoal, ChronicleRules.teaser);
      expect(c.pendingChronScene, isNull);
    });

    test('운영자가 2편을 열면 이어짐 · 장부 조각 넷 · 왕성 앞 지휘관 → 「흑등의 장부」 · 읽기', () async {
      var c = await chronAccount(chron: const ChronicleState(part: 1, chapter: 3, done: [1]), open: {1, 2});
      expect(c.chronPart, 2);
      await seeChron(c);
      c = await walked(c);
      await winAll(c, ChronicleRules.c21.fights.single);
      expect(c.chronicle.pieces, 1);
      await seeChron(c);
      c = await walked(c);
      for (final f in ChronicleRules.c22.fights) {
        expect(c.chronFreePiece(f), isFalse, reason: '혼자면 싸워야');
        await winAll(c, f);
      }
      expect(c.chronicle.pieces, ChronicleRules.ledgerPieces);
      expect(c.chronGoalMet, isTrue);
      expect(c.pendingChronScene, isNull, reason: '끝 대사가 없는 장은 「다음 장으로」');
      expect(await c.chronNext(), '장부 조각 네 개가 모였어요');
      // 3장: 장면(촛불 아래 장부)부터
      expect(c.pendingChronScene!.image, ChronicleRules.sceneLedger);
      await seeChron(c);
      c = await walked(c);
      await winAll(c, ChronicleRules.c23.fights.single);
      final note = await c.chronNext();
      expect(note, contains('장부를 읽은 자'));
      expect(note, contains(ChronicleRules.nextHint));
      expect(c.chronicle.ledger, isTrue);
      expect(c.titlesNewestFirst, contains(TitleId.chronLedger));
      await c.readLedger();
      expect(c.chronicle.ledgerRead, isTrue);
    });

    test('3편: 부탁 · 흑요석 성문 · 흑철 주괴 → 브리타의 장신구(흑철 · 추가 능력 2) · 끝 줄', () async {
      var c = await chronAccount(chron: const ChronicleState(part: 2, chapter: 3, done: [1, 2], ledger: true), open: {1, 2, 3});
      expect(c.chronPart, 3);
      await seeChron(c);
      c = await walked(c);
      await c.admitBagForTest({'hardWood': 5, 'fireJelly': 5, 'tannedLeather': 2});
      for (final g in ChronicleRules.c31.gives) {
        expect(await c.chronGive(g), ChronGiveResult.ok);
      }
      await seeChron(c);
      c = await walked(c);
      await winAll(c, ChronicleRules.c32.fights.single);
      expect(await c.chronNext(), '석탄 수레를 끌고 마을로 가요');
      await seeChron(c);
      c = await walked(c);
      expect(await c.chronGive(ChronicleRules.c33.gives.single), ChronGiveResult.short);
      await c.admitBagForTest({'darkIronIngot': 1});
      expect(await c.chronGive(ChronicleRules.c33.gives.single), ChronGiveResult.ok);
      final before = c.armory.items.length;
      final note = await c.chronNext();
      expect(note, contains(ChronicleRules.endLine));
      expect(c.chronAllDone, isTrue);
      final charm = c.armory.items.skip(before).single;
      expect(charm.base, EquipBase.darkironAcc);
      expect(charm.extras.length, 2);
      expect(c.titlesNewestFirst, contains(TitleId.chronForge));
      expect(c.chronGoal, ChronicleRules.endLine);
    });

    test('편을 닫아 두면 1편도 「업데이트 때」 · 앞 편 없이는 안 열림', () async {
      final c = await chronAccount(open: {2, 3});
      expect(c.chronPart, 0);
      expect(c.chronWaiting, isTrue);
      expect(c.chronGoal, ChronicleRules.teaser);
      expect(c.pendingChronScene, isNull);
    });

    test('첫 편 3장: 공성전이 닫혀 있으면 기간 없이 야생 수비대 3번으로 끝냄', () async {
      final keep = ErbardRules.schedule;
      ErbardRules.schedule = ErbardRules.closedSchedule;
      addTearDown(() => ErbardRules.schedule = keep);
      final (c0, _) = await t60.act5(
          login: false,
          state: const Act5State(
              opened: true, chapter: 3, seen: {'e1a', 'e1b', 'e1c', 'e2a', 'e2b'}, ticketAt: -40000, ch3Siege: 5, pioneered: true));
      final c = c0;
      expect(c.siegeOpen, isFalse);
      expect(c.act5Goal, '빈 영지의 야생 수비대와 세 번 싸워요');
      final e = ErbardRules.estate('mor_mill')!;
      expect(c.erbardFightKind(e), 'wild');
      expect(c.erbardFightKind(ErbardRules.estate('royal')!), isNull);
      for (var k = 0; k < 3; k++) {
        final b = (await c.startErbardFight(e))!;
        t60.win(b);
        await c.finishErbardFight(b);
      }
      expect(c.act5.ch3Solo, 3);
      expect(c.pendingAct5Scene, ErbardRules.e3aLose);
      await t60.seeAll(c);
      expect(c.act5Done, isTrue);
      expect(c.chronPart, 1, reason: '바로 연대기 1편');
    });
  });
}

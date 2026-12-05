import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Element;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/models/highland_state.dart';
import 'package:isekai_reality/core/models/pet_state.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/data/storage/record_store.dart';
import 'package:isekai_reality/features/act3/act3_screen.dart';
import 'package:isekai_reality/features/act3/lamp_turn_view.dart';
import 'package:isekai_reality/features/battle/battle_view.dart';
import 'package:isekai_reality/features/bulssi/bulssi_mood.dart';
import 'package:isekai_reality/features/highland/highland_screen.dart';
import 'package:isekai_reality/features/highland/sky_turn_view.dart';
import 'package:isekai_reality/features/jobs/skill_screen.dart';
import 'package:isekai_reality/features/map/pet_picker.dart';
import 'package:isekai_reality/features/pets/companion_pet_panel.dart';
import 'package:isekai_reality/features/pets/pet_evolve.dart';
import 'package:isekai_reality/features/pets/pet_screen.dart';
import 'package:isekai_reality/features/status/status_screen.dart';
import 'package:isekai_reality/features/town/bag_tab.dart';
import 'package:isekai_reality/features/village/village_screen.dart';
import 'package:isekai_reality/theme/app_colors.dart';
import 'package:isekai_reality/theme/top_notice.dart';

import 'batch52_test.dart' as b52;
import 'batch53_test.dart' as b53;
import 'batch56_test.dart' as b56;
import 'batch83_test.dart' as b83;
import 'batch86_test.dart' as t86;
import 'batch92_test.dart' as t92;
import 'support/village_seed.dart';

final _root = GlobalKey();
Future<void> _loadFonts() async {
  for (final family in ['Roboto', 'FlutterTest']) {
    final korean = FontLoader(family);
    for (final f in ['NanumGothic-Regular', 'NanumGothic-Bold', 'NanumGothic-ExtraBold']) {
      korean.addFont(File('test/fonts/$f.ttf').readAsBytes().then((b) => ByteData.view(b.buffer)));
    }
    await korean.load();
  }
  final manifest = jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final family in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(family['family'] as String);
    for (final font in (family['fonts'] as List).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

Future<void> _shot(WidgetTester tester, String name) async {
  await tester.runAsync(() async {
    for (final element in find.byType(Image).evaluate()) {
      final image = element.widget as Image;
      await precacheImage(image.image, element, onError: (_, __) {});
    }
  });
  await tester.pump();
  for (var i = 0; i < 2; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump();
  }
  final boundary = tester.renderObject(find.byKey(_root)) as RenderRepaintBoundary;
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1.5);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  });
  File('build/screenshots/b92_$name.png')
    ..createSync(recursive: true)
    ..writeAsBytesSync(bytes!);
}

const _devices = [
  ('SE', Size(750, 1334), 2.0, 40.0, 0.0),
  ('큰iPhone', Size(1290, 2796), 3.0, 177.0, 102.0),
];

void _device(WidgetTester tester, (String, Size, double, double, double) d) {
  tester.view.physicalSize = d.$2;
  tester.view.devicePixelRatio = d.$3;
  tester.view.padding = FakeViewPadding(top: d.$4, bottom: d.$5);
  tester.view.viewPadding = FakeViewPadding(top: d.$4, bottom: d.$5);
  addTearDown(tester.view.reset);
}

Future<void> _settle(WidgetTester tester, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

Future<void> _page(WidgetTester tester, Widget home) async {
  await tester.pumpWidget(RepaintBoundary(
    key: _root,
    child: MaterialApp(
        key: UniqueKey(),
        debugShowCheckedModeBanner: false,
        theme: ThemeData(brightness: Brightness.dark, fontFamily: 'Roboto'),
        builder: (context, child) => TopNoticeHost(child: child!),
        home: home),
  ));
  await _settle(tester);
}



Future<void> _done(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 3));
}


Future<void> _mid(WidgetTester tester, Finder f) async {
  await tester.runAsync(() => Scrollable.ensureVisible(tester.element(f), alignment: 0.45));
  await _settle(tester, 2);
}


Future<AppController> _reload(AppController c) async => (await b52.start(c.store as InMemoryRecordStore)).$1;

/// 펫 셋 (성체 Lv.15 까마귀 · Lv.20 부엉이 · [third]) + 재료
Future<AppController> _pets({Map<String, int> mats = const {}, String? owlEvo, String? crowEvo, int crowExp = 3000}) =>
    startVillage(22, gains: mats, village: {'seen': ['intro', 'farewell', 'shelterCard']}, more: {
      'pets': PetState(
        pets: [
          Pet(uid: 'p1', species: PetSpecies.owl, name: '부엉', exp: t92.lv20, bornAt: DateTime(2026, 11, 1), evoElement: owlEvo),
          Pet(uid: 'p2', species: PetSpecies.crow, name: '까망', exp: crowExp, bornAt: DateTime(2026, 11, 3), evoElement: crowEvo),
        ],
        companion: 'p1',
        firstPet: 'p1',
        firstSpiritName: '불씨',
        farewellAt: DateTime(2026, 11, 2),
      ).toJson(),
    });

/// 진화한 펫이 함께하는 전투 무대
Widget _stage(AppController c, Pet pet) {
  final b = Battle(
    playerMaxHp: 1200,
    playerAttack: 80,
    floors: [const Foe(monster: MonsterId.goblinRaider, maxHp: 4000, attack: 30)],
    rng: math.Random(3),
    petSkill: pet.skill,
    petAdult: true,
  );
  return BulssiScope(
    mood: BulssiMood.gold,
    spiritName: '불씨',
    petSpecies: pet.species,
    petAdult: pet.adult,
    petEvo: pet.evo,
    child: Scaffold(
      backgroundColor: const Color(0xFF0B0D26),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: BattleView(
            battle: b,
            fit: true,
            onFinished: () {},
            background: BaldrinRules.dungeonBg,
            tickInterval: const Duration(hours: 1),
            playerName: c.profile.name,
            look: c.profile.look,
            vibrate: false,
          ),
        ),
      ),
    ),
  );
}

/// 아기 · 성체 · 각성 펫이 함께하는 전투 무대 (방향 보기)
Widget _faceStage(AppController c, PetSpecies s, {bool adult = false, bool awake = false}) {
  final b = Battle(
    playerMaxHp: 1200,
    playerAttack: 80,
    floors: [const Foe(monster: MonsterId.goblinRaider, maxHp: 4000, attack: 30)],
    rng: math.Random(3),
  );
  return BulssiScope(
    mood: BulssiMood.gold,
    spiritName: '불씨',
    petSpecies: s,
    petAdult: adult || awake,
    child: Scaffold(
      backgroundColor: const Color(0xFF0B0D26),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(children: [
            Text('${PetRules.info(s).name} · ${awake ? '각성' : adult ? '성체' : '아기'}',
                style: const TextStyle(color: AppColors.goldBright, fontSize: 16)),
            const SizedBox(height: 6),
            Expanded(
              child: BattleView(
                battle: b,
                fit: true,
                onFinished: () {},
                background: BaldrinRules.dungeonBg,
                tickInterval: const Duration(hours: 1),
                playerName: c.profile.name,
                look: c.profile.look,
                vibrate: false,
              ),
            ),
          ]),
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(_loadFonts);
  setUp(() => b56.now = b52.t0);

  for (final d in _devices) {
    final n = d.$1;

    testWidgets('b92 $n: 1 펫 화면 · 진화 창 · 연출', (tester) async {
      _device(tester, d);
      late AppController none;
      late AppController rich;
      late AppController poor;
      await tester.runAsync(() async {
        none = await _pets(mats: {MaterialId.gemLight.name: 2});
        rich = await _pets(mats: t92.richMats());
        poor = await _pets(mats: {MaterialId.evoStone.name: 1, MaterialId.gemLight.name: 2});
      });
      await _page(tester, PetScreen(key: UniqueKey(), controller: none));
      await _shot(tester, '${n}_01_펫_진화의돌없음');
      // 묶음 98 #503: 카드의 「Lv.20에 한 번 더 진화해요」 줄은 뺌
      await _page(tester, PetScreen(key: UniqueKey(), controller: rich));
      await _shot(tester, '${n}_02_펫_진화하기');
      await tester.tap(find.byKey(const Key('petEvolve_p1')));
      await _settle(tester, 5);
      await _shot(tester, '${n}_03_진화창_재료넉넉');
      final sheet = find.descendant(of: find.byKey(const Key('evoSheet')), matching: find.byType(Scrollable)).first;
      await tester.scrollUntilVisible(find.byKey(const Key('evoCard_dark')), 120, scrollable: sheet);
      await tester.tap(find.byKey(const Key('evoCard_dark')));
      await _settle(tester, 2);
      await tester.scrollUntilVisible(find.byKey(const Key('evoGo')), 120, scrollable: sheet);
      await _settle(tester, 2);
      await _shot(tester, '${n}_04_진화창_고름');
      await tester.tap(find.byKey(const Key('evoGo')));
      await _settle(tester, 4);
      await _shot(tester, '${n}_05_확인창');
      await _done(tester);
      await _page(tester, PetScreen(key: UniqueKey(), controller: poor));
      await tester.tap(find.byKey(const Key('petEvolve_p1')));
      await _settle(tester, 5);
      await tester.tap(find.byKey(const Key('evoCard_light')));
      await _settle(tester, 2);
      await _shot(tester, '${n}_06_진화창_재료모자람');
      await _done(tester);
      // 연출 중간 · 끝
      late Pet before;
      late Pet after;
      await tester.runAsync(() async {
        before = rich.pets.byUid('p1')!;
        await rich.evolvePet('p1', 'dark');
        after = rich.pets.byUid('p1')!;
      });
      for (final (at, name) in [(0.5, '07_연출_중간'), (1.0, '08_연출_끝')]) {
        await _page(
            tester,
            Scaffold(
                backgroundColor: const Color(0xEE050614),
                body: PetEvolveScene(key: UniqueKey(), before: before, after: after, at: at)));
        await _shot(tester, '${n}_$name');
      }
      await _page(tester, PetScreen(key: UniqueKey(), controller: rich));
      await _shot(tester, '${n}_09_진화끝_카드');
      await _done(tester);
    },
        // 묶음 99 #510 · #514: 펫 · 스킬 화면이 바뀌어 예전 캡처는 쉼 (새 화면은 batch99_shots)
        skip: true);

    testWidgets('b92 $n: 2 진화한 펫 · 빨간 점', (tester) async {
      _device(tester, d);
      late AppController c;
      late AppController dot;
      await tester.runAsync(() async {
        c = await _pets(owlEvo: 'light', crowEvo: 'dark', crowExp: t92.lv20);
        dot = await _pets(mats: t92.richMats());
      });
      await _page(
          tester,
          Scaffold(
              body: StatusScreen(
            player: c.player,
            hp: c.hp,
            mp: c.mp,
            maxHp: c.maxHp,
            mpMax: c.mpMax,
            armory: c.armory,
            requestPanel: CompanionPetPanel(controller: c),
          )));
      await _mid(tester, find.byType(CompanionPetPanel));
      await _shot(tester, '${n}_10_상태_진화한펫');
      await _page(
          tester,
          Scaffold(
              backgroundColor: AppColors.deepNight,
              body: SafeArea(
                  child: Padding(
                padding: const EdgeInsets.all(12),
                child: ExpeditionPetPicker(controller: c, pets: c.pets.pets, chosen: 'p1', onPick: (_) {}),
              ))));
      await _shot(tester, '${n}_11_원정보내기_목록');
      await _page(tester, _stage(c, c.pets.byUid('p1')!));
      await _shot(tester, '${n}_12_전투_정면_새벽부엉이');
      await _page(tester, _stage(c, c.pets.byUid('p2')!));
      await _shot(tester, '${n}_13_전투_옆모습_밤까마귀');
      await _done(tester);
      await _page(
          tester,
          Scaffold(
              body: StatusScreen(
            player: dot.player,
            hp: dot.hp,
            mp: dot.mp,
            maxHp: dot.maxHp,
            mpMax: dot.mpMax,
            armory: dot.armory,
            requestPanel: CompanionPetPanel(controller: dot),
          )));
      await _mid(tester, find.byType(CompanionPetPanel));
      await _shot(tester, '${n}_14_상태_진화빨간점');
      await _page(tester, Scaffold(body: VillageScreen(key: UniqueKey(), controller: dot)));
      await _shot(tester, '${n}_15_마을_펫쉼터_빨간점');
      await _page(tester, Scaffold(body: BagTab(key: UniqueKey(), controller: dot)));
      await _shot(tester, '${n}_16_가방_진화의돌');
      await _done(tester);
    });

    testWidgets('b92 $n: 3 진화의 돌 얻는 순간', (tester) async {
      _device(tester, d);
      // 하이랜드 수호자
      late AppController c;
      await tester.runAsync(() async {
        final b3 = SkyBoard.generate(4, 3);
        c = await b83.onIsland(
            climb: SkyClimb(
                slot: b83.slotNowAm(), seed: 4, floor: 3, wind: 2, opened: [b3.entrance, b3.goal], hero: b3.goal, shards: 3));
      });
      await _page(tester, HighlandScreen(key: UniqueKey(), controller: c, turnStep: const Duration(milliseconds: 60)));
      await tester.tap(find.byKey(const Key('skyWake')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await _settle(tester, 4);
      final t = tester.widget<SkyTurnView>(find.byType(SkyTurnView)).turn;
      t.foeHp = 1;
      await tester.tap(find.byKey(const Key('skyCmd_strike')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await _settle(tester, 12);
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
      await _settle(tester, 6);
      await _shot(tester, '${n}_17_하이랜드수호자_결과');
      await _done(tester);
      // 3막 등불 보스
      late AppController a;
      late A3Enc enc;
      await tester.runAsync(() async {
        final c0 = await b53.opened();
        await c0.store.saveJson(
            'act3',
            c0.act3
                .copyWith(
                    energy: 100, firstFight: true, flags: {'volk', 'wallFought'}, choice: 'garen', floorNow: 5, floorBest: 4)
                .toJson());
        a = await _reload(c0);
        enc = a.enterFloor()!.first;
      });
      await _page(tester, Act3BattleScreen(key: UniqueKey(), controller: a, encounter: enc));
      await _settle(tester, 4);
      final lt = tester.widget<LampTurnView>(find.byType(LampTurnView)).turn;
      for (var i = 0; i < 30 && !lt.isOver; i++) {
        lt.foeHp = 1;
        lt.hp = lt.heroMaxHp;
        await tester.tap(find.byKey(const Key('lampCmd_strike')));
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
        await _settle(tester, 6);
      }
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await _settle(tester, 10);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -500));
      await _settle(tester, 3);
      await _shot(tester, '${n}_18_등불보스_결과');
      await _done(tester);
    });

    testWidgets('b92 $n: 4 스킬 「칸에」 · 전투 방향', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async {
        c = await t86.job(40, owned: ['warrior', 'mage'], subs: ['mage'], gold: 5000);
        final skills = JobRules.info(JobId.warrior).skills;
        while (c.canRaiseSkill(skills[0])) {
          await c.raiseSkill(skills[0]);
        }
        await c.raiseSkill(skills[1]);
        await c.raiseSkill(skills[2]);
        final battle = [for (final s in skills) if (JobRules.skill(s).isBattle && c.skillLevel(s) > 0) s];
        if (battle.isNotEmpty) await c.setLoadout(0, 'job:${battle.first.name}');
      });
      await _page(tester, SkillScreen(key: UniqueKey(), controller: c));
      await tester.tap(find.byKey(const Key('skillTab_0')));
      await _settle(tester, 3);
      await _shot(tester, '${n}_19_스킬_칸에_강화_MAX_칸1');
      await tester.tap(find.byKey(const Key('skillTab_3')));
      await _settle(tester, 3);
      await _shot(tester, '${n}_20_숙련카드');
      await _done(tester);
      for (final (s, adult, awake, name) in [
        (PetSpecies.griffin, false, false, '21_아기그리핀'),
        (PetSpecies.panther, true, false, '22_성체녹턴'),
        (PetSpecies.behemoth, true, true, '23_각성고르'),
        (PetSpecies.dragon, false, false, '24_아기드래곤'),
      ]) {
        await _page(tester, _faceStage(c, s, adult: adult, awake: awake));
        await _shot(tester, '${n}_$name');
      }
      await _done(tester);
    });
  }
}

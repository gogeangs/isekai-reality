import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Element;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/models/pet_state.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/data/storage/record_store.dart';
import 'package:isekai_reality/features/alchemy/alchemy_screen.dart';
import 'package:isekai_reality/features/alchemy/convert_panel.dart';
import 'package:isekai_reality/features/battle/battle_view.dart';
import 'package:isekai_reality/features/battle/dungeon_screen.dart';
import 'package:isekai_reality/features/map/expedition_sheet.dart';
import 'package:isekai_reality/features/pets/pet_screen.dart';
import 'package:isekai_reality/features/status/status_screen.dart';
import 'package:isekai_reality/theme/ornaments.dart';
import 'package:isekai_reality/theme/top_notice.dart';
import 'package:isekai_reality/core/geo/geo.dart';
import 'package:isekai_reality/data/health/health_source.dart';
import 'package:isekai_reality/core/models/daily_record.dart';

import 'batch52_test.dart' as b52;
import 'batch56_test.dart' as b56;
import 'batch98_test.dart' as t98;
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
  File('build/screenshots/b100_$name.png')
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

Widget _opener(void Function(BuildContext) open, {Widget? behind}) => Scaffold(
    body: Builder(
        builder: (ctx) => Stack(children: [
              if (behind != null) Positioned.fill(child: behind),
              Center(child: TextButton(key: const Key('open'), onPressed: () => open(ctx), child: const Text(''))),
            ])));

Future<void> _openTap(WidgetTester tester, Widget opener) async {
  await _page(tester, opener);
  await tester.tap(find.byKey(const Key('open')));
  await _settle(tester, 5);
}

Future<void> _done(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 9));
}

Future<void> _mid(WidgetTester tester, Finder f, [double a = 0.45]) async {
  if (f.evaluate().isEmpty) return;
  await tester.runAsync(() => Scrollable.ensureVisible(tester.element(f), alignment: a));
  await _settle(tester, 2);
}

Future<void> _tapIf(WidgetTester tester, Finder f, [int settle = 4]) async {
  if (f.evaluate().isEmpty) return;
  await tester.tap(f.first, warnIfMissed: false);
  await _settle(tester, settle);
}

Widget _panel(Widget child) => Scaffold(
      body: NightBackground(
        child: SafeArea(child: SingleChildScrollView(padding: const EdgeInsets.all(12), child: child)),
      ),
    );

const _here = GeoPoint(37.3219, 126.8309);

class _Clock {
  _Clock(this.now);
  DateTime now;
  DateTime call() => now;
}

/// 펫 3마리 · Lv.50 계정 (#520)
Future<AppController> _petAccount(_Clock t) async {
  final s = InMemoryRecordStore(
    profile: const PlayerProfile(name: '하루', spiritName: '불씨', spiritKind: SpiritKind.water, lastSeenLevel: 99),
    history: [DailyRecord(date: DateTime(2026, 12, 4), gains: {'exp': LevelRules.totalExpToReach(50)})],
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
  final c = AppController(store: s, health: FakeHealthSource(stepsByDay: const {}), clock: t.call)
    ..mailSources = const [];
  await c.init();
  await c.handleFix(const LocationFix(point: _here));
  return c;
}

Widget _status(AppController c) => Scaffold(
      body: NightBackground(
        child: ListenableBuilder(
          listenable: c,
          builder: (context, _) => StatusScreen(
            player: c.player,
            hp: c.hp,
            mp: c.mp,
            maxHp: c.maxHp,
            mpMax: c.mpMax,
            armory: c.armory,
            look: c.profile.look,
            heroJob: c.heroJobArt,
            now: c.now,
            spiritAway: c.activeExpeditions.isEmpty ? null : '원정 중',
          ),
        ),
      ),
    );

/// 직업 하나: 상태 그림 · 전투 대기 · 공격 4칸 · 승리
Widget _jobSheet(String job, HeroLook look) => Scaffold(
      body: NightBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('${JobRules.info(JobId.values.byName(job)).name} · ${look == HeroLook.female ? '여' : '남'}',
                  style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Expanded(
                child: Row(children: [
                  Expanded(child: Column(children: [
                    const Text('상태 화면', style: TextStyle(color: Colors.white70)),
                    Expanded(child: Image.asset('assets/images/hero_${job}_${look.name}.webp', fit: BoxFit.contain)),
                  ])),
                  Expanded(child: Column(children: [
                    const Text('승리', style: TextStyle(color: Colors.white70)),
                    Expanded(child: Image.asset(victoryHeroAsset(look, job: job), fit: BoxFit.contain)),
                  ])),
                ]),
              ),
              const Text('전투 대기 · 공격 2 · 4 · 5칸', style: TextStyle(color: Colors.white70)),
              SizedBox(
                height: 170,
                child: Row(children: [
                  Expanded(child: HeroSprite(look: look, pose: HeroPose.idle, job: job)),
                  for (final f in [1, 3, 4]) Expanded(child: HeroSprite(look: look, pose: HeroPose.attack, job: job, frame: f)),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );

void main() {
  setUpAll(_loadFonts);
  setUp(() {
    b56.now = b52.t0;
    ConvertPanel.lastTab = 0;
  });

  for (final d in _devices) {
    final n = d.$1;

    testWidgets('b100 $n: 원정 기력 · 원정 창', (tester) async {
      _device(tester, d);
      final t = _Clock(DateTime(2026, 12, 5, 10));
      late AppController c;
      late List<FieldSpawn> sp;
      await tester.runAsync(() async {
        c = await _petAccount(t);
        sp = [...c.todaySpawns]..sort((a, b) => _here.distanceTo(a.point).compareTo(_here.distanceTo(b.point)));
      });
      await _openTap(tester, _opener((ctx) => showSpawnSheet(ctx, c, sp.first)));
      await _shot(tester, '${n}_01_원정창_주인공줄없음_가득');
      await _done(tester);
      await tester.runAsync(() async {
        await c.sendSpirit(sp.first, petUid: 'p1');
        await c.sendSpirit(sp[1], petUid: 'p2');
        t.now = t.now.add(const Duration(seconds: 30));
        await c.refreshVitals();
      });
      await _page(tester, _status(c));
      await _shot(tester, '${n}_02_상태_원정2마리_기력줄어듦');
      await _done(tester);
      await _openTap(tester, _opener((ctx) => showSpawnSheet(ctx, c, sp[2])));
      await _shot(tester, '${n}_03_원정창_세번째_지금기력');
      await _done(tester);
      await _page(tester, PetScreen(key: UniqueKey(), controller: c));
      await _shot(tester, '${n}_04_펫화면_기력같음');
      await _done(tester);
    });

    testWidgets('b100 $n: 직업 승리 그림 · 숨은 직업 그림', (tester) async {
      _device(tester, d);
      // 던전 승리: 각성한 직업 그림
      for (final (i, main, female) in [(5, 'warrior', false), (6, 'alchemist', true)]) {
        late AppController c;
        await tester.runAsync(() async {
          final c0 = await t98.awakened(main: main);
          if (female) await c0.store.saveProfile(c0.profile.copyWith(look: HeroLook.female));
          c = (await b56.start(store: c0.store as InMemoryRecordStore, login: false)).$1;
        });
        await _page(tester, DungeonScreen(key: UniqueKey(), controller: c, tickInterval: const Duration(milliseconds: 150)));
        await _settle(tester, 3);
        await _tapIf(tester, find.textContaining('던전 열기'), 4);
        if (find.byType(BattleView).evaluate().isNotEmpty) {
          final bt = tester.widget<BattleView>(find.byType(BattleView)).battle;
          for (var k = 0; k < 150 && !bt.isOver; k++) {
            bt.foeHp = 1;
            bt.playerHp = bt.playerMaxHp;
            await tester.pump(const Duration(milliseconds: 200));
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
          }
          for (var k = 0; k < 40 && find.byKey(const Key('victoryScene')).evaluate().isEmpty; k++) {
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
            await tester.pump(const Duration(milliseconds: 200));
          }
          await _settle(tester, 3);
          await _mid(tester, find.byKey(const Key('victoryScene')), 0.1);
          await _shot(tester, '${n}_0${i}_던전승리_${JobRules.info(JobId.values.byName(main)).name}_${female ? '여' : '남'}');
        }
        await _done(tester);
      }
      // 숨은 직업 8 + 감정사 승리 (직업마다 1장)
      final jobs = [for (final j in JobRules.hiddenArtJobs) j.name];
      for (final (k, j) in jobs.indexed) {
        await _page(tester, _jobSheet(j, k.isEven ? HeroLook.male : HeroLook.female));
        await _shot(tester, '${n}_${10 + k}_숨은직업_${JobRules.info(JobId.values.byName(j)).name}');
        await _done(tester);
      }
      await _page(
          tester,
          Scaffold(
              body: NightBackground(
                  child: SafeArea(
                      child: GridView.count(crossAxisCount: 4, childAspectRatio: 0.7, children: [
            for (final j in [...JobRules.combatArtJobs.map((e) => e.name)])
              for (final l in HeroLook.values)
                Column(children: [
                  Expanded(child: Image.asset(victoryHeroAsset(l, job: j), fit: BoxFit.contain)),
                  Text('${JobRules.info(JobId.values.byName(j)).name} ${l == HeroLook.female ? '여' : '남'}',
                      style: const TextStyle(color: Colors.white, fontSize: 10)),
                ]),
          ])))));
      await _shot(tester, '${n}_18_승리그림_모두');
      await _done(tester);
    });

    testWidgets('b100 $n: 변환 제단 교환 · 가공 시간 · 바로 완료', (tester) async {
      _device(tester, d);
      final t = _Clock(b52.t0);
      late AppController c;
      await tester.runAsync(() async => c = await startVillage(30,
          clock: t.call,
          gains: {
            'shadeMushroom': 6, 'springPetal': 4, 'moonMushroom': 3, 'slimeJelly': 5, 'herb': 12,
            'mithrilOre': 3, 'fireCore': 3, 'gold': 3000, 'manaStone': 5,
          }));
      Future<void> altar() async {
        await _page(tester, _panel(ConvertPanel(key: UniqueKey(), controller: c)));
        await _settle(tester, 3);
      }

      ConvertPanel.lastTab = 1;
      await altar();
      await _shot(tester, '${n}_20_교환_채집재료');
      await _tapIf(tester, find.descendant(of: find.byKey(const Key('convEx_shadeMushroom')), matching: find.byType(GestureDetector)).first);
      await _shot(tester, '${n}_21_교환_받을재료고르기');
      await _done(tester);
      // 변환 도는 중: 시간 줄 없음
      ConvertPanel.lastTab = 0;
      await tester.runAsync(() async => await c.startConvert(ConvertRules.upgrade(MaterialId.slimeJelly)!));
      await altar();
      await _shot(tester, '${n}_22_변환중_시간줄없음');
      await _tapIf(tester, find.byWidgetPredicate((w) => w.key is ValueKey<String> && '${(w.key as ValueKey).value}'.startsWith('convUp_')), 3);
      await _shot(tester, '${n}_23_변환중_흐린버튼알림');
      await _done(tester);
      // 공방 가공 (5분 · 바로 없음)
      await tester.runAsync(() async => await c.process(ProcessRules.byId('extract')!));
      await _page(tester, _panel(ProcessPanel(key: UniqueKey(), controller: c)));
      await _shot(tester, '${n}_24_공방가공_진행카드_5분');
      // 빛나는 코어 30분 → 바로
      t.now = t.now.add(const Duration(minutes: 6));
      await tester.runAsync(() async {
        await c.collectProcess(false);
        await c.process(ProcessRules.byId('glowFire')!);
      });
      await _page(tester, _panel(ProcessPanel(key: UniqueKey(), controller: c)));
      await _shot(tester, '${n}_25_공방가공_30분_바로');
      await _done(tester);
      // 대장간 미스릴 주괴 1시간 → 바로 → 서두를까 창 → 다 됨
      await tester.runAsync(() async => await c.process(ProcessRules.byId('mithrilIngot')!));
      await _page(tester, _panel(ProcessPanel(key: UniqueKey(), controller: c, smithy: true)));
      await _shot(tester, '${n}_26_대장간가공_1시간_시간표시');
      await _tapIf(tester, find.byKey(const Key('processRush_smithy')));
      await _shot(tester, '${n}_27_서두를까창');
      await _tapIf(tester, find.byKey(const Key('processRushMana')), 4);
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await _settle(tester, 3);
      await _shot(tester, '${n}_28_대장간가공_다됨_꺼내기');
      await _done(tester);
    });
  }
}

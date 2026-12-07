// ignore_for_file: invalid_use_of_visible_for_testing_member
// #547 스토어 스크린샷 후보 (손으로: flutter test tool/store_shots_test.dart → build/store/)
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Element;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/models/act3_state.dart';
import 'package:isekai_reality/core/models/armory.dart';
import 'package:isekai_reality/core/models/pet_state.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/data/health/health_source.dart';
import 'package:isekai_reality/data/storage/record_store.dart';
import 'package:isekai_reality/features/act3/act3_screen.dart';
import 'package:isekai_reality/features/status/status_screen.dart';
import 'package:isekai_reality/theme/ornaments.dart';
import 'package:isekai_reality/features/act3/ally_screens.dart';
import 'package:isekai_reality/features/battle/battle_view.dart';
import 'package:isekai_reality/features/pets/pet_screen.dart';
import 'package:isekai_reality/features/smithy/smithy_screen.dart';
import 'package:isekai_reality/features/village/tavern_screen.dart';
import 'package:isekai_reality/features/village/training_screen.dart';
import 'package:isekai_reality/features/village/village_screen.dart';
import 'package:isekai_reality/theme/top_notice.dart';

import '../test/batch52_test.dart' as b52;
import '../test/batch56_test.dart' as b56;
import '../test/batch95_test.dart' as t95;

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
    final image = await boundary.toImage(pixelRatio: 3);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  });
  File('build/store/$name.png')
    ..createSync(recursive: true)
    ..writeAsBytesSync(bytes!);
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
  await tester.pump(const Duration(seconds: 9));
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



// 스토어 크기: 아이폰 6.9" 1320×2868 (440×956 @3) · Play 휴대폰 세로 1080×2160 (360×720 @3)
const _stores = [
  ('iPhone69', Size(1320, 2868), 59.0 * 3, 34.0 * 3),
  ('Play', Size(1080, 2160), 24.0 * 3, 0.0),
];

void _store(WidgetTester tester, (String, Size, double, double) d) {
  tester.view.physicalSize = d.$2;
  tester.view.devicePixelRatio = 3;
  tester.view.padding = FakeViewPadding(top: d.$3, bottom: d.$4);
  tester.view.viewPadding = FakeViewPadding(top: d.$3, bottom: d.$4);
  addTearDown(tester.view.reset);
}

/// 화려한 장비 (미스릴 · 주황 +7) 한 벌
List<EquipItem> _flashy() {
  final bases = [EquipBase.values.firstWhere((b) => b.name == 'mithrilSword', orElse: () => EquipBase.values.first)];
  final out = <EquipItem>[];
  for (final slot in EquipSlot.values) {
    final cands = [
      for (final b in EquipBase.values)
        if (EquipmentRules.info(b).slot == slot && BagRules.craftValue(b) != null) b
    ]..sort((a, b) => BagRules.powerMult(a).compareTo(BagRules.powerMult(b)));
    final b = cands.isEmpty ? bases.first : cands.last;
    out.add(EquipItem(uid: 's${slot.index}', base: b, grade: EquipGrade.orange, enhance: 7, extras: const {'str': 3, 'agi': 2, 'luck': 2}));
  }
  return out;
}

Future<AppController> _rich() async {
  final c0 = await t95.act3With();
  final need = LevelRules.totalExpToReach(46) - c0.player.totalExp;
  await c0.gainRawForTest({'exp': need, 'gold': 48000, 'manaStone': 320, 'ironIngot': 12, 'silverIngot': 8, 'hardWood': 9, 'herb': 30});
  await c0.store.saveJson('jobs', {
    'awakened': true, 'v57': true, 'v31': true, 'pageOpen': true, 'pageIntro': true,
    'main': 'warrior', 'owned': ['warrior'],
  });
  // 펫: 다 큰 펫 셋 (경험치 넉넉 · 동행은 부엉)
  final ps = PetState.fromJson((await c0.store.loadJson('pets'))!);
  var exp = 0;
  for (var l = 1; l < 18; l++) {
    exp += PetRules.expToNext(l);
  }
  await c0.store.saveJson(
      'pets',
      ps.copyWith(pets: [for (final p in ps.pets) Pet(uid: p.uid, species: p.species, name: p.name, exp: exp, bond: 80, bornAt: p.bornAt)])
          .toJson());
  // 던전 열쇠 (오늘 걸음)
  final t = c0.history.last;
  await c0.store.upsert(t.copyWith(steps: 12000));
  final g = _flashy();
  await c0.store.saveJson('armory', Armory(items: g, equipped: {for (final i in g) i.slot: i.uid}, nextId: 99).toJson());
  final s = c0.act3;
  await c0.store.saveJson(
      'act3',
      s.copyWith(allies: [
        ...s.allies,
        AllyData(id: 'a81', race: 'elf', job: 'archer', name: '미나', level: 44, joinLevel: 21, star: 5, stats: const [17, 16, 18, 15], traits: const ['keen', 'swift']),
        AllyData(id: 'a82', race: 'dwarf', job: 'knight', name: '토리', level: 43, joinLevel: 21, star: 4, stats: const [15, 16, 12, 12]),
      ], party: ['a81', 'lian'], tickets: 3).toJson());
  return (await b52.start(c0.store as InMemoryRecordStore)).$1;
}

void main() {
  setUpAll(_loadFonts);
  setUp(() => b56.now = b52.t0);

  for (final d in _stores) {
    final n = d.$1;

    testWidgets('스토어 $n', (tester) async {
      _store(tester, d);
      late AppController c;
      await tester.runAsync(() async => c = await _rich());
      // 01 3막 지역 지도 (그림)
      await _page(tester, Act3Screen(key: UniqueKey(), controller: c));
      await _settle(tester, 4);
      await _shot(tester, '${n}_03_지역지도');
      await _done(tester);
      // 02 싸움 → 이김 (3막 필드 · 동료 둘)
      final place = Act3Rules.regions.first.places.firstWhere((p) => p.monster != null);
      await _page(
          tester,
          Act3BattleScreen(
              key: UniqueKey(),
              controller: c,
              encounter: A3Enc(kind: A3Kind.field, place: place.id, foes: [place.monster!, place.monster!], energy: 10),
              tickInterval: const Duration(milliseconds: 150)));
      for (var k = 0; k < 10; k++) {
        await tester.pump(const Duration(milliseconds: 200));
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      }
      await _shot(tester, '${n}_04_싸움');
      if (find.byType(BattleView).evaluate().isNotEmpty) {
        final bt = tester.widget<BattleView>(find.byType(BattleView)).battle;
        for (var k = 0; k < 160 && !bt.isOver; k++) {
          bt.foeHp = 1;
          bt.playerHp = bt.playerMaxHp;
          await tester.pump(const Duration(milliseconds: 200));
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
        }
        for (var k = 0; k < 40 && find.byKey(const Key('act3Reward')).evaluate().isEmpty; k++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
          await tester.pump(const Duration(milliseconds: 200));
        }
        await _settle(tester, 3);
        await _shot(tester, '${n}_05_승리');
      }
      await _done(tester);
      // 상태창
      await _page(
          tester,
          Scaffold(
            body: NightBackground(
              child: StatusScreen(
                player: c.player,
                hp: c.hp,
                mp: c.mpShown,
                maxHp: c.maxHp,
                mpMax: c.mpMax,
                armory: c.armory,
                look: c.profile.look,
                now: c.now,
                requestPanel: const SizedBox(height: 600),
              ),
            ),
          ));
      await _settle(tester, 4);
      await _shot(tester, '${n}_02_상태창');
      await _done(tester);
      await _page(tester, Scaffold(body: VillageScreen(controller: c)));
      await _settle(tester, 4);
      await _shot(tester, '${n}_06_마을');
      await _done(tester);
      await _page(tester, SmithyScreen(key: UniqueKey(), controller: c));
      await _settle(tester, 4);
      await _shot(tester, '${n}_07_대장간');
      await _done(tester);
      await _page(tester, PetScreen(key: UniqueKey(), controller: c));
      await _settle(tester, 4);
      await _shot(tester, '${n}_08_펫');
      await _done(tester);
      final a = c.act3.ally('a81')!;
      await _openTap(tester, _opener((ctx) => showDialog<void>(context: ctx, builder: (_) => RecruitResultDialog(controller: c, first: a)),
          behind: TavernScreen(controller: c, allyTab: true)));
      await tester.pump(const Duration(milliseconds: 900));
      await _shot(tester, '${n}_11_동료뽑기_전설');
      await tester.pump(const Duration(seconds: 8));
      await _done(tester);
      await _page(tester, TrainingScreen(key: UniqueKey(), controller: c, tab: 4));
      await _settle(tester, 4);
      await _shot(tester, '${n}_12_동료훈련');
      await _done(tester);
      final fresh = AppController(store: InMemoryRecordStore(), health: FakeHealthSource(granted: false), clock: () => b52.t0);
      await tester.pumpWidget(RepaintBoundary(key: _root, child: IsekaiRealityApp(controller: fresh)));
      await tester.runAsync(() => fresh.init());
      await _settle(tester, 8);
      await _shot(tester, '${n}_01_첫화면');
      await _done(tester);
    });
  }
}

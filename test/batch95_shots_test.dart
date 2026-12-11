import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Element;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/models/armory.dart';
import 'package:isekai_reality/core/models/pet_state.dart';
import 'package:isekai_reality/core/models/vitals.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/data/storage/record_store.dart';
import 'package:isekai_reality/features/act3/act3_screen.dart';
import 'package:isekai_reality/features/act3/ally_screens.dart';
import 'package:isekai_reality/features/battle/battle_view.dart';
import 'package:isekai_reality/features/battle/field_battle_screen.dart';
import 'package:isekai_reality/features/bulssi/bulssi_mood.dart';
import 'package:isekai_reality/features/highland/highland_screen.dart';
import 'package:isekai_reality/features/map/expedition_result.dart';
import 'package:isekai_reality/features/pets/companion_pet_panel.dart';
import 'package:isekai_reality/features/pets/pet_screen.dart';
import 'package:isekai_reality/features/smithy/smithy_screen.dart';
import 'package:isekai_reality/features/town/inn_screen.dart';
import 'package:isekai_reality/theme/ornaments.dart';
import 'package:isekai_reality/theme/top_notice.dart';

import 'batch52_test.dart' as b52;
import 'batch56_test.dart' as b56;
import 'batch83_test.dart' as b83;
import 'batch95_test.dart' as t95;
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
  File('build/screenshots/b95_$name.png')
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




/// 영웅 · 전설 · 일반 · 희귀가 섞인 펫 계정
Future<AppController> petMix() => startVillage(16, farewell: true, more: {
      'pets': PetState(
        pets: [
          Pet(uid: 'p1', species: PetSpecies.drake, name: '드레이크', bornAt: DateTime(2026, 11, 1), exp: 5000),
          Pet(uid: 'p2', species: PetSpecies.panther, name: '녹턴', bornAt: DateTime(2026, 11, 2), exp: 0),
          Pet(uid: 'p3', species: PetSpecies.whale, name: '고래', bornAt: DateTime(2026, 11, 3), exp: 0),
          Pet(uid: 'p4', species: PetSpecies.dragon, name: '엠버', bornAt: DateTime(2026, 11, 4), exp: 5000),
          Pet(uid: 'p5', species: PetSpecies.crow, name: '까마귀', bornAt: DateTime(2026, 11, 5), exp: 0),
          Pet(uid: 'p6', species: PetSpecies.wolf, name: '늑대', bornAt: DateTime(2026, 11, 6), exp: 0),
        ],
        companion: 'p4',
        firstPet: 'p5',
        farewellAt: DateTime(2026, 11, 2),
      ).toJson(),
    });

/// 동료(첫째)에게 장비 셋 (내구도 [durs]) · 가방에 바꿀 장비
Future<AppController> allyGear({List<int> durs = const [100, 22, 0]}) async {
  final c0 = await t95.act3With(choice: 'garen');
  final store = c0.store as InMemoryRecordStore;
  await store.saveJson(
      'armory',
      c0.armory.copyWith(items: [
        ...c0.armory.items,
        EquipItem(uid: 'aw', base: EquipBase.staff, grade: EquipGrade.green, durability: durs[0]),
        EquipItem(uid: 'ab', base: EquipBase.armor, grade: EquipGrade.blue, durability: durs[1]),
        EquipItem(uid: 'ah', base: EquipBase.cap, grade: EquipGrade.white, durability: durs[2]),
        const EquipItem(uid: 'n1', base: EquipBase.armor, grade: EquipGrade.purple, extras: {'str': 2}),
        const EquipItem(uid: 'n2', base: EquipBase.armor, grade: EquipGrade.white),
        const EquipItem(uid: 'n3', base: EquipBase.armor, grade: EquipGrade.blue),
        const EquipItem(uid: 'n4', base: EquipBase.bow, grade: EquipGrade.green),
        const EquipItem(uid: 'n5', base: EquipBase.ironSword, grade: EquipGrade.blue),
      ]).toJson());
  final c = (await b52.start(store)).$1;
  final a = c.partyAllies.first;
  for (final u in ['aw', 'ab', 'ah']) {
    await c.equipAlly(a.id, u);
  }
  return c;
}

void main() {
  setUpAll(_loadFonts);
  setUp(() => b56.now = b52.t0);

  for (final d in _devices) {
    final n = d.$1;

    testWidgets('b95 $n: 1 하이랜드 · 마르타 · 여정 기력', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async => c = await b83.onIsland(isle: Isle.thunder));
      await _page(tester, HighlandScreen(key: UniqueKey(), controller: c));
      await _shot(tester, '${n}_01_하이랜드_못깬섬');
      await _done(tester);
      for (final (lunch, name) in [(1, '02_여관_도시락받기'), (3, '03_여관_도시락3개_대사')]) {
        late AppController m;
        await tester.runAsync(() async => m = await t95.act3With(lunch: lunch));
        await _page(tester, InnScreen(key: UniqueKey(), controller: m));
        if (lunch == 3) {
          await tester.tap(find.byKey(const Key('innLunchTake')));
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
          await _settle(tester, 3);
        }
        await _shot(tester, '${n}_$name');
        await _done(tester);
      }
      for (final (choice, name) in [('marta', '04_여정기력_안내_마르타'), ('garen', '05_여정기력_안내_가렌')]) {
        late AppController m;
        await tester.runAsync(() async => m = await t95.act3With(choice: choice, lunch: 2, energy: 20));
        await _page(tester, Act3Screen(key: UniqueKey(), controller: m));
        await tester.tap(find.byKey(const Key('act3EnergyTap')));
        await _settle(tester, 4);
        await _shot(tester, '${n}_$name');
        await _done(tester);
      }
    });

    testWidgets('b95 $n: 2 가방 가득 · 팔기 / 버리기', (tester) async {
      _device(tester, d);
      late AppController c;
      late FieldSpawn spawn;
      await tester.runAsync(() async {
        c = await t95.fullVillage();
        spawn = c.todaySpawns.first;
      });
      await _page(tester, FieldBattleScreen(key: UniqueKey(), controller: c, spawn: spawn, tickInterval: const Duration(milliseconds: 100)));
      for (var i = 0; i < 80 && find.byKey(const Key('bagRest')).evaluate().isEmpty; i++) {
        if (find.byType(BattleView).evaluate().isNotEmpty) {
          final b = tester.widget<BattleView>(find.byType(BattleView)).battle;
          b.foeHp = 1;
          b.playerHp = b.playerMaxHp;
        }
        await tester.pump(const Duration(milliseconds: 300));
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      }
      await _settle(tester, 8);
      if (find.byKey(const Key('bagRest')).evaluate().isNotEmpty) await _mid(tester, find.byKey(const Key('bagRest')));
      await _shot(tester, '${n}_06_사냥결과_팔기버리기');
      if (find.byKey(const Key('bagRestDiscard')).evaluate().isNotEmpty) {
        await tester.tap(find.byKey(const Key('bagRestDiscard')));
        await _settle(tester, 2);
      }
      await _shot(tester, '${n}_07_사냥결과_한번더');
      await _done(tester);
      // 원정 결과 (넘친 것)
      late AppController e;
      late Expedition ex;
      await tester.runAsync(() async {
        final c0 = await startVillage(14, farewell: true);
        final t = vt0;
        e = await startVillage(14,
            farewell: true,
            vitals: Vitals(hp: 99999, expeditions: [
              Expedition(
                spawnId: 'r1',
                monster: MonsterId.giantRat.name,
                lat: 37.5,
                lng: 127.0,
                distanceM: 300,
                mpCost: 1,
                startedAt: t.subtract(const Duration(minutes: 30)),
                arriveAt: t.subtract(const Duration(minutes: 20)),
                returnAt: t.subtract(const Duration(minutes: 10)),
              ),
            ]),
            gains: {...t95.fullStacks(c0), 'gold': 500});
        ex = e.finishedExpeditions.first;
      });
      await _page(
          tester,
          Scaffold(
              backgroundColor: const Color(0xFF0B0D26),
              body: Center(
                  child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 22),
                      child: ExpeditionResultCard(ex: ex, spiritName: '불씨', controller: e)))));
      await _shot(tester, '${n}_08_원정결과_팔기버리기');
      await _done(tester);
      // 원정 여러 마리 · 넘김 → 자동 팔기 알림
      await _page(tester, Scaffold(body: NightBackground(child: Builder(builder: (ctx) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          showTopNotice(ctx, BagRest.soldNotice(7, 184), icon: Icons.sell_rounded);
        });
        return const SizedBox.expand();
      }))));
      await _settle(tester, 3);
      await _shot(tester, '${n}_09_원정_자동팔기_알림');
      await _done(tester);
      // 보스 (숨은 보스) 결과: 덩어리 없이 우편함 그대로
      late AppController h;
      await tester.runAsync(() async {
        h = await t95.act3With(choice: 'garen');
        await t95.fillAct3Bag(h);
      });
      await _page(tester, Act3BattleScreen(key: UniqueKey(), controller: h, encounter: h.denFight, tickInterval: const Duration(milliseconds: 200)));
      await _settle(tester, 4);
      final bt = tester.widget<BattleView>(find.byType(BattleView)).battle;
      for (var i = 0; i < 40 && !bt.isOver; i++) {
        bt.foeHp = 1;
        bt.playerHp = bt.playerMaxHp;
        await tester.pump(const Duration(milliseconds: 250));
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      }
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await _settle(tester, 12);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -500));
      await _settle(tester, 3);
      await _shot(tester, '${n}_10_보스결과_우편함');
      await _done(tester);
    });

    testWidgets('b95 $n: 3 펫 그림', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async => c = await petMix());
      await _page(
          tester,
          Scaffold(
              body: NightBackground(
                  child: SafeArea(
                      child: SingleChildScrollView(
                          // 상태 화면 안 「내 펫」 자리와 같은 폭 (양옆 약 39)
                          padding: const EdgeInsets.symmetric(horizontal: 39),
                          child: CompanionPetPanel(controller: c))))));
      await _shot(tester, '${n}_11_상태_내펫');
      await _done(tester);
      await _page(tester, PetScreen(key: UniqueKey(), controller: c, focus: 'p4'));
      await _shot(tester, '${n}_12_펫화면_엠버');
      await _done(tester);
      late FieldSpawn spawn;
      await tester.runAsync(() async => spawn = c.todaySpawns.first);
      // 전투 무대: 함께하는 펫 (엠버 성체 · 고래 아기) — 발이 땅에 닿게
      for (final (sp, adult, name) in [
        (PetSpecies.dragon, true, '13_전투무대_엠버성체'),
        (PetSpecies.whale, false, '13b_전투무대_고래아기'),
      ]) {
        await _page(
            tester,
            BulssiScope(
                mood: BulssiMood.gold,
                spiritName: '불씨',
                petSpecies: sp,
                petAdult: adult,
                child: FieldBattleScreen(
                    key: UniqueKey(), controller: c, spawn: spawn, tickInterval: const Duration(seconds: 5))));
        await _settle(tester, 4);
        await _shot(tester, '${n}_$name');
        await _done(tester);
      }
    });

    testWidgets('b95 $n: 4 동료 장비', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async => c = await allyGear());
      final a = c.partyAllies.first;
      await _page(tester, AllyDetailScreen(key: UniqueKey(), controller: c, allyId: a.id));
      await tester.scrollUntilVisible(find.byKey(const Key('allySlot_body')), 300, scrollable: find.byType(Scrollable).first);
      await _mid(tester, find.byKey(const Key('allySlot_body')));
      await _shot(tester, '${n}_14_동료상세_내구도');
      await tester.tap(find.byKey(const Key('allySlot_body')));
      await _settle(tester, 5);
      await _shot(tester, '${n}_17_동료장비고르기_비교');
      await tester.tapAt(const Offset(10, 60));
      await _settle(tester, 4);
      await tester.tap(find.byKey(const Key('allySlot_weapon')));
      await _settle(tester, 5);
      await _shot(tester, '${n}_18_동료무기고르기_잘맞아요');
      await _done(tester);
      // 망가짐 알림 (싸운 뒤)
      late AppController b;
      await tester.runAsync(() async => b = await allyGear(durs: const [100, 1, 100]));
      await _page(tester, Act3BattleScreen(key: UniqueKey(), controller: b, placeId: 'baldrin_ashplain', tickInterval: const Duration(milliseconds: 200)));
      await _settle(tester, 4);
      final bt = tester.widget<BattleView>(find.byType(BattleView)).battle;
      for (var i = 0; i < 40 && !bt.isOver; i++) {
        bt.foeHp = 1;
        bt.playerHp = bt.playerMaxHp;
        await tester.pump(const Duration(milliseconds: 250));
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      }
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      for (var i = 0; i < 20 && find.textContaining('망가졌어요').evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump(const Duration(milliseconds: 200));
      }
      await _settle(tester, 2);
      await _shot(tester, '${n}_15_동료장비_망가짐알림');
      await _done(tester);
      // 대장간 수리
      late AppController s;
      await tester.runAsync(() async => s = await allyGear());
      await _page(tester, SmithyFnScreen(key: UniqueKey(), controller: s, fn: SmithyFn.repair));
      await _settle(tester, 4);
      await tester.scrollUntilVisible(_allyGroup(), 300, scrollable: find.byType(Scrollable).last);
      await tester.runAsync(() => Scrollable.ensureVisible(tester.element(_allyGroup()), alignment: 0.1));
      await _settle(tester, 3);
      await _shot(tester, '${n}_16_대장간_동료장비수리');
      await _done(tester);
    });
  }
}

Finder _allyGroup() => find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('group_ally_')).first;

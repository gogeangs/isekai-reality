// 묶음 114 화면: 대장간 새 화면 · 납품 의뢰 · 요리 · 펫 간식 · 상점 칸 · 호위 · 펫 심부름
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Element;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/models/act3_state.dart';
import 'package:isekai_reality/data/storage/record_store.dart';
import 'package:isekai_reality/core/models/board_state.dart';
import 'package:isekai_reality/core/models/pet_state.dart';
import 'package:isekai_reality/core/models/fetch_trip.dart';
import 'package:isekai_reality/core/geo/geo.dart';
import 'package:isekai_reality/features/village/tavern_screen.dart';
import 'package:isekai_reality/features/town/shop_screen.dart';
import 'package:isekai_reality/features/harvest/harvest_sheet.dart';
import 'package:isekai_reality/features/pets/pet_screen.dart';
import 'package:isekai_reality/features/village/board_screen.dart';
import 'package:isekai_reality/features/smithy/smithy_screen.dart';
import 'package:isekai_reality/core/models/armory.dart';
import 'support/village_seed.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/features/alchemy/convert_panel.dart';
import 'package:isekai_reality/theme/top_notice.dart';

import 'batch52_test.dart' as b52;
import 'batch56_test.dart' as b56;
import 'batch95_test.dart' as t95;
import 'batch51_test.dart' as b51;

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
  File('build/screenshots/b114_$name.png')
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

/// 3막 계정 (금화 넉넉 · [edit] 로 기록 바꿈)
Future<AppController> _a3({Act3State Function(Act3State)? edit}) async {
  final c0 = await t95.act3With();
  await c0.gainRawForTest({'gold': 20000});
  final s = edit?.call(c0.act3) ?? c0.act3;
  await c0.store.saveJson('act3', s.toJson());
  return (await b52.start(c0.store as InMemoryRecordStore)).$1;
}



/// 대장간 시험 계정: Lv.30 · 장비 여러 개 · 재료 · 금화
Future<AppController> smithyAccount({int level = 30}) async {
  EquipItem it(String uid, EquipBase b, EquipGrade g,
          {int enh = 0, int dur = 100, Map<String, int> ex = const {}, Map<String, int> used = const {}}) =>
      EquipItem(uid: uid, base: b, grade: g, enhance: enh, durability: dur, extras: ex, materialsUsed: used);
  final items = [
    it('w', EquipBase.hornDagger, EquipGrade.blue, enh: 3, dur: 60, ex: {'atkP': 4, 'critP': 2}, used: {'ironShard': 4, 'ratHide': 2}),
    it('h', EquipBase.cap, EquipGrade.green, dur: 0, ex: {'hpP': 3}, used: {'ratHide': 3}),
    it('b', EquipBase.armor, EquipGrade.purple, enh: 1, ex: {'defP': 3, 'hpP': 4, 'rShield': 1}),
    it('x1', EquipBase.dagger, EquipGrade.white, used: {'ironShard': 3, 'ratHide': 1}),
    it('x2', EquipBase.gloves, EquipGrade.white, used: {'ratHide': 2, 'smallHorn': 1}),
    it('x3', EquipBase.boots, EquipGrade.green, ex: {'walkP': 4}, used: {'ratHide': 2}),
    it('x4', EquipBase.staff, EquipGrade.orange, enh: 2, ex: {'atkP': 6, 'expP': 5, 'goldP': 7}, used: {'twig': 4}),
  ];
  final a = Armory(items: items, equipped: {EquipSlot.weapon: 'w', EquipSlot.head: 'h', EquipSlot.body: 'b'}, nextId: 20);
  final c = await startVillage(level, more: {'armory': a.toJson()}, gains: {
    'gold': 9000,
    'mana_stone': 60,
    'ironShard': 12,
    'ratHide': 9,
    'smallHorn': 3,
    'ironIngot': 3,
    'tannedLeather': 1,
    'gemFire': 2,
    'gemWater': 1,
    'goldOre': 1,
    'glowFireCore': 2,
  });
  return c;
}

void main() {
  setUpAll(_loadFonts);
  setUp(() {
    b56.now = b52.t0;
    ConvertPanel.lastTab = 0;
  });

  for (final d in _devices) {
    final n = d.$1;
    testWidgets('b114 $n: 대장간 첫 화면 · 기능 화면', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async => c = await smithyAccount());
      await _page(tester, SmithyScreen(key: UniqueKey(), controller: c));
      await _shot(tester, '${n}_01_대장간_첫화면');
      for (final fn in SmithyFn.values) {
        await _page(tester, SmithyFnScreen(key: UniqueKey(), controller: c, fn: fn));
        await _shot(tester, '${n}_02_${fn.index}_${fn.label}');
      }
      // 제작 확인 창 · 속성 창 · 세공 화면 · 분해 결과
      await _page(tester, SmithyFnScreen(key: UniqueKey(), controller: c, fn: SmithyFn.craft));
      await _tapIf(tester, find.byKey(const Key('recipe_cap')));
      await _shot(tester, '${n}_03_제작_확인창');
      await _page(tester, SmithyFnScreen(key: UniqueKey(), controller: c, fn: SmithyFn.element));
      await _tapIf(tester, find.byKey(const Key('elementBtn_h')));
      await _tapIf(tester, find.byKey(const Key('pick_apply_h_fire')));
      await _shot(tester, '${n}_04_속성_입히기창');
      await _page(tester, SmithyFnScreen(key: UniqueKey(), controller: c, fn: SmithyFn.element));
      await tester.runAsync(() => c.smith('b', SmithAction.apply, to: Element.fire));
      await _settle(tester);
      await _tapIf(tester, find.byKey(const Key('elementBtn_b')));
      await _shot(tester, '${n}_05_속성_바꾸기창');
      await _page(tester, RefineScreen(key: UniqueKey(), controller: c, uid: 'b'));
      await _tapIf(tester, find.byKey(const Key('refineLock_hpP')));
      await _shot(tester, '${n}_06_세공_잠금');
      await _tapIf(tester, find.byKey(const Key('refineRoll')));
      await _shot(tester, '${n}_07_세공_확인창');
      await _page(tester, SmithyFnScreen(key: UniqueKey(), controller: c, fn: SmithyFn.salvage));
      await _tapIf(tester, find.byKey(const Key('salvageAllWhite')));
      await _tapIf(tester, find.byKey(const Key('salvageCard_x4')));
      await _shot(tester, '${n}_08_분해_고름');
      await _tapIf(tester, find.byKey(const Key('salvageGo')));
      await _shot(tester, '${n}_09_분해_확인');
      await _page(tester, Builder(builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                key: const Key('openResult'),
                onPressed: () => showSalvageResult(
                    context,
                    const SalvageResult(
                        count: 3,
                        manaStones: 3,
                        materials: {MaterialId.ironShard: 2, MaterialId.ratHide: 2, MaterialId.twig: 2},
                        bonus: {MaterialId.gemFire: 1, MaterialId.ironShard: 1})),
                child: const Text('열기'),
              ),
            ),
          )));
      await _tapIf(tester, find.byKey(const Key('openResult')));
      await _shot(tester, '${n}_10_분해_결과_덤');
      await _page(tester, BossSetScreen(key: UniqueKey(), controller: c));
      await _shot(tester, '${n}_11_보스세트');
      await _done(tester);
    });

    testWidgets('b114 $n: 납품 의뢰 · 요리 · 펫 간식 · 잡화상', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async => c = await startVillage(30, gains: {'ratHide': 3, 'gold': 2000}, more: {
            'board': BoardState(day: '2026-11-16', slots: const [
              ErrandSlot(templateId: 'deliver:poisonMushroom'),
              ErrandSlot(templateId: 'deliver:ratHide', accepted: true, level: 30),
              ErrandSlot(templateId: 'slime3'),
            ]).toJson(),
          }));
      await _page(tester, BoardScreen(key: UniqueKey(), controller: c));
      await _tapIf(tester, find.byKey(const Key('boardTab_errand')));
      await _mid(tester, find.byKey(const Key('errandNote_0')));
      await _shot(tester, '${n}_20_납품_쪽지');
      await _tapIf(tester, find.byKey(const Key('errandNote_1')));
      await _shot(tester, '${n}_21_납품_상세');
      await _done(tester);
      late AppController t;
      await tester.runAsync(() async => t = await b51.start(b51.account(
          seen: ['meet'], mats: {'boarMeat': 2, 'rabbitMeat': 3, 'springPetal': 1, 'autumnPetal': 1, 'shadeMushroom': 2})));
      await _page(tester, TavernScreen(key: UniqueKey(), controller: t));
      await _mid(tester, find.byKey(const Key('tavernDishes')));
      await _shot(tester, '${n}_22_주점_요리');
      await tester.runAsync(() => t.cookMeal(Meal.hunterStew));
      await _settle(tester);
      await _mid(tester, find.byKey(const Key('tavernDishes')));
      await _shot(tester, '${n}_23_주점_요리_먹음');
      await _page(tester, ShopScreen(key: UniqueKey(), controller: t));
      await _shot(tester, '${n}_24_잡화상_칸');
      await _done(tester);
    });

    testWidgets('b114 $n: 호위 동료 고르기 · 펫 심부름', (tester) async {
      _device(tester, d);
      late AppController a;
      await tester.runAsync(() async => a = await _a3());
      await _page(tester, Builder(builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                  key: const Key('openEscort'),
                  onPressed: () => pickEscortAllies(context, a),
                  child: const Text('열기')),
            ),
          )));
      await _tapIf(tester, find.byKey(const Key('openEscort')));
      await _shot(tester, '${n}_30_호위_고르기_전');
      final cells = find.byWidgetPredicate(
          (w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('escortAlly_'));
      if (cells.evaluate().length >= 2) {
        await _tapIf(tester, cells.at(0));
        await _tapIf(tester, cells.at(1));
      }
      await _shot(tester, '${n}_31_호위_둘_고름');
      await _done(tester);

      // 펫 심부름: 보낼 펫 고르기 · 가지러 가는 중 창
      const here = GeoPoint(37.3219, 126.8309);
      final spot = HarvestSpot(id: 'sky-chest-1', kind: HarvestKind.relic, point: GeoPoint(here.lat + 0.006, here.lng + 0.004));
      final store = b51.account();
      final raw = await tester.runAsync(() => store.loadJson('pets'));
      final ps = PetState.fromJson(raw!);
      await tester.runAsync(() => store.saveJson(
          'pets',
          PetState.fromJson({
            ...ps.toJson(),
            'pets': [
              ...ps.toJson()['pets'] as List,
              Pet(uid: 'p2', species: PetSpecies.drake, name: '불꽃', bornAt: DateTime(2026, 10, 3)).toJson(),
              Pet(uid: 'p3', species: PetSpecies.golem, name: '바위', bornAt: DateTime(2026, 10, 4)).toJson(),
            ],
            'tired': {'p3': DateTime(2026, 11, 16, 12).toIso8601String()},
          }).toJson()));
      late AppController c;
      await tester.runAsync(() async {
        c = await b51.start(store);
        await c.handleFix(const LocationFix(point: here));
      });
      await _page(tester, Builder(builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                  key: const Key('openSpot'),
                  onPressed: () => showHarvestSheet(context, c, spot),
                  child: const Text('열기')),
            ),
          )));
      await _tapIf(tester, find.byKey(const Key('openSpot')));
      await _tapIf(tester, find.byKey(const Key('fetchSend')));
      await _shot(tester, '${n}_32_심부름_펫고르기');
      await _tapIf(tester, find.byKey(const Key('fetchPet_p2')));
      await _shot(tester, '${n}_33_심부름_펫고름');
      await _done(tester);
      await tester.runAsync(() => c.store.saveJson('fetch', {
            'list': [
              FetchTrip(
                spotId: spot.id,
                petUid: 'p2',
                petName: '불꽃',
                lat: spot.point.lat,
                lng: spot.point.lng,
                startedAt: b51.t0.subtract(const Duration(minutes: 4)),
                returnAt: b51.t0.add(const Duration(minutes: 6)),
                fromLat: here.lat,
                fromLng: here.lng,
                sky: true,
              ).toJson(),
            ],
          }));
      late AppController c2;
      await tester.runAsync(() async {
        c2 = await b51.start(store);
        await c2.handleFix(const LocationFix(point: here));
      });
      await _page(tester, Builder(builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                  key: const Key('openSpot2'),
                  onPressed: () => showHarvestSheet(context, c2, spot),
                  child: const Text('열기')),
            ),
          )));
      await _tapIf(tester, find.byKey(const Key('openSpot2')));
      await _shot(tester, '${n}_34_가지러가는중');
      await _done(tester);
    });

    testWidgets('b114 $n: 펫 먹이 주기 (고기 간식 · 뿔 껌)', (tester) async {
      _device(tester, d);
      final store = b51.account();
      await tester.runAsync(() => store.saveJson('alchemy', {
            'potions': {'meatSnack': 2, 'hornGum': 1},
          }));
      late AppController c;
      await tester.runAsync(() async => c = await b51.start(store));
      await _page(tester, PetScreen(key: UniqueKey(), controller: c));
      await _mid(tester, find.byKey(const Key('petFeed_p1')));
      await _tapIf(tester, find.byKey(const Key('petFeed_p1')));
      await _shot(tester, '${n}_40_먹이주기');
      await _done(tester);
    });
  }
}

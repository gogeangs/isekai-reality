import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Element;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/models/highland_state.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/data/storage/record_store.dart';
import 'package:isekai_reality/features/act3/act3_screen.dart';
import 'package:isekai_reality/features/act3/act3_town.dart';
import 'package:isekai_reality/features/alchemy/alchemy_screen.dart';
import 'package:isekai_reality/features/battle/battle_view.dart';
import 'package:isekai_reality/features/highland/highland_screen.dart';
import 'package:isekai_reality/features/highland/sky_turn_view.dart';
import 'package:isekai_reality/features/jobs/skill_screen.dart';
import 'package:isekai_reality/features/map/map_screen.dart';
import 'package:isekai_reality/features/pets/pet_screen.dart';
import 'package:isekai_reality/features/town/sell_sheet.dart' show SellGroup;
import 'package:isekai_reality/features/town/shop_screen.dart';
import 'package:isekai_reality/theme/top_notice.dart';

import 'batch52_test.dart' as b52;
import 'batch53_test.dart' as b53;
import 'batch56_test.dart' as b56;
import 'batch83_test.dart' as b83;
import 'batch85_test.dart' show awakened;
import 'batch92_test.dart' as t92;
import 'batch93_test.dart' as t93;
import 'batch94_test.dart' as t94;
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
  File('build/screenshots/b94_$name.png')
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



void main() {
  setUpAll(_loadFonts);
  setUp(() => b56.now = b52.t0);

  for (final d in _devices) {
    final n = d.$1;

    testWidgets('b94 $n: 1 보석 길', (tester) async {
      _device(tester, d);
      // 하이랜드 수호자 (번개 섬)
      late AppController c;
      await tester.runAsync(() async {
        final b3 = SkyBoard.generate(4, 3);
        c = await b83.onIsland(
            isle: Isle.thunder,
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
      if (find.text('기록에 남겨 두기').evaluate().isNotEmpty) {
        await tester.tap(find.text('기록에 남겨 두기'));
        await _settle(tester, 6);
      }
      await tester.drag(find.byType(Scrollable).last, const Offset(0, -600));
      await _settle(tester, 4);
      await _shot(tester, '${n}_01_수호자결과_섬속성보석');
      await _done(tester);
      // 숨은 보스 결과 (독 보석)
      late AppController h;
      await tester.runAsync(() async => h = await t93.atLamp());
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
      await _shot(tester, '${n}_02_숨은보스결과_독보석');
      await _done(tester);
      // 진화 창 얻는 곳 (두꺼비: 독 · 그리핀: 번개 · 바람)
      for (final (sp, name) in [(PetSpecies.toad, '03_진화창_독'), (PetSpecies.griffin, '04_진화창_번개바람')]) {
        late AppController p;
        await tester.runAsync(() async => p = await t92.withPet(sp, mats: {MaterialId.evoStone.name: 1}));
        await _page(tester, PetScreen(key: UniqueKey(), controller: p));
        await tester.tap(find.byKey(const Key('petEvolve_p1')));
        await _settle(tester, 5);
        await _shot(tester, '${n}_$name');
        await _done(tester);
      }
    });

    testWidgets('b94 $n: 2 작업대', (tester) async {
      _device(tester, d);
      for (final (ready, name) in [(null, '05_작업대_넣을때'), (false, '06_작업대_끓는중'), (true, '07_작업대_다끓음')]) {
        late AppController c;
        await tester.runAsync(() async => c = await t94.benchAccount(ready: ready));
        await _page(tester, AlchemyScreen(key: UniqueKey(), controller: c));
        if (ready == null) {
          for (final m in ['herb', 'herb', 'slimeJelly']) {
            final f = find.byKey(Key('shelf_$m'));
            await tester.ensureVisible(f);
            await _settle(tester, 2);
            await tester.tap(f);
            await _settle(tester, 5);
          }
          await tester.ensureVisible(find.byKey(const Key('brewBoil_0')));
          await _settle(tester, 6);
        } else {
          await _settle(tester, 4);
        }
        await _shot(tester, '${n}_$name');
        await _done(tester);
      }
    });

    testWidgets('b94 $n: 3 피피의 노점', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async {
        final c0 = await b53.opened();
        await c0.store.saveJson('jobs', awakened()['jobs'] as Map<String, dynamic>);
        c = (await b52.start(c0.store as InMemoryRecordStore)).$1;
      });
      await _page(tester, TownScreen(key: UniqueKey(), controller: c));
      await tester.scrollUntilVisible(find.byKey(const Key('townStall')), 300, scrollable: find.byType(Scrollable).first);
      await _mid(tester, find.byKey(const Key('townStall')));
      await _shot(tester, '${n}_08_피피노점_격자');
      final item = c.stallItems.first;
      await tester.tap(find.byKey(Key('stall_${item.name}')));
      await _settle(tester, 4);
      if (find.byKey(const Key('buyPlus')).evaluate().isNotEmpty) {
        await tester.tap(find.byKey(const Key('buyPlus')));
        await _settle(tester, 2);
      }
      await _shot(tester, '${n}_09_피피노점_개수창');
      await _done(tester);
    });

    testWidgets('b94 $n: 4 스킬 전투 칸', (tester) async {
      _device(tester, d);
      late AppController before;
      late AppController after;
      await tester.runAsync(() async {
        before = await startVillage(14, farewell: true, more: {
          'jobs': {'v57': true, 'v31': true, 'main': 'warrior', 'owned': ['warrior'], 'subs': <String>[], 'learned': {'cleave': 1}},
        });
        after = await startVillage(18, farewell: true, more: {
          'jobs': {
            'awakened': true, 'v57': true, 'v31': true, 'main': 'warrior', 'owned': ['warrior'], 'subs': <String>[],
            'learned': {'cleave': 1},
          },
        });
        await after.setLoadout(2, 'job:cleave');
      });
      await _page(tester, SkillScreen(key: UniqueKey(), controller: before));
      await _shot(tester, '${n}_10_전투칸_각성전');
      await _page(tester, SkillScreen(key: UniqueKey(), controller: after));
      await _shot(tester, '${n}_11_전투칸_각성뒤');
      await tester.tap(find.byKey(const Key('skillChip_main')));
      await _settle(tester, 3);
      await _mid(tester, find.byKey(const Key('skillToSlot_cleave')));
      await _shot(tester, '${n}_12_스킬카드_칸1');
      await _done(tester);
    },
        // 묶음 99 #510 · #514: 펫 · 스킬 화면이 바뀌어 예전 캡처는 쉼 (새 화면은 batch99_shots)
        skip: true);

    testWidgets('b94 $n: 5 잡화상 팔기 장비', (tester) async {
      _device(tester, d);
      for (final (bag, name) in [(3, '13_팔기장비_팔수있음'), (0, '14_팔기장비_없음')]) {
        late AppController c;
        await tester.runAsync(() async => c = await t94.gearAccount(worn: 3, bag: bag));
        await _page(tester, ShopScreen(key: UniqueKey(), controller: c, sellGroup: SellGroup.equip));
        await tester.drag(find.byKey(const Key('sellList')), const Offset(0, -260));
        await _settle(tester, 3);
        await _shot(tester, '${n}_$name');
        await _done(tester);
      }
    });

    testWidgets('b94 $n: 6 지도 원정 바로', (tester) async {
      _device(tester, d);
      for (final (cnt, mana, ads, name) in [
        (1, 5, true, '15_원정한마리_바로'),
        (2, 5, true, '16_원정두마리_바로'),
        (2, 0, false, '17_원정_흐린바로'),
      ]) {
        late AppController c;
        await tester.runAsync(() async => c = await t94.expAccount(n: cnt, mana: mana, ads: ads));
        await _page(tester, Scaffold(body: MapScreen(key: UniqueKey(), controller: c)));
        await _settle(tester, 3);
        if (cnt > 1) {
          await tester.tap(find.byKey(const Key('expeditionStrip')));
          await _settle(tester, 3);
        }
        await _shot(tester, '${n}_$name');
        await _done(tester);
      }
      // 「바로」를 누르면 서두를까 창
      late AppController c;
      await tester.runAsync(() async => c = await t94.expAccount());
      await _page(tester, Scaffold(body: MapScreen(key: UniqueKey(), controller: c)));
      await _settle(tester, 3);
      await tester.tap(find.byKey(const Key('expRush_x0')));
      await _settle(tester, 4);
      await _shot(tester, '${n}_18_바로_서두를까창');
      await _done(tester);
    });
  }
}

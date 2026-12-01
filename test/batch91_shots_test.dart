import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Element;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/models/daily_record.dart';
import 'package:isekai_reality/core/models/highland_state.dart';
import 'package:isekai_reality/core/models/pet_state.dart';
import 'package:isekai_reality/core/models/vitals.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/data/storage/record_store.dart';
import 'package:isekai_reality/features/highland/highland_screen.dart';
import 'package:isekai_reality/features/mail/mail_screen.dart';
import 'package:isekai_reality/features/pets/companion_pet_panel.dart';
import 'package:isekai_reality/features/pets/mare_find.dart';
import 'package:isekai_reality/features/status/status_screen.dart';
import 'package:isekai_reality/features/town/bag_tab.dart';
import 'package:isekai_reality/features/town/inn_screen.dart';
import 'package:isekai_reality/features/village/tavern_screen.dart';
import 'package:isekai_reality/theme/top_notice.dart';

import 'batch52_test.dart' as b52;
import 'batch53_test.dart' as b53;
import 'batch56_test.dart' as b56;
import 'batch72_test.dart' as b72;
import 'batch83_test.dart' as b83;
import 'batch91_test.dart' as t91;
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
  File('build/screenshots/b91_$name.png')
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


Widget _opener(void Function(BuildContext) open) => Scaffold(
    body: Builder(
        builder: (ctx) => Center(
            child: TextButton(key: const Key('open'), onPressed: () => open(ctx), child: const Text('열기')))));

Future<void> _openTap(WidgetTester tester, Widget opener) async {
  await _page(tester, opener);
  await tester.tap(find.byKey(const Key('open')));
  await _settle(tester, 5);
}


Future<AppController> _reload(AppController c) async => (await b52.start(c.store as InMemoryRecordStore)).$1;

/// 가방 화면 + 위쪽 띠 한 줄
Future<void> _bagWithNotice(WidgetTester tester, AppController c, String text) async {
  await _page(
      tester,
      Scaffold(
          body: Builder(builder: (ctx) {
        WidgetsBinding.instance.addPostFrameCallback((_) => showTopNotice(ctx, text, icon: Icons.mail_rounded));
        return BagTab(key: UniqueKey(), controller: c);
      })));
  await _settle(tester, 3);
}

Map<String, dynamic> _mare({Map<String, int> finds = const {'riverPearl': 2}}) => {
      'pets': PetState(
        pets: [Pet(uid: 'p1', species: PetSpecies.leviathan, name: '마레', bornAt: DateTime(2026, 11, 1))],
        companion: 'p1',
        firstPet: 'p1',
        farewellAt: DateTime(2026, 11, 2),
        mareFinds: finds,
      ).toJson(),
    };

void main() {
  setUpAll(_loadFonts);
  setUp(() => b56.now = b52.t0);

  for (final d in _devices) {
    final n = d.$1;

    testWidgets('b91 $n: 1 가방 가득 · 칸이 줄어', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async {
        c = await b72.fullBag();
        for (var i = 0; i < 2; i++) {
          final spawn = c.todaySpawns[i];
          final b = c.startFieldBattle(spawn)!..runToEnd();
          await c.finishFieldBattle(spawn, b);
        }
        // 사냥 · 원정에서 새로 얻은 것 (칸이 없어 우편함으로)
        final fresh = [for (final m in MaterialId.values) if (c.player.materialExact(m) == 0) m].take(3);
        await c.gainRawForTest({for (final m in fresh) m.name: 2});
      });
      final k = c.takeBagMailed();
      await _bagWithNotice(tester, c, '가방이 가득해 $k개를 우편함에 맡겼어요');
      await _shot(tester, '${n}_01_가방가득_위띠_가방');
      await _page(tester, MailScreen(key: UniqueKey(), controller: c));
      await _shot(tester, '${n}_02_가방가득_우편함');
      await _done(tester);
      // 큰 짐 보따리가 끝난 다음 날
      var now = vt0;
      late AppController p;
      final day = int.parse(DailyRecord.dayKeyOf(vt0).replaceAll('-', ''));
      await tester.runAsync(() async {
        p = await t91.full(clock: () => now, more: {
          'jobs': {
            'marks': {'bigPackDay': day},
          },
        });
        now = vt0.add(const Duration(days: 1));
        await p.settleBag();
      });
      final s = p.takeBagShrunk();
      await _bagWithNotice(tester, p, '가방 칸이 줄어 $s개를 우편함에 넣었어요');
      await _shot(tester, '${n}_03_칸이줄어_위띠_가방칸');
      await _done(tester);
    });

    testWidgets('b91 $n: 2 마레 물가', (tester) async {
      _device(tester, d);
      for (final full in [false, true]) {
        late AppController c;
        await tester.runAsync(() async => c = full ? await t91.full(more: _mare()) : await startVillage(12, more: _mare()));
        await _openTap(tester, _opener((ctx) => showMareFindDialog(ctx, c)));
        await _shot(tester, '${n}_0${full ? 5 : 4}_마레_${full ? '가방가득' : '가방있음'}');
        await _done(tester);
      }
    });

    testWidgets('b91 $n: 3 하이랜드 이어하기', (tester) async {
      _device(tester, d);
      const seed = 21;
      final b1 = SkyBoard.generate(seed, 1);
      for (final (name, mats, ads) in [
        ('깃털있음', const {'skyFeather': 2}, 0),
        ('깃털없음', const <String, int>{}, 0),
        ('광고다씀', const {'skyFeather': 1}, 3),
      ]) {
        late AppController c;
        await tester.runAsync(() async {
          c = await b83.onIsland(
              mats: mats,
              climb: SkyClimb(slot: b83.slotNowAm(), seed: seed, wind: 1, opened: [b1.entrance], hero: b1.entrance));
          if (ads > 0) {
            await c.store.saveJson('highland', c.highland.copyWith(contAds: ads).toJson());
            c = await b83.onIsland(
                mats: mats,
                climb: SkyClimb(slot: b83.slotNowAm(), seed: seed, wind: 1, opened: [b1.entrance], hero: b1.entrance));
          }
          c.watchAd = (_) async => true;
        });
        if (ads > 0) {
          await tester.runAsync(() async {
            for (var i = 0; i < ads; i++) {
              c.debugSetSkyWind(0);
              await c.continueSkyWithAd();
            }
            c.debugSetSkyWind(1);
          });
        }
        await _page(tester, HighlandScreen(key: UniqueKey(), controller: c));
        // 한 칸 걷으면 바람이 다함 → 이어하기 창
        final cell = b1.neighbors4(b1.entrance).firstWhere((i) => b1.at(i) != SkyCell.soldier);
        final r = tester.getRect(find.byKey(Key('skyTile_$cell')));
        await tester.tapAt(r.topCenter + Offset(0, r.height / 3));
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
        await _settle(tester, 10);
        await _shot(tester, '${n}_0${name == '깃털있음' ? 6 : name == '깃털없음' ? 7 : 8}_이어하기_$name');
        if (name == '깃털있음') {
          await tester.tap(find.byKey(const Key('skyContFeather')));
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
          await _settle(tester, 8);
          await _shot(tester, '${n}_09_이어한뒤_같은층');
        }
        await _done(tester);
      }
    });

    testWidgets('b91 $n: 4 아기 드레이크 · 여관 · 주점 NEW', (tester) async {
      _device(tester, d);
      var now = DateTime(2026, 11, 16, 10);
      late AppController c;
      await tester.runAsync(() async {
        c = await startVillage(12, clock: () => now, more: {
          'pets': PetState(
            pets: [Pet(uid: 'p1', species: PetSpecies.drake, name: '불꼬리', bornAt: DateTime(2026, 11, 10))],
            companion: 'p1',
            firstPet: 'p1',
            farewellAt: DateTime(2026, 11, 2),
          ).toJson(),
        }, vitals: Vitals(hp: 20, mp: 3, mpAt: now));
        c.watchAd = (_) async => true;
        await c.restAtInn();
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
      await _shot(tester, '${n}_10_상태_아기드레이크');
      now = now.add(const Duration(minutes: 20));
      await tester.runAsync(c.refreshVitals);
      await _page(tester, InnScreen(controller: c));
      await _shot(tester, '${n}_11_여관_광고1시간쉬기');
      await tester.runAsync(() async {
        await c.innAd();
        await c.innAd();
      });
      await _page(tester, InnScreen(controller: c));
      await _shot(tester, '${n}_12_여관_두번다씀');
      await _done(tester);
      late AppController t;
      await tester.runAsync(() async {
        final c0 = await b53.opened();
        await c0.store.saveJson('act3', c0.act3.copyWith(tickets: 3).toJson());
        t = await _reload(c0);
        await t.recruit();
        await t.recruit();
      });
      await _page(tester, TavernScreen(key: UniqueKey(), controller: t));
      await _shot(tester, '${n}_13_주점_동료탭_빨간점');
      await tester.tap(find.byKey(const Key('tavernTab_1')));
      await _settle(tester, 4);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
      await _settle(tester, 3);
      await _shot(tester, '${n}_14_동료탭_NEW');
      await _done(tester);
    });
  }
}

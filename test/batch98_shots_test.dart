import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Element;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/geo/geo.dart';
import 'package:isekai_reality/core/models/daily_record.dart';
import 'package:isekai_reality/core/models/vitals.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/data/storage/record_store.dart';
import 'package:isekai_reality/features/act3/act3_screen.dart';
import 'package:isekai_reality/features/act3/act3_town.dart';
import 'package:isekai_reality/features/alchemy/convert_panel.dart';
import 'package:isekai_reality/features/battle/battle_view.dart';
import 'package:isekai_reality/features/harvest/harvest_games.dart';
import 'package:isekai_reality/features/jobs/guild_screen.dart';
import 'package:isekai_reality/features/map/expedition_sheet.dart';
import 'package:isekai_reality/features/pets/pet_screen.dart';
import 'package:isekai_reality/features/status/status_screen.dart';
import 'package:isekai_reality/features/town/bag_tab.dart';
import 'package:isekai_reality/features/town/sell_sheet.dart';
import 'package:isekai_reality/features/town/shop_screen.dart';
import 'package:isekai_reality/features/village/market_screen.dart';
import 'package:isekai_reality/theme/ornaments.dart';
import 'package:isekai_reality/theme/top_notice.dart';

import 'batch52_test.dart' as b52;
import 'batch56_test.dart' as b56;
import 'batch95_test.dart' as t95;
import 'batch98_test.dart' as t98;
import 'support/village_seed.dart';

final _root = GlobalKey();
const _home = GeoPoint(37.3219, 126.8309);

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
  File('build/screenshots/b98_$name.png')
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
  await tester.runAsync(() => Scrollable.ensureVisible(tester.element(f), alignment: a));
  await _settle(tester, 2);
}

void main() {
  setUpAll(_loadFonts);
  setUp(() {
    b56.now = b52.t0;
    ConvertPanel.lastTab = 0;
  });

  for (final d in _devices) {
    final n = d.$1;

    testWidgets('b98 $n: 2막 이야기 전 · 후 물약 값 · 광석', (tester) async {
      _device(tester, d);
      late AppController before, after;
      await tester.runAsync(() async {
        before = await startVillage(14, gains: {'gold': 900});
        after = await startVillage(14, farewell: true, gains: {'gold': 900});
      });
      for (final (i, c, label) in [(1, before, '2막전_Lv14'), (2, after, '2막뒤_Lv14')]) {
        await _page(tester, ShopScreen(key: UniqueKey(), controller: c));
        final heal = find.byKey(const Key('shopItem_heal'));
        if (heal.evaluate().isNotEmpty) await _mid(tester, heal, 0.3);
        await _shot(tester, '${n}_0${i}_잡화상_물약값_$label');
        await _done(tester);
      }
      await _page(
          tester,
          HarvestGameScreen(
            key: UniqueKey(),
            kind: HarvestKind.ore,
            ease: 1,
            toolAsset: 'tool_${HarvestRules.info(HarvestKind.ore).tool.name}_iron',
            toolName: '철 ${HarvestRules.info(HarvestKind.ore).toolName}',
            base: HarvestRules.info(HarvestKind.ore).base,
            vibrate: false,
            sound: false,
            debugHold: true,
            oreHard: before.oreHardness,
            oreRock: HarvestRules.oreRock(before.oreAct),
          ));
      await _settle(tester, 3);
      await _shot(tester, '${n}_03_광석바위_2막전_Lv14');
      await _done(tester);
    });

    testWidgets('b98 $n: 희귀 스킬북 · 조합 칸 · 팔기 · 거래소', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async {
        c = await t98.awakened(bag: {'shardMeteor': 34, 'shardGuardOath': 60, 'shardWindRide': 6});
        await c.makeRareBook(JobSkill.bookMeteor);
        for (var i = 0; i < 6; i++) {
          await c.makeRareBook(JobSkill.bookGuardOath);
        }
      });
      Future<void> sheetOf(MaterialId m, String name) async {
        await _openTap(tester, _opener((ctx) => showBagEntry(ctx, c, MaterialEntry(m, c.player.materialExact(m)))));
        await _shot(tester, name);
        await _done(tester);
      }

      await sheetOf(MaterialId.rareBookMeteor, '${n}_04_가방_희귀스킬북_읽기배우기');
      await tester.runAsync(() async {
        await c.readRareBook(JobSkill.bookGuardOath);
        await c.readRareBook(JobSkill.bookGuardOath);
      });
      await sheetOf(MaterialId.rareBookGuardOath, '${n}_05_가방_희귀스킬북_2단계에서3단계');
      await tester.runAsync(() async {
        for (var i = 0; i < 3; i++) {
          await c.readRareBook(JobSkill.bookGuardOath);
        }
      });
      await sheetOf(MaterialId.rareBookGuardOath, '${n}_06_가방_희귀스킬북_최고단계');
      await _page(tester, ShopScreen(key: UniqueKey(), controller: c, sellGroup: SellGroup.material));
      await _settle(tester, 4);
      final row = find.byKey(const Key('sellRow_m:rareBookMeteor'));
      if (row.evaluate().isNotEmpty) await _mid(tester, row, 0.3);
      await _shot(tester, '${n}_07_잡화상팔기_희귀스킬북');
      await _done(tester);
      await _page(tester, MarketScreen(key: UniqueKey(), controller: c, tab: 1));
      await _settle(tester, 6);
      await _shot(tester, '${n}_08_거래소_올리기');
      await _done(tester);
      await _page(tester, GuildScreen(key: UniqueKey(), controller: c));
      await tester.tap(find.byKey(const Key('guildTab_books')));
      await _settle(tester, 4);
      await tester.scrollUntilVisible(find.byKey(const Key('guildRareBooks')), 300, scrollable: find.byType(Scrollable).last);
      await _mid(tester, find.byKey(const Key('guildRareBooks')), 0.08);
      await _shot(tester, '${n}_09_조합_희귀책칸');
      await _done(tester);
    });

    testWidgets('b98 $n: 경험치 막대 · 3막 결과 · 길 · 마차 · 천막 여관 · 야영지', (tester) async {
      _device(tester, d);
      // 0.04 표 Lv.45 · 30% 계정 → 켤 때 0.06 표로
      late AppController m;
      await tester.runAsync(() async {
        final total = LevelRules.totalExpToReach(45, curve: 97) + LevelRules.expRequiredFor(45, curve: 97) * 3 ~/ 10;
        final store = InMemoryRecordStore(
          level97Account: true,
          profile: const PlayerProfile(name: '하루', spiritName: '불씨', spiritKind: SpiritKind.water, lastSeenLevel: 99),
          history: [
            DailyRecord(date: DateTime(2026, 11, 15), gains: {'exp': total}),
          ],
          json: {
            'tutorial': {'step': TutorialStep.done.index},
            'gates': {'legacy': false, 'v28': true, 'seen': [for (final f in Feature.values) f.name]},
          },
        );
        m = (await b52.start(store)).$1;
      });
      await _page(
          tester,
          Scaffold(
            body: NightBackground(
              child: StatusScreen(
                player: m.player,
                hp: m.hp,
                mp: m.mp,
                maxHp: m.maxHp,
                mpMax: m.mpMax,
                armory: m.armory,
                look: m.profile.look,
                now: m.now,
                requestPanel: const SizedBox(height: 600),
              ),
            ),
          ));
      await _shot(tester, '${n}_10_상태_경험치막대_옮긴뒤');
      await _done(tester);

      // 3막 필드 결과 (경험치 · 길 +400보) — 조각은 그날 이미 얻은 뒤
      late AppController c;
      await tester.runAsync(() async {
        c = await t95.act3With();
        await c.gainRawForTest({'gold': 3000});
        await c.debugShardRolls(MaterialId.shardMeteor, 1);
        await c.debugShardRolls(MaterialId.shardShadowStep, 1);
      });
      await _page(tester,
          Act3BattleScreen(key: UniqueKey(), controller: c, placeId: 'baldrin_ashplain', tickInterval: const Duration(milliseconds: 200)));
      await _settle(tester, 4);
      final bt = tester.widget<BattleView>(find.byType(BattleView)).battle;
      for (var i = 0; i < 40 && !bt.isOver; i++) {
        bt.foeHp = 1;
        bt.playerHp = bt.playerMaxHp;
        await tester.pump(const Duration(milliseconds: 250));
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      }
      for (var i = 0; i < 30 && find.byKey(const Key('act3Reward')).evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump(const Duration(milliseconds: 200));
      }
      await _settle(tester, 3);
      if (find.byKey(const Key('act3RoadGain')).evaluate().isNotEmpty) {
        await _mid(tester, find.byKey(const Key('act3RoadGain')), 0.6);
      }
      await _shot(tester, '${n}_11_3막필드결과_경험치_길');
      await _done(tester);

      // 길 막대 · 마차
      await _page(tester, Act3Screen(key: UniqueKey(), controller: c));
      await _settle(tester, 4);
      if (find.byKey(const Key('act3Road')).evaluate().isNotEmpty) await _mid(tester, find.byKey(const Key('act3Road')), 0.5);
      await _shot(tester, '${n}_12_길막대_마차타기');
      await tester.tap(find.byKey(const Key('rideCart')));
      await _settle(tester, 4);
      await _shot(tester, '${n}_13_마차_탄뒤');
      await _settle(tester, 15);
      await tester.tap(find.byKey(const Key('act3RoadTap')));
      await _settle(tester, 5);
      await _shot(tester, '${n}_14_길창_오늘채운길');
      await _done(tester);
      // 지역 일 위 알림 (퀘스트를 끝낸 뒤)
      await _openTap(
          tester,
          _opener((ctx) => showTopNotice(ctx, '「셀레니아 대장터」 가는 길이 1,000보 줄었어요', icon: Icons.directions_walk_rounded),
              behind: Act3Screen(controller: c)));
      await _settle(tester, 2);
      await _shot(tester, '${n}_15_지역일_위알림');
      await _done(tester);

      // 천막 여관 (받을 수 있음 · 받음) · 야영지 (처음 · 칩 · 카드)
      late AppController t;
      await tester.runAsync(() async => t = await t95.act3With(energy: 40));
      await _page(tester, TownScreen(key: UniqueKey(), controller: t));
      await _shot(tester, '${n}_16_야영지_처음');
      await tester.tap(find.byKey(const Key('resident_orum')));
      await _settle(tester, 3);
      await _shot(tester, '${n}_17_야영지_칩눌러_오름');
      await _mid(tester, find.byKey(const Key('townInn')), 0.6);
      await _shot(tester, '${n}_18_천막여관_받을수있음');
      await tester.tap(find.byKey(const Key('innRest')));
      await _settle(tester, 4);
      await _shot(tester, '${n}_19_천막여관_받음');
      await _settle(tester, 15);
      await tester.tapAt(tester.getTopLeft(find.byKey(const Key('cardStall'))) + const Offset(24, 14));
      await _settle(tester, 3);
      await _mid(tester, find.byKey(const Key('campStage')), 0.05);
      await _shot(tester, '${n}_20_야영지_노점카드_피피');
      await _done(tester);

      // HP 0 안내
      late AppController z;
      await tester.runAsync(() async {
        final z0 = await t95.act3With();
        await z0.store.saveVitals((await z0.store.loadVitals()).copyWith(hp: 0));
        z = (await b52.start(z0.store as InMemoryRecordStore)).$1;
      });
      await _openTap(tester, _opener((ctx) => showPlaceSheet(ctx, z, 'baldrin_ashplain')));
      await _settle(tester, 3);
      await _shot(tester, '${n}_21_HP0_안내');
      await _done(tester);
    });

    testWidgets('b98 $n: 창 · 레시피 · 펫 카드 · 고르는 칸', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async {
        c = await startVillage(30, farewell: true, vitals: Vitals(hp: 9999, mp: 999, mpAt: b52.t0));
        await c.handleFix(const LocationFix(point: _home));
      });
      const spawn = FieldSpawn(
        id: 'b98-long',
        monster: MonsterId.basilisk,
        point: GeoPoint(37.3239, 126.8329),
        modifiers: [ModifierId.venomous, ModifierId.giant, ModifierId.enraged, ModifierId.sturdy],
      );
      await _openTap(tester, _opener((ctx) => showSpawnSheet(ctx, c, spawn)));
      await _settle(tester, 4);
      await _shot(tester, '${n}_22_지도몬스터창_긴설명_닫기_손잡이');
      await _done(tester);
      // 고친 다른 창: 가방 칸 · 레시피 목록
      await _openTap(tester, _opener((ctx) => showBagEntry(ctx, c, const ItemEntry(ShopItem.bulssiPotion, 2))));
      await _shot(tester, '${n}_23_창_가방칸_펫간식');
      await _done(tester);

      // 레시피 정령 물약 (헤어지기 전 · 후) · 능력 · 저항 설명
      late AppController pre;
      await tester.runAsync(() async => pre = await startVillage(14));
      // 정령과 헤어지기 전 = 정령 물약 (헤어진 뒤 펫 간식은 23)
      await _openTap(tester, _opener((ctx) => showBagEntry(ctx, pre, const ItemEntry(ShopItem.bulssiPotion, 2))));
      await _shot(tester, '${n}_24_정령물약_헤어지기전');
      await _done(tester);
      await _openTap(tester, _opener((ctx) => showBagEntry(ctx, pre, const PotionEntry('healBig', 1))));
      await _shot(tester, '${n}_25_공방물약_설명');
      await _done(tester);
      // 능력 · 저항 물약 설명 (가방 칸)
      for (final (i, key) in [(26, 'strength'), (27, 'resistFire')]) {
        await _openTap(tester, _opener((ctx) => showBagEntry(ctx, c, PotionEntry(key, 2))));
        await _shot(tester, '${n}_${i}_물약설명_$key');
        await _done(tester);
      }

      // 펫 화면 카드
      await _page(tester, PetScreen(key: UniqueKey(), controller: c));
      await _settle(tester, 4);
      await _shot(tester, '${n}_28_펫화면_카드');
      await _done(tester);

      // 교환 「무엇으로?」 (금화 모자란 칸 포함)
      late AppController v;
      await tester.runAsync(() async =>
          v = await startVillage(14, gains: {'slimeJelly': 9, 'herb': 7, 'boarHide': 3, 'fireCore': 2, 'gold': 5}));
      await _page(tester, Scaffold(body: SafeArea(child: SingleChildScrollView(child: ConvertPanel(controller: v)))));
      await tester.tap(find.byKey(const Key('convTab_1')));
      await _settle(tester, 3);
      final ex = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('convEx_'));
      if (ex.evaluate().isNotEmpty) {
        final b = find.descendant(of: ex.first, matching: find.byType(GestureDetector)).first;
        await tester.tap(b, warnIfMissed: false);
        await _settle(tester, 4);
      }
      await _shot(tester, '${n}_29_교환_무엇으로_격자');
      await _done(tester);
    });
  }
}

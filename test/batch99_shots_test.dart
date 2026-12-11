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
import 'package:isekai_reality/features/act3/cart_mission.dart';
import 'package:isekai_reality/features/act3/region_screens.dart';
import 'package:isekai_reality/features/alchemy/alchemy_screen.dart';
import 'package:isekai_reality/features/alchemy/convert_panel.dart';
import 'package:isekai_reality/features/battle/battle_view.dart';
import 'package:isekai_reality/features/battle/dungeon_screen.dart';
import 'package:isekai_reality/features/codex/codex_screen.dart';
import 'package:isekai_reality/features/jobs/guild_screen.dart';
import 'package:isekai_reality/features/jobs/job_picker.dart';
import 'package:isekai_reality/features/jobs/skill_screen.dart';
import 'package:isekai_reality/features/pets/pet_screen.dart';
import 'package:isekai_reality/features/smithy/smithy_screen.dart';
import 'package:isekai_reality/features/town/bag_tab.dart';
import 'package:isekai_reality/features/village/market_screen.dart';
import 'package:isekai_reality/theme/top_notice.dart';

import 'batch52_test.dart' as b52;
import 'batch56_test.dart' as b56;
import 'batch92_test.dart' as t92;
import 'batch95_test.dart' as t95;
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
  File('build/screenshots/b99_$name.png')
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

/// 단서 표시를 [n] 개까지 채운 3막 계정
Future<AppController> _clues(int n) async {
  final c0 = await t95.act3With();
  await c0.gainRawForTest({'gold': 4000});
  final a = c0.act3;
  await c0.store.saveJson(
      'act3', a.copyWith(flags: {...a.flags, for (var i = 1; i <= n; i++) 'clue:baldrin:$i'}, roadSteps: 7300).toJson());
  return (await b52.start(c0.store as InMemoryRecordStore)).$1;
}

void main() {
  setUpAll(_loadFonts);
  setUp(() {
    b56.now = b52.t0;
    ConvertPanel.lastTab = 0;
  });

  for (final d in _devices) {
    final n = d.$1;

    testWidgets('b99 $n: 길의 단서 · 걸음 막대 · 마차 임무', (tester) async {
      _device(tester, d);
      for (final k in [0, 2]) {
        late AppController c;
        await tester.runAsync(() async => c = await _clues(k));
        await _page(tester, Act3Screen(key: UniqueKey(), controller: c));
        await _settle(tester, 4);
        await _mid(tester, find.byKey(const Key('act3ClueLine')), 0.4);
        await _shot(tester, '${n}_0${k == 0 ? 1 : 2}_길의단서_$k개');
        if (k == 2) {
          await _tapIf(tester, find.byKey(const Key('act3ClueTap')));
          await _shot(tester, '${n}_03_단서창');
          await _done(tester);
          await _page(tester, Act3Screen(key: UniqueKey(), controller: c));
          await _settle(tester, 4);
          await _mid(tester, find.byKey(const Key('act3RoadTap')), 0.4);
          await _tapIf(tester, find.byKey(const Key('act3RoadTap')));
          await _shot(tester, '${n}_04_걸음창_걷기싸움마차');
        }
        await _done(tester);
      }
      // 3개 → 큰 알림
      await _openTap(tester, _opener((ctx) => showRoadFound(ctx, '셀레니아 대장터 가는 길을 찾았어요!')));
      await _shot(tester, '${n}_05_길을찾았어요');
      await _done(tester);

      // 마차: 탐색 · 호위 고르기 → 가는 중 → 결과
      late AppController c;
      await tester.runAsync(() async => c = await _clues(1));
      await _openTap(tester, _opener((ctx) => showCartSend(ctx, c)));
      await _tapIf(tester, find.byWidgetPredicate((w) => w.key is ValueKey<String> && '${(w.key as ValueKey).value}'.startsWith('cartAlly_')), 3);
      await _shot(tester, '${n}_06_마차_탐색고르기');
      await _tapIf(tester, find.byKey(const Key('cartKind_escort')), 3);
      await _shot(tester, '${n}_07_마차_호위고르기');
      await _done(tester);
      await tester.runAsync(() async {
        final allies = [for (final a in c.partyAllies) a.id];
        await c.sendCart('explore', allies.take(1).toList());
      });
      await _openTap(tester, _opener((ctx) => showCartAway(ctx, c)));
      await _shot(tester, '${n}_08_마차_가는중');
      await _done(tester);
      late CartResult? r;
      await tester.runAsync(() async {
        await c.gainRawForTest({Wallet.manaStone: 50});
        await c.rushCart();
        r = await c.collectCart();
      });
      if (r != null) {
        await _openTap(tester, _opener((ctx) => showCartResult(ctx, c, r!)));
        await _shot(tester, '${n}_09_마차_결과');
        await _done(tester);
      }
      await _page(tester, RegionTownScreen(key: UniqueKey(), controller: c, region: RegionRules.all.first));
      await _settle(tester, 4);
      await _mid(tester, find.byKey(const Key('townBoard')), 0.3);
      await _shot(tester, '${n}_10_퀘스트_호위목표');
      await _done(tester);
    });

    testWidgets('b99 $n: 대장간 단계 · 거래소 보스 · 단계 장비', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async {
        final c0 = await t98.awakened(bag: {
          'silverIngot': 8,
          'darkIronIngot': 8,
          'manaOre': 6,
          'hardWood': 6,
          'tannedLeather': 6,
        });
        await c0.gainRawForTest({'gold': 9000});
        final a = c0.armory;
        await c0.store.saveJson(
            'armory',
            a.copyWith(items: [
              ...a.items,
              EquipItem(uid: 'eqW', base: EquipBase.wardenWeapon, grade: EquipGrade.purple, enhance: 5, durability: 72, element: Element.metal),
              EquipItem(uid: 'eqM', base: EquipBase.darkironSword, grade: EquipGrade.blue, extras: const {'critD': 12, 'steal': 3}),
              EquipItem(uid: 'eqR', base: EquipBase.silverBody, grade: EquipGrade.orange, extras: const {'defP': 5, 'hpP': 6, 'goldP': 9, 'rShield': 1}),
            ], nextId: a.nextId + 3).toJson());
        c = (await b56.start(store: c0.store as InMemoryRecordStore)).$1;
      });
      await _page(tester, SmithyFnScreen(key: UniqueKey(), controller: c, fn: SmithyFn.craft));
      await _settle(tester, 4);
      await _shot(tester, '${n}_11_대장간_단계칩_자물쇠');
      await _tapIf(tester, find.byKey(const Key('tierChip_silver')));
      await _shot(tester, '${n}_12_대장간_은_격자');
      await _tapIf(tester, find.byKey(const Key('tierChip_darkIron')));
      await _shot(tester, '${n}_13_대장간_흑철_격자');
      await _tapIf(tester, find.byKey(const Key('tierChip_mithril')), 3);
      await _shot(tester, '${n}_14_대장간_미스릴_잠김알림');
      await _done(tester);
      await _page(tester, MarketScreen(key: UniqueKey(), controller: c, tab: 1));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await _settle(tester, 3);
      for (final t in ['좋아요', '알겠어요']) {
        await _tapIf(tester, find.text(t), 3);
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      }
      await _tapIf(tester, find.byKey(const Key('marketTab_1')), 3);
      await _tapIf(tester, find.byKey(const Key('marketCat_equip')), 4);
      await _mid(tester, find.byKey(const Key('own_eqW')), 0.2);
      await _shot(tester, '${n}_15_거래소_보스단계_올리기');
      await _done(tester);
      // 장비 자세히: 새 능력 · 희귀 줄
      for (final (i, uid) in [(16, 'eqM'), (17, 'eqR')]) {
        final it = c.armory.items.firstWhere((e) => e.uid == uid);
        await _openTap(tester, _opener((ctx) => showBagEntry(ctx, c, EquipEntry(it))));
        await _shot(tester, '${n}_${i}_장비자세히_${uid == 'eqR' ? '희귀능력' : '새능력'}');
        await _done(tester);
      }
      // 도감 「잘 나오는 능력」
      await _page(
          tester,
          Scaffold(
              body: CodexScreen(
                  key: UniqueKey(),
                  purifiedMonsters: const {MonsterId.goblinRaider, MonsterId.giantRat},
                  huntCounts: const {MonsterId.goblinRaider: 4, MonsterId.giantRat: 9})));
      await _settle(tester, 3);
      await _tapIf(tester, find.byKey(const Key('codexTile_goblinRaider')));
      await _shot(tester, '${n}_18_도감_잘나오는능력');
      await _done(tester);
    });

    testWidgets('b99 $n: 레시피 연금술사 · 직업 설명 · 작업대 · 희귀 책', (tester) async {
      _device(tester, d);
      late AppController w, a;
      await tester.runAsync(() async {
        w = await t98.awakened();
        a = await t98.awakened(main: 'alchemist');
        Future<AppController> noted(AppController x) async {
          await x.store.saveJson('alchemy', x.alchemy.copyWith(noted: const ['strength', 'resistFire', 'weaponFire', 'antidote', 'steps']).toJson());
          final y = (await b52.start(x.store as InMemoryRecordStore)).$1;
          await y.gainRawForTest({'gold': 2000});
          return y;
        }

        w = await noted(w);
        a = await noted(a);
      });
      for (final (i, c, label) in [(19, w, '전사'), (20, a, '연금술사')]) {
        await _page(tester, AlchemyScreen(key: UniqueKey(), controller: c));
        await _settle(tester, 4);
        await _tapIf(tester, find.byKey(const Key('recipeOpen')));
        final more = find.byKey(const Key('recipeAlchemistMore'));
        if (more.evaluate().isNotEmpty) await _mid(tester, more, 0.8);
        await _shot(tester, '${n}_${i}_레시피책_$label');
        await _done(tester);
      }
      await _page(tester, Scaffold(body: SafeArea(child: JobPicker(key: UniqueKey(), controller: w, onPick: (_) {}))));
      await _settle(tester, 4);
      await _tapIf(tester, find.byKey(const Key('jobTabCraft')));
      await _tapIf(tester, find.byKey(const Key('jobPick_alchemist')));
      await _shot(tester, '${n}_21_직업고르기_연금술사설명');
      await _done(tester);
      // 작업대: 가마솥 · 증류기 · 제단 (넘기는 중 화살표 그대로)
      await _page(tester, AlchemyScreen(key: UniqueKey(), controller: a));
      await _settle(tester, 4);
      await _shot(tester, '${n}_22_작업대_가마솥');
      final pages = find.byKey(const Key('benchPages'));
      final g = await tester.startGesture(tester.getCenter(pages));
      for (var k = 0; k < 6; k++) {
        await g.moveBy(const Offset(-30, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await _shot(tester, '${n}_23_작업대_넘기는중_화살표고정');
      await g.up();
      await _settle(tester, 4);
      for (final (i, label) in [(24, '증류기'), (25, '제단')]) {
        if (i == 24) {
          while ((tester.widget<PageView>(pages).controller?.page ?? 0) < a.cauldronCount - 0.5) {
            await tester.tap(find.byKey(const Key('benchNext')));
            await _settle(tester, 3);
          }
        } else {
          await tester.tap(find.byKey(const Key('benchNext')));
          await _settle(tester, 3);
        }
        await _shot(tester, '${n}_${i}_작업대_$label');
      }
      await _done(tester);
      // 조합 희귀 책 (얻는 곳 줄 없음)
      await _page(tester, GuildScreen(key: UniqueKey(), controller: w));
      await _tapIf(tester, find.byKey(const Key('guildTab_books')));
      await tester.scrollUntilVisible(find.byKey(const Key('guildRareBooks')), 300, scrollable: find.byType(Scrollable).last);
      await _mid(tester, find.byKey(const Key('guildRareBooks')), 0.08);
      await _shot(tester, '${n}_26_조합_희귀책칸');
      await _done(tester);
    });

    testWidgets('b99 $n: 펫 화면', (tester) async {
      _device(tester, d);
      final hero = PetSpecies.values.firstWhere(PetRules.isHero);
      late AppController c;
      await tester.runAsync(() async {
        c = await startVillage(30,
            farewell: true,
            vitals: Vitals(hp: 9999, mp: 999, mpAt: vt0, expeditions: [
              Expedition(
                spawnId: 'b99-pet',
                monster: MonsterId.giantRat.name,
                lat: 37.32,
                lng: 126.83,
                distanceM: 800,
                mpCost: 10,
                startedAt: vt0.subtract(const Duration(minutes: 4)),
                arriveAt: vt0.add(const Duration(minutes: 2)),
                returnAt: vt0.add(const Duration(minutes: 6)),
                petUid: 'p3',
                petName: '나비',
              ),
            ]),
            more: {
              'pets': PetState(
                pets: [
                  Pet(uid: 'p1', species: PetSpecies.crow, name: '콩이', exp: t92.lv20, bornAt: DateTime(2026, 11, 1), bond: 29),
                  Pet(uid: 'p2', species: hero, name: '하늘', exp: 4200, bornAt: DateTime(2026, 11, 3), bond: 12),
                  Pet(uid: 'p3', species: PetSpecies.blackCat, name: '나비', exp: 900, bornAt: DateTime(2026, 11, 5)),
                ],
                companion: 'p1',
                firstPet: 'p1',
                firstSpiritName: '불씨',
                farewellAt: DateTime(2026, 11, 2),
              ).toJson(),
            });
      });
      await _page(tester, PetScreen(key: UniqueKey(), controller: c));
      await _settle(tester, 4);
      await _shot(tester, '${n}_27_펫_동행');
      await _mid(tester, find.byKey(const Key('petFeed_p1')), 0.8);
      await _shot(tester, '${n}_28_펫_진화버튼_아래');
      await _done(tester);
      for (final (i, uid, label) in [(29, 'p2', '영웅'), (30, 'p3', '원정중')]) {
        await _page(tester, PetScreen(key: UniqueKey(), controller: c));
        await _settle(tester, 3);
        await tester.tap(find.byKey(Key('petChip_$uid')));
        await _settle(tester, 3);
        await _shot(tester, '${n}_${i}_펫_$label');
        await _done(tester);
      }
    });

    testWidgets('b99 $n: 스킬 화면', (tester) async {
      _device(tester, d);
      late AppController c, pre;
      await tester.runAsync(() async {
        c = await t98.awakened();
        await c.gainRawForTest({'gold': 9000});
        final skills = JobRules.info(JobId.warrior).skills;
        for (final s in skills.take(3)) {
          await c.raiseSkill(s);
        }
        await c.raiseSkill(skills.first);
        await c.raiseSkill(skills.first);
        for (final (s, _) in JobRules.books.take(3)) {
          await c.buyBook(s);
        }
        pre = await startVillage(12);
      });
      await _page(tester, SkillScreen(key: UniqueKey(), controller: c));
      await _settle(tester, 4);
      await _shot(tester, '${n}_31_스킬_전사나무');
      final first = JobRules.info(JobId.warrior).skills.first;
      await _tapIf(tester, find.byKey(Key('jobSkillTile_${first.name}')));
      await _shot(tester, '${n}_32_스킬_자세히');
      await _done(tester);
      // 끌어다 놓는 중
      await _page(tester, SkillScreen(key: UniqueKey(), controller: c));
      await _settle(tester, 4);
      final tile = find.byKey(Key('jobSkillTile_${first.name}'));
      final g = await tester.startGesture(tester.getCenter(tile) - const Offset(0, 20));
      await tester.pump(const Duration(milliseconds: 400));
      final target = tester.getCenter(find.byKey(const Key('skillSlot_2')));
      await g.moveTo((tester.getCenter(tile) + target) / 2);
      await tester.pump(const Duration(milliseconds: 100));
      await g.moveTo(target);
      await tester.pump(const Duration(milliseconds: 100));
      await _shot(tester, '${n}_33_스킬_끌어다놓기');
      await g.up();
      await _settle(tester, 3);
      await _shot(tester, '${n}_34_스킬_칸에들어감');
      await _tapIf(tester, find.byKey(const Key('skillTab_2')));
      await _shot(tester, '${n}_35_스킬_공용');
      await _tapIf(tester, find.byKey(const Key('skillTab_3')));
      await _shot(tester, '${n}_36_스킬_숙련');
      await _done(tester);
      await _page(tester, SkillScreen(key: UniqueKey(), controller: pre));
      await _settle(tester, 4);
      await _shot(tester, '${n}_37_스킬_각성전');
      await _done(tester);
    });

    testWidgets('b99 $n: 지역 마을 2~5 무대', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async => c = await t95.act3With());
      for (final (i, r) in RegionRules.all.indexed) {
        await _page(tester, RegionTownScreen(key: UniqueKey(), controller: c, region: r));
        await _settle(tester, 3);
        await _shot(tester, '${n}_${38 + i * 3}_${r.townName}_처음');
        await _tapIf(tester, find.byKey(Key('resident_${r.residents[2].id}')), 3);
        await _shot(tester, '${n}_${39 + i * 3}_${r.townName}_칩');
        await _mid(tester, find.byKey(const Key('cardStall')), 0.7);
        await tester.tapAt(tester.getTopLeft(find.byKey(const Key('cardStall'))) + const Offset(24, 14));
        await _settle(tester, 3);
        await _mid(tester, find.byKey(const Key('regionStage')), 0.05);
        await _shot(tester, '${n}_${40 + i * 3}_${r.townName}_가게카드');
        await _done(tester);
      }
    });

    testWidgets('b99 $n: 던전 이김 · 짐 (띠가 머리를 가리지 않음)', (tester) async {
      _device(tester, d);
      for (final (i, female, win) in [(50, false, true), (51, true, true), (52, false, false)]) {
        late AppController c;
        await tester.runAsync(() async {
          final c0 = await startVillage(14);
          if (female) await c0.store.saveProfile(c0.profile.copyWith(look: HeroLook.female));
          c = (await b56.start(store: c0.store as InMemoryRecordStore, login: false)).$1;
        });
        await _page(tester, DungeonScreen(key: UniqueKey(), controller: c, tickInterval: const Duration(milliseconds: 150)));
        await _settle(tester, 3);
        await _tapIf(tester, find.text('던전 열기 · 열쇠 1개'), 4);
        if (find.byType(BattleView).evaluate().isEmpty) {
          await _done(tester);
          continue;
        }
        final bt = tester.widget<BattleView>(find.byType(BattleView)).battle;
        for (var k = 0; k < 120 && !bt.isOver; k++) {
          if (win) {
            bt.foeHp = 1;
            bt.playerHp = bt.playerMaxHp;
          } else {
            bt.playerHp = 1;
          }
          await tester.pump(const Duration(milliseconds: 200));
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
        }
        for (var k = 0; k < 40 && find.byKey(const Key('victoryScene')).evaluate().isEmpty; k++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
          await tester.pump(const Duration(milliseconds: 200));
        }
        await _settle(tester, 3);
        await _mid(tester, find.byKey(const Key('victoryScene')), 0.1);
        await _shot(tester, '${n}_${i}_던전_${win ? '이김' : '짐'}_${female ? '여' : '남'}');
        await _done(tester);
      }
    });
  }
}

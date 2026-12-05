import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Element;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/models/act3_state.dart';
import 'package:isekai_reality/core/models/highland_state.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/data/storage/record_store.dart';
import 'package:isekai_reality/features/act3/act3_screen.dart';
import 'package:isekai_reality/features/act3/ally_screens.dart';
import 'package:isekai_reality/features/village/tavern_screen.dart';
import 'package:isekai_reality/features/act3/lamp_turn_view.dart';
import 'package:isekai_reality/features/battle/battle_view.dart';
import 'package:isekai_reality/features/highland/highland_screen.dart';
import 'package:isekai_reality/features/highland/sky_turn_view.dart';
import 'package:isekai_reality/features/jobs/skill_screen.dart';
import 'package:isekai_reality/features/pets/pet_screen.dart';
import 'package:isekai_reality/theme/top_notice.dart';

import 'batch52_test.dart' as b52;
import 'batch53_test.dart' as b53;
import 'batch56_test.dart' as b56;
import 'batch83_test.dart' as b83;
import 'batch86_test.dart' as t86;
import 'batch92_test.dart' as t92;
import 'batch93_test.dart' as t93;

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
  File('build/screenshots/b93_$name.png')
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

/// 3막 계정 + 모집권 [tickets] · 모험가 [recruits] 명
Future<AppController> _tavern({int tickets = 3, int recruits = 2}) async {
  final c0 = await b53.opened();
  await c0.store.saveJson('act3', c0.act3.copyWith(tickets: tickets + recruits).toJson());
  final c = await _reload(c0);
  for (var i = 0; i < recruits; i++) {
    await c.recruit();
  }
  return c;
}

void main() {
  setUpAll(_loadFonts);
  setUp(() => b56.now = b52.t0);

  for (final d in _devices) {
    final n = d.$1;

    testWidgets('b93 $n: 1 보석 · 진화의 돌', (tester) async {
      _device(tester, d);
      // 등불 보스 결과
      late AppController a;
      late A3Enc enc;
      await tester.runAsync(() async {
        a = await t93.atLamp();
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
      await _shot(tester, '${n}_01_등불보스_결과_보석');
      await _done(tester);
      // 숨은 보스 결과 (처음 · 진화의 돌)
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
      await _shot(tester, '${n}_02_숨은보스_결과_진화의돌');
      await _done(tester);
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
      // 처음 쓰러뜨리면 비문이 먼저 — 닫고 결과
      if (find.text('기록에 남겨 두기').evaluate().isNotEmpty) {
        await tester.tap(find.text('기록에 남겨 두기'));
        await _settle(tester, 6);
      }
      await tester.drag(find.byType(Scrollable).last, const Offset(0, -600));
      await _settle(tester, 4);
      await _shot(tester, '${n}_03_하이랜드수호자_결과_보석');
      await _done(tester);
      // 진화 창: 보석이 모자랄 때 얻는 곳
      late AppController p;
      await tester.runAsync(() async => p = await t92.withPet(PetSpecies.owl, mats: {MaterialId.evoStone.name: 1, MaterialId.gemLight.name: 2}));
      await _page(tester, PetScreen(key: UniqueKey(), controller: p));
      await tester.tap(find.byKey(const Key('petEvolve_p1')));
      await _settle(tester, 5);
      await _shot(tester, '${n}_04_진화창_보석얻는곳');
      await _done(tester);
    });

    testWidgets('b93 $n: 2 주점 동료 · 상세 넘기기', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async => c = await _tavern());
      await _page(tester, TavernScreen(key: UniqueKey(), controller: c, allyTab: true));
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
      await _settle(tester, 3);
      await _shot(tester, '${n}_05_동료카드_데려가기_빼기_NEW');
      final first = c.allies.first;
      await tester.tap(find.byKey(Key('allyRow_${first.id}')));
      await _settle(tester, 6);
      await _shot(tester, '${n}_06_카드눌러_상세_화살표');
      await _done(tester);
      await _page(tester, TavernScreen(key: UniqueKey(), controller: c, allyTab: true));
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
      await _settle(tester, 3);
      await tester.tap(find.byKey(const Key('allyChip_adv')));
      await _settle(tester, 2);
      final adv = c.nameless;
      await tester.tap(find.byKey(Key('allyRow_${adv.first.id}')));
      await _settle(tester, 6);
      await tester.tap(find.byKey(const Key('allyNext')));
      await _settle(tester, 3);
      await _shot(tester, '${n}_07_모험가필터_다음동료');
      await _done(tester);
    });

    testWidgets('b93 $n: 3 새 동료 창 · 모험가 부르기', (tester) async {
      _device(tester, d);
      for (final (left, name) in [(1, '있음'), (0, '없음')]) {
        late AppController c;
        late AllyData a;
        await tester.runAsync(() async {
          c = await _tavern(tickets: left + 1, recruits: 0);
          a = (await c.recruit())!;
          c.watchAd = left == 0 ? null : (_) async => true;
        });
        await _openTap(tester, _opener((ctx) => showDialog<void>(context: ctx, builder: (_) => RecruitResultDialog(controller: c, first: a))));
        if (left == 1) await _shot(tester, '${n}_08_새동료_처음');
        await tester.tap(find.byKey(const Key('recruitRelease')));
        await _settle(tester, 2);
        if (left == 1) await _shot(tester, '${n}_09_정말내보낼까요');
        await tester.tap(find.byKey(const Key('recruitRelease')));
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
        await _settle(tester, 3);
        await _shot(tester, '${n}_1${left == 1 ? 0 : 1}_내보낸뒤_모집권$name');
        await tester.pump(const Duration(seconds: 4));
        await _done(tester);
      }
      // 모험가 부르기: 모집권 0 + 광고 남음 · 있음 + 광고 남음 · 광고 다 봄
      for (final (t, ad, used, name) in [
        (0, true, false, '12_모집권0_광고남음'),
        (2, true, false, '13_모집권있음_광고남음'),
        (0, true, true, '14_광고다봄'),
      ]) {
        late AppController c;
        await tester.runAsync(() async {
          c = await _tavern(tickets: t, recruits: 1);
          c.watchAd = ad ? (_) async => true : null;
          if (used) await c.adTicket();
          if (used) {
            while (c.recruitTickets > 0) {
              await c.recruit();
            }
          }
        });
        await _page(tester, TavernScreen(key: UniqueKey(), controller: c, allyTab: true));
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -900));
        await _settle(tester, 3);
        await _shot(tester, '${n}_$name');
        await _done(tester);
      }
    });

    testWidgets('b93 $n: 4 스킬 포인트', (tester) async {
      _device(tester, d);
      late AppController c;
      late AppController one;
      await tester.runAsync(() async {
        c = await t86.job(30, owned: ['warrior', 'mage'], subs: ['mage'], gold: 5000);
        final s = JobRules.info(JobId.warrior).skills;
        for (var i = 0; i < 3; i++) {
          await c.raiseSkill(s[1]);
        }
        one = await t86.job(25);
        final o = JobRules.info(JobId.warrior).skills;
        // 1점만 남게: 1점 단계부터, 그다음 2점 단계(3점 이상 남을 때)
        var moved = true;
        while (moved && one.skillPointsLeft > 1) {
          moved = false;
          for (final x in o) {
            if (one.skillPointsLeft > 1 && one.canRaiseSkill(x) && JobRules.stepCost(one.skillLevel(x) + 1) == 1) {
              await one.raiseSkill(x);
              moved = true;
            }
          }
          if (!moved) {
            for (final x in o.skip(2)) {
              if (one.skillPointsLeft >= 3 && one.canRaiseSkill(x)) {
                await one.raiseSkill(x);
                moved = true;
                break;
              }
            }
          }
        }
      });
      await _page(tester, SkillScreen(key: UniqueKey(), controller: c));
      await _shot(tester, '${n}_15_스킬_포인트문장');
      await tester.tap(find.byKey(const Key('skillChip_main')));
      await _settle(tester, 3);
      await _mid(tester, find.byKey(Key('skillRaise_${JobRules.info(JobId.warrior).skills[1].name}')));
      await _shot(tester, '${n}_16_3단계뒤_포인트2');
      await _page(tester, SkillScreen(key: UniqueKey(), controller: one));
      await tester.tap(find.byKey(const Key('skillChip_main')));
      await _settle(tester, 3);
      await _mid(tester, find.byKey(Key('skillRaise_${JobRules.info(JobId.warrior).skills[1].name}')));
      await _shot(tester, '${n}_17_포인트1_흐린버튼');
      await _done(tester);
    },
        // 묶음 99 #510 · #514: 펫 · 스킬 화면이 바뀌어 예전 캡처는 쉼 (새 화면은 batch99_shots)
        skip: true);
  }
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

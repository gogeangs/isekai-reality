// 묶음 90 (build/screenshots/b90_*) — 큰 iPhone · SE

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Element;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/models/daily_record.dart';
import 'package:isekai_reality/core/models/vitals.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/data/storage/record_store.dart';
import 'package:isekai_reality/features/act3/act3_screen.dart';
import 'package:isekai_reality/features/act3/act3_town.dart';
import 'package:isekai_reality/features/battle/battle_view.dart';
import 'package:isekai_reality/features/jobs/guild_screen.dart';
import 'package:isekai_reality/features/map/expedition_result.dart';
import 'package:isekai_reality/features/map/expedition_sheet.dart';
import 'package:isekai_reality/features/settings/settings_screen.dart';
import 'package:isekai_reality/features/village/tavern_screen.dart';
import 'package:isekai_reality/theme/top_notice.dart';

import 'batch52_test.dart' as b52;
import 'batch53_test.dart' as b53;
import 'batch56_test.dart' as b56;
import 'batch86_test.dart' as t86;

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
  File('build/screenshots/b90_$name.png')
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

/// 3막 실시간 싸움 화면 (타격감)
Widget _fight(AppController c, Battle b, {String bg = BaldrinRules.dungeonBg}) => Scaffold(
      backgroundColor: const Color(0xFF0B0D26),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: BattleView(
            battle: b,
            fit: true,
            onFinished: () {},
            background: bg,
            tickInterval: const Duration(milliseconds: 900),
            playerName: c.profile.name,
            look: c.profile.look,
            tapFeel: true,
            shake: true,
            vibrate: false,
          ),
        ),
      ),
    );

Battle _battle({double crit = 0, int foeHp = 4000, int foeAtk = 30, bool boss = false, bool telegraphs = true}) => Battle(
      playerMaxHp: 1200,
      playerAttack: 80,
      playerCrit: crit,
      floors: [Foe(monster: boss ? MonsterId.ashHounds : MonsterId.goblinRaider, maxHp: foeHp, attack: foeAtk)],
      rng: math.Random(3),
      heroSkills: true,
      telegraphs: telegraphs,
    );

void main() {
  setUpAll(_loadFonts);
  setUp(() => b56.now = b52.t0);

  for (final d in _devices) {
    final n = d.$1;

    testWidgets('b90 $n: 1 원정 광고', (tester) async {
      _device(tester, d);
      late AppController c;
      final t0 = b52.t0;
      Expedition ex(String id, {bool done = false}) {
        final e = Expedition(
          spawnId: id,
          monster: MonsterId.giantRat.name,
          lat: 37.5,
          lng: 127.0,
          distanceM: 400,
          mpCost: 8,
          startedAt: t0.subtract(const Duration(minutes: 5)),
          arriveAt: t0.add(const Duration(minutes: 5)),
          returnAt: t0.add(const Duration(minutes: 15)),
          petUid: 'p1',
          petName: '부엉',
        );
        return done ? e.withResult(true, reward: const {'exp': 30, 'gold': 40}, baseReward: const {'exp': 30, 'gold': 40}) : e;
      }

      await tester.runAsync(() async {
        final c0 = await b53.opened();
        await c0.store.saveVitals((await c0.store.loadVitals()).copyWith(expeditions: [ex('s1')]));
        c = await _reload(c0);
        c.watchAd = (_) async => true;
      });
      await _page(
          tester,
          Scaffold(
              body: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: ExpeditionStrip(controller: c, open: true, onToggle: () {}),
                  ))));
      await _shot(tester, '${n}_01_원정_시간절반없음');
      final done = ex('s2', done: true);
      await _openTap(tester, _opener((ctx) => showExpeditionResult(ctx, done, '부엉', controller: c)));
      await _shot(tester, '${n}_02_원정결과_두배_오늘0of5');
      await _done(tester);
      await tester.runAsync(() async {
        final today = DailyRecord(date: DateTime(t0.year, t0.month, t0.day), counters: const {'adExpDouble': 5});
        await c.store.upsert(today);
        c = await _reload(c);
        c.watchAd = (_) async => true;
      });
      await _openTap(tester, _opener((ctx) => showExpeditionResult(ctx, done, '부엉', controller: c)));
      await _shot(tester, '${n}_03_원정결과_두배_다씀');
      await _done(tester);
    });

    testWidgets('b90 $n: 2 3막 기력', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async {
        final c0 = await b53.opened();
        await c0.store.saveJson('act3',
            c0.act3.copyWith(energy: 100, firstFight: true, flags: {'volk', 'wallFought'}, choice: 'garen').toJson());
        c = await _reload(c0);
      });
      await _page(tester, Act3Screen(key: UniqueKey(), controller: c));
      await tester.tap(find.byKey(const Key('place_baldrin_ashplain')));
      await _settle(tester, 4);
      await _shot(tester, '${n}_04_지역지도_기력10_싸우기');
      await _page(tester, FortScreen(key: UniqueKey(), controller: c));
      await _shot(tester, '${n}_05_던전층_기력20');
      await _done(tester);
    });

    testWidgets('b90 $n: 3 3막 타격감', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async => c = await b53.opened());
      // 콤보 · 연타!
      var b = _battle(foeHp: 100000, foeAtk: 1, telegraphs: false);
      await _page(tester, _fight(c, b));
      final stage = find.byKey(const Key('battleStage'));
      final at = tester.getCenter(stage) + const Offset(60, -20);
      for (var i = 0; i < 40 && (b.strongNext || b.floorTicks % 4 != 0); i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      for (var i = 0; i < 20 && find.text('8히트').evaluate().isEmpty; i++) {
        await tester.tapAt(at + Offset((i % 3) * 8.0, (i % 2) * 6.0));
        await tester.pump(const Duration(milliseconds: 200));
      }
      await _shot(tester, '${n}_06_콤보_히트');
      for (var i = 0; i < 20 && find.byKey(const Key('feelFlash_연타!')).evaluate().isEmpty; i++) {
        await tester.tapAt(at + Offset((i % 3) * 8.0, (i % 2) * 6.0));
        await tester.pump(const Duration(milliseconds: 200));
      }
      await tester.pump(const Duration(milliseconds: 60));
      await _shot(tester, '${n}_07_연타');
      await tester.pump(const Duration(seconds: 2));
      // 치명!
      b = _battle(crit: 1, foeHp: 100000, foeAtk: 1);
      await _page(tester, _fight(c, b));
      await tester.pump(const Duration(milliseconds: 1000));
      await tester.pump(const Duration(milliseconds: 300));
      await _shot(tester, '${n}_08_치명');
      // 밀려남 (강타)
      b = _battle(foeHp: 100000, foeAtk: 1)..bashCharge = 99;
      await _page(tester, _fight(c, b));
      await tester.tap(find.byKey(const Key('bashButton')));
      await tester.pump(const Duration(milliseconds: 230));
      await _shot(tester, '${n}_09_밀려남');
      // 붉은 테 (큰 공격을 그대로 맞음) · 막았다!
      b = _battle(foeHp: 100000, foeAtk: 140);
      await _page(tester, _fight(c, b));
      for (var i = 0; i < 40 && find.byKey(const Key('feelRedEdge')).evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await _shot(tester, '${n}_10_붉은테');
      b = _battle(foeHp: 100000, foeAtk: 300);
      await _page(tester, _fight(c, b));
      for (var i = 0; i < 60 && !b.strongNext; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pump(const Duration(milliseconds: 650));
      await tester.tapAt(at);
      for (var i = 0; i < 30 && find.byKey(const Key('feelFlash_막았다!')).evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
      await _shot(tester, '${n}_11_막았다');
      // 마지막 일격
      b = _battle(foeHp: 100000, foeAtk: 1);
      await _page(tester, _fight(c, b));
      b.foeHp = 3;
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 250));
      await _shot(tester, '${n}_12_마지막일격');
      await tester.pump(const Duration(seconds: 3));
      await _page(tester, Scaffold(body: SettingsScreen(key: UniqueKey(), controller: c)));
      await tester.scrollUntilVisible(find.byKey(const Key('feelShake')), 200, scrollable: find.byType(Scrollable).first);
      await _mid(tester, find.byKey(const Key('feelShake')));
      await _shot(tester, '${n}_13_설정_화면흔들림');
      await _done(tester);
    });

    testWidgets('b90 $n: 4 주점', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async {
        final c0 = await b53.opened();
        await c0.store.saveJson('act3', c0.act3.copyWith(tickets: 3).toJson());
        c = await _reload(c0);
        await c.recruit();
        await c.recruit();
      });
      await _page(tester, TavernScreen(key: UniqueKey(), controller: c));
      await _shot(tester, '${n}_14_주점_소문전_식사전');
      await tester.tap(find.byKey(const Key('tavernHear')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await _settle(tester, 3);
      await tester.ensureVisible(find.byKey(const Key('eat_stew')));
      await tester.tap(find.byKey(const Key('eat_stew')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await _settle(tester, 4);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 1200));
      await _settle(tester, 3);
      await _shot(tester, '${n}_15_주점_소문뒤_먹은뒤배지');
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -500));
      await _settle(tester, 3);
      await _shot(tester, '${n}_16_주점_메뉴판_소문기록');
      await _page(tester, TavernScreen(key: UniqueKey(), controller: c, allyTab: true));
      await tester.tap(find.byKey(Key('partySlot_${c.partyAllies.last.id}')));
      await _settle(tester, 2);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -260));
      await _settle(tester, 3);
      await _shot(tester, '${n}_17_동료_자리고르기');
      final other = c.allies.firstWhere((a) => !c.act3.party.contains(a.id));
      await tester.tap(find.byKey(Key('partyToggle_${other.id}')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await _settle(tester, 3);
      await _shot(tester, '${n}_18_동료_끼운뒤');
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -800));
      await _settle(tester, 3);
      await _shot(tester, '${n}_19_동료_모집권띠');
      await _done(tester);
      late AppController p;
      await tester.runAsync(() async {
        final (c0, a) = await b56.start();
        await c0.refreshParty();
        await c0.createParty('새벽 산책단');
        a.addMember('ABC234', 'u_star', '별', stepsWeek: 48200);
        a.addMember('ABC234', 'u_moon', '달', stepsWeek: 21500);
        await c0.refreshParty();
        c0.takePartyNotice();
        p = c0;
      });
      await _page(tester, TavernScreen(key: UniqueKey(), controller: p, partyTab: true));
      await _shot(tester, '${n}_20_파티탭');
      await tester.tap(find.byKey(const Key('partyMore')));
      await _settle(tester, 3);
      await _shot(tester, '${n}_21_파티_더보기');
      await _done(tester);
    });

    testWidgets('b90 $n: 5 조합', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async {
        c = await t86.job(22, owned: ['warrior', 'mage', 'blacksmith'], subs: ['mage'], gold: 3000);
        await c.buyBook(JobSkill.bookFirstAid);
      });
      await _page(tester, GuildScreen(key: UniqueKey(), controller: c));
      await _shot(tester, '${n}_22_조합_전투');
      await _mid(tester, find.byKey(const Key('guildJob_warrior')));
      await tester.tap(find.byKey(const Key('guildJob_warrior')));
      await _settle(tester, 3);
      await _shot(tester, '${n}_22b_조합_내직업판');
      await _mid(tester, find.byKey(const Key('guildJob_archer')));
      await tester.tap(find.byKey(const Key('guildJob_archer')));
      await _settle(tester, 3);
      await _shot(tester, '${n}_23_조합_다른직업');
      await tester.tap(find.byKey(const Key('guildTab_craft')));
      await _settle(tester, 3);
      await _mid(tester, find.byKey(const Key('guildJob_blacksmith')));
      await tester.tap(find.byKey(const Key('guildJob_blacksmith')));
      await _settle(tester, 3);
      await _shot(tester, '${n}_24_조합_생산');
      await tester.tap(find.byKey(const Key('guildTab_books')));
      await _settle(tester, 3);
      await _shot(tester, '${n}_25_스킬북');
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -500));
      await _settle(tester, 3);
      await _shot(tester, '${n}_26_스킬북_아래');
      await _done(tester);
      late AppController e;
      await tester.runAsync(() async => e = await t86.job(22, owned: ['warrior'], gold: 100));
      await _page(tester, GuildScreen(key: UniqueKey(), controller: e, glowSub: true));
      await _shot(tester, '${n}_27_보조빈칸');
      await _done(tester);
    });
  }
}

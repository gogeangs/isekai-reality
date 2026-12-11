import 'package:flutter/material.dart' hide Element;
import '../../theme/game_sheet.dart';

import '../battle/bag_rest_block.dart';

import '../../app_controller.dart';
import '../../core/format.dart';
import '../../core/rules/rules.dart';
import '../../theme/app_colors.dart';
import '../../theme/ornaments.dart';
import '../../theme/top_notice.dart';
import '../awakening/awakening_screen.dart' show IllustratedScene, SceneWho;
import '../battle/battle_view.dart';
import '../battle/dungeon_screen.dart' show confirmStopResting;
import '../battle/hero_rig.dart';
import '../bulssi/bulssi_bubble.dart';
import '../bulssi/spirit_art.dart' show SpiritMood;
import '../smithy/equipment_view.dart';
import '../village/tavern_screen.dart';
import 'act3_town.dart';
import 'lamp_turn_view.dart';
import 'cart_mission.dart';
import '../../data/sound/bgm.dart';
import 'region_screens.dart';

part 'act3_screen/place.dart';
part 'act3_screen/journal.dart';
part 'act3_screen/battle.dart';

/// 3막에 들어간다 (마을의 다리 · 지도 「여정」): 처음이면 다리 장면부터
Future<void> openJourney(BuildContext context, AppController c) async {
  if (c.bridgeScenePending) {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => BridgeSceneScreen(controller: c)));
    if (!context.mounted || !c.act3Open) return;
  }
  if (!c.act3Open) {
    showTopNotice(context, c.act2.kingDone ? 'Lv.${Act3Rules.openLevel}에 다리를 건널 수 있어요' : '아직 다리가 놓이지 않았어요',
        icon: Icons.lock_rounded);
    return;
  }
  await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => Act3Screen(controller: c)));
}

/// 처음 다리를 건너는 장면: 리안 · 가렌 · 첫 펫. 끝나면 3막이 열림
class BridgeSceneScreen extends StatefulWidget {
  const BridgeSceneScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<BridgeSceneScreen> createState() => _BridgeSceneScreenState();
}

class _BridgeSceneScreenState extends State<BridgeSceneScreen> {
  AppController get c => widget.controller;
  int _line = 0;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    Bgm.instance.push(this, BgmTrack.story);
    c.holdNoticesWhile(true);
  }

  @override
  void dispose() {
    c.holdNoticesWhile(false);
    Bgm.instance.pop(this);
    super.dispose();
  }

  Future<void> _next() async {
    if (_line < Act3Rules.bridgeScene.length - 1) {
      setState(() => _line++);
      return;
    }
    if (_done) return;
    _done = true;
    await c.openAct3();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final (who, line) = Act3Rules.bridgeScene[_line];
    final speaker = switch (who) {
      'lian' => '리안',
      'garen' => '가렌',
      _ => c.firstPet?.name ?? c.voicePet?.name ?? '펫',
    };
    return PopScope(
      canPop: _done,
      child: Scaffold(
        key: const Key('bridgeScene'),
        backgroundColor: AppColors.deepNight,
        body: IllustratedScene(
          key: ValueKey('bridge$_line'),
          image: Act3Rules.bridgeImage,
          speaker: speaker,
          who: switch (who) {
            'lian' => const SceneWho.face('assets/images/npc_lian.webp'),
            'garen' => const SceneWho.face('assets/images/npc_garen.webp'),
            _ => SceneWho.petOr(c.firstPet ?? c.voicePet),
          },
          line: line,
          lineKey: 'bridge-$_line',
          onNext: _next,
        ),
      ),
    );
  }
}

/// 3막 화면: 위 여정 기력 · 데려가는 동료 / 지도 · 일지 · 세계 / 아래 다음 지역 길
class Act3Screen extends StatefulWidget {
  const Act3Screen({super.key, required this.controller, this.tab = 0});

  final AppController controller;
  final int tab;

  @override
  State<Act3Screen> createState() => _Act3ScreenState();
}

class _Act3ScreenState extends State<Act3Screen> {
  AppController get c => widget.controller;
  late int _tab = widget.tab;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _pending());
  }

  /// 지역에 처음 온 장면 · 미뤄 둔 큰 고르기 · 3막 끝 장면
  Future<void> _pending() async {
    final r = c.regionNow;
    if (!mounted) return;
    if (r != null && c.regionArrivePending(r)) await showRegionArrive(context, c, r);
    if (!mounted) return;
    if (r != null && c.regionChoicePending(r) && r.choice.afterLamp) {
      await afterRegionLamp(context, c, r);
    } else if (c.act3EndPending) {
      await Navigator.of(context)
          .push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => Act3EndScreen(controller: c)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    return Scaffold(
      key: const Key('act3Screen'),
      backgroundColor: AppColors.deepNight,
      body: ListenableBuilder(
        listenable: c,
        builder: (context, _) => NightBackground(
          child: Padding(
            padding: EdgeInsets.fromLTRB(12, pad.top + 6, 12, pad.bottom + 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                OrnateTopBar(title: c.currentRegion.name, onBack: () => Navigator.of(context).maybePop()),
                const SizedBox(height: 6),
                _topBar(),
                const SizedBox(height: 8),
                Row(children: [
                  for (final (i, t) in const ['지도', '일지', '세계'].indexed) ...[
                    if (i > 0) const SizedBox(width: 6),
                    Expanded(
                      child: ChoiceChip(
                        key: Key('act3Tab_$i'),
                        label: SizedBox(width: double.infinity, child: Text(t, textAlign: TextAlign.center)),
                        selected: _tab == i,
                        onSelected: (_) => setState(() => _tab = i),
                      ),
                    ),
                  ],
                ]),
                const SizedBox(height: 8),
                Expanded(
                  child: switch (_tab) {
                    0 => _RegionMap(controller: c),
                    1 => _Journal(
                        controller: c,
                        onGo: (id) {
                          setState(() => _tab = 0);
                          showPlaceSheet(context, c, id);
                        }),
                    _ => _WorldMap(controller: c),
                  },
                ),
                const SizedBox(height: 6),
                _roadBar(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _topBar() {
    final e = c.journeyEnergy;
    // 램프 아이콘 · 막대를 누르면 채우는 법 · 쓰는 곳 안내
    return Row(children: [
      Expanded(
        child: GestureDetector(
          key: const Key('act3EnergyTap'),
          behavior: HitTestBehavior.opaque,
          onTap: _energyInfo,
          child: Row(children: [
            Image.asset(Act3Rules.energyImage,
                width: 30,
                height: 30,
                errorBuilder: (_, __, ___) =>
                    const Icon(Icons.local_fire_department_rounded, color: AppColors.goldBright)),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('여정 기력 $e / ${Act3Rules.energyMax}',
                      key: const Key('act3Energy'),
                      style: const TextStyle(color: AppColors.text, fontSize: 12, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 3),
                  GlowBar(
                      ratio: e / Act3Rules.energyMax, colors: const [Color(0xFF7FD6FF), Color(0xFF3B8DD6)], height: 8),
                  // #554 지난 지역에서는 여정 기력이 차지 않음
                  if (c.inPastRegion)
                    const Padding(
                      padding: EdgeInsets.only(top: 3),
                      child: Text('지난 지역 · 기력이 차지 않아요',
                          key: Key('act3PastRegion'), style: TextStyle(color: AppColors.textMuted, fontSize: 11)),
                    ),
                ],
              ),
            ),
          ]),
        ),
      ),
      if (c.lunchCount > 0) ...[
        const SizedBox(width: 6),
        GestureDetector(
          key: const Key('eatLunch'),
          onTap: () async {
            if (c.inPastRegion) {
              showTopNotice(context, '지난 지역에서는 쓸 수 없어요');
              return;
            }
            final ok = await c.eatLunch();
            if (!mounted) return;
            showTopNotice(context, ok ? '마르타의 도시락을 먹었어요 · 여정 기력 +${BaldrinRules.lunchEnergy}' : '여정 기력이 가득해요');
          },
          child: Stack(clipBehavior: Clip.none, children: [
            Image.asset(BaldrinRules.lunchImage,
                width: 34,
                height: 34,
                errorBuilder: (_, __, ___) => const Icon(Icons.lunch_dining_rounded, color: AppColors.goldBright)),
            Positioned(
              right: -4,
              bottom: -4,
              child: Text('${c.lunchCount}',
                  style: const TextStyle(color: AppColors.goldBright, fontSize: 11, fontWeight: FontWeight.w900)),
            ),
          ]),
        ),
      ],
      const SizedBox(width: 10),
      // 데려가는 동료 (누르면 「아르카 마을 주점에서 바꿀 수 있어요」)
      for (final a in c.partyAllies)
        Padding(
          padding: const EdgeInsets.only(left: 4),
          child: GestureDetector(
            key: Key('act3Ally_${a.id}'),
            onTap: () => _partyDialog(),
            child: AllyFace(look: c.allyLook(a), size: 38),
          ),
        ),
    ]);
  }

  /// 여정 기력 안내 (아스트라 · 길드 · 지팡이 보너스는 숨김)
  Future<void> _energyInfo() => showDialog<void>(
        context: context,
        builder: (d) => GameAlert(
          key: const Key('act3EnergyInfo'),
          title: Text('여정 기력 ${c.journeyEnergy} / ${Act3Rules.energyMax}',
              key: const Key('act3EnergyInfoTitle'), style: AppText.title(18)),
          content: ListenableBuilder(
            listenable: c,
            builder: (_, __) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('채우는 법', style: AppText.group(size: 15, color: AppColors.goldBright)),
                const SizedBox(height: 4),
                EnergyInfoLine(
                    key: const Key('energyInfoSteps'),
                    text: '${comma(Act3Rules.energyStepUnit)}보 걸으면 +${Act3Rules.energyPerStep}'),
                EnergyInfoLine(
                    key: const Key('energyInfoInn'),
                    text: '피난민 야영지 천막 여관 · 하루 한 번 +${BaldrinRules.innEnergy}',
                    tag: c.innEnergyToday ? '아직' : '오늘 받음',
                    tagOn: c.innEnergyToday),
                if (c.martaChosen)
                  EnergyInfoLine(
                      key: const Key('energyInfoLunch'),
                      text: '마르타의 도시락 +${BaldrinRules.lunchEnergy} · 가진 수 ${c.lunchCount}'),
                const SizedBox(height: 10),
                Text('쓰는 곳', style: AppText.group(size: 15, color: AppColors.goldBright)),
                const SizedBox(height: 4),
                EnergyInfoLine(
                    key: const Key('energyInfoUse'),
                    text: '필드 사냥 ${Act3Rules.energyField} · 던전 한 층 · 숨은 보스 ${Act3Rules.energyFloor}'),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d), child: const Text('닫기')),
          ],
        ),
      );

  Future<void> _partyDialog() => showDialog<void>(
        context: context,
        builder: (d) => GameAlert(
          key: const Key('act3PartyDialog'),
          title: Text('데려가는 동료', style: AppText.title(18)),
          content: const KText('동료는 아르카 마을 주점에서 바꿀 수 있어요.', style: TextStyle(color: AppColors.text, height: 1.45)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d), child: const Text('닫기')),
            TextButton(
              key: const Key('act3GoTavern'),
              onPressed: () {
                Navigator.pop(d);
                Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => TavernScreen(controller: c, allyTab: true)));
              },
              child: const Text('주점으로 가기'),
            ),
          ],
        ),
      );

  Widget _roadBar() {
    final r = c.road;
    final next = r.next;
    if (next == null || c.regionReached(next.id)) {
      return OrnatePanel(
        key: const Key('act3Road'),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: KText(
            c.act3Done
                ? '다섯 등불이 모두 켜졌어요. 「세계」에서 지역을 골라 오갈 수 있어요.'
                : next == null
                    ? '마지막 지역이에요. 성소의 등불을 켜면 3막이 끝나요.'
                    : '「세계」에서 이미 가 본 지역이에요.',
            style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
      );
    }
    final clues = c.cluesFound;
    return OrnatePanel(
      key: const Key('act3Road'),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            // 「○○ 가는 길 · 길의 단서 ○ / 3」 + 단서 칸 3개 (누르면 단서 창) · 아래 「또는 걸어서」 막대
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                GestureDetector(
                  key: const Key('act3ClueTap'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => showClueSheet(context, c),
                  child: Row(children: [
                    Expanded(
                      // 두 줄: 「○○ 가는 길」 · 「길의 단서 ○ / 3」 (말줄임 없이)
                      child: Column(
                          key: const Key('act3ClueLine'),
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${next.name} 가는 길',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: AppColors.text, fontSize: 13, fontWeight: FontWeight.w800)),
                            Text('길의 단서 $clues / ${Act3Rules.clueCount}',
                                style: const TextStyle(color: AppColors.goldBright, fontSize: 12, fontWeight: FontWeight.w700)),
                          ]),
                    ),
                    for (var n = 1; n <= Act3Rules.clueCount; n++)
                      Padding(
                        padding: const EdgeInsets.only(left: 3),
                        child: _ClueBox(found: c.clueFound(n), size: 22, key: Key('clueBox_$n')),
                      ),
                  ]),
                ),
                const SizedBox(height: 5),
                GestureDetector(
                  key: const Key('act3RoadTap'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => showRoadSheet(context, c),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      const Icon(Icons.directions_walk_rounded, color: AppColors.textMuted, size: 14),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text('또는 걸어서 ${comma(r.steps.clamp(0, r.need))} / ${comma(r.need)}보',
                            style: const TextStyle(color: AppColors.textMuted, fontSize: 11)),
                      ),
                    ]),
                    const SizedBox(height: 3),
                    GlowBar(ratio: r.steps / r.need, colors: BarColors.exp, height: 4),
                  ]),
                ),
              ]),
            ),
            const SizedBox(width: 8),
            // 마차 임무 (탐색 · 호위)
            CartChip(controller: c, onChanged: () => setState(() {})),
          ]),
          if (c.canEnterNext) ...[
            const SizedBox(height: 6),
            GoldButton(
              key: const Key('enterRegion'),
              label: '「${next.name}」으로 들어가기',
              height: 42,
              fontSize: 16,
              onPressed: () async {
                final reg = await c.enterNextRegion();
                if (reg == null || !mounted) return;
                setState(() => _tab = 0);
                await showRegionArrive(context, c, reg);
              },
            ),
          ] else if (r.steps >= r.need || clues >= Act3Rules.clueCount) ...[
            const SizedBox(height: 4),
            KText(
                !c.regionLit(c.currentRegion.id)
                    ? '길을 찾았어요. 이 지역 등불을 켜면 들어갈 수 있어요.'
                    : '길을 찾았어요. Lv.${next.level}이 되면 들어갈 수 있어요.',
                style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
          ],
        ],
      ),
    );
  }
}

/// 단서 칸 하나 (찾은 칸 금색)
class _ClueBox extends StatelessWidget {
  const _ClueBox({super.key, required this.found, this.size = 22});

  final bool found;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: found ? kGoldGradient : null,
          color: found ? null : const Color(0x331A1424),
          border: Border.all(color: found ? AppColors.goldBright : const Color(0xFF47507E)),
          boxShadow: found ? [BoxShadow(color: AppColors.goldBright.withValues(alpha: 0.5), blurRadius: 6)] : null,
        ),
        child: Icon(found ? Icons.explore_rounded : Icons.help_outline_rounded,
            size: size * 0.66, color: found ? AppColors.goldInk : const Color(0xFF6A72A8)),
      );
}

/// 단서 창 — 단서마다 찾았는지만 (어디서 찾는지는 보이지 않음)
Future<void> showClueSheet(BuildContext context, AppController c) => showGameSheet<void>(
      context: context,
      builder: (sheet) {
        final next = c.road.next;
        return Padding(
          key: const Key('clueSheet'),
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(next == null ? '길의 단서' : '${next.name} 가는 길', style: AppText.title(18)),
            const SizedBox(height: 4),
            const KText('단서 셋을 찾으면 다음 지역으로 가는 길이 열려요.',
                style: TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
            const SizedBox(height: 12),
            for (var n = 1; n <= Act3Rules.clueCount; n++)
              Container(
                key: Key('clueRow_$n'),
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                decoration: BoxDecoration(
                  color: const Color(0xE61C2140),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: c.clueFound(n) ? AppColors.gold : const Color(0xFF3E4475)),
                ),
                child: Row(children: [
                  _ClueBox(found: c.clueFound(n), size: 30),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text('단서 $n',
                        style: const TextStyle(color: AppColors.text, fontSize: 14, fontWeight: FontWeight.w800)),
                  ),
                  Text(c.clueFound(n) ? '찾았어요' : '아직',
                      style: TextStyle(
                          color: c.clueFound(n) ? AppColors.goldBright : AppColors.textMuted,
                          fontSize: 13,
                          fontWeight: FontWeight.w700)),
                ]),
              ),
          ]),
        );
      },
    );

/// 「또는 걸어서」 창 — 오늘 채운 걸음 (걷기 · 싸움 · 마차)
Future<void> showRoadSheet(BuildContext context, AppController c) => showGameSheet<void>(
      context: context,
      builder: (sheet) {
        final r = c.road;
        final today = c.roadToday;
        return Padding(
          key: const Key('roadSheet'),
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('또는 걸어서', style: AppText.title(18)),
            const SizedBox(height: 4),
            const KText('단서를 다 못 찾아도 이만큼 가면 다음 지역이 열려요. 걷기 · 싸움 · 마차로 채워요.',
                style: TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
            const SizedBox(height: 8),
            Text('${comma(r.steps.clamp(0, r.need))} / ${comma(r.need)}보',
                style: const TextStyle(color: AppColors.goldBright, fontSize: 13, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            GlowBar(ratio: r.need == 0 ? 0 : r.steps / r.need, colors: BarColors.exp, height: 7),
            const SizedBox(height: 12),
            Text('오늘 · ${[for (final k in Act3Rules.roadSources) '${Act3Rules.roadSourceName(k)} ${comma(today[k] ?? 0)}'].join(' · ')}',
                key: const Key('roadToday'),
                style: const TextStyle(color: AppColors.text, fontSize: 13.5, fontWeight: FontWeight.w700)),
          ]),
        );
      },
    );

/// 단서 셋이 다 모였을 때 큰 알림
Future<void> showRoadFound(BuildContext context, String line) => showDialog<void>(
      context: context,
      barrierColor: const Color(0xAA05060F),
      builder: (d) => Dialog(
        key: const Key('roadFound'),
        backgroundColor: Colors.transparent,
        child: OrnatePanel(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var n = 0; n < Act3Rules.clueCount; n++)
                const Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: _ClueBox(found: true, size: 36)),
            ]),
            const SizedBox(height: 14),
            Text(line, textAlign: TextAlign.center, style: AppText.title(19)),
            const SizedBox(height: 6),
            const KText('지도 아래에서 다음 지역으로 떠날 수 있어요.',
                textAlign: TextAlign.center, style: TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
            const SizedBox(height: 14),
            GoldButton(label: '좋아요', height: 44, onPressed: () => Navigator.of(d).pop()),
          ]),
        ),
      ),
    );

/// 동료 얼굴 (이야기 동료는 얼굴 그림, 이름 없는 동료는 직업 색 동그라미)
class AllyFace extends StatelessWidget {
  const AllyFace({super.key, required this.look, this.size = 40});

  final ({String? art, String? face, int color}) look;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = Color(look.color);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: 0.3),
        border: Border.all(color: AppColors.goldBright, width: 1.4),
      ),
      child: ClipOval(
        child: look.face == null
            ? Icon(Icons.person_rounded, color: color, size: size * 0.7)
            : Image.asset(look.face!,
                fit: BoxFit.cover,
                // 직업 그림(전신)은 얼굴 쪽만
                alignment: look.face!.contains('ally_job_') ? const Alignment(0, -0.8) : Alignment.center,
                errorBuilder: (_, __, ___) => Icon(Icons.person_rounded, color: color, size: size * 0.7)),
      ),
    );
  }
}

/// 지역 지도: 그림 위에 장소 아이콘 (눌러서 이동)
class _RegionMap extends StatelessWidget {
  const _RegionMap({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final r = c.currentRegion;
    return LayoutBuilder(builder: (context, box) {
      const ratio = 1024 / 1536;
      var w = box.maxWidth, h = w / ratio;
      if (h > box.maxHeight) {
        h = box.maxHeight;
        w = h * ratio;
      }
      return Center(
        child: SizedBox(
          key: const Key('regionMap'),
          width: w,
          height: h,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Stack(children: [
              Positioned.fill(
                child: Image.asset(r.map,
                    fit: BoxFit.cover, errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFF2A2C4A))),
              ),
              for (final p in r.places)
                Positioned(
                  left: p.x * w - 44,
                  top: p.y * h - 26,
                  width: 88,
                  child: _PlaceMark(
                      place: p,
                      name: placeName(c, p),
                      alert: placeAlert(c, p.id),
                      onTap: () => showPlaceSheet(context, c, p.id)),
                ),
            ]),
          ),
        ),
      );
    });
  }
}

/// 장소 아이콘 위 「!」 (할 이야기 · 보고할 퀘스트가 있는 곳)
bool placeAlert(AppController c, String id) => switch (id) {
      'baldrin_town' => c.volkTalkPending ||
          [for (final q in SideQuest.values) c.sideReady(q)].any((x) => x) ||
          Resident.values.any((r) => c.residentOffer(r) != null),
      'baldrin_ashplain' => c.mainStep == 0,
      'baldrin_wallroad' => c.wallPending,
      'baldrin_wolfhill' => c.nestPending,
      'baldrin_fort' => c.dungeonOpen && !c.baldrinLit,
      'baldrin_windden' => c.denOpen && !c.denCleared,
      _ => _regionAlert(c, id),
    };

bool _regionAlert(AppController c, String id) {
  final r = RegionRules.byPlace(id);
  if (r == null) return false;
  final p = Act3Rules.place(id);
  final step = c.regionStep(r);
  return switch (p?.kind) {
    SpotKind.town => c.regionTalkPending(r) ||
        r.quests.any((q) => c.questReady(q)) ||
        r.residents.any((x) => c.regionOffer(r, x) != null) ||
        c.regionAllyOffers(r).isNotEmpty,
    SpotKind.dungeon => c.regionDungeonOpen(r) && !c.regionLit(r.region),
    SpotKind.hidden => c.regionHiddenOpen(r) && !c.regionHiddenCleared(r),
    _ => (step == 0 && id == r.mains.first.place) ||
        (id == r.eventPlace && (c.regionEventPending(r) || (c.regionChoicePending(r) && !r.choice.afterLamp))),
  };
}

class _PlaceMark extends StatelessWidget {
  const _PlaceMark({required this.place, required this.name, required this.onTap, this.alert = false});

  final PlaceInfo place;
  final String name;
  final bool alert;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final icon = switch (place.kind) {
      SpotKind.town => Icons.holiday_village_rounded,
      SpotKind.field => Icons.landscape_rounded,
      SpotKind.dungeon => Icons.fort_rounded,
      SpotKind.hidden => Icons.help_outline_rounded,
    };
    return GestureDetector(
      key: Key('place_${place.id}'),
      onTap: onTap,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xE6141638),
            border: Border.all(color: AppColors.goldBright, width: 1.4),
            boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 6)],
          ),
          child: Stack(clipBehavior: Clip.none, children: [
            Center(child: Icon(icon, size: 19, color: AppColors.goldBright)),
            if (alert)
              Positioned(
                right: -4,
                top: -6,
                child: Container(
                  key: Key('placeAlert_${place.id}'),
                  width: 16,
                  height: 16,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(color: Color(0xFFE0533F), shape: BoxShape.circle),
                  child:
                      const Text('!', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900)),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 2),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
          decoration: BoxDecoration(
            color: const Color(0xD9101024),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppColors.text, fontSize: 10.5, fontWeight: FontWeight.w800)),
        ),
      ]),
    );
  }
}

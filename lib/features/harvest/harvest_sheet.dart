import 'dart:async';
import 'dart:math' as math;
import '../../theme/game_sheet.dart';

import 'package:flutter/material.dart' hide Element;

import '../../app_controller.dart';
import '../../core/models/fetch_trip.dart';
import '../../core/rules/rules.dart';
import '../../theme/app_colors.dart';
import '../../theme/ornaments.dart';
import '../town/material_view.dart';
import 'harvest_games.dart';
import '../bulssi/bulssi_bubble.dart';
import '../../theme/top_notice.dart';
import '../../core/format.dart';
import '../jobs/job_skill_bar.dart';
import '../pets/pet_art.dart';
import '../village/face_pick.dart';

String harvestReason(HarvestCheck c) => switch (c) {
      HarvestCheck.ok => '',
      HarvestCheck.far => '가까이 가야 채집할 수 있어요',
      HarvestCheck.empty => '다 캤어요. 시간이 지나면 다시 차올라요',
      HarvestCheck.moving => '멈춰야 할 수 있어요',
      HarvestCheck.noTool => '도구가 닳았어요. 고치면 다시 할 수 있어요',
      HarvestCheck.passenger => '차 안에서는 할 수 없어요',
    };

String _left(Duration d) =>
    d.inMinutes >= 60 ? '${d.inHours}시간 ${d.inMinutes % 60}분' : '${d.inMinutes + 1}분';

/// 지도에서 채집 자리를 눌렀을 때
Future<void> showHarvestSheet(
    BuildContext context, AppController c, HarvestSpot spot) async {
  // 길 찾기 보물 상자 (도구 없이 연다)
  if (c.isTreasure(spot)) return _showTreasure(context, c, spot);
  // 새로 시작한 사람은 채집 도구를 만들어야 채집할 수 있다
  if (c.harvestNeedsTool) {
    final name = HarvestRules.toolName(spot.info.tool);
    showTopNotice(context, '${josa(name, '이/가')} 필요해요. 대장간에서 만들 수 있어요',
        icon: Icons.handyman_rounded);
    return;
  }
  return showGameSheet<void>(
      context: context,
      builder: (sheet) => HarvestSheet(controller: c, spot: spot),
    );
}

class HarvestSheet extends StatelessWidget {
  const HarvestSheet({super.key, required this.controller, required this.spot});

  final AppController controller;
  final HarvestSpot spot;

  Future<void> _go(BuildContext context, HarvestGrade grade,
      {Map<MaterialId, int>? done}) async {
    final c = controller;
    final mats = done ?? await c.harvestAt(spot, grade);
    if (!context.mounted || mats == null) return;
    final line = [
      for (final e in mats.entries) '${Materials.info(e.key).name} +${e.value}',
    ].join(', ');
    showTopNotice(context, grade == HarvestGrade.quick
            ? '채집했어요! $line'
            : '${gradeLabel(grade)} $line');
    // 고대 유물: 옛 이야기 한 조각
    final lore = c.lastRelicLore;
    if (spot.kind == HarvestKind.relic && lore != null) {
      showTopNotice(context, '옛 이야기 · $lore',
          icon: Icons.menu_book_rounded, duration: const Duration(seconds: 6));
    }
    // 고대 유물 예언 조각 (처음 세 번)
    final piece = c.takeProphecy();
    if (piece != null && context.mounted) {
      await showProphecy(context, piece);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final c = controller;
          final info = spot.info;
          final charges = c.harvestCharges(spot);
          final refill = c.harvestRefill(spot);
          final quick = c.canHarvest(spot);
          final game = c.canHarvest(spot, minigame: true);
          final dur = c.toolDurability(info.tool);
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [
                    MaterialIcon(info.base, size: 56),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(info.name, style: AppText.title(19)),
                          const SizedBox(height: 2),
                          Row(children: [
                            const Text('남은 횟수 ',
                                style: TextStyle(
                                    color: AppColors.goldBright, fontSize: 14)),
                            GlyphDots(
                                filled: charges,
                                total: HarvestRules.maxCharges,
                                size: 11),
                            if (refill != null)
                              Flexible(
                                child: Text(' · ${_left(refill)} 뒤 하나 더',
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        color: AppColors.goldBright,
                                        fontSize: 14)),
                              ),
                          ]),
                          Text(
                              switch (spot.kind) {
                                HarvestKind.mushroom => '그늘버섯·독버섯이 늘 나오고, 가끔 달빛 버섯',
                                HarvestKind.flower => '계절 꽃잎이 늘 나오고, 가끔 햇살 꽃가루·바람꽃',
                                HarvestKind.gem => '원석 조각이 늘 나오고, 가끔 속성 보석',
                                _ => '${Materials.info(info.base).name}이(가) 늘 나오고, 가끔 ${Materials.info(info.rare).name}',
                              },
                              style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                        ],
                      ),
                    ),
                  ]),
                  const SizedBox(height: 14),
                  // 풍요의 손길 · 발굴
                  JobSkillBar(controller: c, places: [
                    spot.kind == HarvestKind.relic
                        ? SkillPlace.relic
                        : SkillPlace.harvest,
                  ]),
                  GoldButton(
                    key: const Key('harvestQuick'),
                    label: '빠른 채집',
                    onPressed: quick == HarvestCheck.ok
                        ? () => _go(context, HarvestGrade.quick)
                        : null,
                  ),
                  if (quick != HarvestCheck.ok)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(harvestReason(quick),
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                    ),
                  const SizedBox(height: 10),
                  Opacity(
                    opacity: game == HarvestCheck.ok ? 1 : 0.45,
                    child: FrameButton(
                      key: const Key('harvestGame'),
                      label: '미니게임 · ${info.game}',
                      onPressed: game == HarvestCheck.ok
                          ? () async {
                              final tier = c.toolTier(info.tool);
                              final r = await Navigator.of(context)
                                  .push<HarvestGameResult>(MaterialPageRoute(
                                      builder: (_) => HarvestGameScreen(
                                            kind: spot.kind,
                                            ease: c.harvestEase(spot.kind),
                                            toolAsset:
                                                'tool_${info.tool.name}_${tier.name}',
                                            toolName: '${tier.label} ${info.toolName}',
                                            base: info.base,
                                            oreHard: c.oreHardness,
                                            oreRock: HarvestRules.oreRock(c.oreAct),
                                            first: c.harvestGameFirst(spot.kind),
                                            streak: c.harvestKindStreak(spot.kind),
                                            vibrate: c.vibrate,
                                            sound: c.sound,
                                            onStart: () =>
                                                c.markHarvestGameSeen(spot.kind),
                                            // 결과 연출에서 받은 재료를 보여 주려고 화면 안에서 채집을 마친다
                                            resolve: (p) => c.harvestAt(
                                                spot, p.grade,
                                                rare: p.rare),
                                          )));
                              if (r == null || !context.mounted) return;
                              // 「그만두기」 → 빠른 채집
                              if (r.quit) {
                                await _go(context, HarvestGrade.quick);
                              } else if (r.mats != null) {
                                await _go(context, r.grade, done: r.mats);
                              }
                            }
                          : null,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                      game == HarvestCheck.ok || game == quick
                          ? '${c.toolTier(info.tool).label} ${info.toolName} 내구도 $dur / ${c.toolMaxOf(info.tool)} · 잘하면 더 많이, 귀한 재료도 잘 나와요'
                          : harvestReason(game),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                ],
              ),
            ),
          );
        },
      );
}

/// 채집 도구 속성 고르기 (대장간 수리 화면의 도구 창에서). 빛나는 속성 코어가 있는 속성만 (금화 100)
Future<void> pickToolElement(BuildContext context, AppController c, HarvestTool t) async {
  final options = [
    for (final e in Element.values)
      if (c.player.materialCount(EquipmentRules.imbueCore(e)) > 0) e,
  ];
  final picked = await showDialog<Element>(
    context: context,
    builder: (d) => GameAlert(
      title: Text('${HarvestRules.toolName(t)}에 속성 입히기', style: AppText.dialogTitle(19)),
      content: options.isEmpty
          ? KText('빛나는 속성 코어가 있어야 해요. 공방 「가공」에서 만들 수 있어요.', style: AppText.body())
          : Column(mainAxisSize: MainAxisSize.min, children: [
              KText('빛나는 속성 코어 1개 + 금화 ${EquipmentRules.imbueGold}. 그 속성의 귀한 재료가 더 잘 나와요.',
                  style: AppText.desc(size: 12)),
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final e in options)
                  ActionChip(
                    key: Key('toolElement_${e.name}'),
                    label: Text(e.label),
                    onPressed: () => Navigator.of(d).pop(e),
                  ),
              ]),
            ]),
      actions: [
        TextButton(onPressed: () => Navigator.of(d).pop(), child: const Text('닫기')),
      ],
    ),
  );
  if (picked == null) return;
  final ok = await c.imbueTool(t, picked);
  if (context.mounted) {
    showTopNotice(context, ok ? '${HarvestRules.toolName(t)}에 ${picked.label} 속성을 입혔어요!' : '금화나 코어가 모자라요.');
  }
}

/// 예언 조각: 양피지가 펼쳐지고 → 글귀 → 정령 한마디
Future<void> showProphecy(BuildContext context, int index) =>
    showDialog<void>(
      context: context,
      barrierColor: const Color(0xCC05060F),
      builder: (d) => _ProphecyView(index: index),
    );

class _ProphecyView extends StatefulWidget {
  const _ProphecyView({required this.index});

  final int index;

  @override
  State<_ProphecyView> createState() => _ProphecyViewState();
}

class _ProphecyViewState extends State<_ProphecyView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1800))
    ..forward();

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (text, spirit) = HarvestRules.prophecy[widget.index];
    final w = math.min(340.0, MediaQuery.sizeOf(context).width - 32);
    return Center(
      child: Material(
        type: MaterialType.transparency,
        child: AnimatedBuilder(
          animation: _a,
          builder: (context, _) {
            // 0~0.35 양피지가 옆으로 펼쳐짐 · 0.35~0.7 글귀 · 0.7~ 정령 한마디
            final open = Curves.easeOutCubic
                .transform((_a.value / 0.35).clamp(0.0, 1.0));
            final textIn = ((_a.value - 0.35) / 0.35).clamp(0.0, 1.0);
            final spiritIn = ((_a.value - 0.7) / 0.3).clamp(0.0, 1.0);
            return Column(mainAxisSize: MainAxisSize.min, children: [
              Text('예언 조각 ${widget.index + 1}',
                  key: const Key('prophecyTitle'),
                  style: AppText.title(15, color: AppColors.goldBright)),
              const SizedBox(height: 8),
              ClipRect(
                child: Align(
                  widthFactor: 0.15 + 0.85 * open,
                  child: ParchmentSheet(
                    width: w,
                    
                    child: Opacity(
                      opacity: textIn,
                      child: Text(text,
                          key: const Key('prophecyText'),
                          textAlign: TextAlign.center,
                          style: AppText.title(17, color: const Color(0xFF3A2614)).copyWith(height: 1.6)),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Opacity(
                opacity: spiritIn,
                child: SizedBox(
                    width: w,
                    child: BulssiBubble(
                        key: const Key('prophecySpirit'), line: spirit, size: 48)),
              ),
              const SizedBox(height: 10),
              Opacity(
                opacity: spiritIn,
                child: TextButton(
                  key: const Key('prophecyClose'),
                  onPressed: spiritIn < 1 ? null : () => Navigator.pop(context),
                  child: const Text('기록에 남겨 두기'),
                ),
              ),
            ]);
          },
        ),
      ),
    );
  }
}


/// 길 찾기 보물 상자
Future<void> _showTreasure(
        BuildContext context, AppController c, HarvestSpot spot) =>
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.night,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
          child: ListenableBuilder(
            listenable: c,
            builder: (context, _) {
              final p = c.lastPoint;
              final near = p != null &&
                  spot.point.distanceTo(p) <= HarvestRules.reachM;
              // 등불을 켠 3막 지역 재료
              final reg = c.regionOfSpot(spot);
              final title = reg == null ? '숨은 보물 상자' : '${Act3Rules.region(reg.region).name}의 재료';
              // #598 설명은 한 문장으로
              final sub = reg == null ? '길 찾기로 찾은, 금화와 재료가 든 상자예요.' : '등불이 켜진 저쪽 세계에서 흘러온 재료예요.';
              // #577 지역 재료면 지도와 같은 재료 그림 (상자는 금화)
              final art = reg == null ? 'assets/images/icon_gold.webp' : 'assets/images/mat_${reg.mapMat.name}.webp';
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [
                    Image.asset(art,
                        key: const Key('treasureArt'),
                        width: 52,
                        height: 52,
                        errorBuilder: (_, __, ___) =>
                            Image.asset('assets/images/icon_gold.webp', width: 52, height: 52)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: AppText.title(19)),
                          const SizedBox(height: 4),
                          Text(sub,
                              style: const TextStyle(
                                  color: AppColors.textMuted, fontSize: 13)),
                        ],
                      ),
                    ),
                  ]),
                  const SizedBox(height: 16),
                  // #576 멀리 있으면 펫을 보내 가져오기 (가지러 간 중이면 남은 시간 · 바로 돌아오기)
                  if (c.fetchFor(spot) case final f?) ...[
                    _Tick(builder: (_) => _FetchProgress(controller: c, trip: c.fetchFor(spot) ?? f, art: art)),
                  ] else if (!near && c.farewellDone && c.pets.pets.isNotEmpty) ...[
                    FrameButton(
                      key: const Key('fetchSend'),
                      label: '펫 보내 가져오기',
                      onPressed: () => _sendFetch(sheet, c, spot),
                    ),
                    const SizedBox(height: 10),
                  ],
                  if (c.fetchFor(spot) == null)
                  GoldButton(
                    label: near ? (reg == null ? '상자 열기' : '줍기') : '가까이 가면 열 수 있어요',
                    onPressed: !near
                        ? null
                        : () async {
                            final mats = await c.openTreasure(spot);
                            if (!sheet.mounted) return;
                            Navigator.of(sheet).pop();
                            if (mats == null || !context.mounted) return;
                            final line = [
                              '금화 +${c.lastTreasureGold}',
                              for (final e in mats.entries)
                                '${Materials.info(e.key).name} +${e.value}',
                            ].join(', ');
                            showTopNotice(context, reg == null ? '보물 상자를 열었어요! $line' : '주웠어요! $line',
                                icon: Icons.inventory_2_rounded);
                          },
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );


/// #576 펫 고르기 → 보내기 (거리로 시간 · 기력 원정의 절반쯤 · 싸움 없음).
/// #598 호위 동료 고르기와 같은 얼굴 칸 · 칸을 눌러 한 마리 고르고 「○○ 보내기」
Future<void> _sendFetch(BuildContext context, AppController c, HarvestSpot spot) async {
  // 걷는 펫의 길을 찾는 동안에는 곧은 거리 값을 먼저 보이고, 길이 나오면 바꿈
  unawaited(c.prepareFetchRoute(spot));
  String? picked;
  final uid = await showGameSheet<String>(
    context: context,
    builder: (pick) => ListenableBuilder(
      listenable: c,
      builder: (pick, _) => StatefulBuilder(builder: (pick, setPick) {
        final plans = {for (final p in c.pets.pets) p.uid: c.planFetch(spot, p.uid)};
        final pets = [...c.pets.pets]..sort((a, b) {
            final pa = plans[a.uid]!, pb = plans[b.uid]!;
            if (pa.ok != pb.ok) return pa.ok ? -1 : 1;
            return pa.time.compareTo(pb.time);
          });
        if (picked != null && !(plans[picked]?.ok ?? false)) picked = null;
        String nameOf(String id) => c.pets.byUid(id)?.name ?? '펫';
        return SafeArea(
          child: Padding(
            key: const Key('fetchPicker'),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('누구를 보낼까요?', style: AppText.title(19)),
                const SizedBox(height: 6),
                const Wrap(spacing: 6, runSpacing: 6, children: [
                  InfoChip('싸움 없이 다녀와요'),
                  InfoChip('기력을 조금 써요'),
                ]),
                const SizedBox(height: 12),
                FacePickGrid(
                  maxHeight: MediaQuery.sizeOf(pick).height * 0.55,
                  children: [
                    for (final p in pets)
                      () {
                        final plan = plans[p.uid]!;
                        final why = switch (plan.check) {
                          ExpeditionCheck.ok =>
                            '${((plan.time.inSeconds + 59) ~/ 60).clamp(1, 9999)}분 · 기력 ${plan.mpCost}',
                          ExpeditionCheck.busy => '원정 중',
                          ExpeditionCheck.tired => '지쳐 쉬는 중',
                          ExpeditionCheck.training => '훈련 중',
                          ExpeditionCheck.notEnoughMp => '기력이 모자라요',
                          ExpeditionCheck.needsLocation => '위치를 찾는 중',
                          _ => '지금은 못 가요',
                        };
                        return FacePickCell(
                          key: Key('fetchPet_${p.uid}'),
                          face: PetArt.of(p, size: 80),
                          name: p.name,
                          sub: why,
                          subColor: plan.ok ? null : const Color(0xFFFF8A80),
                          selected: picked == p.uid,
                          enabled: plan.ok,
                          onTap: () => setPick(() => picked = picked == p.uid ? null : p.uid),
                        );
                      }(),
                  ],
                ),
                const SizedBox(height: 12),
                SendButton(
                  key: const Key('fetchGo'),
                  label: picked == null ? '펫을 골라요' : '${nameOf(picked!)} 보내기',
                  onPressed: picked == null ? null : () => Navigator.of(pick).pop(picked),
                ),
              ],
            ),
          ),
        );
      }),
    ),
  );
  if (uid == null || !context.mounted) return;
  final r = await c.sendFetch(spot, uid);
  if (!context.mounted) return;
  final name = c.pets.byUid(uid)?.name ?? '펫';
  showTopNotice(context, r == ExpeditionCheck.ok ? '${josa(name, '이/가')} 가지러 갔어요' : '지금은 보낼 수 없어요');
}

/// 가지러 간 펫 (#598): 「○○가 가지러 가는 중」 · 남은 시간 (금색 큰 글자) · 진행 막대 위를 움직이는 펫 ·
/// 같은 크기 단추 둘 (광고 보고 바로 · 마석 N로 바로 — 모양과 글은 그대로)
class _FetchProgress extends StatelessWidget {
  const _FetchProgress({required this.controller, required this.trip, required this.art});

  final AppController controller;
  final FetchTrip trip;

  /// 오른쪽 끝 물건 그림
  final String art;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final now = c.now;
    final left = trip.returnAt.difference(now);
    final mins = left.isNegative ? 0 : ((left.inSeconds + 59) ~/ 60).clamp(1, 9999);
    final cost = c.fetchRushCost(trip);
    final going = now.isBefore(trip.arriveAt);
    final total = trip.returnAt.difference(trip.startedAt).inMilliseconds;
    final f = total <= 0 ? 1.0 : (now.difference(trip.startedAt).inMilliseconds / total).clamp(0.0, 1.0);
    // 앞 절반은 물건 쪽으로, 뒤 절반은 왼쪽으로 돌아옴
    final x = f < 0.5 ? f * 2 : 2 - f * 2;
    final pet = c.pets.byUid(trip.petUid);
    const h = 52.0;
    return Column(
      key: const Key('fetchProgress'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          decoration: BoxDecoration(
            color: const Color(0xF0161A44),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                child: KText(
                    going ? '${josa(trip.petName, '이/가')} 가지러 가는 중' : '${josa(trip.petName, '이/가')} 가지고 돌아오는 중',
                    key: const Key('fetchState'),
                    style: const TextStyle(color: AppColors.text, fontSize: 15, fontWeight: FontWeight.w800)),
              ),
              Text('$mins분',
                  key: const Key('fetchLeft'),
                  style: AppText.title(24, color: AppColors.goldBright)),
            ]),
            const SizedBox(height: 10),
            LayoutBuilder(builder: (context, box) {
              final w = box.maxWidth;
              const petW = 44.0, itemW = 40.0;
              final track = w - itemW - petW / 2;
              return SizedBox(
                height: h,
                child: Stack(clipBehavior: Clip.none, children: [
                  Positioned(
                    left: petW / 2,
                    right: itemW / 2,
                    top: h - 12,
                    height: 6,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0x33FFFFFF),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                  Positioned(
                    left: petW / 2,
                    width: (track * x).clamp(0.0, track),
                    top: h - 12,
                    height: 6,
                    child: DecoratedBox(
                      decoration: BoxDecoration(gradient: kGoldGradient, borderRadius: BorderRadius.circular(3)),
                    ),
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    width: itemW,
                    height: itemW,
                    child: Image.asset(art,
                        errorBuilder: (_, __, ___) => Image.asset('assets/images/icon_gold.webp')),
                  ),
                  Positioned(
                    left: (track * x).clamp(0.0, track),
                    bottom: 2,
                    width: petW,
                    height: petW,
                    child: Transform.flip(
                      flipX: !going,
                      child: pet == null
                          ? const Icon(Icons.pets_rounded, color: AppColors.goldBright)
                          : PetArt.of(pet, size: petW),
                    ),
                  ),
                ]),
              );
            }),
          ]),
        ),
        const SizedBox(height: 12),
        Row(children: [
          if (c.canRushFetchByAd(trip)) ...[
            Expanded(
              child: FrameButton(
                key: const Key('fetchRushAd'),
                label: '광고 보고 바로',
                height: 54,
                onPressed: () async {
                  final ok = await c.rushFetch(trip, byAd: true);
                  if (!context.mounted) return;
                  if (!ok) showTopNotice(context, '광고를 볼 수 없어요');
                },
              ),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: GoldButton(
              key: const Key('fetchRush'),
              label: '마석 $cost로 바로',
              height: 54,
              fontSize: 17,
              onPressed: c.player.manaStones < cost
                  ? null
                  : () async {
                      final ok = await c.rushFetch(trip);
                      if (!context.mounted) return;
                      if (!ok) showTopNotice(context, '지금은 바로 돌아올 수 없어요');
                    },
            ),
          ),
        ]),
      ],
    );
  }
}

/// 1초마다 다시 그림 (남은 시간 · 막대 위 펫)
class _Tick extends StatefulWidget {
  const _Tick({required this.builder});

  final WidgetBuilder builder;

  @override
  State<_Tick> createState() => _TickState();
}

class _TickState extends State<_Tick> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

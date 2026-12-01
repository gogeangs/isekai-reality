import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app_controller.dart';
import 'expedition_result.dart' show expeditionLossLine;
import '../../core/format.dart';
import '../../core/models/pet_state.dart' show Pet;
import '../../core/models/vitals.dart';
import '../../core/rules/rules.dart';
import '../../theme/app_colors.dart';
import '../../theme/ornaments.dart';
import '../battle/battle_view.dart';
import '../battle/dungeon_screen.dart' show confirmStopResting;
import '../battle/field_battle_screen.dart';
import '../battle/modifier_view.dart';
import '../bulssi/bulssi_mood.dart';
import '../pets/pet_art.dart';
import 'pet_picker.dart';
import '../battle/element_view.dart';
import '../../theme/top_notice.dart';
import '../bulssi/bulssi_bubble.dart';
import '../tutorial/spotlight.dart';
import '../jobs/job_skill_bar.dart';

/// 정령 원정을 보낼 수 없는 이유
String expeditionReason(ExpeditionCheck c) => switch (c) {
      ExpeditionCheck.ok => '',
      ExpeditionCheck.needsLocation => '위치를 켜야 보낼 수 있어요',
      ExpeditionCheck.notEnoughMp => '기력이 모자라요',
      ExpeditionCheck.busy => '이미 원정 중이에요',
      ExpeditionCheck.tired => '지쳐서 쉬는 중이에요',
      ExpeditionCheck.training => '훈련장에서 훈련 중이에요',
      ExpeditionCheck.noHp => 'HP가 없어 따라갈 수 없어요 · 걷거나 여관에서 쉬어요',
    };

/// 묶음 82 #381: 「주인공도 함께 가요 · HP ○ / ○ · MP ○ / ○」 + 상대 어려움 · HP 낮음
class _HeroGoes extends StatelessWidget {
  const _HeroGoes({required this.controller, required this.odds});
  final AppController controller;
  final int? odds;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final low = c.maxHp > 0 && c.hp * 100 < c.maxHp * 30;
    final (label, color) = switch (odds) {
      0 => ('쉬워요', const Color(0xFF7FD98F)),
      1 => ('해볼 만해요', AppColors.goldBright),
      2 => ('어려워요', const Color(0xFFFF8A7A)),
      _ => ('', AppColors.textMuted),
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const GameIcon('vitality', size: 16),
        const SizedBox(width: 4),
        Flexible(
          child: KText(
              '주인공도 함께 가요 · HP ${comma(c.hp)} / ${comma(c.maxHp)}'
              '${c.jobsOpen ? ' · MP ${comma(c.jobMp)} / ${comma(c.jobMpMax)}' : ''}',
              key: const Key('expHeroLine'),
              style: const TextStyle(color: AppColors.text, fontSize: 12.5, fontWeight: FontWeight.w700)),
        ),
      ]),
      if (label.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text('상대 · $label', key: Key('expOdds_$odds'), style: TextStyle(color: color, fontSize: 12.5, fontWeight: FontWeight.w800)),
        ),
      if (low && c.hp > 0)
        const Padding(
          padding: EdgeInsets.only(top: 2),
          child: Text('HP가 낮아요', key: Key('expHpLow'), style: TextStyle(color: Color(0xFFFFD25A), fontSize: 12.5, fontWeight: FontWeight.w800)),
        ),
    ]);
  }
}

String _minutes(Duration d) {
  final m = d.inMinutes;
  if (m >= 60) return '${m ~/ 60}시간 ${m % 60}분';
  return '${m < 1 ? 1 : m}분';
}

/// 지도에서 필드 몬스터를 눌렀을 때: 직접 정화(가까이 있을 때) 또는 정령 보내기
Future<void> showSpawnSheet(
  BuildContext context,
  AppController c,
  FieldSpawn spawn,
) async {
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.night,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) => SpawnSheet(controller: c, spawn: spawn),
  );
}

/// 원정 중 「바로 돌아오기」 (묶음 18 #151). 돌아왔으면 true.
/// 마석 개수만 보여 주고 계산은 숨긴다. 튜토리얼은 마석 버튼만(손가락 안내).
Future<bool> showRushSheet(
    BuildContext context, AppController c, Expedition ex) async {
  final done = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: AppColors.night,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (d) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
        child: ListenableBuilder(
          listenable: c,
          builder: (d, _) {
            final tut = AppController.isTutorialSpawn(ex.spawnId);
            final cost = c.rushCost(ex);
            final short = c.player.manaStones < cost;
            Future<void> go({bool byAd = false}) async {
              final ok = await c.rushExpedition(ex, byAd: byAd);
              if (!d.mounted) return;
              if (ok) {
                Navigator.pop(d, true);
              } else if (byAd) {
                showTopNotice(d, '광고를 불러오지 못했어요.');
              }
            }

            return Column(
              key: const Key('rushSheet'),
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const BulssiLine(line: '서두를까? 조금만 도와주면 금방 다녀올게!'),
                const SizedBox(height: 14),
                Stack(clipBehavior: Clip.none, children: [
                  GoldButton(
                    key: const Key('rushMana'),
                    label: '$cost개로 바로 돌아오기',
                    height: 54,
                    fontSize: 19,
                    leading: const GameIcon('mana_stone', size: 24),
                    onPressed: short || !c.canRush(ex) ? null : () => go(),
                  ),
                  if (tut && !short)
                    const Positioned(
                        right: 6,
                        bottom: -40,
                        child: IgnorePointer(child: FingerHint())),
                ]),
                if (short) ...[
                  const SizedBox(height: 4),
                  const Text('마석이 모자라요',
                      key: Key('rushShort'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: AppColors.danger,
                          fontSize: 14,
                          fontWeight: FontWeight.w700)),
                ],
                // 튜토리얼에서는 광고(추적 허용 창이 함께 뜬다)를 뒤로 미룬다
                if (!tut && c.canRushByAd(ex)) ...[
                  const SizedBox(height: 8),
                  AdButton(
                      key: const Key('rushAd'),
                      label: '광고 보고 바로 돌아오기',
                      onPressed: () => go(byAd: true)),
                ],
                SizedBox(height: tut ? 40 : 4),
                TextButton(
                  key: const Key('rushWait'),
                  onPressed: () => Navigator.pop(d, false),
                  child: const Text('기다릴게', style: TextStyle(fontSize: 14)),
                ),
              ],
            );
          },
        ),
      ),
    ),
  );
  return done ?? false;
}

class SpawnSheet extends StatefulWidget {
  const SpawnSheet({super.key, required this.controller, required this.spawn});

  final AppController controller;
  final FieldSpawn spawn;

  @override
  State<SpawnSheet> createState() => _SpawnSheetState();
}

class _SpawnSheetState extends State<SpawnSheet> {
  /// 보낼 펫 (정령이 떠난 뒤). null 이면 동행 펫, 동행 펫이 나가 있으면 쉬는 펫
  String? _petUid;

  AppController get controller => widget.controller;
  FieldSpawn get spawn => widget.spawn;

  /// 묶음 32 #188 · 81 #374: 잘 맞는 펫을 앞에
  List<Pet> get _order {
    final c = controller;
    return [
      ...c.pets.pets.where((p) => c.petSuits(p, spawn)),
      ...c.pets.pets.where((p) => !c.petSuits(p, spawn)),
    ];
  }

  String? get _chosen {
    final c = controller;
    if (!c.farewellDone) return null;
    if (_petUid != null && c.petCanSend(_petUid!)) return _petUid;
    // 펫이 한 마리면 지금처럼 (동행 펫)
    if (c.pets.pets.length <= 1) {
      final comp = c.companionPet;
      if (comp != null && !c.isAway(comp.uid)) return comp.uid;
      final idle = c.idlePets;
      return idle.isEmpty ? null : idle.first.uid;
    }
    // 묶음 81 #374: 보낼 수 있는 펫 중 맨 앞. 없으면 null (이미 나간 펫을 고른 채 보이지 않게)
    for (final p in _order) {
      if (c.petCanSend(p.uid)) return p.uid;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    // 길을 찾으면 거리·MP·시간이 길 거리로 바뀐다 (11-11 #42)
    controller.prepareRoute(spawn);
    return ListenableBuilder(
        listenable: controller, builder: (context, _) => _build(context));
  }

  // 묶음 82 #381: 상대 어려움 (숨은 셈은 같은 조건이면 다시 하지 않음)
  String? _oddsKey;
  int? _oddsVal;
  int? _odds(AppController c, String? petUid) {
    final key = '${spawn.id}|$petUid|${c.hp}|${c.jobMp}';
    if (key != _oddsKey) {
      _oddsKey = key;
      _oddsVal = c.expeditionOdds(spawn, petUid: petUid);
    }
    return _oddsVal;
  }

  Widget _build(BuildContext context) {
    final c = controller;
    final info = spawn.info;
    final chosen = _chosen;
    final plan = c.planExpedition(spawn, petUid: chosen);
    final near = c.nearbySpawn?.id == spawn.id;
    final chosenPet = chosen == null ? null : c.pets.byUid(chosen);
    final spiritName = chosenPet?.name ?? c.companionName;
    // 묶음 81 #374: 펫이 여럿인데 모두 원정 중 · 쉬는 중 · 훈련 중
    final noneFree = c.farewellDone && c.pets.pets.length > 1 && chosen == null;
    final back = c.firstPetBack;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
        child: SingleChildScrollView(child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              MonsterPicture(monster: spawn.monster, size: 72),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      ElementIcon(info.element, size: 18),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(spawn.name,
                            style: AppText.title(19,
                                color: modGradeColor(spawn.grade))),
                      ),
                    ]),
                    const SizedBox(height: 4),
                    Text(info.habitat,
                        style: const TextStyle(
                            color: AppColors.textMuted, fontSize: 12)),
                  ],
                ),
              ),
            ]),
            if (spawn.modifiers.isNotEmpty) ...[
              const SizedBox(height: 10),
              ModifierPanel(mods: spawn.modifiers),
            ],
            const SizedBox(height: 14),
            if (near) ...[
              GoldButton(
                label: '직접 사냥하기',
                onPressed: c.hp <= 0
                    ? null
                    : () async {
                        if (c.resting) {
                          final ok = await confirmStopResting(context);
                          if (!ok || !context.mounted) return;
                        }
                        Navigator.of(context).pop();
                        await Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                FieldBattleScreen(controller: c, spawn: spawn),
                          ),
                        );
                      },
              ),
              const SizedBox(height: 10),
            ],
            OrnatePanel(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(children: [
                      const GameIcon('expedition', size: 40),
                      const SizedBox(width: 6),
                      if (chosenPet != null) ...[
                        PetArt.of(chosenPet, size: 36),
                        const SizedBox(width: 6),
                      ] else if (!noneFree) ...[
                        const CompanionArt(size: 36),
                        const SizedBox(width: 6),
                      ],
                      Expanded(
                        child: KText(noneFree ? '원정 보내기' : '$spiritName 원정 보내기',
                            key: const Key('expHead'),
                            style: AppText.title(16)),
                      ),
                    ]),
                    if (c.farewellDone && c.pets.pets.length > 1) ...[
                      const SizedBox(height: 6),
                      ExpeditionPetPicker(
                        controller: c,
                        pets: _order,
                        chosen: chosen,
                        suits: (p) => c.petSuits(p, spawn),
                        onPick: (uid) => setState(() => _petUid = uid),
                      ),
                      if (chosenPet != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: KText(
                              '특기: ${chosenPet.specialText}',
                              style: const TextStyle(
                                  color: AppColors.goldBright, fontSize: 12)),
                        ),
                      // 묶음 70 #294: 나는 펫
                      if (chosenPet != null && chosenPet.info.flies)
                        const Padding(
                          padding: EdgeInsets.only(top: 2),
                          child: KText('하늘을 날아 곧장 가요',
                              key: Key('flyLine'),
                              style: TextStyle(color: Color(0xFF9BD7FF), fontSize: 12)),
                        ),
                    ],
                    const SizedBox(height: 8),
                    if (plan.check != ExpeditionCheck.needsLocation) ...[
                      _InfoRow(
                          label: '거리',
                          wing: chosenPet != null && chosenPet.info.flies,
                          value: plan.distanceM >= 1000
                              ? '${(plan.distanceM / 1000).toStringAsFixed(1)}km'
                              : '${plan.distanceM.round()}m'
                                  '${chosenPet != null && chosenPet.info.flies ? '' : !plan.routeReady ? ' (길 찾는 중…)' : plan.followsRoads ? ' (길 따라)' : ''}'),
                      _InfoRow(
                          label: '기력',
                          value: '${plan.mpCost} 사용 (지금 ${c.mp} / '
                              '${c.mpMax})'),
                      _InfoRow(
                          label: '시간',
                          value: '가는 데 ${_minutes(plan.oneWay)}, '
                              '돌아오기까지 ${_minutes(plan.oneWay * 2)}'
                              '${c.compassReady ? ' (나침반으로 절반)' : ''}'),
                    ],
                    // 묶음 82 #381: 주인공도 따라가 싸움 (튜토리얼 원정은 그대로)
                    if (!AppController.isTutorialSpawn(spawn.id)) ...[
                      const SizedBox(height: 4),
                      _HeroGoes(controller: c, odds: _odds(c, chosen)),
                    ],
                    const SizedBox(height: 6),
                    KText(
                      AppController.isTutorialSpawn(spawn.id)
                          ? '${c.farewellDone ? '펫' : '정령'}이 싸우고 무사히 돌아와요.'
                          : '주인공도 따라가 함께 싸워요. 지금 HP · MP로 싸우고 줄어든 만큼 그대로예요. '
                              '지면 기력을 쓰고 지쳐서 돌아와요.',
                      key: const Key('expHeroText'),
                      style: const TextStyle(
                          color: AppColors.textMuted, fontSize: 12, height: 1.35),
                    ),
                    if (plan.check != ExpeditionCheck.ok) ...[
                      const SizedBox(height: 6),
                      Text(expeditionReason(plan.check),
                          style: const TextStyle(
                              color: AppColors.goldBright,
                              fontSize: 14,
                              fontWeight: FontWeight.w700)),
                    ],
                    // 11-11 #64: 가방에 마나 물약이 있으면 그 자리에서 마시기
                    if (plan.check == ExpeditionCheck.notEnoughMp)
                      ..._manaButtons(c, plan.mpCost - c.mp),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            // 묶음 30 #55: 먼 길 안내 (이번 원정 더 멀리)
            JobSkillBar(controller: c, places: const [SkillPlace.expeditionSend]),
            // 묶음 81 #373: 쉬는 중이면 여관 회복이 멈춤
            if (c.resting && !noneFree)
              const Padding(
                padding: EdgeInsets.only(bottom: 6),
                child: Text('보내면 여관 회복이 멈춰요',
                    key: Key('expInnPause'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.goldBright, fontSize: 12)),
              ),
            // 11-11 #64: 보낼 수 없으면 흐리게 (눌리지 않음)
            Opacity(
              opacity: plan.check == ExpeditionCheck.ok && !noneFree ? 1 : 0.4,
              child: GoldButton(
              key: const Key('sendSpirit'),
              label: noneFree
                  ? '모두 원정 중이에요${back == null ? '' : ' · ${_minutes(back)} 뒤 돌아와요'}'
                  : '${c.farewellDone ? spiritName : '정령'} 보내기',
              onPressed: plan.check == ExpeditionCheck.ok && !noneFree
                  ? () async {
                      final result =
                          await c.sendSpirit(spawn, petUid: chosen);
                      if (!context.mounted) return;
                      Navigator.of(context).pop();
                      showTopNotice(context, result == ExpeditionCheck.ok
                            ? '${josa(spiritName, '이/가')} 원정을 떠났어요. '
                                '${_minutes(plan.oneWay * 2)} 뒤에 돌아와요!'
                            : expeditionReason(result));
                    }
                  : null,
            ),
            ),
          ],
        )),
      ),
    );
  }
}

/// MP가 모자랄 때 마나 물약 버튼 (가장 알맞은 것 두 가지)
List<Widget> _manaButtons(AppController c, int need) {
  final opts = c.manaOptions(need);
  if (opts.isEmpty) return const [];
  final best = opts.first;
  return [
    const SizedBox(height: 8),
    for (final o in opts.take(2))
      Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: FrameButton(
          key: Key('mana_${o.item?.name ?? o.key}'),
          label: '${o.name} 마시기 · ${o.count}개 있음',
          height: 42,
          onPressed: () => c.drinkMana(o),
        ),
      ),
    if (best.bottles > 1)
      Text(
          best.bottles <= 3 && best.bottles <= best.count
              ? '${best.name} ${best.bottles}병 마시면 원정 가능'
              : '물약으로 채우기 어려워요',
          style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
  ];
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value, this.wing = false});

  final String label;
  final String value;

  /// 묶음 70 #294: 나는 펫이면 거리 옆에 작은 날개
  final bool wing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [
          SizedBox(
            width: 44,
            child: Text(label,
                style:
                    const TextStyle(color: AppColors.textMuted, fontSize: 14)),
          ),
          Expanded(
            child: Row(children: [
              Flexible(
                child: Text(value,
                    style: const TextStyle(color: AppColors.text, fontSize: 14)),
              ),
              if (wing) ...[
                const SizedBox(width: 4),
                Image.asset('assets/images/flag_emb_wing.webp',
                    key: const Key('flyWing'), width: 18, height: 18),
              ],
            ]),
          ),
        ]),
      );
}

/// 원정 중인 정령 안내 (지도 아래)
class ExpeditionCard extends StatelessWidget {
  const ExpeditionCard(
      {super.key, required this.controller, required this.ex, this.others = 0, this.onRush});

  final AppController controller;
  final Expedition ex;

  /// 「바로」 버튼: 서두르기 창 (없으면 여기서 바로 연다)
  final VoidCallback? onRush;

  /// 함께 나가 있는 다른 원정 수
  final int others;

  @override
  Widget build(BuildContext context) {
    final now = controller.now;
    final going = ex.goingAt(now);
    final total = ex.returnAt.difference(ex.startedAt).inSeconds;
    final done = now.difference(ex.startedAt).inSeconds;
    final left = ex.returnAt.difference(now);
    final pet = ex.petUid == null ? null : controller.pets.byUid(ex.petUid!);
    // 묶음 78 #360: 한 줄짜리 낮은 카드 (얼굴 · 이름 · 가는 중/돌아오는 중 · 막대 · 남은 시간 · 묶음 90 #445: 「시간 절반」 광고 없앰)
    // 묶음 94 #473: SE처럼 좁으면 HP · MP 줄은 아래 줄로 (「바로」 버튼에 가리지 않게)
    final narrow = MediaQuery.sizeOf(context).width < 390;
    final loss = ex.decided && (ex.hpLost > 0 || ex.mpLost > 0) ? expeditionLossLine(ex) : null;
    return Container(
      key: Key('expCard_${ex.spawnId}'),
      height: MapScreenSizes.expCardH,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: const Color(0xF0141638),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
      ),
      child: Row(children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFF1A1D4A),
            border: Border.all(color: AppColors.goldBright, width: 1.2),
          ),
          clipBehavior: Clip.antiAlias,
          child: pet != null ? PetArt.of(pet, size: 40) : const CompanionArt(size: 40),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(
                child: Text(
                    '${ex.petName ?? controller.firstSpiritName} · ${going ? '가는 중' : '돌아오는 중'}'
                    '${others > 0 ? ' (외 $others마리)' : ''}'
                    '${loss != null && !narrow ? ' · $loss' : ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: AppColors.text, fontSize: 13.5, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: 6),
              Text(_minutes(left.isNegative ? Duration.zero : left),
                  style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
            ]),
            if (loss != null && narrow)
              Text(loss,
                  key: Key('expCardLoss_${ex.spawnId}'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
            SizedBox(height: loss != null && narrow ? 3 : 5),
            GlowBar(ratio: total <= 0 ? 1 : (done / total).clamp(0.0, 1.0), colors: BarColors.mana, height: 6),
          ]),
        ),
        RushChip(
          controller: controller,
          ex: ex,
          onTap: onRush ?? () => showRushSheet(context, controller, ex),
        ),
      ]),
    );
  }
}

/// 묶음 94 #473: 원정 카드 오른쪽 작은 금색 「바로」 + 아래 마석 · 광고 표시. 누르면 「서두를까?」 창.
/// 1분 미만 남았으면 숨김, 마석이 모자라고 오늘 광고도 다 썼으면 흐리게(누르면 창에서 이유).
class RushChip extends StatelessWidget {
  const RushChip({super.key, required this.controller, required this.ex, required this.onTap});

  final AppController controller;
  final Expedition ex;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final left = ex.returnAt.difference(c.now);
    if (!c.canRush(ex) || left < const Duration(minutes: 1)) return const SizedBox.shrink();
    final byAd = c.canRushByAd(ex);
    final dim = c.player.manaStones < c.rushCost(ex) && !byAd;
    final chip = Column(mainAxisSize: MainAxisSize.min, children: [
      Container(
        height: 24,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          gradient: kGoldGradient,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.bolt_rounded, size: 15, color: AppColors.goldInk),
          SizedBox(width: 1),
          Text('바로', style: TextStyle(color: AppColors.goldInk, fontSize: 12.5, fontWeight: FontWeight.w900)),
        ]),
      ),
      const SizedBox(height: 2),
      Row(mainAxisSize: MainAxisSize.min, children: [
        const GameIcon('mana_stone', size: 12),
        if (byAd) ...[
          const SizedBox(width: 3),
          const Icon(Icons.play_circle_fill_rounded, size: 12, color: AppColors.textMuted),
        ],
      ]),
    ]);
    return GestureDetector(
      key: Key('expRush_${ex.spawnId}'),
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minWidth: 52, minHeight: 44),
        padding: const EdgeInsets.only(left: 8),
        alignment: Alignment.center,
        child: dim ? Opacity(key: Key('expRushDim_${ex.spawnId}'), opacity: 0.4, child: chip) : chip,
      ),
    );
  }
}

/// 지도 아래 원정 한 줄 띠 (11-11 #78). 누르면 원정마다 카드로 펼친다.
/// 돌아와 결과가 나오면 금빛으로 반짝이고, 누르면 원정 결과 카드(#51).
class ExpeditionStrip extends StatelessWidget {
  const ExpeditionStrip({
    super.key,
    required this.controller,
    required this.open,
    required this.onToggle,
    this.onShowResults,
    this.onRush,
  });

  final AppController controller;
  final bool open;
  final VoidCallback onToggle;
  final VoidCallback? onShowResults;

  /// 원정 하나를 눌렀을 때: 바로 돌아오기 창 (묶음 18 #151)
  final void Function(Expedition ex)? onRush;

  Widget _face(Expedition ex, double size) {
    final pet = ex.petUid == null ? null : controller.pets.byUid(ex.petUid!);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFF1A1D4A),
        border: Border.all(color: AppColors.goldBright, width: 1.2),
      ),
      clipBehavior: Clip.antiAlias,
      child: pet != null
          ? PetArt.of(pet, size: size)
          : CompanionArt(size: size),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final now = c.now;
    final actives = [...c.activeExpeditions]
      ..sort((a, b) => a.returnAt.compareTo(b.returnAt));
    final returned = c.finishedExpeditions;
    // 결과가 나온 원정이 있으면 반짝이는 띠 하나
    if (returned.isNotEmpty) {
      return GestureDetector(
        key: const Key('expeditionReturned'),
        onTap: onShowResults,
        child: Container(
          height: MapScreenSizes.expStripH,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            gradient: kGoldGradient,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                  color: AppColors.goldBright.withValues(alpha: 0.8),
                  blurRadius: 16),
            ],
          ),
          child: Row(children: [
            for (var i = 0; i < returned.length && i < 3; i++)
              Align(widthFactor: 0.7, child: _face(returned[i], 30)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                returned.length == 1
                    ? '${returned.first.petName ?? c.firstSpiritName}이(가) 돌아왔어요! 결과 보기'
                    : '원정 ${returned.length}마리가 돌아왔어요! 결과 보기',
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: AppColors.goldInk,
                    fontSize: 14,
                    fontWeight: FontWeight.w800),
              ),
            ),
            const Icon(Icons.auto_awesome_rounded, color: AppColors.goldInk, size: 20),
          ]),
        ),
      );
    }
    if (actives.isEmpty) return const SizedBox.shrink();
    if (open) {
      // 묶음 78 #360: 맨 위 머리줄(누르면 접힘) + 낮은 카드, 화면 절반을 넘으면 그 안에서 내림
      final maxH = MediaQuery.sizeOf(context).height * 0.5;
      return Column(
        key: const Key('expeditionOpen'),
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            key: const Key('expeditionClose'),
            onTap: onToggle,
            child: Container(
              height: MapScreenSizes.expStripH,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: const Color(0xF0141638),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.gold.withValues(alpha: 0.7)),
              ),
              child: Row(children: [
                Expanded(
                  child: Text('원정 ${actives.length}마리',
                      style: const TextStyle(color: AppColors.text, fontSize: 14, fontWeight: FontWeight.w700)),
                ),
                const Text('접기', style: TextStyle(color: AppColors.goldBright, fontSize: 13, fontWeight: FontWeight.w700)),
                const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.goldBright),
              ]),
            ),
          ),
          const SizedBox(height: 4),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: math.max(0, maxH - MapScreenSizes.expStripH - 4)),
            child: SingleChildScrollView(
              key: const Key('expeditionList'),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                for (final ex in actives) ...[
                  GestureDetector(
                    onTap: onRush == null
                        ? null
                        : () {
                            onToggle(); // ⑥ 서두르기 창을 열면 목록은 접힘
                            onRush!(ex);
                          },
                    child: ExpeditionCard(
                      controller: c,
                      ex: ex,
                      onRush: onRush == null
                          ? null
                          : () {
                              onToggle();
                              onRush!(ex);
                            },
                    ),
                  ),
                  const SizedBox(height: 4),
                ],
              ]),
            ),
          ),
        ],
      );
    }
    final first = actives.first;
    final left = first.returnAt.difference(now);
    final going = first.goingAt(now);
    final total = first.returnAt.difference(first.startedAt).inSeconds;
    final done = now.difference(first.startedAt).inSeconds;
    final id = Monsters.byName(first.monster);
    final name = id == null ? '몬스터' : Monsters.info(id).name;
    return GestureDetector(
      key: const Key('expeditionStrip'),
      // 하나면 바로 돌아오기 창, 여럿이면 펼쳐서 고르기
      onTap: actives.length == 1 && onRush != null
          ? () => onRush!(first)
          : onToggle,
      child: Container(
        height: MapScreenSizes.expStripH,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: const Color(0xF0141638),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.gold.withValues(alpha: 0.7)),
        ),
        child: Row(children: [
          for (var i = 0; i < actives.length && i < 3; i++)
            Align(widthFactor: 0.7, child: _face(actives[i], 30)),
          const SizedBox(width: 10),
          Flexible(
            flex: 5,
            child: Text(
              actives.length == 1
                  ? (going ? '$name에게 가는 중' : '돌아오는 중')
                  : '원정 ${actives.length}마리',
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  color: AppColors.text, fontSize: 14, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: GlowBar(
                ratio: total <= 0 ? 1 : (done / total).clamp(0.0, 1.0),
                colors: BarColors.mana,
                height: 6),
          ),
          const SizedBox(width: 8),
          Text(
            actives.length == 1
                ? _minutes(left.isNegative ? Duration.zero : left)
                : '빠른 도착 ${_minutes(left.isNegative ? Duration.zero : left)}',
            style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
          ),
          // 묶음 94 #473: 한 마리면 띠에도 「바로」
          if (actives.length == 1)
            RushChip(
              controller: c,
              ex: first,
              onTap: onRush != null ? () => onRush!(first) : () => showRushSheet(context, c, first),
            ),
          // 묶음 78 #360: 여럿이면 펼칠 수 있다는 ⌃
          if (actives.length > 1)
            const Icon(Icons.keyboard_arrow_up_rounded, key: Key('expeditionUp'), color: AppColors.goldBright),
        ]),
      ),
    );
  }
}

/// 지도 아래 띠 높이 (map_screen 과 같이 쓴다)
class MapScreenSizes {
  MapScreenSizes._();
  static const double expStripH = 44;
  static const double expCardH = 64;
}

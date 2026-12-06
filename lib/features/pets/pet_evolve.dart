import 'dart:math' as math;
import '../../theme/game_sheet.dart';

import 'package:flutter/material.dart' hide Element;

import '../../app_controller.dart';
import '../../core/format.dart';
import '../../core/models/pet_state.dart';
import '../../core/rules/rules.dart';
import '../../theme/app_colors.dart';
import '../../theme/ornaments.dart';
import '../town/material_view.dart';
import '../../data/sound/bgm.dart';
import 'pet_art.dart';

/// 묶음 92 #459: 진화 갈래 속성 이름 (현자 갈래는 「현자」)
String evoTag(PetEvo e) => e.element?.label ?? '현자';

/// 「진화하기」 → 두 갈래 카드(SE는 위아래) → 「이 모습으로 진화」 → 확인 창 → 연출
Future<void> showPetEvolveSheet(BuildContext context, AppController c, Pet pet) async {
  final picked = await showGameSheet<PetEvo>(
    context: context,
      scroll: false,
    builder: (sheet) => _EvolveSheet(controller: c, pet: pet),
  );
  if (picked == null || !context.mounted) return;
  final ok = await c.evolvePet(pet.uid, picked.code);
  if (!ok || !context.mounted) return;
  final now = c.pets.byUid(pet.uid) ?? pet;
  await showDialog<void>(
    context: context,
    barrierColor: const Color(0xEE050614),
    builder: (_) => PetEvolveScene(before: pet, after: now),
  );
}

class _EvolveSheet extends StatefulWidget {
  const _EvolveSheet({required this.controller, required this.pet});

  final AppController controller;
  final Pet pet;

  @override
  State<_EvolveSheet> createState() => _EvolveSheetState();
}

class _EvolveSheetState extends State<_EvolveSheet> {
  PetEvo? _pick;

  Future<void> _confirm(PetEvo e) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (d) => GameAlert(
        key: const Key('evoConfirm'),
        title: const Text('진화'),
        content: KText('한 번 고르면 바꿀 수 없어요. ${josa(e.name, '으로/로')} 진화할까요?',
            key: const Key('evoConfirmText'),
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.text, fontSize: 15)),
        actions: [
          TextButton(key: const Key('evoConfirmBack'), onPressed: () => Navigator.pop(d, false), child: const Text('다시 볼게요')),
          TextButton(key: const Key('evoConfirmYes'), onPressed: () => Navigator.pop(d, true), child: const Text('진화')),
        ],
      ),
    );
    if (yes == true && mounted) Navigator.of(context).pop(e);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final pet = widget.pet;
    final evos = PetRules.evosOf(pet.species);
    final narrow = MediaQuery.sizeOf(context).width < 390;
    final cards = [
      for (final e in evos)
        _EvoCard(
          evo: e,
          cost: c.evoCost(e),
          selected: _pick == e,
          onTap: () => setState(() => _pick = e),
        ),
    ];
    final pick = _pick;
    final ready = pick != null && c.evoCost(pick).ok;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.9),
        child: ListView(
          key: const Key('evoSheet'),
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
          children: [
            Text('${pet.name} 진화', style: AppText.title(20)),
            const SizedBox(height: 4),
            const KText('두 모습 중 하나를 골라요. 같은 속성은 원정이, 다른 속성은 전투 스킬이 세져요.',
                style: TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
            const SizedBox(height: 10),
            if (narrow)
              for (final (i, w) in cards.indexed) ...[if (i > 0) const SizedBox(height: 10), w]
            else
              IntrinsicHeight(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (final (i, w) in cards.indexed) ...[if (i > 0) const SizedBox(width: 10), Expanded(child: w)],
                ]),
              ),
            const SizedBox(height: 14),
            Opacity(
              opacity: ready ? 1 : 0.45,
              child: GoldButton(
                key: const Key('evoGo'),
                label: '이 모습으로 진화',
                height: 48,
                onPressed: ready ? () => _confirm(pick) : null,
              ),
            ),
            if (pick != null && !ready)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: KText('재료가 모자라요',
                    key: Key('evoShort'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.danger, fontSize: 12.5)),
              ),
            TextButton(
              key: const Key('evoClose'),
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('닫기', style: TextStyle(color: AppColors.textMuted)),
            ),
          ],
        ),
      ),
    );
  }
}

class _EvoCard extends StatelessWidget {
  const _EvoCard({required this.evo, required this.cost, required this.selected, required this.onTap});

  final PetEvo evo;
  final EvoCost cost;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    Widget costRow(Widget icon, String name, int have, int need) {
      final short = have < need;
      return Padding(
        padding: const EdgeInsets.only(top: 3),
        child: Row(children: [
          SizedBox(width: 22, height: 22, child: icon),
          const SizedBox(width: 4),
          Expanded(
              child: KText(name,
                  maxLines: 1, style: const TextStyle(color: AppColors.text, fontSize: 12))),
          Text('$have / $need',
              style: TextStyle(
                  color: short ? AppColors.danger : AppColors.goldBright,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800)),
        ]),
      );
    }

    final gem = cost.gem;
    return GestureDetector(
      key: Key('evoCard_${evo.code}'),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
        decoration: BoxDecoration(
          color: const Color(0xE6231C33),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color: selected ? AppColors.goldBright : AppColors.gold.withValues(alpha: 0.35), width: selected ? 2.4 : 1),
          boxShadow: selected ? const [BoxShadow(color: Color(0x66FFD86B), blurRadius: 10)] : null,
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(child: PetArt(species: evo.species, adult: true, evo: evo, size: 104)),
          const SizedBox(height: 4),
          Text(evo.name,
              textAlign: TextAlign.center, style: AppText.title(16, color: AppColors.text)),
          const SizedBox(height: 4),
          Center(
            child: Container(
              key: Key('evoTag_${evo.code}'),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: evo.expedition ? const Color(0xFF2E5A3C) : const Color(0xFF5A2E3C),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(evo.expedition ? '원정이 세져요' : '전투 스킬이 바뀌어요',
                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
            ),
          ),
          const SizedBox(height: 6),
          if (!evo.expedition)
            Text(evo.skillName ?? '',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.goldBright, fontSize: 13, fontWeight: FontWeight.w800)),
          KText(evo.text,
              textAlign: TextAlign.center, style: const TextStyle(color: AppColors.text, fontSize: 12.5, height: 1.35)),
          const SizedBox(height: 6),
          costRow(const MaterialIcon(MaterialId.evoStone, size: 22), '진화의 돌', cost.stones, PetRules.evoStones),
          costRow(
              gem == null ? const Icon(Icons.diamond_rounded, size: 20, color: AppColors.goldBright) : MaterialIcon(gem, size: 22),
              gem == null ? '속성 보석 (아무거나)' : Materials.info(gem).name,
              cost.gems,
              PetRules.evoGems),
          // 묶음 93 #466: 보석이 모자라면 얻는 곳
          if (!cost.gemOk)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: KText(
                  '${gem == null ? '속성 보석' : Materials.info(gem).name}: ${PetEvoRules.gemSources(evo.element)}',
                  key: Key('evoGemWhere_${evo.code}'),
                  style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
            ),
        ]),
      ),
    );
  }
}

/// 진화 연출 (1.5초쯤, 누르면 건너뜀): 펫 뒤 빛 → 성체가 하얗게 빛남 → 진화 그림 → 한 줄
class PetEvolveScene extends StatefulWidget {
  const PetEvolveScene({super.key, required this.before, required this.after, this.duration = const Duration(milliseconds: 1500), this.at});

  final Pet before;
  final Pet after;
  final Duration duration;

  /// 시험 · 캡처: 연출을 이 지점(0~1)에 멈춰 둠
  final double? at;

  @override
  State<PetEvolveScene> createState() => _PetEvolveSceneState();
}

class _PetEvolveSceneState extends State<PetEvolveScene> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: widget.duration);

  @override
  void initState() {
    super.initState();
    Bgm.instance.push(this, BgmTrack.story); // 묶음 102 #532
    if (widget.at != null) {
      _a.value = widget.at!;
    } else {
      _a.forward();
    }
  }

  @override
  void dispose() {
    _a.dispose();
    Bgm.instance.pop(this); // 묶음 102 #532
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final after = widget.after;
    final name = after.evo?.name ?? after.kindName;
    return GestureDetector(
      key: const Key('evoScene'),
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (_a.isAnimating) {
          _a.value = 1;
        } else {
          Navigator.of(context).maybePop();
        }
      },
      child: Material(
        type: MaterialType.transparency,
        child: AnimatedBuilder(
          animation: _a,
          builder: (context, _) {
            final v = _a.value;
            final glow = v < 0.55 ? v / 0.55 : 1 - (v - 0.55) / 0.45;
            final swapped = v >= 0.55;
            final done = v >= 1;
            return Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                SizedBox(
                  width: 280,
                  height: 280,
                  child: Stack(alignment: Alignment.center, children: [
                    Transform.rotate(
                      angle: v * math.pi,
                      child: Opacity(
                        opacity: (0.4 + 0.6 * glow).clamp(0.0, 1.0),
                        child: Image.asset('assets/images/fx_pet_evolve.webp',
                            key: const Key('evoFx'),
                            width: 280,
                            height: 280,
                            errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                      ),
                    ),
                    ColorFiltered(
                      colorFilter: ColorFilter.mode(
                          Colors.white.withValues(alpha: (glow * 0.85).clamp(0.0, 1.0)), BlendMode.srcATop),
                      child: swapped
                          ? PetArt.of(after, key: const Key('evoSceneAfter'), size: 200)
                          : PetArt.of(widget.before, key: const Key('evoSceneBefore'), size: 200),
                    ),
                  ]),
                ),
                const SizedBox(height: 10),
                AnimatedOpacity(
                  opacity: done ? 1 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: KText('${josa(after.name, '이/가')} ${josa(name, '으로/로')} 진화했어요!',
                        key: const Key('evoSceneText'),
                        textAlign: TextAlign.center,
                        style: AppText.title(20, color: AppColors.goldBright)),
                  ),
                ),
              ]),
            );
          },
        ),
      ),
    );
  }
}

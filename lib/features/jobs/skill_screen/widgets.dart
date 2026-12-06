part of '../skill_screen.dart';

/// 칸 번호 작은 금빛 동그라미
class _Badge extends StatelessWidget {
  const _Badge(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        width: 20,
        height: 20,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.gold,
          border: Border.all(color: const Color(0xFF2A1D08), width: 1),
        ),
        child: Text(text, style: const TextStyle(color: Color(0xFF2A1D08), fontSize: 11, fontWeight: FontWeight.w900)),
      );
}

/// 묶음 99 #514: 나무의 스킬 동그라미 — 그림 · (칸 번호) · 이름 · 「3/5 · MAX · 배우기 · 잠김」. 길게 눌러 끌어서 칸에 놓기
class _SkillCircle extends StatelessWidget {
  const _SkillCircle({
    required this.controller,
    required this.skill,
    required this.size,
    required this.onTap,
    this.sub = false,
    this.pair = false,
  });

  final AppController controller;
  final JobSkill skill;
  final double size;
  final VoidCallback onTap;
  final bool sub;
  final bool pair;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final info = JobRules.skill(skill);
    final lv = c.skillLevel(skill);
    const max = JobRules.maxSkillLevel;
    final can = c.canRaiseSkill(skill);
    final slot = slotOf(c, 'job:${skill.name}');
    final status = lv >= max
        ? 'MAX'
        : lv > 0
            ? '$lv/$max'
            : can
                ? '배우기'
                : '잠김';
    final ring = lv > 0
        ? AppColors.goldBright
        : can
            ? const Color(0xFF6BD97A)
            : const Color(0xFF3A3468);
    final circle = Stack(clipBehavior: Clip.none, children: [
      Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF15133A),
          border: Border.all(color: ring, width: lv > 0 ? 2.4 : 1.6),
          boxShadow: lv >= max ? [BoxShadow(color: AppColors.gold.withValues(alpha: 0.45), blurRadius: 12)] : null,
        ),
        child: ClipOval(child: SkillArt.jobIcon(skill, size: size * 0.78, dim: lv == 0)),
      ),
      if (slot != null) Positioned(top: -2, right: -2, child: _Badge('$slot')),
      if (lv == 0 && !can)
        Positioned(bottom: 0, right: 2, child: Icon(Icons.lock_rounded, size: size * 0.24, color: AppColors.textMuted)),
    ]);
    final draggable = lv > 0
        ? LongPressDraggable<String>(
            data: 'job:${skill.name}',
            delay: const Duration(milliseconds: 180),
            feedback: Material(color: Colors.transparent, child: Opacity(opacity: 0.85, child: circle)),
            childWhenDragging: Opacity(opacity: 0.35, child: circle),
            child: circle,
          )
        : circle;
    return GestureDetector(
      key: Key('jobSkillTile_${skill.name}'),
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Center(child: draggable),
        const SizedBox(height: 4),
        Text(pair ? '${info.name} · 이명' : info.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(color: lv > 0 ? AppColors.text : AppColors.textMuted, fontSize: 12, fontWeight: FontWeight.w700)),
        Text(status,
            key: Key('skillCircleState_${skill.name}'),
            style: TextStyle(
                color: status == 'MAX'
                    ? AppColors.goldBright
                    : status == '배우기'
                        ? const Color(0xFF6BD97A)
                        : lv > 0
                            ? AppColors.gold
                            : AppColors.textMuted,
                fontSize: 11,
                fontWeight: FontWeight.w900)),
      ]),
    );
  }
}

/// 각성 자리 — 점선 동그라미 + 자물쇠
class _LockedCircle extends StatelessWidget {
  const _LockedCircle({required this.size});
  final double size;

  @override
  Widget build(BuildContext context) => Column(key: const Key('skillAwakenLock'), mainAxisSize: MainAxisSize.min, children: [
        CustomPaint(
          painter: _DashedCircle(color: AppColors.gold.withValues(alpha: 0.6)),
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(Icons.lock_rounded, size: size * 0.34, color: AppColors.textMuted),
          ),
        ),
        const SizedBox(height: 4),
        const Text('각성', style: TextStyle(color: AppColors.textMuted, fontSize: 12, fontWeight: FontWeight.w700)),
        const Text('잠김', style: TextStyle(color: AppColors.textMuted, fontSize: 11, fontWeight: FontWeight.w900)),
      ]);
}

class _DashedCircle extends CustomPainter {
  _DashedCircle({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final r = size.shortestSide / 2 - 1;
    const n = 24;
    for (var i = 0; i < n; i++) {
      canvas.drawArc(Rect.fromCircle(center: size.center(Offset.zero), radius: r), i * 2 * math.pi / n, math.pi / n, false, p);
    }
  }

  @override
  bool shouldRepaint(covariant _DashedCircle old) => old.color != color;
}

/// 묶음 86 #433: 액티브(금색) · 패시브(초록) 표시
class KindTag extends StatelessWidget {
  const KindTag({super.key, required this.active});
  final bool active;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        decoration: BoxDecoration(
          color: active ? const Color(0xFFE3B95A) : const Color(0xFF2E7A62),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(active ? '액티브' : '패시브',
            style: TextStyle(
                color: active ? const Color(0xFF2A1D05) : const Color(0xFFE6FFF3), fontSize: 10, fontWeight: FontWeight.w800)),
      );
}

/// 숙련 한 장: 지금 단계 패시브 · 다음 단계까지 막대 · 공격 스킬(숙련된부터 · 「칸에」)
class _MasteryCard extends StatelessWidget {
  const _MasteryCard({super.key, required this.controller, required this.mastery, required this.onPut});

  final AppController controller;
  final Mastery mastery;
  final VoidCallback onPut;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final m = mastery;
    final st = c.masteryStage(m);
    final v = c.masteryOf(m);
    final steps = MasteryRules.bigSteps;
    final next = st.index + 1 < MasteryStage.values.length ? MasteryStage.values[st.index + 1] : null;
    final lo = steps[st.index];
    final hi = next == null ? lo : steps[next.index];
    final frac = next == null ? 1.0 : ((v - lo) / math.max(1, hi - lo)).clamp(0.0, 1.0);
    MasterySkillInfo? at(MasteryStage s) =>
        JobRules.masterySkills.where((x) => x.mastery == m && x.stage == s).firstOrNull;
    final passive = [
      for (final s in [MasteryStage.master, MasteryStage.skilled, MasteryStage.familiar])
        if (st.index >= s.index && at(s) != null && !at(s)!.active) at(s)!,
    ].firstOrNull;
    final active = at(MasteryStage.expert);
    final hasActive = active != null && st.index >= MasteryStage.expert.index;
    return SkillMasterFrame(
      id: 'm_${m.name}',
      stage: st == MasteryStage.master ? st : null,
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
        decoration: BoxDecoration(
          color: const Color(0xFF1F1C40),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF3A3468)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Image.asset('assets/images/mastery_${m.name}.webp',
                width: 36,
                height: 36,
                errorBuilder: (_, __, ___) =>
                    const SizedBox(width: 36, height: 36, child: Icon(Icons.auto_awesome, color: AppColors.goldBright))),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Wrap(spacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text('${m.label} 숙련', style: const TextStyle(color: AppColors.text, fontSize: 13.5, fontWeight: FontWeight.w700)),
                  Text(MasteryRules.stageLabel(st),
                      key: Key('masteryStage_${m.name}'),
                      style: const TextStyle(color: AppColors.goldBright, fontSize: 12, fontWeight: FontWeight.w900)),
                  if (passive != null) ...[
                    Text(passive.name, style: const TextStyle(color: AppColors.text, fontSize: 12.5)),
                    const KindTag(active: false),
                  ],
                ]),
                if (passive != null)
                  KText(passive.text, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: SizedBox(
                    height: 5,
                    child: Stack(children: [
                      Container(color: const Color(0xFF0E1030)),
                      FractionallySizedBox(
                        key: Key('masteryBar_${m.name}'),
                        widthFactor: frac,
                        child: Container(color: const Color(0xFF7FD6A4)),
                      ),
                    ]),
                  ),
                ),
              ]),
            ),
            const SizedBox(width: 6),
            Text(next == null ? '끝까지' : '숙련도로\n${MasteryRules.stageLabel(next)}까지',
                textAlign: TextAlign.right,
                style: const TextStyle(color: Color(0xFF7FD6A4), fontSize: 10.5, height: 1.25)),
          ]),
          if (active != null) ...[
            const SizedBox(height: 6),
            Opacity(
              opacity: hasActive ? 1 : 0.5,
              child: Row(children: [
                SkillArt.masteryIcon(m, active: true, size: 32, dim: !hasActive),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Wrap(spacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      Text(active.name, style: const TextStyle(color: AppColors.text, fontSize: 13, fontWeight: FontWeight.w700)),
                      const KindTag(active: true),
                      const _Chip('전투 · MP 없음', color: Color(0xFFF2C3BD)),
                    ]),
                    KText(hasActive ? active.text : '${m.label} 숙련 「${MasteryRules.stageLabel(MasteryStage.expert)}」에 생겨요',
                        style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
                  ]),
                ),
                if (hasActive) ...[
                  const SizedBox(width: 8),
                  _PutButton(key: Key('masteryToSlot_${m.name}'), onTap: onPut, slot: slotOf(c, 'mastery:${m.name}')),
                ],
              ]),
            ),
          ],
        ]),
      ),
    );
  }
}

/// 묶음 94 #471: 보이는 칸 번호(전투 칸 줄 왼쪽부터 1 · 2 · 3 · 4) ↔ 저장 순서(battleSlots · battleLoadout).
/// 각성 뒤 왼쪽부터 저장 2 · 3 · 0 · 1 (묶음 85 #420 강타 · 방어 태세 자리) → 칸 1 · 2 · 3 · 4.
/// 각성 전(칸 2개)은 강타 · 방어 태세 고정 뒤 저장 0 · 1 → 칸 1 · 2. 저장 · 전투 화면 버튼 자리는 그대로.
const List<int> fourSlotLabels = [3, 4, 1, 2];
int slotLabel(bool four, int storage) =>
    four && storage >= 0 && storage < fourSlotLabels.length ? fourSlotLabels[storage] : storage + 1;

/// 지금 전투 칸에 들어 있는 칸 번호 (보이는 번호, 없으면 null)
int? slotOf(AppController c, String entry) {
  final cur = c.fourSlots ? c.battleSlots : c.battleLoadout;
  final i = cur.indexOf(entry);
  return i < 0 ? null : slotLabel(c.fourSlots, i);
}

/// 묶음 92 #460: 「칸에」 버튼 — 「+ 강화 / 배우기」와 가로로 나란히, 같은 높이(36) · 같은 둥근 모양(남색).
/// 이미 칸에 들어 있으면 금색 「칸 ○」 (누르면 지금처럼 위 칸을 골라 옮기기)
class _PutButton extends StatelessWidget {
  const _PutButton({super.key, required this.onTap, this.slot});
  final VoidCallback onTap;
  final int? slot;

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 390;
    final inSlot = slot != null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        constraints: BoxConstraints(minWidth: narrow ? 52 : 60, minHeight: 36),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFF272A58),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: inSlot ? AppColors.gold : const Color(0xFF3B3F7A), width: 2),
        ),
        child: Text(inSlot ? '칸 $slot' : '칸에',
            style: TextStyle(
                color: inSlot ? AppColors.goldBright : AppColors.text, fontSize: 12, fontWeight: FontWeight.w900)),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.text, {super.key, this.color = AppColors.textMuted});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
        decoration: BoxDecoration(color: const Color(0xFF15133A), borderRadius: BorderRadius.circular(9)),
        child: Text(text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: color, fontSize: 10.5, fontWeight: FontWeight.w700)),
      );
}

/// 묶음 75 #325: 스킬 이름 옆 숙련 단계 말 (서툰은 안 씀)
class SkillStageWord extends StatelessWidget {
  const SkillStageWord({super.key, required this.id, required this.stage});

  final String id;
  final MasteryStage? stage;

  @override
  Widget build(BuildContext context) {
    final w = stage == null ? null : MasteryRules.skillStageWord(stage!);
    if (w == null) return const SizedBox.shrink();
    final master = stage == MasteryStage.master;
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Container(
        key: Key('skillStage_$id'),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        decoration: BoxDecoration(
          color: master ? AppColors.gold.withValues(alpha: 0.22) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: master ? AppColors.goldBright : AppColors.gold.withValues(alpha: 0.5)),
        ),
        child: Text(w,
            style: TextStyle(
                color: master ? AppColors.goldBright : AppColors.gold, fontSize: 11, fontWeight: FontWeight.w700)),
      ),
    );
  }
}

/// 묶음 75 #325: 장인 스킬 칸은 금테
class SkillMasterFrame extends StatelessWidget {
  const SkillMasterFrame({super.key, required this.id, required this.stage, required this.child});

  final String id;
  final MasteryStage? stage;
  final Widget child;

  @override
  Widget build(BuildContext context) => stage != MasteryStage.master
      ? child
      : DecoratedBox(
          key: Key('skillMaster_$id'),
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.goldBright, width: 2.5),
            boxShadow: [BoxShadow(color: AppColors.gold.withValues(alpha: 0.35), blurRadius: 10)],
          ),
          child: child,
        );
}

/// 묶음 85 #414: 직업 숙련 — 스킬을 모두 끝까지 올린 뒤 남는 포인트 (1점 = 스킬 +1%)
class _DrillRow extends StatelessWidget {
  const _DrillRow({required this.controller, required this.job, required this.onRaise});

  final AppController controller;
  final JobId job;
  final VoidCallback onRaise;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final n = c.jobDrill(job);
    final can = c.canRaiseDrill(job);
    final open = c.jobSkillsMaxed(job);
    return Container(
      key: Key('jobDrill_${job.name}'),
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
      decoration: BoxDecoration(color: const Color(0xFF26224D), borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('직업 숙련 $n점 · 스킬 +$n%',
                key: const Key('jobDrillText'),
                style: TextStyle(
                    color: open ? AppColors.goldBright : AppColors.textMuted, fontSize: 12.5, fontWeight: FontWeight.w800)),
            KText(
                n >= JobRules.drillMax
                    ? '끝까지 올렸어요'
                    : open
                        ? '남은 포인트를 넣을 수 있어요'
                        : '스킬을 모두 Lv.${JobRules.openMaxLevel(c.player.level.level)}까지 올리면 열려요',
                style: const TextStyle(color: AppColors.textMuted, fontSize: 11)),
          ]),
        ),
        GestureDetector(
          key: Key('jobDrillRaise_${job.name}'),
          onTap: can
              ? () async {
                  await c.raiseDrill(job);
                  onRaise();
                }
              : null,
          child: Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: can ? const Color(0xFF2F8A3C) : const Color(0xFF3A3468), width: 2),
              gradient: can
                  ? const LinearGradient(
                      begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF8DE59A), Color(0xFF4FBF61)])
                  : null,
              color: can ? null : const Color(0xFF2A2650),
            ),
            child: Icon(Icons.add_rounded, size: 22, color: can ? const Color(0xFF0D2412) : AppColors.textMuted),
          ),
        ),
      ]),
    );
  }
}

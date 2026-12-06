part of '../erbard_screens.dart';

/// 묶음 102 #531: 에르바르드 연대기 — 지금 장의 할 일 (걷기 · 건네기 · 싸움 · 다음 장)
Future<void> showChronicleSheet(BuildContext context, AppController c) => showGameSheet<void>(
      context: context,
      builder: (sheet) => ChronicleSheet(controller: c),
    );

class ChronicleSheet extends StatelessWidget {
  const ChronicleSheet({super.key, required this.controller});

  final AppController controller;

  static String? stageOf(int part) => switch (part) {
        1 => 'assets/images/npc_odel_stage.webp',
        3 => 'assets/images/npc_brita_stage.webp',
        _ => null,
      };

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: controller,
        builder: (context, _) => _body(context),
      );

  Widget _body(BuildContext context) {
    final c = controller;
    final ch = c.chronChapter;
    final part = c.chronPart <= 0 ? null : ChronicleRules.part(c.chronPart);
    return Padding(
      key: const Key('chronSheet'),
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          if (part != null && stageOf(part.n) != null)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Image.asset(stageOf(part.n)!, width: 76, height: 76, errorBuilder: (_, __, ___) => const SizedBox(width: 76)),
            ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(part == null ? '에르바르드 연대기' : '연대기 ${part.n}편 「${part.title}」', style: AppText.title(17)),
              if (ch != null)
                Text('${ch.n}장 · ${ch.title}', style: const TextStyle(color: AppColors.goldBright, fontSize: 13.5, fontWeight: FontWeight.w800)),
            ]),
          ),
        ]),
        const SizedBox(height: 8),
        KText(c.chronGoal, key: const Key('chronGoal'), style: const TextStyle(color: AppColors.text, fontSize: 13.5, height: 1.35)),
        if (ch != null && c.chronicle.has(ch.opening.id)) ...[
          const SizedBox(height: 12),
          _StepRow(controller: c),
          for (final g in ch.gives) _GiveRow(controller: c, give: g),
          for (final f in ch.fights) _FightRow(controller: c, fight: f),
          if (ch.part == 2) _Pieces(have: c.chronicle.pieces),
          const SizedBox(height: 10),
          if (c.chronGoalMet && ch.ending == null)
            GoldButton(
              key: const Key('chronNext'),
              label: ch.n < 3 ? '다음 장으로' : '이야기 마무리',
              onPressed: () async {
                final note = await c.chronNext();
                if (!context.mounted) return;
                if (note != null) showTopNotice(context, note, icon: Icons.auto_stories_rounded);
                await showAct4Pending(context, c);
              },
            )
          else if (c.pendingChronScene != null)
            GoldButton(
              key: const Key('chronWatch'),
              label: '이야기 보기',
              onPressed: () => showAct4Pending(context, c),
            ),
        ] else if (c.pendingChronScene != null) ...[
          const SizedBox(height: 10),
          GoldButton(key: const Key('chronWatch'), label: '이야기 보기', onPressed: () => showAct4Pending(context, c)),
        ],
      ]),
    );
  }
}

class _Done extends StatelessWidget {
  const _Done({required this.on});
  final bool on;

  @override
  Widget build(BuildContext context) => Icon(
        on ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
        size: 20,
        color: on ? AppColors.goldBright : AppColors.textMuted,
      );
}

class _StepRow extends StatelessWidget {
  const _StepRow({required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Padding(
      key: const Key('chronSteps'),
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(children: [
        const Icon(Icons.directions_walk_rounded, color: AppColors.goldBright, size: 22),
        const SizedBox(width: 8),
        const Text('걷기', style: TextStyle(color: AppColors.text, fontSize: 14, fontWeight: FontWeight.w700)),
        const SizedBox(width: 10),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
                value: c.chronStepProgress, minHeight: 6, backgroundColor: const Color(0x33FFFFFF), color: AppColors.goldBright),
          ),
        ),
        const SizedBox(width: 8),
        _Done(on: c.chronStepsDone),
      ]),
    );
  }
}

class _GiveRow extends StatelessWidget {
  const _GiveRow({required this.controller, required this.give});
  final AppController controller;
  final ChronGive give;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final done = c.chronGiveDone(give);
    final enough = c.chronHave(give) >= give.count - c.chronGiven(give);
    return Padding(
      key: Key('chronGive_${give.key}'),
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        MaterialIcon(give.material ?? MaterialId.slimeJelly, size: 32),
        const SizedBox(width: 8),
        Expanded(
          child: Text('${give.label} ${give.count}',
              style: TextStyle(color: done ? AppColors.textMuted : AppColors.text, fontSize: 14, fontWeight: FontWeight.w700)),
        ),
        if (done)
          const _Done(on: true)
        else
          Builder(
            builder: (cell) => GestureDetector(
              onTap: enough ? null : () => showNearNotice(cell, '${josa(give.label, '이/가')} 모자라요'),
              child: AbsorbPointer(
                absorbing: !enough,
                child: GoldButton(
                  label: '건네기',
                  height: 34,
                  fontSize: 13,
                  onPressed: !enough
                      ? null
                      : () async {
                          final r = await c.chronGive(give);
                          if (!cell.mounted) return;
                          if (r == ChronGiveResult.short) showNearNotice(cell, '${josa(give.label, '이/가')} 모자라요');
                        },
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

class _FightRow extends StatelessWidget {
  const _FightRow({required this.controller, required this.fight});
  final AppController controller;
  final ChronFight fight;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final done = c.chronFightDone(fight);
    final wins = c.chronWinsOf(fight);
    final free = c.chronFreePiece(fight);
    final e = ErbardRules.estate(fight.estate);
    return Padding(
      key: Key('chronFight_${fight.key}'),
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        Image.asset(e == null ? ErbardRules.ticketImage : ErbardRules.estateIcon(e), width: 32, height: 32,
            errorBuilder: (_, __, ___) => const SizedBox(width: 32)),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(fight.name, style: TextStyle(color: done ? AppColors.textMuted : AppColors.text, fontSize: 14, fontWeight: FontWeight.w700)),
            const SizedBox(height: 3),
            Row(children: [
              for (var k = 0; k < fight.slots; k++)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Icon(wins & (1 << k) != 0 ? Icons.circle : Icons.circle_outlined, size: 11, color: AppColors.goldBright),
                ),
            ]),
          ]),
        ),
        if (done)
          const _Done(on: true)
        else if (free)
          GoldButton(
            key: Key('chronPiece_${fight.key}'),
            label: '조각 받기',
            height: 34,
            fontSize: 13,
            onPressed: () async {
              final ok = await c.chronTakePiece(fight);
              if (ok && context.mounted) showTopNotice(context, '우리 길드 영지라 싸움 없이 장부 조각을 받았어요', icon: Icons.flag_rounded);
            },
          )
        else
          GoldButton(
            key: Key('chronFightGo_${fight.key}'),
            label: '싸우기',
            height: 34,
            fontSize: 13,
            onPressed: () async {
              final b = c.startChronFight(fight);
              if (b == null || e == null) return;
              await Navigator.of(context).push(MaterialPageRoute<void>(
                  fullscreenDialog: true, builder: (_) => ErbardBattleScreen(controller: c, battle: b, estate: e, chron: true)));
            },
          ),
      ]),
    );
  }
}

class _Pieces extends StatelessWidget {
  const _Pieces({required this.have});
  final int have;

  @override
  Widget build(BuildContext context) => Padding(
        key: const Key('chronPieces'),
        padding: const EdgeInsets.only(top: 2, bottom: 6),
        child: Row(children: [
          const Text('장부 조각', style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
          const SizedBox(width: 8),
          for (var i = 0; i < ChronicleRules.ledgerPieces; i++)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Opacity(
                opacity: i < have ? 1 : 0.25,
                child: Image.asset(ChronicleRules.pieceImage, width: 30, height: 30,
                    errorBuilder: (_, __, ___) => const Icon(Icons.description_rounded, size: 26, color: AppColors.goldBright)),
              ),
            ),
        ]),
      );
}

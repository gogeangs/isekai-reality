part of '../board_screen.dart';

/// 길드 의뢰 칸 (예전 「수시 의뢰」)
class _ErrandPanel extends StatelessWidget {
  const _ErrandPanel({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final b = controller.board;
    return FoldingQuestPanel(
      done: false,
      foldedText: '',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const BoardPlaque('조합 의뢰'),
          const _BoardNote('수락하면 시작 · 끝내면 2시간 뒤 새 의뢰 · 자정에 모두 바뀌어요'),
          const SizedBox(height: 4),
          // 다 한 의뢰(받기)가 맨 위
          // #580 호위에서 돌아오는 길 습격 (자정까지 남아 있음)
          if (controller.escortAmbush) ...[
            QuestCard(
              key: const Key('escortAmbushNote'),
              seed: 3,
              title: '습격! 수레를 노리는 몬스터',
              progress: '${controller.escortAmbushAllies.map((a) => a.name).join(' · ')}와 함께 · 자정까지',
              reward: '이기면 금화 더 · 동료가 더 강해져요',
              done: false,
              glow: true,
              icon: const Icon(Icons.warning_amber_rounded, color: Color(0xFFB04A3A), size: 30),
              button: '싸우기',
              buttonGold: true,
              onButton: () => fightEscortAmbush(context, controller),
            ),
            const SizedBox(height: 6),
          ],
          NoteGrid(children: [
            for (final i in _errandOrder(controller, [for (var i = 0; i < b.slots.length; i++) i]))
              _ErrandNote(controller: controller, slot: i),
          ]),
        ],
      ),
    );
  }
}

/// 길드 의뢰 남은 시간 (자정까지)
String _untilMidnight(DateTime now) {
  final mid = DateTime(now.year, now.month, now.day + 1);
  final left = mid.difference(now);
  return left.inHours > 0
      ? '${left.inHours}시간 ${left.inMinutes % 60}분'
      : '${left.inMinutes % 60 + 1}분';
}

class _ErrandNote extends StatefulWidget {
  const _ErrandNote({required this.controller, required this.slot});

  final AppController controller;
  final int slot;

  @override
  State<_ErrandNote> createState() => _ErrandNoteState();
}

class _ErrandNoteState extends State<_ErrandNote> {
  /// 방금 보상을 받은 쪽지 (인장 → 사라짐)
  (String, String)? _claimed;

  Future<void> _claim(ErrandTemplate t) async {
    final c = widget.controller;
    final ok = await c.claimErrand(widget.slot);
    if (!mounted || !ok) return;
    setState(() => _claimed = (
          'errand|${widget.slot}|${t.id}|${c.now.millisecondsSinceEpoch}',
          t.title
        ));
    if (t.id == BoardRules.escortErrand.id) {
      await showEscortResult(context, c);
    } else {
      showTopNotice(context, '의뢰 완료! ${t.rewardLabel}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final slot = widget.slot;
    final b = c.board;
    final s = b.slots[slot];
    final t = c.errandAt(slot);
    final claimed = _claimed;
    if (claimed != null && !_vanished.contains(claimed.$1)) {
      return VanishingNote(
        id: claimed.$1,
        child: SmallNote(title: claimed.$2, seed: slot + 7, done: true),
      );
    }
    if (t == null) {
      final ready = s.readyAt;
      final String text;
      if (ready != null && c.now.isBefore(ready)) {
        final left = ready.difference(c.now);
        text = '다음 의뢰 · ${left.inHours > 0 ? '${left.inHours}시간 ' : ''}'
            '${left.inMinutes % 60 + (left.inHours == 0 && left.inMinutes % 60 == 0 ? 1 : 0)}분';
      } else {
        text = '곧 새 의뢰가 붙어요';
      }
      // 「새 의뢰가 붙기까지」 빈칸 (흐린 넓은 카드)
      return QuestCard(
        key: Key('errandEmpty_$slot'),
        seed: slot + 7,
        title: text,
        done: false,
        icon: const Icon(Icons.hourglass_bottom_rounded, color: kInkSoft, size: 30),
      );
    }
    final progress = c.errandProgress(slot);
    final done = s.accepted && progress >= t.target;
    final escort = t.id == BoardRules.escortErrand.id;
    final left = escort ? c.escortLeft(slot) : null;
    return SmallNote(
      key: Key('errandNote_$slot'),
      npc: _npcOf(t),
      title: t.title,
      seed: slot + (s.templateId?.length ?? 0),
      ratio: s.accepted
          ? escort
              ? (left == null ? 1 : 1 - left.inSeconds / BoardRules.escortTime.inSeconds)
              : progress / t.target
          : null,
      progress: s.accepted
          ? escort
              ? (left == null ? '돌아왔어요' : '호위 중 · ${(left.inSeconds + 59) ~/ 60}분')
              : '${comma(progress)} / ${comma(t.target)}${t.unit}'
          : '수락 전',
      glow: done,
      sealed: s.accepted && !done,
      reward: escort ? _escortRewardLabel : t.rewardLabel,
      icon: _npcOf(t) == null ? const GameIcon('board', size: 36) : null,
      button: done ? '받기' : (!s.accepted ? '수락하기' : null),
      onTap: done
          ? () => _claim(t)
          : () => showErrandDetail(context, c, slot),
    );
  }
}

/// #580 호위 결과 창: 받은 것 · 습격이면 「지금 싸우기 / 나중에」 (나중이면 게시판에 남아 있다가 자정에 사라짐)
Future<void> showEscortResult(BuildContext context, AppController c) {
  if (!context.mounted) return Future.value();
  final lines = c.lastEscortLines;
  final ambush = c.escortAmbush;
  return showGameSheet<void>(
    context: context,
    builder: (sheet) => Padding(
      key: const Key('escortResult'),
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const GameIcon('carriage', size: 36, fallback: Icons.airport_shuttle_rounded),
          const SizedBox(width: 8),
          Expanded(child: Text('호위에서 돌아왔어요', style: AppText.title(18))),
        ]),
        const SizedBox(height: 10),
        for (final l in lines)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: KText(l,
                style: const TextStyle(color: AppColors.goldBright, fontSize: 13.5, fontWeight: FontWeight.w700)),
          ),
        const SizedBox(height: 12),
        if (ambush) ...[
          const KText('습격! 돌아오는 길에 수레를 노리는 몬스터가 붙었어요!',
              key: Key('escortAmbushLine'),
              style: TextStyle(color: Color(0xFFFF9C8A), fontSize: 13.5, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          GoldButton(
            key: const Key('escortFightNow'),
            label: '지금 싸우기',
            height: 46,
            onPressed: () {
              Navigator.of(sheet).pop();
              fightEscortAmbush(context, c);
            },
          ),
          TextButton(
            key: const Key('escortFightLater'),
            onPressed: () => Navigator.of(sheet).pop(),
            child: const Text('나중에 · 게시판에 남겨 둬요 (자정까지)', style: TextStyle(color: AppColors.textMuted)),
          ),
        ] else
          GoldButton(label: '좋아요', height: 44, onPressed: () => Navigator.of(sheet).pop()),
      ]),
    ),
  );
}

/// #580 습격 싸움 — 주인공 + 호위 동료가 전투 화면에서 직접
Future<void> fightEscortAmbush(BuildContext context, AppController c) async {
  if (!context.mounted) return;
  if (c.hp <= 0) {
    showTopNotice(context, '체력이 없어요 · 쉬고 나서 싸워요');
    return;
  }
  final e = c.escortAmbushEncounter();
  if (e == null) {
    showTopNotice(context, '습격이 지나갔어요');
    return;
  }
  try {
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => Act3BattleScreen(controller: c, encounter: e)));
  } catch (_) {
    if (context.mounted) showTopNotice(context, '싸움을 열지 못했어요 · 잠시 뒤 다시');
  }
}

/// #575 호위 의뢰 보상 줄 (숫자는 받을 때)
const _escortRewardLabel = '금화 + 단계 재료 + 가끔 장비';

/// #575 호위 보낼 동료 고르기 (1~2명). 고른 id 목록 (그만두면 null)
Future<List<String>?> pickEscortAllies(BuildContext context, AppController c) {
  final picked = <String>{};
  return showGameSheet<List<String>>(
    context: context,
    builder: (sheet) => StatefulBuilder(
      builder: (sheet, setSheet) {
        final choices = c.escortChoices;
        return SafeArea(
          child: Padding(
            key: const Key('escortPicker'),
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('호위 보낼 동료', style: AppText.title(19)),
                const SizedBox(height: 4),
                const KText('한두 명 · 60분 동안 상인 수레를 이웃 마을까지 지켜요. 그동안 3막 싸움 · 훈련 · 마차에 못 데려가요.',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
                const SizedBox(height: 10),
                if (choices.isEmpty)
                  const KText('지금 보낼 수 있는 동료가 없어요.',
                      style: TextStyle(color: AppColors.textMuted, fontSize: 14))
                else
                  ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * 0.5),
                    child: ListView(shrinkWrap: true, children: [
                      for (final a in choices)
                        CheckboxListTile(
                          key: Key('escortAlly_${a.id}'),
                          dense: true,
                          value: picked.contains(a.id),
                          activeColor: AppColors.gold,
                          onChanged: !picked.contains(a.id) && picked.length >= BoardRules.escortAlliesMax
                              ? null
                              : (v) => setSheet(() => v == true ? picked.add(a.id) : picked.remove(a.id)),
                          title: Text('${a.name} · Lv.${a.level}',
                              style: const TextStyle(color: AppColors.text, fontSize: 14, fontWeight: FontWeight.w700)),
                        ),
                    ]),
                  ),
                const SizedBox(height: 10),
                GoldButton(
                  key: const Key('escortGo'),
                  label: picked.isEmpty ? '동료를 골라요' : '${picked.length}명 보내기',
                  onPressed: picked.isEmpty ? null : () => Navigator.of(sheet).pop(picked.toList()),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

/// 길드 의뢰 상세 창 (큰 양피지): 이름·설명·진행·보상·남은 시간 + 수락/포기/보상 받기.
/// 수락 도장 「쿵」은 여기서
Future<void> showErrandDetail(
        BuildContext context, AppController c, int slot) =>
    showGameSheet<void>(
      context: context,
      builder: (sheet) => TourScreenMark(
        name: 'errandDetail',
        child: _ErrandDetail(controller: c, slot: slot),
      ),
      backgroundColor: Colors.transparent,
);

class _ErrandDetail extends StatefulWidget {
  const _ErrandDetail({required this.controller, required this.slot});

  final AppController controller;
  final int slot;

  @override
  State<_ErrandDetail> createState() => _ErrandDetailState();
}

class _ErrandDetailState extends State<_ErrandDetail> {
  bool? _wasAccepted;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: widget.controller,
        builder: (context, _) {
          final c = widget.controller;
          final slot = widget.slot;
          final s = c.board.slots[slot];
          final t = c.errandAt(slot);
          if (t == null) return const SizedBox.shrink();
          final progress = c.errandProgress(slot);
          final done = s.accepted && progress >= t.target;
          final stampIn = _wasAccepted == false && s.accepted;
          _wasAccepted = s.accepted;
          return _DetailSheet(
            seed: slot,
            stamp: done
                ? null
                : s.accepted
                    ? WaxSeal(key: ValueKey('seal_$slot'), stampIn: stampIn, size: 42)
                    : null,
            title: t.title,
            line: t.id == BoardRules.escortErrand.id
                ? (s.accepted
                    ? '${[for (final id in s.allies) c.allies.where((a) => a.id == id).firstOrNull?.name ?? ''].where((n) => n.isNotEmpty).join(' · ')} — 수레를 지키러 갔어요. 돌아오면 쪽지가 빛나요.'
                    : '동료 한두 명이 상인 수레를 이웃 마을까지 지켜 줘요 · 60분. 가끔 돌아오는 길에 습격이 있어요.')
                : switch ((_npcOf(t), s.accepted)) {
              (final n?, false) =>
                '${josa(VillageRules.npc(n).name, '이/가')} 붙인 쪽지예요. 수락하면 그때부터 세요.',
              (_, true) => '수락했어요. 끝내면 쪽지가 빛나요.',
              _ => '수락하면 그때부터 세요.',
            },
            ratio: s.accepted ? progress / t.target : null,
            progress: s.accepted
                ? '${comma(progress)} / ${comma(t.target)}${t.unit}'
                : null,
            rewards: t.id == BoardRules.escortErrand.id
                ? const NoteRewards(items: [
                    (GameIcon('gold', size: 15, fallback: Icons.monetization_on_rounded), '금화'),
                    (Icon(Icons.diamond_outlined, size: 15, color: kInkSoft), '단계 재료'),
                    (Icon(Icons.shield_outlined, size: 15, color: kInkSoft), '가끔 장비'),
                  ])
                : ErrandRewards(t: t, level: c.player.level.level),
            timeLeft: '자정까지 ${_untilMidnight(c.now)}',
            actions: [
              // 「포기」는 왼쪽에 붉은 테두리 작은 버튼, 누르면 확인 창
              if (s.accepted && !done) ...[
                _AbandonButton(
                  key: Key('errandAbandon_$slot'),
                  onConfirmed: () async {
                    await c.abandonErrand(slot);
                    if (context.mounted) Navigator.of(context).maybePop();
                  },
                ),
                const SizedBox(width: 16),
              ],
              Expanded(
                child: GoldButton(
                  key: Key(!s.accepted
                      ? 'errandAccept_$slot'
                      : done
                          ? 'errandClaim_$slot'
                          : 'errandWait_$slot'),
                  label: !s.accepted
                      ? '수락하기'
                      : done
                          ? '보상 받기'
                          : '진행 중',
                  height: 44,
                  fontSize: 15,
                  onPressed: !s.accepted && t.id == BoardRules.escortErrand.id
                      ? () async {
                          if (!c.escortFitsToday) {
                            showTopNotice(context, '자정 전에 돌아올 수 없어요 · 내일 새 의뢰로');
                            return;
                          }
                          final allies = await pickEscortAllies(context, c);
                          if (allies == null || !context.mounted) return;
                          final ok = await c.acceptEscort(slot, allies);
                          if (!context.mounted) return;
                          if (!ok) {
                            showTopNotice(context, '지금은 보낼 수 없어요');
                            return;
                          }
                          await Future<void>.delayed(const Duration(milliseconds: 1100));
                          if (context.mounted) Navigator.of(context).maybePop();
                        }
                      : !s.accepted
                      ? () async {
                          await c.acceptErrand(slot);
                          // 도장이 「쿵」 찍힌 걸 보고 닫힌다
                          await Future<void>.delayed(
                              const Duration(milliseconds: 1100));
                          if (context.mounted) Navigator.of(context).maybePop();
                        }
                      : done
                          ? () async {
                              final ok = await c.claimErrand(slot);
                              if (!context.mounted) return;
                              final nav = Navigator.of(context);
                              nav.maybePop();
                              if (ok) {
                                if (t.id == BoardRules.escortErrand.id) {
                                  if (nav.mounted) await showEscortResult(nav.context, c);
                                } else {
                                  showTopNotice(context, '의뢰 완료! ${t.rewardLabel}');
                                }
                              }
                            }
                          : null,
                ),
              ),
            ],
          );
        },
      );
}

/// 길드 의뢰 보상 띠: 금화·마석·재료를 아이콘과 함께
/// 마을 사람 쪽지의 그 사람
Npc? _npcOf(ErrandTemplate t) =>
    Npc.values.where((n) => n.name == t.npc).firstOrNull;

class ErrandRewards extends StatelessWidget {
  const ErrandRewards({super.key, required this.t, this.level = 1});

  final ErrandTemplate t;

  /// #552 받는 때 레벨 따라 오른 값을 보여 줌
  final int level;

  @override
  Widget build(BuildContext context) => NoteRewards(items: [
        if (t.exp > 0)
          (
            const Icon(Icons.auto_awesome_rounded, size: 15, color: kInkSoft),
            '경험치 ${QuestRules.expAt(t.exp, level)}'
          ),
        if (t.gold > 0)
          (
            const GameIcon('gold',
                size: 15, fallback: Icons.monetization_on_rounded),
            '금화 ${QuestRules.goldAt(t.gold, level)}'
          ),
        if (t.manaStones > 0)
          (
            const GameIcon('mana_stone',
                size: 15, fallback: Icons.diamond_rounded),
            '마석 ${t.manaStones}'
          ),
        for (final e in t.materials.entries)
          (MaterialIcon(e.key, size: 15), '${Materials.info(e.key).name} ${e.value}'),
      ]);
}

/// 의뢰 포기 버튼 (붉은 테두리, 누르면 확인 창)
class _AbandonButton extends StatelessWidget {
  const _AbandonButton({super.key, required this.onConfirmed});

  final Future<void> Function() onConfirmed;

  @override
  Widget build(BuildContext context) => OutlinedButton(
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFFA8322A),
          side: const BorderSide(color: Color(0xFFB8453A), width: 1.6),
          backgroundColor: const Color(0x22B8453A),
          minimumSize: const Size(64, 44),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        onPressed: () async {
          final ok = await showDialog<bool>(
            context: context,
            builder: (d) => GameAlert(
              title: const Text('이 의뢰를 포기할까요?'),
              content: const KText('지금까지 센 것은 사라지고, 2시간 뒤 새 의뢰가 붙어요.'),
              actions: [
                TextButton(
                    key: const Key('errandAbandonNo'),
                    onPressed: () => Navigator.of(d).pop(false),
                    child: const Text('계속하기')),
                TextButton(
                    key: const Key('errandAbandonYes'),
                    onPressed: () => Navigator.of(d).pop(true),
                    child: const Text('포기하기')),
              ],
            ),
          );
          if (ok == true) await onConfirmed();
        },
        child: const Text('포기',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
      );
}

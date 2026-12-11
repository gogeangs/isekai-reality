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
      showTopNotice(context, _doneLine(c, t));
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
        // #608 모래시계 그림 (옆 쪽지의 둥근 얼굴 표지와 같은 크기 44)
        icon: Image.asset('assets/images/icon_hourglass.webp',
            key: const Key('errandHourglass'),
            width: 44,
            height: 44,
            errorBuilder: (_, __, ___) => const Icon(Icons.hourglass_bottom_rounded, color: kInkSoft, size: 30)),
      );
    }
    final progress = c.errandProgress(slot);
    final done = s.accepted && progress >= t.target;
    final escort = t.id == BoardRules.escortErrand.id;
    final left = escort ? c.escortLeft(slot) : null;
    // #588 납품: 가진 수 / 필요한 수 (받기 전에도)
    final deliver = DeliverRules.isDeliver(t.id);
    final have = deliver ? c.deliverHave(t) : 0;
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
      progress: deliver
          ? '가진 것 ${comma(have)} / ${comma(t.target)}${t.unit}${s.accepted ? '' : ' · 수락 전'}'
          : s.accepted
          ? escort
              ? (left == null ? '돌아왔어요' : '호위 중 · ${(left.inSeconds + 59) ~/ 60}분')
              : '${comma(progress)} / ${comma(t.target)}${t.unit}'
          : '수락 전',
      glow: done,
      sealed: s.accepted && !done,
      reward: escort
          ? _escortRewardLabel
          : deliver
              ? '금화 ${comma(c.deliverGold(t, c.player.level.level))}'
              : t.rewardLabel,
      icon: _npcOf(t) == null
          ? (deliver
              ? MaterialIcon(DeliverRules.materialOf(t.id)!, size: 36)
              : const GameIcon('board', size: 36))
          : null,
      button: done ? (deliver ? '건네기' : '받기') : (!s.accepted ? '수락하기' : null),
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

/// 의뢰를 끝낸 알림 (#588 납품은 「건넸어요」)
String _doneLine(AppController c, ErrandTemplate t) => DeliverRules.isDeliver(t.id)
    ? '건넸어요! 금화 ${comma(c.deliverGold(t, c.player.level.level))}'
    : '의뢰 완료! ${t.rewardLabel}';

/// #575 호위 의뢰 보상 줄 (숫자는 받을 때)
const _escortRewardLabel = '금화 + 단계 재료 + 가끔 장비';

/// #575 호위 보낼 동료 고르기 (1~2명). 고른 id 목록 (그만두면 null).
/// #597 얼굴 칸 세 개씩 · 칸을 눌러 고름 · 둘을 고르면 나머지는 흐리게 · 레벨 높은 순
Future<List<String>?> pickEscortAllies(BuildContext context, AppController c) {
  final picked = <String>[];
  return showGameSheet<List<String>>(
    context: context,
    builder: (sheet) => StatefulBuilder(
      builder: (sheet, setSheet) {
        final choices = [...c.escortChoices];
        final order = {for (final (i, a) in choices.indexed) a.id: i};
        choices.sort((a, b) => a.level != b.level ? b.level.compareTo(a.level) : order[a.id]!.compareTo(order[b.id]!));
        final full = picked.length >= BoardRules.escortAlliesMax;
        String nameOf(String id) => choices.firstWhere((a) => a.id == id).name;
        return SafeArea(
          child: Padding(
            key: const Key('escortPicker'),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('호위 보낼 동료', style: AppText.title(19)),
                const SizedBox(height: 6),
                const Wrap(spacing: 6, runSpacing: 6, children: [
                  InfoChip('한두 명'),
                  InfoChip('60분'),
                  InfoChip('그동안 싸움 · 훈련 · 마차에 못 가요'),
                ]),
                const SizedBox(height: 12),
                if (choices.isEmpty)
                  const KText('지금 보낼 수 있는 동료가 없어요.',
                      style: TextStyle(color: AppColors.textMuted, fontSize: 14))
                else
                  FacePickGrid(
                    maxHeight: MediaQuery.sizeOf(sheet).height * 0.6,
                    children: [
                      for (final a in choices)
                        FacePickCell(
                          key: Key('escortAlly_${a.id}'),
                          face: _AllyPortrait(look: c.allyLook(a)),
                          name: a.name,
                          sub: 'Lv.${a.level} · ${c.allyJobName(a)}',
                          selected: picked.contains(a.id),
                          enabled: !full,
                          onTap: () => setSheet(() => picked.contains(a.id) ? picked.remove(a.id) : picked.add(a.id)),
                        ),
                    ],
                  ),
                const SizedBox(height: 12),
                SendButton(
                  key: const Key('escortGo'),
                  label: picked.isEmpty ? '동료를 골라요' : '${picked.map(nameOf).join(' · ')} 보내기',
                  onPressed: picked.isEmpty ? null : () => Navigator.of(sheet).pop(List.of(picked)),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

/// 동료 얼굴 (칸 크기에 맞춘 네모 그림 · 직업 그림은 얼굴 쪽)
class _AllyPortrait extends StatelessWidget {
  const _AllyPortrait({required this.look});

  final ({String? art, String? face, int color}) look;

  @override
  Widget build(BuildContext context) {
    final src = look.face ?? look.art;
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: ColoredBox(
        color: Color(look.color).withValues(alpha: 0.25),
        child: src == null
            ? Icon(Icons.person_rounded, color: Color(look.color), size: 48)
            : Image.asset(src,
                fit: BoxFit.cover,
                alignment: src.contains('ally_job_') ? const Alignment(0, -0.8) : Alignment.topCenter,
                errorBuilder: (_, __, ___) => Icon(Icons.person_rounded, color: Color(look.color), size: 48)),
      ),
    );
  }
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
          final deliver = DeliverRules.materialOf(t.id);
          final have = deliver == null ? 0 : c.deliverHave(t);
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
            line: deliver != null
                ? '${DeliverRules.orderLine(deliver)} ${s.accepted ? '가진 것을 건네면 끝나요.' : '수락한 뒤 가진 것을 건네면 끝나요.'}'
                : t.id == BoardRules.escortErrand.id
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
            progress: deliver != null
                ? '가진 것 ${comma(have)} / ${comma(t.target)}${t.unit}'
                : s.accepted
                ? '${comma(progress)} / ${comma(t.target)}${t.unit}'
                : null,
            rewards: t.id == BoardRules.escortErrand.id
                ? const NoteRewards(items: [
                    (GameIcon('gold', size: 15, fallback: Icons.monetization_on_rounded), '금화'),
                    (Icon(Icons.diamond_outlined, size: 15, color: kInkSoft), '단계 재료'),
                    (Icon(Icons.shield_outlined, size: 15, color: kInkSoft), '가끔 장비'),
                  ])
                : ErrandRewards(
                    t: t,
                    level: c.player.level.level,
                    gold: deliver == null ? null : c.deliverGold(t, c.player.level.level)),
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
                      : deliver != null
                          ? '건네기'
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
                                  showTopNotice(context, _doneLine(c, t));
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
  const ErrandRewards({super.key, required this.t, this.level = 1, this.gold});

  final ErrandTemplate t;

  /// #588 납품 의뢰처럼 금화를 따로 셈한 값 (없으면 [t] 의 금화)
  final int? gold;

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
            '금화 ${gold ?? QuestRules.goldAt(t.gold, level)}'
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

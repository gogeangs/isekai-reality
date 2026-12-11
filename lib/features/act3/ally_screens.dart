import 'dart:async';
import 'dart:math' as math;
import '../../theme/game_sheet.dart';

import 'package:flutter/material.dart' hide Element;

import '../../app_controller.dart';
import '../../core/format.dart';
import '../../core/models/act3_state.dart';
import '../../core/models/armory.dart';
import '../../core/rules/rules.dart';
import '../../theme/app_colors.dart';
import '../../theme/ornaments.dart';
import '../../theme/top_notice.dart';
import '../smithy/equipment_view.dart';
import 'act3_screen.dart' show AllyFace;
import '../profile/profile_screen.dart' show SocialFace;

part 'ally_screens/detail.dart';
part 'ally_screens/recruit.dart';

const List<String> _statNames = ['힘', '체력', '민첩', '지능'];

/// 주점 「동료」 탭: 데려가는 동료 둘 · 이야기 동료 · 이름 없는 동료 · 모집
/// 주점 「동료」 탭 — 맨 위 「나 + 데려갈 둘」 · 칩 · 2열 카드 · 모집권 띠
class AllyTab extends StatefulWidget {
  const AllyTab({super.key, required this.controller});

  final AppController controller;

  @override
  State<AllyTab> createState() => _AllyTabState();
}

enum _AllyFilter { all, story, adv }

class _AllyTabState extends State<AllyTab> {
  AppController get c => widget.controller;

  /// 고른 자리 (0 · 1) — 아래 카드를 누르면 여기에 끼움
  int? _pick;
  _AllyFilter _filter = _AllyFilter.all;

  /// 이번에 탭을 열었을 때 새로 온 동료 (「NEW」 리본, 열면 모두 본 것으로)
  final Set<String> _fresh = {};
  bool _seeing = false;

  void _noteFresh() {
    final now = [
      for (final a in c.act3.allies)
        if (c.allyIsNew(a.id)) a.id
    ];
    if (now.isEmpty || _seeing) return;
    _fresh.addAll(now);
    _seeing = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await c.seeNewAllies();
      _seeing = false;
    });
  }

  Future<void> _recruit(BuildContext context) async {
    if (c.rosterFull) {
      showTopNotice(context, '동료 자리가 꽉 찼어요 · 리안과 친해지면 늘어요', icon: Icons.info_outline_rounded);
      return;
    }
    final a = await c.recruit();
    if (!context.mounted) return;
    if (a == null) {
      showTopNotice(context, '모집권이 없어요', icon: Icons.info_outline_rounded);
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (d) => RecruitResultDialog(controller: c, first: a),
    );
  }

  Future<void> _adTicket(BuildContext context) async {
    final ok = await c.adTicket();
    if (!ok && context.mounted) {
      showTopNotice(context, '광고를 끝까지 보지 못해 모집권을 받지 못했어요', icon: Icons.info_outline_rounded);
    }
  }

  Future<void> _odds(BuildContext context) => showDialog<void>(
        context: context,
        builder: (d) => GameAlert(
          key: const Key('oddsDialog'),
          title: Text('모집 확률', style: AppText.title(18)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final l in Act3Rules.odds())
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: KText('· $l', style: const TextStyle(color: AppColors.text, fontSize: 13, height: 1.4)),
                ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d), child: const Text('닫기')),
          ],
        ),
      );

  /// 지금 보이는 목록 (고른 칩 · 보이는 순서) — 상세에서 ‹ › 로 넘길 때 같은 순서
  List<AllyData> get _list {
    final story = [
      for (final a in c.allies)
        if (a.isStory) a
    ];
    final adv = c.nameless;
    return switch (_filter) {
      _AllyFilter.story => story,
      _AllyFilter.adv => adv,
      _ => [...story, ...adv],
    };
  }

  void _detail(AllyData a) => Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => AllyDetailScreen(controller: c, allyId: a.id, order: [for (final x in _list) x.id])));

  /// 카드를 누르면: 데려가는 중이면 뺌, 아니면 고른 자리(없으면 빈 자리)에 끼움
  Future<void> _tapCard(AllyData a) async {
    if (c.allyTrainingLeft(a.id) case final left?) {
      showTopNotice(context, '훈련장에서 훈련 중이에요 · ${trainLeftLabel(left)} 남음', icon: Icons.info_outline_rounded);
      return;
    }
    final p = [...c.act3.party];
    if (p.contains(a.id)) {
      p.remove(a.id);
      setState(() => _pick = null);
      await c.setParty(p);
      return;
    }
    final at = _pick;
    if (at != null && at < p.length) {
      p[at] = a.id;
    } else if (p.length < 2) {
      p.add(a.id);
    } else {
      showTopNotice(context, '자리를 먼저 눌러 고르거나 한 명을 빼 주세요', icon: Icons.info_outline_rounded);
      return;
    }
    setState(() => _pick = null);
    await c.setParty(p);
  }

  @override
  Widget build(BuildContext context) {
    _noteFresh();
    final party = c.act3.party;
    final mates = c.partyAllies;
    final story = [
      for (final a in c.allies)
        if (a.isStory) a
    ];
    final adv = c.nameless;
    final list = switch (_filter) {
      _AllyFilter.story => story,
      _AllyFilter.adv => adv,
      _ => [...story, ...adv],
    };
    Widget slot(int i) {
      final a = i < mates.length ? mates[i] : null;
      final picked = _pick == i;
      return Expanded(
        child: GestureDetector(
          key: a == null ? Key('partySlotEmpty_$i') : Key('partySlot_${a.id}'),
          onTap: () => setState(() => _pick = picked ? null : i),
          child: Container(
            height: 104,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xCC2E2440),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                  color: picked ? const Color(0xFFFFB85C) : AppColors.gold.withValues(alpha: a == null ? 0.35 : 0.7),
                  width: picked ? 2.2 : 1.2),
            ),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              a == null
                  ? Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.textMuted)),
                      child: const Icon(Icons.add_rounded, color: AppColors.textMuted))
                  : AllyFace(look: c.allyLook(a), size: 46),
              const SizedBox(height: 3),
              Text(a?.name ?? '빈 자리',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.text, fontSize: 12.5, fontWeight: FontWeight.w800)),
              Text(a == null ? (picked ? '아래에서 고르기' : '눌러서 고르기') : 'Lv.${a.level} · ${c.allyJobName(a)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.textMuted, fontSize: 10.5)),
            ]),
          ),
        ),
      );
    }

    Widget chip(_AllyFilter f, String label) => Padding(
          padding: const EdgeInsets.only(right: 6),
          child: ChoiceChip(
            key: Key('allyChip_${f.name}'),
            label: Text(label),
            selected: _filter == f,
            onSelected: (_) => setState(() => _filter = f),
            selectedColor: AppColors.gold,
            backgroundColor: AppColors.chipBg,
            showCheckmark: false,
            labelStyle: TextStyle(
                color: _filter == f ? AppColors.night : AppColors.text, fontWeight: FontWeight.w700, fontSize: 12.5),
          ),
        );

    return Column(
      key: const Key('allyTab'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Expanded(child: Text('데려가는 동료', style: AppText.group(size: 15, color: AppColors.goldBright))),
          Text(_pick != null ? '아래에서 동료를 눌러 넣어요' : '자리를 누르고 동료를 골라요',
              style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
        ]),
        const SizedBox(height: 6),
        Row(key: const Key('allyParty'), children: [
          Expanded(
            child: Container(
              key: const Key('partySlotMe'),
              height: 104,
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xCC2E2440),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.goldBright, width: 1.4),
              ),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                ClipOval(
                  child: SizedBox(width: 46, height: 46, child: SocialFace(face: c.avatarFace, size: 46)),
                ),
                const SizedBox(height: 3),
                Text(c.profile.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: AppColors.goldBright, fontSize: 12.5, fontWeight: FontWeight.w800)),
                Text('Lv.${c.player.level.level} · ${c.pairName ?? c.mainJobLabel ?? '각성자'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: AppColors.textMuted, fontSize: 10.5)),
              ]),
            ),
          ),
          const SizedBox(width: 6),
          slot(0),
          const SizedBox(width: 6),
          slot(1),
        ]),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            chip(_AllyFilter.all, '전체 ${story.length + adv.length}'),
            chip(_AllyFilter.story, '이야기 ${story.length}'),
            chip(_AllyFilter.adv, '모험가 ${adv.length}/${c.rosterLimit}'),
          ]),
        ),
        const SizedBox(height: 8),
        if (list.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child:
                KText('아직 함께하는 모험가가 없어요. 모집권으로 불러 보세요.', style: TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
          ),
        for (var k = 0; k < list.length; k += 2) ...[
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
                child: _AllyCard(
                    c: c,
                    ally: list[k],
                    inParty: party.contains(list[k].id),
                    fresh: _fresh.contains(list[k].id),
                    onTap: _tapCard,
                    onDetail: _detail)),
            const SizedBox(width: 8),
            Expanded(
                child: k + 1 < list.length
                    ? _AllyCard(
                        c: c,
                        ally: list[k + 1],
                        inParty: party.contains(list[k + 1].id),
                        fresh: _fresh.contains(list[k + 1].id),
                        onTap: _tapCard,
                        onDetail: _detail)
                    : const SizedBox.shrink()),
          ]),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 4),
        // 모집권 띠 한 줄
        Container(
          key: const Key('allyRecruit'),
          padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFF4A2C18), Color(0xFF2D1D14)]),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.gold, width: 1.4),
          ),
          child: Row(children: [
            Image.asset(Act3Rules.ticketImage,
                width: 40,
                height: 40,
                errorBuilder: (_, __, ___) =>
                    const Icon(Icons.confirmation_number_rounded, color: AppColors.goldBright, size: 32)),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('모험가 부르기',
                    style: TextStyle(color: AppColors.text, fontSize: 14, fontWeight: FontWeight.w800)),
                Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text('모집권 ${c.recruitTickets}장',
                      key: const Key('ticketCount'),
                      style: const TextStyle(color: AppColors.goldBright, fontSize: 11.5, fontWeight: FontWeight.w700)),
                  GestureDetector(
                    key: const Key('oddsButton'),
                    onTap: () => _odds(context),
                    child: const Text(' · 확률 보기',
                        style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 11.5,
                            decoration: TextDecoration.underline,
                            decorationColor: AppColors.textMuted)),
                  ),
                ]),
              ]),
            ),
            // 모집권 0 + 광고 남음 → 큰 버튼이 광고 · 모집권이 있으면 아래 작은 광고 버튼
            SizedBox(
              width: 142,
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (c.recruitTickets <= 0 && c.canAdTicket)
                  AdButton(
                    key: const Key('adTicket'),
                    label: '광고 보고 1장',
                    height: 40,
                    onPressed: () => _adTicket(context),
                  )
                else
                  Opacity(
                    opacity: c.recruitTickets > 0 ? 1 : 0.5,
                    child: GoldButton(
                      key: const Key('recruitButton'),
                      label: c.recruitTickets > 0 ? '1장 쓰기' : '모집권이 없어요',
                      height: 40,
                      fontSize: c.recruitTickets > 0 ? 14 : 12.5,
                      onPressed: c.recruitTickets > 0 ? () => _recruit(context) : null,
                    ),
                  ),
                if (c.recruitTickets > 0 && c.canAdTicket) ...[
                  const SizedBox(height: 6),
                  SmallAdButton(
                    key: const Key('adTicketSmall'),
                    label: '광고 1장 · 오늘 1번',
                    onTap: () => _adTicket(context),
                  ),
                ],
              ]),
            ),
          ]),
        ),
        if (c.adTicketUsedToday)
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: KText('광고는 내일 다시 · 걸으면 모집권',
                key: Key('adTicketDone'),
                textAlign: TextAlign.right,
                style: TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
          ),
        const SizedBox(height: 4),
        KText('다리 너머에서 ${comma(Act3Rules.ticketSteps)}보 걸을 때마다 1장 (하루 ${Act3Rules.ticketStepsPerDay}장까지)',
            style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
      ],
    );
  }
}

/// 동료 카드 (얼굴 · 이름 · Lv · 역할 · 특성). 카드를 누르면 상세, 오른쪽 아래 버튼으로 데려가기 · 빼기
class _AllyCard extends StatelessWidget {
  const _AllyCard(
      {required this.c,
      required this.ally,
      required this.inParty,
      required this.onTap,
      required this.onDetail,
      this.fresh = false});

  final AppController c;
  final AllyData ally;
  final bool inParty;

  /// 새로 온 동료 「NEW」 리본
  final bool fresh;

  /// 데려가기 · 빼기 (지금 규칙 그대로)
  final void Function(AllyData) onTap;
  final void Function(AllyData) onDetail;

  @override
  Widget build(BuildContext context) {
    final traits = [
      for (final t in ally.traits)
        if (Act3Rules.trait(t) case final x?) x.name
    ];
    return Stack(clipBehavior: Clip.none, children: [
      Material(
        color: Colors.transparent,
        child: InkWell(
          key: Key('allyRow_${ally.id}'),
          onTap: () => onDetail(ally),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            key: Key('allyDetail_${ally.id}'),
            padding: const EdgeInsets.fromLTRB(8, 8, 6, 6),
            decoration: BoxDecoration(
              color: const Color(0xE6231C33),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                  color: inParty ? const Color(0xFFFFB85C) : AppColors.gold.withValues(alpha: 0.3),
                  width: inParty ? 2 : 1),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                AllyFace(look: c.allyLook(ally), size: 40),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(ally.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: AppColors.text, fontSize: 13, fontWeight: FontWeight.w800)),
                    // #579 모든 카드가 같은 높이: 별 줄 · 특성 줄은 늘 같은 자리 (이야기 동료는 작은 글, 특성은 한 줄 「…」)
                    SizedBox(
                      height: 14,
                      child: ally.isStory
                          ? const Text('이야기 동료',
                              key: Key('allyStoryTag'),
                              maxLines: 1,
                              style: TextStyle(color: AppColors.textMuted, fontSize: 10, height: 1.3))
                          : AllyStars(star: c.allyStar(ally), size: 11),
                    ),
                    Text('Lv.${ally.level} · ${c.allyJobName(ally)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: AppColors.textMuted, fontSize: 10.5)),
                    SizedBox(
                      height: 15,
                      child: Text(traits.join(' · '),
                          key: Key('allyTraitLine_${ally.id}'),
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: AppColors.goldBright, fontSize: 10.5)),
                    ),
                  ]),
                ),
              ]),
              const SizedBox(height: 4),
              Row(children: [
                Expanded(
                  child: c.escortAllies[ally.id] != null
                      ? Text('호위 중 · ${((c.escortAllies[ally.id]!.difference(c.now).inSeconds + 59) ~/ 60).clamp(1, 999)}분',
                          key: Key('allyEscortTag_${ally.id}'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: AppColors.goldBright, fontSize: 10.5, fontWeight: FontWeight.w800))
                      : c.allyTrainingLeft(ally.id) != null
                      ? Text('훈련 중 · ${trainLeftLabel(c.allyTrainingLeft(ally.id)!)}',
                          key: Key('allyTrainingTag_${ally.id}'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: AppColors.goldBright, fontSize: 10.5, fontWeight: FontWeight.w800))
                      : inParty
                      ? const Text('함께 가는 중',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: Color(0xFFFFB85C), fontSize: 10.5, fontWeight: FontWeight.w800))
                      : const SizedBox.shrink(),
                ),
                // 버튼: 누르는 범위 44 · 높이 32, 카드 누르기와 겹치지 않음
                GestureDetector(
                  key: Key('partyToggle_${ally.id}'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onTap(ally),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 44, minWidth: 64),
                    alignment: Alignment.centerRight,
                    child: Container(
                      height: 32,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: inParty ? const Color(0xFF272A58) : const Color(0x332A1A08),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                            color: inParty ? const Color(0xFF3B3F7A) : AppColors.goldBright,
                            width: inParty ? 1.2 : 1.6),
                      ),
                      child: Text(c.allyInTraining(ally.id) ? '훈련 중' : inParty ? '빼기' : '데려가기',
                          style: TextStyle(
                              color: inParty || c.allyInTraining(ally.id) ? AppColors.textMuted : AppColors.goldBright,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800)),
                    ),
                  ),
                ),
              ]),
            ]),
          ),
        ),
      ),
      if (fresh)
        Positioned(
          left: -4,
          top: -6,
          child: IgnorePointer(
            child: Container(
              key: Key('allyNew_${ally.id}'),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: const Color(0xFFE0574F),
                borderRadius: BorderRadius.circular(6),
                boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 3, offset: Offset(0, 1))],
              ),
              child: const Text('NEW',
                  style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 0.5)),
            ),
          ),
        ),
    ]);
  }
}

class _Stats extends StatelessWidget {
  const _Stats({required this.ally});

  final AllyData ally;

  @override
  Widget build(BuildContext context) => Text(
        [for (var i = 0; i < 4; i++) '${_statNames[i]} ${ally.statsNow[i]}'].join(' · '),
        style: const TextStyle(color: AppColors.goldBright, fontSize: 13),
      );
}

class _Traits extends StatelessWidget {
  const _Traits({required this.ally});

  final AllyData ally;

  @override
  Widget build(BuildContext context) {
    final names = [
      for (final t in ally.traits)
        if (Act3Rules.trait(t) case final x?) x.name,
    ];
    if (names.isEmpty) return const SizedBox();
    return Wrap(spacing: 6, runSpacing: 4, children: [
      for (final n in names)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: AppColors.gold.withValues(alpha: 0.6)),
          ),
          child: Text(n, style: const TextStyle(color: AppColors.text, fontSize: 11.5)),
        ),
    ]);
  }
}

/// 훈련 남은 시간 (시간 단위, 1시간 아래면 분)
String trainLeftLabel(Duration d) => d.inHours >= 1 ? '${d.inHours + (d.inMinutes % 60 > 0 ? 1 : 0)}시간' : '${d.inMinutes < 1 ? 1 : d.inMinutes}분';

/// #556 별 색: ★1~★3 금빛 · ★4 주황 · ★5 무지개빛 분홍
Color allyStarColor(int star) => switch (star) {
      >= 5 => const Color(0xFFFF7BD5),
      4 => const Color(0xFFFFA244),
      _ => AppColors.goldBright,
    };

/// 동료 별 한 줄 (★ 개수, 이야기 동료는 그리지 않음)
class AllyStars extends StatelessWidget {
  const AllyStars({super.key, required this.star, this.size = 12});

  final int? star;
  final double size;

  @override
  Widget build(BuildContext context) {
    final n = star;
    if (n == null || n <= 0) return const SizedBox.shrink();
    final color = allyStarColor(n);
    return Text('★' * n,
        key: Key('allyStars_$n'),
        style: TextStyle(
          color: color,
          fontSize: size,
          height: 1.1,
          letterSpacing: -0.5,
          shadows: n >= 4 ? [Shadow(color: color.withValues(alpha: 0.8), blurRadius: n >= 5 ? 10 : 6)] : null,
        ));
  }
}

/// 뽑기 결과 ★4 · ★5 빛 (★5는 더 크게 · 빛살이 돎)
class StarBurst extends StatefulWidget {
  const StarBurst({super.key, required this.star, required this.child});

  final int star;
  final Widget child;

  @override
  State<StarBurst> createState() => _StarBurstState();
}

class _StarBurstState extends State<StarBurst> with SingleTickerProviderStateMixin {
  late final AnimationController _a =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));

  @override
  void initState() {
    super.initState();
    // 세 바퀴 돌고 멈춤 (창을 연 동안 계속 돌지 않게)
    if (widget.star >= 4) _a.repeat(count: 3);
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.star < 4) return widget.child;
    final big = widget.star >= 5;
    final color = allyStarColor(widget.star);
    final box = big ? 150.0 : 112.0;
    return SizedBox(
      key: Key('starBurst_${widget.star}'),
      width: box,
      height: box,
      child: AnimatedBuilder(
        animation: _a,
        builder: (_, child) {
          final t = _a.value;
          final pulse = 0.5 + 0.5 * (1 - (2 * t - 1).abs());
          return Stack(alignment: Alignment.center, children: [
            Transform.rotate(
              angle: t * 6.2832 * (big ? 1 : 0.5),
              child: CustomPaint(size: Size(box, box), painter: _RaysPainter(color: color, rays: big ? 16 : 10, alpha: 0.25 + 0.25 * pulse)),
            ),
            Container(
              width: box * 0.62,
              height: box * 0.62,
              decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [
                BoxShadow(color: color.withValues(alpha: 0.35 + 0.35 * pulse), blurRadius: big ? 34 : 22, spreadRadius: big ? 6 : 2),
              ]),
            ),
            child!,
          ]);
        },
        child: widget.child,
      ),
    );
  }
}

class _RaysPainter extends CustomPainter {
  _RaysPainter({required this.color, required this.rays, required this.alpha});

  final Color color;
  final int rays;
  final double alpha;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final paint = Paint()..color = color.withValues(alpha: alpha);
    for (var i = 0; i < rays; i++) {
      final a = i * 6.2832 / rays;
      final path = Path()
        ..moveTo(c.dx, c.dy)
        ..lineTo(c.dx + r * cosA(a - 0.08), c.dy + r * sinA(a - 0.08))
        ..lineTo(c.dx + r * cosA(a + 0.08), c.dy + r * sinA(a + 0.08))
        ..close();
      canvas.drawPath(path, paint);
    }
  }

  static double cosA(double a) => math.cos(a);
  static double sinA(double a) => math.sin(a);

  @override
  bool shouldRepaint(covariant _RaysPainter o) => o.alpha != alpha || o.color != color;
}

import 'dart:async';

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

const List<String> _statNames = ['힘', '체력', '민첩', '지능'];

/// 주점 「동료」 탭 (묶음 52 #243): 데려가는 동료 둘 · 이야기 동료 · 이름 없는 동료 · 모집
/// 묶음 90 #449: 주점 「동료」 탭 — 맨 위 「나 + 데려갈 둘」 · 칩 · 2열 카드 · 모집권 띠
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

  /// 묶음 91 #453: 이번에 탭을 열었을 때 새로 온 동료 (「NEW」 리본, 열면 모두 본 것으로)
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
          Expanded(child: Text('데려가는 동료', style: AppText.title(15, color: AppColors.goldBright))),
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
            // 묶음 93 #465: 모집권 0 + 광고 남음 → 큰 버튼이 광고 · 모집권이 있으면 아래 작은 광고 버튼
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

/// 동료 카드 (얼굴 · 이름 · Lv · 역할 · 특성). 묶음 93 #462: 카드를 누르면 상세, 오른쪽 아래 버튼으로 데려가기 · 빼기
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

  /// 묶음 91 #453: 새로 온 동료 「NEW」 리본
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
                    Text('Lv.${ally.level} · ${c.allyJobName(ally)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: AppColors.textMuted, fontSize: 10.5)),
                    if (traits.isNotEmpty)
                      Text(traits.join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: AppColors.goldBright, fontSize: 10.5)),
                  ]),
                ),
              ]),
              const SizedBox(height: 4),
              Row(children: [
                Expanded(
                  child: inParty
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
                      child: Text(inParty ? '빼기' : '데려가기',
                          style: TextStyle(
                              color: inParty ? AppColors.textMuted : AppColors.goldBright,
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
        [for (var i = 0; i < 4; i++) '${_statNames[i]} ${ally.stats[i]}'].join(' · '),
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

/// 동료 자세히: 능력치 · 특성 · 레벨 · 장비 6칸 · 스킬 4칸 · 이름 바꾸기 · 내보내기
class AllyDetailScreen extends StatefulWidget {
  const AllyDetailScreen({super.key, required this.controller, required this.allyId, this.order});

  final AppController controller;
  final String allyId;

  /// 묶음 93 #468: 동료 탭에서 보던 목록 순서 (‹ › · 밀어서 넘기기). 없으면 넘기기 없음
  final List<String>? order;

  @override
  State<AllyDetailScreen> createState() => _AllyDetailScreenState();
}

class _AllyDetailScreenState extends State<AllyDetailScreen> {
  AppController get controller => widget.controller;
  late String allyId = widget.allyId;
  late final List<String> _order = [...?widget.order];
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// 지금 있는 동료만 (내보낸 동료는 빠짐)
  List<String> get _ids => [
        for (final id in _order)
          if (controller.act3.ally(id) != null) id
      ];

  /// [d] 칸 옆 동료로 (끝에서 처음으로)
  void _go(int d) {
    final ids = _ids;
    if (ids.length < 2) return;
    final i = ids.indexOf(allyId);
    final next = ids[((i < 0 ? 0 : i) + d) % ids.length];
    setState(() => allyId = next);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _rename(BuildContext context, AllyData a) async {
    final text = TextEditingController(text: a.name);
    final name = await showDialog<String>(
      context: context,
      builder: (d) => GameAlert(
        title: const Text('이름 바꾸기'),
        content: TextField(controller: text, maxLength: 8, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('그만둘래요')),
          TextButton(onPressed: () => Navigator.pop(d, text.text), child: const Text('바꾸기')),
        ],
      ),
    );
    text.dispose();
    if (name == null) return;
    final ok = await controller.renameAlly(a.id, name);
    if (!ok && name.trim().isNotEmpty && context.mounted) {
      showTopNotice(context, NameRules.banned(name) ? NameRules.bannedMessage : '마을 사람 이름은 쓸 수 없어요',
          icon: Icons.info_outline_rounded);
    }
  }

  Future<void> _release(BuildContext context, AllyData a) async {
    final ok = await showDialog<bool>(
          context: context,
          builder: (d) => GameAlert(
            title: Text('${a.name} 내보내기'),
            content: KText('${josa(a.name, '은/는')} 떠나요. '
                '금화 ${Act3Rules.releaseGold}을 받고, 입던 장비는 가방으로 돌아와요.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('그만둘래요')),
              TextButton(
                  key: const Key('releaseYes'), onPressed: () => Navigator.pop(d, true), child: const Text('내보내기')),
            ],
          ),
        ) ??
        false;
    if (!ok) return;
    final ids = _ids;
    final i = ids.indexOf(a.id);
    await controller.releaseAlly(a.id);
    if (!context.mounted) return;
    // 묶음 93 #468: 다음 동료로 (없으면 목록으로)
    final left = _ids;
    if (left.isEmpty) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => allyId = left[(i < 0 ? 0 : i) % left.length]);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _pickGear(BuildContext context, AllyData a, EquipSlot slot) async {
    final c = controller;
    final worn = [
      for (final g in a.gear)
        if (g.slot == slot) g
    ].firstOrNull;
    // 묶음 95 #483: 좋은 것부터 (▲ 먼저)
    final choices = [...c.allyGearChoices(slot)]
      ..sort((x, y) => (c.allyGearBetter(a, y) ? 1 : 0) - (c.allyGearBetter(a, x) ? 1 : 0));
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.night,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (sheet) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
          child: ListView(
            key: Key('allyGearSheet_${slot.name}'),
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            children: [
              Text(EquipmentRules.slotLabel(slot), style: AppText.title(19)),
              const SizedBox(height: 4),
              const KText('가방에 있는 장비를 건네요. 동료가 입은 장비는 내가 입을 수 없어요.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
              const SizedBox(height: 10),
              // 묶음 95 #483: 맨 위 「지금 입은 것」 한 줄 + 「벗겨서 가방으로」
              if (worn != null) ...[
                Container(
                  key: const Key('allyGearWorn'),
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF15133A),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.goldBright.withValues(alpha: 0.7)),
                  ),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    EquipIcon(base: worn.base, grade: worn.grade, size: 44),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          const Text('지금 입은 것 ',
                              style: TextStyle(color: AppColors.goldBright, fontSize: 12, fontWeight: FontWeight.w800)),
                          Flexible(child: EquipName(worn, size: 14)),
                        ]),
                        ItemStats(worn, fontSize: 11.5),
                        const SizedBox(height: 4),
                        DurabilityBar(value: worn.durability),
                      ]),
                    ),
                  ]),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    key: const Key('allyUnequip'),
                    onPressed: () async {
                      Navigator.pop(sheet);
                      await c.unequipAlly(a.id, slot);
                    },
                    child: const Text('벗겨서 가방으로'),
                  ),
                ),
              ],
              if (choices.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: KText('가방에 이 칸 장비가 없어요.', style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
                ),
              for (final it in choices)
                AllyGearChoice(
                  key: Key('allyGear_${it.uid}'),
                  item: it,
                  lines: c.allyGearLines(a, it),
                  better: c.allyGearBetter(a, it),
                  fits: slot == EquipSlot.weapon && c.allyWeaponFitsBase(a, it.base),
                  onTap: () async {
                    Navigator.pop(sheet);
                    await c.equipAlly(a.id, it.uid);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final c = controller;
    return Scaffold(
      key: const Key('allyDetail'),
      backgroundColor: AppColors.deepNight,
      body: NightBackground(
        child: ListenableBuilder(
          listenable: c,
          builder: (context, _) {
            final a = c.act3.ally(allyId);
            if (a == null) return const SizedBox();
            final skills = c.allySkills(a);
            final points = c.allyPoints(a);
            final inParty = c.act3.party.contains(a.id);
            final paging = _ids.length > 1;
            Widget arrow(String key, IconData icon, int d) => SizedBox(
                  width: 44,
                  height: 44,
                  child: IconButton(
                    key: Key(key),
                    onPressed: () => _go(d),
                    icon: Icon(icon, color: AppColors.goldBright, size: 30),
                  ),
                );
            return GestureDetector(
              // 묶음 93 #468: 좌우로 밀어 옆 동료로
              onHorizontalDragEnd: paging
                  ? (e) {
                      final v = e.primaryVelocity ?? 0;
                      if (v.abs() < 250) return;
                      _go(v < 0 ? 1 : -1);
                    }
                  : null,
              child: ListView(
                key: const Key('allyDetailList'),
                controller: _scroll,
                padding: EdgeInsets.fromLTRB(14, top + 6, 14, 28),
                children: [
                  SizedBox(
                    height: 52,
                    child: Row(children: [
                      DecoratedBox(
                        decoration: const BoxDecoration(color: Color(0x990B0D26), shape: BoxShape.circle),
                        child: IconButton(
                          onPressed: () => Navigator.of(context).maybePop(),
                          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.goldBright),
                          tooltip: '뒤로',
                        ),
                      ),
                      const SizedBox(width: 4),
                      if (paging) arrow('allyPrev', Icons.chevron_left_rounded, -1) else const SizedBox(width: 44),
                      Expanded(child: RibbonHeading(a.name, size: 21)),
                      if (paging) arrow('allyNext', Icons.chevron_right_rounded, 1) else const SizedBox(width: 44),
                      const SizedBox(width: 44),
                    ]),
                  ),
                  const SizedBox(height: 8),
                  OrnatePanel(
                    ornament: true,
                    child: Column(children: [
                      Row(children: [
                        a.isStory && c.allyLook(a).art != null
                            ? Image.asset(c.allyLook(a).art!,
                                width: 96,
                                height: 120,
                                fit: BoxFit.contain,
                                errorBuilder: (_, __, ___) => AllyFace(look: c.allyLook(a), size: 80))
                            : AllyFace(look: c.allyLook(a), size: 80),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(a.name, style: AppText.title(20)),
                              Text(c.allyJobName(a), style: const TextStyle(color: AppColors.textMuted, fontSize: 13)),
                              if (c.allyElement(a) case final e?)
                                Text('${e.label} 속성 마법',
                                    style: const TextStyle(color: AppColors.goldBright, fontSize: 12.5)),
                              const SizedBox(height: 4),
                              Text('Lv.${a.level} · 경험치 ${a.exp} / ${c.allyExpToNext(a)}',
                                  key: const Key('allyLevel'),
                                  style: const TextStyle(color: AppColors.text, fontSize: 13)),
                              const SizedBox(height: 3),
                              GlowBar(ratio: a.exp / c.allyExpToNext(a), colors: BarColors.exp, height: 6),
                            ],
                          ),
                        ),
                      ]),
                      const SizedBox(height: 10),
                      _Stats(ally: a),
                      const SizedBox(height: 6),
                      _Traits(ally: a),
                      const SizedBox(height: 4),
                      const KText('동료 레벨은 함께 싸우면 오르고, 내 레벨을 넘지 않아요.',
                          style: TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
                    ]),
                  ),
                  const SizedBox(height: 10),
                  GoldButton(
                    key: const Key('allyPartyToggle'),
                    label: inParty ? '데려가는 동료에서 빼기' : '데려가기',
                    height: 44,
                    onPressed: () async {
                      final p = [...c.act3.party];
                      if (inParty) {
                        p.remove(a.id);
                      } else if (p.length >= 2) {
                        showTopNotice(context, '두 명까지 데려갈 수 있어요 · 한 명을 먼저 빼 주세요', icon: Icons.info_outline_rounded);
                        return;
                      } else {
                        p.add(a.id);
                      }
                      await c.setParty(p);
                    },
                  ),
                  const SizedBox(height: 10),
                  OrnatePanel(
                    key: const Key('allyGear'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('장비', style: AppText.title(16)),
                        const SizedBox(height: 8),
                        GridView.count(
                          crossAxisCount: 3,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                          // 묶음 95 #482: 내구도 줄이 들어가도 넘치지 않게
                          childAspectRatio: 0.8,
                          children: [
                            for (final s in EquipSlot.values)
                              _GearSlot(
                                slot: s,
                                item: [
                                  for (final g in a.gear)
                                    if (g.slot == s) g
                                ].firstOrNull,
                                fits: s == EquipSlot.weapon && c.allyWeaponFits(a),
                                onTap: () => _pickGear(context, a, s),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  OrnatePanel(
                    key: const Key('allySkills'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(children: [
                          Expanded(child: Text('스킬', style: AppText.title(16))),
                          Text('동료 포인트 $points',
                              key: const Key('allyPoints'),
                              style: const TextStyle(color: AppColors.goldBright, fontSize: 13)),
                        ]),
                        const SizedBox(height: 2),
                        const KText(
                            '동료 레벨 ${Act3Rules.levelsPerPoint}마다 동료 포인트 1. 1번 → 2·3번 → 4번 순서로 열어요. 싸움 버튼에는 하나를 끼워요.',
                            style: TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
                        for (final (i, s) in skills.indexed)
                          _SkillRow(
                            index: i,
                            info: s,
                            open: a.skills.contains(i),
                            equipped: a.slot == i,
                            quest: a.isStory &&
                                Act3Rules.lockedByQuest(StoryAlly.values.byName(a.story!), i) &&
                                !c.allyQuestDone(StoryAlly.values.byName(a.story!)),
                            canUnlock: c.canUnlockSkill(a, i),
                            cost: Act3Rules.skillCost(i),
                            onUnlock: () => c.unlockAllySkill(a.id, i),
                            onEquip: () => c.setAllySkill(a.id, i),
                          ),
                      ],
                    ),
                  ),
                  if (!a.isStory) ...[
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(
                        child: TextButton(
                          key: const Key('allyRename'),
                          style: gameButtonStyle(gold: false),
                          onPressed: () => _rename(context, a),
                          child: const Text('이름 바꾸기'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextButton(
                          key: const Key('allyRelease'),
                          style: gameButtonStyle(gold: false),
                          onPressed: () => _release(context, a),
                          child: const Text('내보내기'),
                        ),
                      ),
                    ]),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _GearSlot extends StatelessWidget {
  const _GearSlot({required this.slot, required this.item, required this.onTap, this.fits = false});

  final EquipSlot slot;
  final EquipItem? item;
  final VoidCallback onTap;

  /// 직업에 잘 맞는 무기 (묶음 53)
  final bool fits;

  @override
  Widget build(BuildContext context) => InkWell(
        key: Key('allySlot_${slot.name}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              item == null
                  ? const Icon(Icons.add_rounded, color: AppColors.textMuted, size: 30)
                  : EquipIcon(base: item!.base, grade: item!.grade, size: 44),
              const SizedBox(height: 4),
              Text(item == null ? EquipmentRules.slotLabel(slot) : EquipmentRules.info(item!.base).name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.text, fontSize: 11)),
              if (fits)
                const Text('잘 맞아요',
                    key: Key('weaponFits'), style: TextStyle(color: AppColors.goldBright, fontSize: 10.5)),
              // 묶음 95 #482: 내 장비와 같은 내구도 (낮으면 빨강)
              if (item case final it?) ...[
                const SizedBox(height: 3),
                AllyDurability(key: Key('allyDur_${slot.name}'), value: it.durability),
              ],
            ],
          ),
        ),
      );
}

class _SkillRow extends StatelessWidget {
  const _SkillRow({
    required this.index,
    required this.info,
    required this.open,
    required this.equipped,
    required this.quest,
    required this.canUnlock,
    required this.cost,
    required this.onUnlock,
    required this.onEquip,
  });

  final int index;
  final AllySkillInfo info;
  final bool open, equipped, quest, canUnlock;
  final int cost;
  final VoidCallback onUnlock, onEquip;

  @override
  Widget build(BuildContext context) => Padding(
        key: Key('allySkill_$index'),
        padding: const EdgeInsets.only(top: 8),
        child: Opacity(
          opacity: open ? 1 : 0.6,
          child: Row(children: [
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: equipped ? AppColors.goldBright : const Color(0x33E8C77A),
              ),
              child: Text('${index + 1}',
                  style:
                      TextStyle(color: equipped ? AppColors.deepNight : AppColors.text, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(info.name,
                      style: const TextStyle(color: AppColors.text, fontSize: 14, fontWeight: FontWeight.w800)),
                  KText(quest && !open ? '가렌의 부탁을 끝내면 열려요.' : info.text,
                      style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                ],
              ),
            ),
            const SizedBox(width: 6),
            if (!open)
              TextButton(
                key: Key('unlockSkill_$index'),
                style: gameButtonStyle(gold: canUnlock),
                onPressed: canUnlock ? onUnlock : null,
                child: Text(quest ? '잠김' : '열기 · $cost'),
              )
            else if (equipped)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Text('끼움', style: TextStyle(color: AppColors.goldBright, fontSize: 12.5)),
              )
            else
              TextButton(
                key: Key('equipSkill_$index'),
                style: gameButtonStyle(gold: false),
                onPressed: onEquip,
                child: const Text('끼우기'),
              ),
          ]),
        ),
      );
}

/// 묶음 93 #465: 작은 테두리 광고 버튼 (▶ 그림 + 글)
class SmallAdButton extends StatelessWidget {
  const SmallAdButton({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 32),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: const Color(0x33000000),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.gold.withValues(alpha: 0.8)),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            const GameGlyph(Glyph.ad, size: 14),
            const SizedBox(width: 4),
            Flexible(
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.goldBright, fontSize: 11, fontWeight: FontWeight.w800)),
            ),
          ]),
        ),
      );
}

/// 묶음 93 #463: 「새 동료」 창 — 「좋아요」 · 「바로 내보내기 · 금화 30」(한 번 더 누르기, 3초) ·
/// 내보낸 뒤 「○○을(를) 내보냈어요 · 금화 30」 + [한 장 더 쓰기] [닫기]
class RecruitResultDialog extends StatefulWidget {
  const RecruitResultDialog({super.key, required this.controller, required this.first});

  final AppController controller;
  final AllyData first;

  @override
  State<RecruitResultDialog> createState() => _RecruitResultDialogState();
}

class _RecruitResultDialogState extends State<RecruitResultDialog> {
  AppController get c => widget.controller;
  late AllyData _ally = widget.first;
  bool _arming = false;
  String? _released;
  Timer? _timer;
  bool _busy = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _arm() {
    _timer?.cancel();
    setState(() => _arming = true);
    _timer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _arming = false);
    });
  }

  Future<void> _release() async {
    if (_busy) return;
    if (!_arming) {
      _arm();
      return;
    }
    _timer?.cancel();
    _busy = true;
    final name = _ally.name;
    final ok = await c.releaseAlly(_ally.id);
    _busy = false;
    if (!mounted) return;
    if (!ok) {
      setState(() => _arming = false);
      showTopNotice(context, '지금은 내보낼 수 없어요', icon: Icons.info_outline_rounded);
      return;
    }
    setState(() {
      _arming = false;
      _released = name;
    });
  }

  Future<void> _again() async {
    if (_busy) return;
    if (c.rosterFull) {
      showTopNotice(context, '동료 자리가 꽉 찼어요 · 리안과 친해지면 늘어요', icon: Icons.info_outline_rounded);
      return;
    }
    _busy = true;
    final a = await c.recruit();
    _busy = false;
    if (!mounted) return;
    if (a == null) {
      showTopNotice(context, '모집권이 없어요', icon: Icons.info_outline_rounded);
      return;
    }
    setState(() {
      _ally = a;
      _released = null;
      _arming = false;
    });
  }

  Future<void> _ad() async {
    final ok = await c.adTicket();
    if (!mounted) return;
    if (!ok) {
      showTopNotice(context, '광고를 끝까지 보지 못해 모집권을 받지 못했어요', icon: Icons.info_outline_rounded);
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final a = _ally;
    final gone = _released;
    final Widget body;
    final List<Widget> buttons;
    if (gone == null) {
      body = Column(mainAxisSize: MainAxisSize.min, children: [
        AllyFace(look: c.allyLook(a), size: 64),
        const SizedBox(height: 8),
        Text(a.name, style: AppText.title(20)),
        Text(c.allyJobName(a), style: const TextStyle(color: AppColors.textMuted, fontSize: 13)),
        const SizedBox(height: 6),
        _Stats(ally: a),
        const SizedBox(height: 4),
        _Traits(ally: a),
      ]);
      buttons = [
        GoldButton(key: const Key('recruitOk'), label: '좋아요', height: 46, onPressed: () => Navigator.pop(context)),
        const SizedBox(height: 8),
        GestureDetector(
          key: const Key('recruitRelease'),
          behavior: HitTestBehavior.opaque,
          onTap: _release,
          child: Container(
            constraints: const BoxConstraints(minHeight: 40),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              color: _arming ? const Color(0x33C0473C) : null,
              border: Border.all(
                  color: _arming ? const Color(0xFFE0574F) : AppColors.gold.withValues(alpha: 0.6),
                  width: _arming ? 2 : 1.2),
            ),
            child: Text(_arming ? '정말 내보낼까요? 한 번 더' : '바로 내보내기 · 금화 ${Act3Rules.releaseGold}',
                style: TextStyle(
                    color: _arming ? const Color(0xFFFF8A80) : AppColors.text,
                    fontSize: 13,
                    fontWeight: FontWeight.w800)),
          ),
        ),
      ];
    } else {
      final tickets = c.recruitTickets;
      body = KText('${josa(gone, '을/를')} 내보냈어요 · 금화 ${Act3Rules.releaseGold}',
          key: const Key('recruitReleased'),
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.text, fontSize: 15, fontWeight: FontWeight.w700));
      buttons = [
        if (tickets <= 0 && c.canAdTicket)
          AdButton(key: const Key('recruitAgainAd'), label: '광고 보고 1장', height: 44, onPressed: _ad)
        else
          Opacity(
            opacity: tickets > 0 ? 1 : 0.5,
            child: GoldButton(
              key: const Key('recruitAgain'),
              label: tickets > 0 ? '한 장 더 쓰기' : '모집권이 없어요',
              height: 44,
              onPressed: tickets > 0 ? _again : null,
            ),
          ),
        const SizedBox(height: 4),
        TextButton(
          key: const Key('recruitClose'),
          onPressed: () => Navigator.pop(context),
          child: const Text('닫기', style: TextStyle(color: AppColors.textMuted)),
        ),
      ];
    }
    return GameAlert(
      key: const Key('recruitResult'),
      title: Text(gone == null ? '새 동료' : '내보냈어요', style: AppText.title(18)),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        body,
        const SizedBox(height: 14),
        ...buttons,
      ]),
    );
  }
}

/// 묶음 95 #482: 동료 장비 칸 내구도 (작은 막대 · 숫자, 낮으면 빨강 · 0이면 「능력 절반」)
class AllyDurability extends StatelessWidget {
  const AllyDurability({super.key, required this.value});

  final int value;

  @override
  Widget build(BuildContext context) {
    final r = value / EquipmentRules.maxDurability;
    final color = value <= 0
        ? AppColors.danger
        : r < 0.3
            ? const Color(0xFFF0B04B)
            : const Color(0xFF7BE08A);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: LinearProgressIndicator(
          value: r.clamp(0, 1).toDouble(),
          minHeight: 4,
          color: color,
          backgroundColor: const Color(0x33FFFFFF),
        ),
      ),
      const SizedBox(height: 1),
      Text(value <= 0 ? '0 · 능력 절반' : '내구도 $value',
          maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: color, fontSize: 10.5)),
    ]);
  }
}

/// 묶음 95 #483: 동료 장비 고르기 한 줄 — 아이콘(더 좋으면 ▲) · 이름 · 「잘 맞아요」 · 비교 ↑ ↓
class AllyGearChoice extends StatelessWidget {
  const AllyGearChoice({
    super.key,
    required this.item,
    required this.lines,
    required this.better,
    required this.fits,
    required this.onTap,
  });

  final EquipItem item;
  final List<(bool, String)> lines;
  final bool better;
  final bool fits;
  final VoidCallback onTap;

  static const Color up = Color(0xFF6BD97A);
  static const Color down = Color(0xFFFF7B72);

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Stack(clipBehavior: Clip.none, children: [
              EquipIcon(base: item.base, grade: item.grade, size: 44),
              if (better)
                Positioned(
                  right: -4,
                  top: -4,
                  child: Container(
                    key: Key('allyGearUp_${item.uid}'),
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                    decoration: BoxDecoration(
                      color: up,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: AppColors.night, width: 1.2),
                    ),
                    child: const Text('▲',
                        style: TextStyle(color: AppColors.night, fontSize: 10, fontWeight: FontWeight.w900)),
                  ),
                ),
            ]),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(child: EquipName(item, size: 14)),
                  if (fits) ...[
                    const SizedBox(width: 6),
                    Text('잘 맞아요',
                        key: Key('allyGearFits_${item.uid}'),
                        style:
                            const TextStyle(color: AppColors.goldBright, fontSize: 11.5, fontWeight: FontWeight.w800)),
                  ],
                ]),
                const SizedBox(height: 2),
                if (lines.isEmpty)
                  Text('지금 입은 것과 같아요',
                      key: Key('allyGearSame_${item.uid}'),
                      style: const TextStyle(color: AppColors.textMuted, fontSize: 12))
                else
                  Wrap(spacing: 8, runSpacing: 1, children: [
                    for (final (u, t) in lines)
                      Text('${u ? '↑' : '↓'} $t',
                          style: TextStyle(color: u ? up : down, fontSize: 12, fontWeight: FontWeight.w700)),
                  ]),
              ]),
            ),
          ]),
        ),
      );
}

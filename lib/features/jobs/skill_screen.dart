import 'dart:math' as math;

import 'skill_icon.dart';
import 'package:flutter/material.dart' hide Element;

import '../../app_controller.dart';
import '../../core/format.dart';
import '../../core/rules/rules.dart';
import '../../theme/app_colors.dart';
import '../../theme/ornaments.dart';
import '../../theme/top_notice.dart';
import '../../theme/game_sheet.dart';
import '../tutorial/feature_tour.dart';
import 'job_skill_bar.dart';

/// 스킬 페이지 (묶음 31 #198 → 묶음 78 #363 #364): 전투 칸 · 고유 스킬(Lv.15 각성 뒤) · 숙련 스킬
class SkillScreen extends StatefulWidget {
  const SkillScreen({super.key, required this.controller, this.tab = 0});

  final AppController controller;

  /// 처음 여는 칸 (0 전투 칸 · 1 고유 스킬 · 2 숙련 스킬)
  final int tab;

  @override
  State<SkillScreen> createState() => _SkillScreenState();
}


/// 묶음 99 #514: 스킬 화면 — 위 「스킬 · 포인트 · 다시 나누기」, 전투 칸 줄(끌어다 놓기), 탭(주 직업 · 보조 · 공용 · 숙련),
/// 직업 탭은 단계별 나무(동그라미 72, SE 64) · 누르면 자세히 창(칸 1~4 · 강화)
class _SkillScreenState extends State<SkillScreen> with TickerProviderStateMixin {
  AppController get c => widget.controller;

  /// 「칸에」로 고른 스킬 (숙련 탭 — 위 전투 칸을 누르면 끼움)
  String? _pick;
  String? _toast;

  /// 0 주 직업 · 1 보조 · 2 공용 · 3 숙련
  late int _tab = widget.tab == 2 ? 3 : 0;

  /// 패시브를 칸에 놓으면 그 칸이 흔들림
  late final AnimationController _shake =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
  int? _shakeAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final n = c.takeDrillNotice();
      if (n != null && mounted) showTopNotice(context, n);
    });
  }

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  List<(int, String)> _tabs(JobId? main, JobId? sub) => [
        if (main != null) (0, JobRules.info(main).name),
        if (sub != null) (1, JobRules.info(sub).name),
        if (c.jobsOpen) (2, '공용'),
        (3, '숙련'),
      ];

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return TourScreenMark(
      name: 'skills',
      child: Scaffold(
        key: const Key('skillScreen'),
        backgroundColor: AppColors.deepNight,
        body: NightBackground(
          header: true,
          child: ListenableBuilder(
            listenable: c,
            builder: (context, _) {
              final main = c.jobsOpen ? c.mainJob : null;
              final sub = c.subJobsOpen ? c.subJob : null;
              final tabs = _tabs(main, sub);
              if (!tabs.any((t) => t.$1 == _tab)) _tab = tabs.first.$1;
              return Padding(
                padding: EdgeInsets.only(top: top),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Padding(padding: const EdgeInsets.fromLTRB(6, 4, 8, 0), child: _topBar(context)),
                  _slotBar(),
                  _tabRow(tabs),
                  Expanded(
                    child: SingleChildScrollView(
                      key: const Key('skillScroll'),
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 40),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: switch (_tab) {
                          0 when main != null => _jobTree(main),
                          1 when sub != null => _jobTree(sub, sub: true),
                          2 => _commonGrid(),
                          _ => _masterySection(),
                        },
                      ),
                    ),
                  ),
                ]),
              );
            },
          ),
        ),
      ),
    );
  }

  // ───────────── 맨 위: 「‹ 스킬」 · 포인트 · 다시 나누기

  Widget _topBar(BuildContext context) => Row(children: [
        IconButton(
          key: const Key('skillBack'),
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.chevron_left_rounded, color: AppColors.goldBright, size: 30),
        ),
        Text('스킬', key: const Key('skillHead'), style: AppText.title(22, color: AppColors.goldBright)),
        const Spacer(),
        if (c.jobsOpen) ...[
          Container(
            key: const Key('skillPointsLeft'),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                  begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF6D88A), Color(0xFFD9A94A)]),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text('포인트 ${c.skillPointsLeft}',
                style: const TextStyle(color: Color(0xFF2A1D08), fontSize: 14, fontWeight: FontWeight.w900)),
          ),
          IconButton(
            key: const Key('skillReset'),
            tooltip: '포인트 다시 나누기',
            onPressed: () => _reset(context),
            icon: const Icon(Icons.refresh_rounded, color: AppColors.textMuted),
          ),
        ],
      ]);

  // ───────────── 전투 칸 줄 (끌어다 놓기)

  Widget _slotBar() {
    final four = c.fourSlots;
    final slots = four ? c.battleSlots : c.battleLoadout;
    String? at(int i) => i < slots.length && slots[i].isNotEmpty ? slots[i] : null;
    // 보이는 순서: 칸 1 · 2 · 3 · 4 (저장 2 · 3 · 0 · 1) · 각성 전엔 칸 1 · 2만
    final order = four ? const [2, 3, 0, 1] : const [0, 1];
    return Container(
      key: const Key('battleBar'),
      margin: const EdgeInsets.fromLTRB(14, 4, 14, 0),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: const Color(0xFF1F1C40),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF8A6A2A), width: 1.2),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Text('전투 칸', style: TextStyle(color: AppColors.goldBright, fontSize: 13.5, fontWeight: FontWeight.w900)),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
                _pick != null ? '「${_entryName(_pick!)}」${_obj(_entryName(_pick!))} 끼울 칸을 눌러요' : '끌어다 놓기',
                key: const Key('battleSlotHint'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: _pick != null ? AppColors.goldBright : AppColors.textMuted, fontSize: 11.5)),
          ),
          if (_pick != null)
            GestureDetector(
              key: const Key('battlePickCancel'),
              onTap: () => setState(() => _pick = null),
              child: const Text('그만두기', style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
            ),
        ]),
        const SizedBox(height: 6),
        Row(children: [
          for (final i in order) Expanded(child: _slotCell(i, at(i))),
        ]),
        if (_toast case final t?)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(t,
                key: const Key('battleSlotToast'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFFBFF0C6), fontSize: 12, fontWeight: FontWeight.w700)),
          ),
      ]),
    );
  }

  Widget _slotCell(int i, String? e) {
    final label = slotLabel(c.fourSlots, i);
    return DragTarget<String>(
      onWillAcceptWithDetails: (_) => true,
      onAcceptWithDetails: (d) => _drop(i, d.data),
      builder: (context, cand, _) {
        final hover = cand.isNotEmpty;
        final cell = GestureDetector(
          key: Key('skillSlot_$i'),
          behavior: HitTestBehavior.opaque,
          onTap: () => _tapSlot(i),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Stack(clipBehavior: Clip.none, children: [
              Container(
                width: 58,
                height: 58,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: hover || _pick != null ? AppColors.gold.withValues(alpha: 0.18) : const Color(0xFF15133A),
                  border: Border.all(
                      color: hover ? AppColors.goldBright : AppColors.gold.withValues(alpha: e == null ? 0.4 : 0.8),
                      width: hover ? 2.2 : 1.4),
                ),
                child: e == null ? _btnArt('btn_skill_empty', 40) : ClipOval(child: _entryIcon(e, size: 52)),
              ),
              // 묶음 75 #325: 강타 · 방어 태세가 장인이면 금테
              if (e != null && e.startsWith('base:') && c.skillStageOf(e.substring(5)) == MasteryStage.master)
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      key: Key('skillMaster_${e.substring(5)}'),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.goldBright, width: 2.5),
                        boxShadow: [BoxShadow(color: AppColors.gold.withValues(alpha: 0.35), blurRadius: 10)],
                      ),
                    ),
                  ),
                ),
              Positioned(top: -4, left: -4, child: _Badge('$label')),
            ]),
            const SizedBox(height: 3),
            Text(e == null ? '비어 있음' : _entryName(e),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: e == null ? AppColors.textMuted : AppColors.text, fontSize: 10.5)),
          ]),
        );
        if (_shakeAt != i) return cell;
        return AnimatedBuilder(
          animation: _shake,
          builder: (context, child) => Transform.translate(
              offset: Offset(math.sin(_shake.value * math.pi * 6) * 6 * (1 - _shake.value), 0), child: child),
          child: cell,
        );
      },
    );
  }

  /// 끌어다 놓기: 패시브 · 생활 스킬은 흔들고 알림
  Future<void> _drop(int i, String e) async {
    final s = _jobOf(e);
    if (s != null) {
      final info = JobRules.skill(s);
      if (info.mode == SkillMode.passive || !info.isBattle) {
        setState(() {
          _shakeAt = i;
          _toast = null;
        });
        _shake.forward(from: 0);
        showTopNotice(
            context,
            info.mode == SkillMode.passive
                ? '「${info.name}」${josa(info.name, '은/는').substring(info.name.length)} 늘 켜져 있어 칸에 넣지 않아도 돼요'
                : '생활 스킬은 전투 칸에 넣지 않아요',
            icon: Icons.info_outline_rounded);
        return;
      }
      if (c.skillLevel(s) <= 0) {
        showTopNotice(context, '먼저 배워야 칸에 넣을 수 있어요', icon: Icons.info_outline_rounded);
        return;
      }
    }
    await _put(i, e);
  }

  Future<void> _put(int i, String e) async {
    final hadBash = c.fourSlots && c.battleSlots.contains('base:bash');
    await c.setLoadout(i, e);
    if (!mounted) return;
    final name = _entryName(e);
    final lostBash = hadBash && !c.battleSlots.contains('base:bash');
    setState(() {
      _pick = null;
      _toast = lostBash ? '강타를 빼면 MP가 없을 때 쓸 버튼이 줄어요' : '칸 ${slotLabel(c.fourSlots, i)}에 「$name」${_obj(name)} 끼웠어요';
    });
  }

  Future<void> _tapSlot(int i) async {
    final e = _pick;
    if (e == null) {
      setState(() => _toast = '아래 스킬을 끌어다 놓거나 눌러서 칸을 골라요');
      return;
    }
    await _put(i, e);
  }

  /// 숙련 탭 「칸에」 → 위 칸 누르기
  void _pickEntry(String e) => setState(() {
        _pick = e;
        _toast = null;
      });

  // ───────────── 탭

  Widget _tabRow(List<(int, String)> tabs) => Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
        child: Row(key: const Key('skillTabs'), children: [
          for (final (i, label) in tabs)
            Expanded(
              child: GestureDetector(
                key: Key('skillTab_$i'),
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _tab = i),
                child: Container(
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                          color: _tab == i ? AppColors.goldBright : const Color(0xFF3A3468), width: _tab == i ? 2.5 : 1),
                    ),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(label,
                        style: TextStyle(
                            color: _tab == i ? AppColors.goldBright : AppColors.textMuted,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800)),
                  ),
                ),
              ),
            ),
        ]),
      );

  // ───────────── 직업 나무

  List<Widget> _jobTree(JobId job, {bool sub = false}) {
    final skills = JobRules.info(job).skills;
    final pair = sub ? null : c.activePair?.skill;
    final extraPair = pair != null && !skills.contains(pair) ? pair : null;
    final rows = <(String, List<JobSkill?>)>[
      for (var r = 0; r * 2 < skills.length; r++)
        (_rowName(r), [skills[r * 2], if (r * 2 + 1 < skills.length) skills[r * 2 + 1]]),
      if (!sub) ('각성', [extraPair]),
    ];
    final size = MediaQuery.sizeOf(context).width < 400 ? 64.0 : 72.0;
    return [
      _traitCard(job, half: sub),
      const SizedBox(height: 12),
      for (final (k, (name, list)) in rows.indexed) ...[
        if (k > 0) _links(rows[k - 1].$2, list),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: 40,
            child: Padding(
              padding: EdgeInsets.only(top: size / 2 - 8),
              child: Text(name,
                  key: Key('skillRowName_$k'),
                  style: const TextStyle(color: AppColors.textMuted, fontSize: 12, fontWeight: FontWeight.w800)),
            ),
          ),
          for (final s in list)
            Expanded(
              child: s == null
                  ? _LockedCircle(size: size)
                  : _SkillCircle(
                      controller: c,
                      skill: s,
                      size: size,
                      sub: sub,
                      pair: s == extraPair,
                      onTap: () => _detail(s, sub: sub),
                    ),
            ),
          if (list.length == 1) const Expanded(child: SizedBox()),
        ]),
      ],
      if (!sub) ...[const SizedBox(height: 10), _DrillRow(controller: c, job: job, onRaise: () => setState(() {}))],
    ];
  }

  static String _rowName(int r) => switch (r) { 0 => '기본', 1 => '중급', 2 => '상급', _ => '비기' };

  /// 위 줄 → 아래 줄 길 (위 스킬을 배웠으면 금빛, 아니면 흐리게)
  Widget _links(List<JobSkill?> up, List<JobSkill?> down) {
    bool lit(JobSkill? s) => s != null && c.skillLevel(s) > 0;
    return Padding(
      padding: const EdgeInsets.only(left: 40),
      child: Row(children: [
        for (var i = 0; i < 2; i++)
          Expanded(
            child: down.length == 1 && i == 1
                ? const SizedBox(height: 16)
                : Center(
                    child: Container(
                      width: 3,
                      height: 16,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(2),
                        color: (down.length == 1 ? up.any(lit) : i < up.length && lit(up[i]))
                            ? AppColors.goldBright
                            : const Color(0xFF3A3468),
                      ),
                    ),
                  ),
          ),
      ]),
    );
  }

  // ───────────── 공용: 동그라미 격자

  List<Widget> _commonGrid() {
    final list = c.commonSkills;
    if (list.isEmpty) {
      return const [
        Padding(
          key: Key('skillCommonEmpty'),
          padding: EdgeInsets.symmetric(vertical: 16),
          child: KText('조합에서 스킬북을 살 수 있어요',
              textAlign: TextAlign.center, style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
        ),
      ];
    }
    final size = MediaQuery.sizeOf(context).width < 400 ? 64.0 : 72.0;
    return [
      const Padding(
        padding: EdgeInsets.only(bottom: 10),
        child: KText('조합에서 산 스킬북 · 포인트로 올려요', style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
      ),
      Wrap(
        key: const Key('skillCommonGrid'),
        runSpacing: 12,
        children: [
          for (final s in list)
            FractionallySizedBox(
              widthFactor: 1 / 3,
              child: _SkillCircle(controller: c, skill: s, size: size, onTap: () => _detail(s)),
            ),
        ],
      ),
    ];
  }

  // ───────────── 자세히 창: 설명 · 단계 · 칸 1~4 · 강화

  Future<void> _detail(JobSkill s, {bool sub = false}) => showGameSheet<void>(
        context: context,
        builder: (sheet) => ListenableBuilder(
          listenable: c,
          builder: (sheet, _) {
            final info = JobRules.skill(s);
            final lv = c.skillLevel(s);
            const max = JobRules.maxSkillLevel;
            final can = c.canRaiseSkill(s);
            final more = c.skillNeedsMorePoints(s);
            final cost = JobRules.stepCost(lv + 1);
            final slottable = info.isBattle && info.mode != SkillMode.passive && lv > 0;
            final four = c.fourSlots;
            final order = four ? const [2, 3, 0, 1] : const [0, 1];
            final entry = 'job:${s.name}';
            final inSlot = slotOf(c, entry);
            final locked = c.skillLockedAt(s);
            return Padding(
              key: Key('skillDetail_${s.name}'),
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  SkillArt.jobIcon(s, size: 64, dim: lv == 0),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(info.name, style: AppText.title(19, color: AppColors.text)),
                      const SizedBox(height: 3),
                      Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                        Text(lv >= max ? 'MAX' : lv > 0 ? 'Lv.$lv / $max' : '아직 안 배움',
                            key: Key('skillDetailLv_${s.name}'),
                            style: const TextStyle(color: AppColors.goldBright, fontSize: 12.5, fontWeight: FontWeight.w900)),
                        KindTag(key: Key('skillKind_${s.name}'), active: info.mode != SkillMode.passive),
                        _Chip(info.isBattle ? '전투' : '생활',
                            color: info.isBattle ? const Color(0xFFF2C3BD) : const Color(0xFFBFF0C6)),
                        if (info.mode != SkillMode.passive) _Chip('MP ${c.skillCost(s, sub: sub)}', color: kJobMpColor),
                      ]),
                    ]),
                  ),
                ]),
                const SizedBox(height: 10),
                KText(info.text, key: Key('skillOpen_${s.name}'), style: const TextStyle(color: AppColors.text, fontSize: 13.5)),
                const SizedBox(height: 10),
                Row(children: [
                  for (var i = 1; i <= max; i++) ...[
                    if (i > 1) const SizedBox(width: 4),
                    Expanded(
                      child: Container(
                        height: 8,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(4),
                          color: i <= lv ? AppColors.gold : const Color(0xFF2A2650),
                          border: Border.all(color: i == lv + 1 ? const Color(0xFF6BD97A) : const Color(0xFF3A3468)),
                        ),
                      ),
                    ),
                  ],
                ]),
                if (slottable) ...[
                  const SizedBox(height: 14),
                  Text(inSlot == null ? '전투 칸에 넣기' : '지금 칸 $inSlot',
                      style: const TextStyle(color: AppColors.goldBright, fontSize: 13, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Row(children: [
                    for (final (k, i) in order.indexed) ...[
                      if (k > 0) const SizedBox(width: 6),
                      Expanded(
                        child: FrameButton(
                          key: Key('skillSlotBtn_${slotLabel(four, i)}'),
                          label: '칸 ${slotLabel(four, i)}',
                          height: 40,
                          onPressed: inSlot == slotLabel(four, i) ? null : () => _put(i, entry),
                        ),
                      ),
                    ],
                  ]),
                ] else if (info.mode == SkillMode.passive && lv > 0) ...[
                  const SizedBox(height: 10),
                  const KText('패시브 · 칸에 넣지 않아도 늘 켜져 있어요',
                      key: Key('skillPassiveNote'), style: TextStyle(color: Color(0xFFBFF0C6), fontSize: 12.5)),
                ],
                const SizedBox(height: 14),
                if (lv < max)
                  GoldButton(
                    key: Key('skillRaise_${s.name}'),
                    label: locked != null && !can
                        ? 'Lv.$locked에 열려요'
                        : more
                            ? '포인트 2 필요'
                            : lv == 0
                                ? '배우기 · 포인트 $cost'
                                : '강화 · 포인트 $cost',
                    height: 46,
                    fontSize: 16,
                    onPressed: can ? () => _raise(s) : null,
                  ),
              ]),
            );
          },
        ),
      );

  // ───────────── 전투 칸 그림 · 이름

  JobSkill? _jobOf(String e) => e.startsWith('job:') ? JobRules.parseSkill(e.substring(4)) : null;

  Mastery? _masteryOf(String e) =>
      e.startsWith('mastery:') ? Mastery.values.where((x) => x.name == e.substring(8)).firstOrNull : null;

  String _entryName(String e) {
    if (_jobOf(e) case final s?) return JobRules.skill(s).name;
    if (_masteryOf(e) case final m?) return JobRules.masteryActive(m).name;
    if (e == 'base:bash') return '강타';
    if (e == 'base:stance') return '방어 태세';
    return '';
  }

  Widget _entryIcon(String e, {double size = 44, bool dim = false}) {
    if (_jobOf(e) case final s?) return SkillArt.jobIcon(s, size: size, dim: dim);
    if (_masteryOf(e) case final m?) return SkillArt.masteryIcon(m, active: true, size: size, dim: dim);
    if (e == 'base:bash') return _btnArt('btn_strike', size);
    if (e == 'base:stance') return _btnArt('btn_guard', size);
    return _btnArt('btn_skill_empty', size);
  }

  Widget _btnArt(String art, double size) => Image.asset('assets/images/$art.webp',
      width: size,
      height: size,
      errorBuilder: (_, __, ___) => Icon(Icons.bolt_rounded, size: size * 0.5, color: AppColors.goldBright));

  /// 「이름」 뒤 을/를
  static String _obj(String name) => josa(name, '을/를').substring(name.length);

  Widget _traitCard(JobId job, {bool half = false}) => Container(
        key: Key('skillTrait_${job.name}'),
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
        decoration: BoxDecoration(color: const Color(0xFF26224D), borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          FramedArt(frame: SkillFrame.passive, art: 'job_${job.name}', size: 40),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                const Text('고유 기술', style: TextStyle(color: AppColors.text, fontSize: 13.5, fontWeight: FontWeight.w700)),
                const KindTag(active: false),
                if (half) const _Chip('절반 세기 · MP 1.5배', key: Key('skillTraitHalf')),
              ]),
              const SizedBox(height: 2),
              KText(JobRules.info(job).trait, style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
            ]),
          ),
        ]),
      );

  List<Widget> _masterySection() {
    // 묶음 85 #416: 돋보기를 끄면 「감정」 숙련은 숨김 (조금이라도 쌓인 사람은 그대로)
    final order = [
      for (final m in Mastery.values)
        if (m != Mastery.appraise || LensRules.lensOn || c.masteryOf(m) > 0) m
    ]..sort((a, b) => c.masteryStage(b).index.compareTo(c.masteryStage(a).index));
    final growth = !c.jobsOpen
        ? null
        : c.subJobsOpen && c.subJobs.isNotEmpty
            ? '주 직업 숙련 1.5배 · 보조 1.2배'
            : '주 직업 숙련 1.5배';
    return [
      const Padding(
        padding: EdgeInsets.only(bottom: 6),
        child: KText('포인트 없이 숙련도로 올라요 · 「칸에」를 누르고 위 칸을 눌러 끼워요',
            style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
      ),
      if (growth != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(growth, key: const Key('masteryGrowth'), style: const TextStyle(color: AppColors.gold, fontSize: 12)),
        ),
      for (final m in order)
        _MasteryCard(
          key: Key('masteryRow_${m.name}'),
          controller: c,
          mastery: m,
          onPut: () => _pickEntry('mastery:${m.name}'),
        ),
    ];
  }

  // ───────────── 포인트

  Future<void> _reset(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: AppColors.night,
        title: const Text('포인트 다시 나누기', style: TextStyle(color: AppColors.text)),
        content: const Text('모든 직업 · 직업 숙련 · 공용 스킬에 쓴 포인트를 한꺼번에 돌려받아요. 직업마다 첫 스킬과 산 스킬북은 Lv.1로 남아요.',
            style: TextStyle(color: AppColors.textMuted)),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('그만두기')),
          TextButton(
              key: const Key('skillResetOk'), onPressed: () => Navigator.of(d).pop(true), child: const Text('다시 나누기')),
        ],
      ),
    );
    if (ok != true) return;
    await c.resetSkills();
    if (!mounted) return;
    if (context.mounted) showTopNotice(context, '포인트를 돌려받았어요. 다시 나눠 보세요!');
  }

  Future<void> _raise(JobSkill s) async {
    final was = c.skillLevel(s);
    if (!await c.raiseSkill(s)) return;
    if (!mounted) return;
    final name = JobRules.skill(s).name;
    final left = c.skillPointsLeft;
    showTopNotice(context,
        was == 0 ? '「$name」${_obj(name)} 배웠어요 · 남은 포인트 $left' : '「$name」 Lv.${was + 1}로 올렸어요 · 남은 포인트 $left');
  }
}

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

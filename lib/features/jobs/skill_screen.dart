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

part 'skill_screen/widgets.dart';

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
    final order = [...Mastery.values]..sort((a, b) => c.masteryStage(b).index.compareTo(c.masteryStage(a).index));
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

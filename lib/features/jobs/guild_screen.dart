import 'dart:math' as math;

import 'skill_icon.dart';
import '../village/scene_header.dart';
import 'package:flutter/material.dart' hide Element;
import '../../core/format.dart';

import '../../app_controller.dart';
import '../../core/rules/rules.dart';
import '../../theme/app_colors.dart';
import '../../theme/ornaments.dart';
import '../../theme/top_notice.dart';
import '../pets/pet_art.dart';
import '../town/material_view.dart' show MaterialIcon;
import '../village/board_parchment.dart' show EqualHeightRow;
import 'job_skill_bar.dart';
import 'job_picker.dart';

/// 직업 하나의 짧은 소개 (고유 기술 한 줄 · 스킬 이름)
class JobSummary extends StatelessWidget {
  const JobSummary({super.key, required this.job, this.sub = false});

  final JobId job;

  /// 보조 직업으로 볼 때 (예전 호출과 맞춤)
  final bool sub;

  @override
  Widget build(BuildContext context) {
    final info = JobRules.info(job);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      KText(info.trait,
          style: const TextStyle(color: AppColors.textMuted, fontSize: 13)),
      // 묶음 76 #341
      Padding(
        padding: const EdgeInsets.only(top: 3),
        child: Text('잘 맞는 스탯 · ${info.mainStat.label}',
            key: Key('jobStat_${job.name}'),
            style: const TextStyle(color: AppColors.goldBright, fontSize: 12.5, fontWeight: FontWeight.w700)),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 3),
        child: Row(children: [
          const Icon(Icons.bolt_rounded, size: 15, color: kJobMpColor),
          const SizedBox(width: 3),
          Flexible(
            child: KText(
                [for (final s in info.skills) JobRules.skill(s).name].join(' · '),
                style: const TextStyle(color: AppColors.text, fontSize: 13)),
          ),
        ]),
      ),
    ]);
  }
}

/// 마을 「길드」 (묶음 30 #55, Lv.15 직업 각성 뒤): 얻은 직업, 주·보조 바꾸기(무료)
class GuildScreen extends StatefulWidget {
  const GuildScreen({super.key, required this.controller, this.glowSub = false});

  final AppController controller;

  /// 묶음 77 #357: Lv.20 보조 직업 카드에서 왔으면 빈 보조 칸이 세 번 빛남
  final bool glowSub;

  @override
  State<GuildScreen> createState() => _GuildScreenState();
}

class _GuildScreenState extends State<GuildScreen> {
  AppController get c => widget.controller;

  /// 처음 들어올 때 새 직업 (한 번 빛남)
  late final Set<JobId> _fresh = {
    for (final j in c.ownedJobs)
      if (c.jobIsNew(j)) j,
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => c.markJobsSeen());
  }

  /// 묶음 86 #432: 바꾸기 확인 창 — 「○○로 바꿀까요? 금화 ○○ · 보조 직업 △△가 비워지고 스킬 포인트 ○점이 돌아와요」
  Future<void> _change(JobId main, JobId? sub) async {
    final plan = c.planChange(main, sub);
    final newSub = plan.mainChange ? null : sub;
    final pv = c.jobPreview(main, newSub);
    final target = sub != null && !plan.mainChange ? sub : main;
    final what = sub == null && !plan.mainChange
        ? '보조 직업 ${josa(JobRules.info(plan.clearedSub ?? main).name, '을/를')} 뺄까요?'
        : '${josa(JobRules.info(target).name, '으로/로')} 바꿀까요?';
    final parts = <String>[
      plan.gold > 0 ? '금화 ${comma(plan.gold)}' : '무료',
      if (plan.clearedSub != null)
        plan.points > 0
            ? '보조 직업 ${josa(JobRules.info(plan.clearedSub!).name, '이/가')} 비워지고 스킬 포인트 ${plan.points}점이 돌아와요'
            : '보조 직업 ${josa(JobRules.info(plan.clearedSub!).name, '이/가')} 비워져요'
      else if (plan.points > 0)
        '스킬 포인트 ${plan.points}점이 돌아와요',
    ];
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => GameAlert(
        key: const Key('jobPreview'),
        title: Text(what),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            JobEmblem(main, size: 40),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('주 ${JobRules.info(main).name}${newSub == null ? '' : ' · 보조 ${JobRules.info(newSub).name}'}',
                    style: const TextStyle(color: AppColors.textMuted, fontSize: 13)),
                pv.special
                    ? _Sparkle(child: Text(pv.name, key: const Key('jobPreviewName'), style: AppText.title(19, color: AppColors.goldBright)))
                    : Text(pv.name, key: const Key('jobPreviewName'), style: AppText.title(19, color: AppColors.goldBright)),
              ]),
            ),
          ]),
          if (pv.imprint != null) ...[
            const SizedBox(height: 8),
            KText('보조 각인 · ${pv.imprint}', style: const TextStyle(color: AppColors.text, fontSize: 13.5)),
          ],
          const SizedBox(height: 10),
          KText(parts.join(' · '),
              key: const Key('jobChangeCost'), style: const TextStyle(color: AppColors.text, fontSize: 13.5)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('그만두기')),
          TextButton(key: const Key('jobChangeOk'), onPressed: () => Navigator.pop(d, true), child: const Text('바꾸기')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final r = await c.changeJobs(main, sub);
    if (!mounted) return;
    switch (r) {
      case JobChange.ok:
        showTopNotice(context, '이제 ${c.pairName ?? JobRules.info(main).name}예요');
      case JobChange.noGold:
        showTopNotice(context, '금화가 ${comma(plan.gold - c.player.gold)} 더 필요해요', icon: Icons.info_outline_rounded);
      case JobChange.same:
      case JobChange.cannot:
        break;
    }
  }

  /// 묶음 77 #356: 고른 칸 (아래 판) · 탭
  JobId? _sel;
  JobGroup? _tab;

  /// 묶음 86 #425: 「스킬북」 탭
  bool _books = false;

  /// 묶음 90 #450: 칸 아래 짧은 역할
  static String roleOf(JobId j) => switch (j) {
        JobId.warrior => '검 · 도끼',
        JobId.archer => '활',
        JobId.mage => '지팡이 · 속성',
        JobId.priest => '회복 · 보호',
        JobId.rogue => '단검 · 연타',
        JobId.knight => '방패 · 막기',
        JobId.blacksmith => '강화 · 제작',
        JobId.alchemist => '물약',
        JobId.herbalist => '채집',
        JobId.tamer => '펫',
        JobId.merchant => '장사',
        JobId.explorer => '걷기',
        JobId.appraiser => '감정',
        _ => '숨은 이명',
      };

  /// 묶음 90 #450: 세라 말풍선 (고른 직업 · 탭에 따라)
  String _seraLine(JobId? sel, JobId? main, JobId? sub, bool open20, bool locked) {
    if (_books) return '스킬북은 한 번 사면 평생 너의 것이다. 포인트로 단계를 키워 보거라.';
    if (main == null) return '직업은 언제든 바꿀 수 있다. 한 길을 깊게 걸어 보거라.';
    if (sel == null || sel == main) {
      final hint = open20 ? c.seraPairHint : null;
      if (hint != null) return hint;
      return open20
          ? '주 직업 하나에 보조 직업 하나. 이명에 따라 이름도 힘도 달라지지.'
          : '직업은 언제든 바꿀 수 있다. 한 길을 깊게 걸어 보거라.';
    }
    final n = JobRules.info(sel).name;
    if (locked) return '${josa(n, '은/는')} 아직이다. 그 길을 조금 더 걸어 보거라.';
    if (sel == sub) return '보조 직업은 주 직업 곁에서 절반의 힘으로 돕는다. 둘이 맞으면 이명이 달라지지.';
    return switch (JobPairRules.groupOf(sel)) {
      JobGroup.combat => '${josa(n, '으로/로')} 싸우겠다면 잘 맞는 무기와 스탯부터 갖춰 보거라.',
      JobGroup.craft => '$n의 손은 마을을 살찌우지. 보조로 달아도 쓸모가 크다.',
      _ => '숨은 길을 찾았구나. $n… 쉽게 얻은 이름이 아니다.',
    };
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    return Scaffold(
      backgroundColor: AppColors.deepNight,
      body: ListenableBuilder(
        listenable: c,
        builder: (context, _) {
          final main = c.mainJob;
          final sub = c.subJob;
          final open20 = c.subJobsOpen;
          final owned = c.ownedJobs.toSet();
          final unlocked = c.unlockedJobs;
          final hidden = [for (final j in JobPairRules.visibleHidden) if (owned.contains(j)) j];
          final tab = _tab ?? (main == null ? JobGroup.combat : JobPairRules.groupOf(main));
          final list = switch (tab) {
            JobGroup.craft => JobPairRules.craftShown(owned),
            JobGroup.hidden => hidden,
            _ => JobPairRules.combat,
          };
          final sel = _sel ?? main;
          final selLocked = sel != null && !unlocked.contains(sel) && !owned.contains(sel);
          final found = {for (final p in c.foundPairs) p.id};
          bool star(JobId j) {
            if (!open20 || main == null || j == main) return false;
            final sp = JobPairRules.specialOf(main, j);
            return sp != null && found.contains(sp.id);
          }
          final advise = _books || (sel != null && sel != main);
          Widget chip(JobGroup g, int n) => Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  key: Key('guildTab_${g.name}'),
                  label: Text('${g.label} $n'),
                  selected: tab == g,
                  onSelected: (_) => setState(() {
                    _tab = g;
                    final l = switch (g) {
                      JobGroup.craft => JobPairRules.craftShown(owned),
                      JobGroup.hidden => hidden,
                      _ => JobPairRules.combat,
                    };
                    if (l.isNotEmpty && !l.contains(_sel ?? main)) _sel = l.first;
                  }),
                  selectedColor: AppColors.gold,
                  backgroundColor: AppColors.chipBg,
                  showCheckmark: false,
                  labelStyle: TextStyle(
                      color: tab == g ? AppColors.night : AppColors.text, fontWeight: FontWeight.w700, fontSize: 12.5),
                ),
              );
          return Column(children: [
            Expanded(
              child: ListView(
                key: const Key('guildScroll'),
                padding: const EdgeInsets.only(bottom: 12),
                children: [
                  SceneHeader(
                    key: const Key('guildScene'),
                    background: 'assets/images/bg_guild_desk.webp',
                    npcArt: advise ? 'assets/images/npc_sera_advise.webp' : 'assets/images/npc_sera_desk.webp',
                    npcName: '세라 · 조합',
                    npcKey: const Key('guildSera'),
                    bubbleKey: const Key('guildSeraLine'),
                    title: '조합',
                    gold: c.player.gold,
                    onBack: () => Navigator.of(context).maybePop(),
                    standLine: 0.7,
                    bubble: _seraLine(sel, main, sub, open20, selLocked),
                    bubbleColor: const Color(0xFFEEF0FA),
                    inkColor: const Color(0xFF22264A),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
                    child: _myJob(main, sub, open20),
                  ),
                  const SizedBox(height: 8),
                  ThinTabs(
                    tabs: [
                      ('guildTab_jobs', '직업', false),
                      if (c.jobsOpen) ('guildTab_books', '스킬북', false),
                    ],
                    selected: _books ? 1 : 0,
                    onTap: (i) => setState(() => _books = i == 1),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
                    child: _books
                        ? _BookList(controller: c)
                        : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(children: [
                                chip(JobGroup.combat, JobPairRules.combat.length),
                                chip(JobGroup.craft, JobPairRules.craftShown(owned).length),
                                if (hidden.isNotEmpty) chip(JobGroup.hidden, hidden.length),
                              ]),
                            ),
                            const SizedBox(height: 8),
                            GridView.count(
                              key: const Key('guildGrid'),
                              crossAxisCount: 3,
                              shrinkWrap: true,
                              padding: EdgeInsets.zero,
                              physics: const NeverScrollableScrollPhysics(),
                              mainAxisSpacing: 8,
                              crossAxisSpacing: 8,
                              childAspectRatio: 1.05,
                              children: [
                                for (final j in list)
                                  _GuildCell(
                                    key: Key('guildJob_${j.name}'),
                                    job: j,
                                    role: roleOf(j),
                                    locked: !unlocked.contains(j) && !owned.contains(j),
                                    progress: c.jobProgress(j),
                                    selected: j == sel,
                                    ribbon: j == main
                                        ? (open20 ? '주' : '지금')
                                        : j == sub
                                            ? '보조'
                                            : null,
                                    star: star(j),
                                    fresh: _fresh.contains(j),
                                    onTap: () => setState(() => _sel = j),
                                  ),
                              ],
                            ),
                          ]),
                  ),
                ],
              ),
            ),
            // 아래 판 (화면 아래 고정)
            // 묶음 90 #450: 칸을 고르면 아래 판 (처음엔 목록이 다 보이게 접어 둠)
            if (!_books && _sel != null && sel != null && main != null)
              _bottom(sel, main, sub, open20, pad.bottom, locked: selLocked)
            else
              SizedBox(height: pad.bottom),
          ]);
        },
      ),
    );
  }

  /// 묶음 90 #450: 내 직업 두 칸 (주 · 보조 나란히) + 지금 이명 한 줄
  Widget _myJob(JobId? main, JobId? sub, bool open20) {
    if (main == null) return const SizedBox.shrink();
    final sp = c.activePair;
    Widget slot(JobId? j, String label, {Key? key, bool glow = false, VoidCallback? onTap}) {
      final empty = j == null;
      final box = GestureDetector(
        key: key,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(9, 8, 9, 8),
          decoration: BoxDecoration(
            color: empty ? Colors.transparent : const Color(0xCC262C52),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
                color: empty
                    ? AppColors.gold.withValues(alpha: 0.5)
                    : label == '주 직업'
                        ? AppColors.gold
                        : const Color(0xFF47507E),
                width: 1.5),
          ),
          child: Row(children: [
            if (j != null)
              JobEmblem(j, size: 40)
            else
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.gold.withValues(alpha: 0.6))),
                child: const Icon(Icons.add_rounded, color: AppColors.gold, size: 24),
              ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(label, style: const TextStyle(color: AppColors.textMuted, fontSize: 10.5)),
                Text(j == null ? '+ 보조 넣기 · 무료' : JobRules.info(j).name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: j == null ? AppColors.goldBright : AppColors.text,
                        fontSize: j == null ? 12.5 : 14.5,
                        fontWeight: FontWeight.w800)),
              ]),
            ),
          ]),
        ),
      );
      if (!glow) return box;
      // 묶음 77 #357: 빈 보조 칸이 세 번 빛남
      return TweenAnimationBuilder<double>(
        key: const Key('guildSubGlow'),
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 2400),
        builder: (_, t, child) => DecoratedBox(
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), boxShadow: [
            BoxShadow(
                color: AppColors.goldBright.withValues(alpha: t >= 1 ? 0 : 0.7 * math.sin(t * math.pi * 3).abs()),
                blurRadius: 16,
                spreadRadius: 2),
          ]),
          child: child,
        ),
        child: box,
      );
    }

    // 보조가 비면 → 직업 목록 (주 직업이 아닌 첫 칸을 골라 둠)
    void toList() => setState(() {
          _books = false;
          final l = switch (_tab ?? JobPairRules.groupOf(main)) {
            JobGroup.craft => JobPairRules.craftShown(c.ownedJobs.toSet()),
            JobGroup.hidden => <JobId>[],
            _ => JobPairRules.combat,
          };
          _sel = l.firstWhere((x) => x != main, orElse: () => main);
        });

    final known = sp != null && c.foundPairs.any((p) => p.id == sp.id);
    return Column(key: const Key('guildMyJob'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (open20)
        Row(children: [
          Expanded(child: slot(main, '주 직업', key: const Key('guildMainSlot'))),
          const SizedBox(width: 8),
          Expanded(
              child: sub == null
                  ? slot(null, '보조 직업', key: const Key('guildSub0'), glow: widget.glowSub, onTap: toList)
                  : slot(sub, '보조 직업', key: const Key('guildSub0'))),
        ])
      else
        slot(main, '내 직업', key: const Key('guildMainSlot')),
      const SizedBox(height: 6),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Flexible(
          child: KText(
              open20 ? '이명 「${c.pairName ?? JobRules.info(main).name}」' : '고유 기술 · ${JobRules.info(main).trait}',
              key: const Key('guildPair'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.goldBright, fontSize: 12.5, fontWeight: FontWeight.w700)),
        ),
        if (known) ...[
          const SizedBox(width: 6),
          Container(
            key: const Key('guildPairStar'),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(gradient: kGoldGradient, borderRadius: BorderRadius.circular(8)),
            child: const Text('★ 숨은 이명',
                style: TextStyle(color: AppColors.goldInk, fontSize: 10.5, fontWeight: FontWeight.w900)),
          ),
        ],
      ]),
      if (open20 && sub != null && c.imprintLine != null)
        KText(
            '보조 각인${c.imprintDeep ? ' 2단계' : ''} · ${JobPairRules.imprintOf(sub).prefix} — ${c.imprintLine}',
            key: const Key('guildImprint'),
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
    ]);
  }

  /// 묶음 90 #450 아래 판: 문장 · 이름 · 역할 / 고유 기술(패시브) / 스킬(액티브 · 패시브) /
  /// 「보조로 달면 → 이명」 / 버튼 「주 직업으로」 「보조로」 (#432 값 · 확인 창)
  Widget _bottom(JobId j, JobId main, JobId? sub, bool open20, double bottomPad, {bool locked = false}) {
    final info = JobRules.info(j);
    final pv = open20 && j != main && !locked ? c.jobPreview(main, j) : null;
    final gold = c.player.gold;
    final mine = j == main || j == sub;
    Widget tag(bool active) => Container(
          margin: const EdgeInsets.only(right: 4),
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 0),
          decoration: BoxDecoration(
            color: active ? const Color(0xFFE3B95A) : const Color(0xFF2E7A62),
            borderRadius: BorderRadius.circular(7),
          ),
          child: Text(active ? '액티브' : '패시브',
              style: TextStyle(
                  color: active ? const Color(0xFF2A1D08) : const Color(0xFFE6FFF3),
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800)),
        );
    Widget btn(String label, String sub2, Key key, VoidCallback? onTap, {int cost = 0, bool primary = true}) {
      final short = cost > gold;
      final off = onTap == null || short;
      final ok = primary
          ? GoldButton(key: key, label: label, height: 38, fontSize: 14, onPressed: off ? null : onTap)
          : FrameButton(key: key, label: label, height: 38, onPressed: off ? null : onTap);
      return Expanded(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ok,
          const SizedBox(height: 2),
          Text(short ? '금화가 ${comma(cost - gold)} 더 필요해요' : sub2,
              key: Key('${(key as ValueKey).value}_cost'),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: short ? AppColors.danger : AppColors.textMuted, fontSize: 11, fontWeight: FontWeight.w700)),
        ]),
      );
    }

    final mainCost = c.planChange(j, null).gold;
    final subCost = open20 ? c.planChange(main, j).gold : 0;
    return Container(
      key: const Key('guildPick'),
      padding: EdgeInsets.fromLTRB(14, 10, 14, bottomPad + 8),
      decoration: const BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xF5262C52), Color(0xF51C2140)]),
        border: Border(top: BorderSide(color: AppColors.gold, width: 2)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          JobEmblem(j, size: 36),
          const SizedBox(width: 8),
          Text(info.name, style: AppText.title(17, color: AppColors.goldBright)),
          const SizedBox(width: 6),
          Text(roleOf(j), style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
          const Spacer(),
          Text('잘 맞는 스탯 · ${info.mainStat.label}',
              style: const TextStyle(color: AppColors.goldBright, fontSize: 11.5, fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 4),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          tag(false),
          Expanded(
            child: KText('고유 기술 · ${info.trait}',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.text, fontSize: 12)),
          ),
        ]),
        const SizedBox(height: 4),
        SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
          for (final sk in info.skills)
            Container(
              padding: const EdgeInsets.fromLTRB(3, 2, 7, 2),
              decoration: BoxDecoration(
                color: const Color(0xFF262C52),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF47507E)),
              ),
              margin: const EdgeInsets.only(right: 4),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                tag(JobRules.skill(sk).isBattle),
                Text(JobRules.skill(sk).name, style: const TextStyle(color: AppColors.text, fontSize: 11)),
              ]),
            ),
        ])),
        const SizedBox(height: 4),
        if (locked)
          const Text('숙련도를 더 쌓으면 열려요',
              key: Key('guildLocked'),
              style: TextStyle(color: Color(0xFF7FD6A4), fontSize: 12.5, fontWeight: FontWeight.w700))
        else if (mine)
          Text(j == main ? '지금 내 ${open20 ? '주 ' : ''}직업이에요' : '지금 내 보조 직업이에요',
              key: const Key('guildMine'),
              style: const TextStyle(color: AppColors.goldBright, fontSize: 12.5, fontWeight: FontWeight.w700))
        else if (pv != null)
          KText(
              pv.imprint == null
                  ? '보조로 달면 → 이명 「${pv.name}」'
                  : '보조로 달면 → 이명 「${pv.name}」 · ${JobPairRules.imprintOf(j).prefix} 각인: ${pv.imprint}',
              key: const Key('guildPickPreview'),
              style: const TextStyle(color: AppColors.goldBright, fontSize: 12, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        if (open20 && j == sub)
          Row(children: [
            btn('주 직업으로', '지금 보조 직업', const Key('jobAsMain'), null),
            const SizedBox(width: 8),
            btn('보조 직업 빼기', '금화 ${comma(c.subChangeGold)}', const Key('jobRemoveSub'), () => _change(main, null),
                cost: c.subChangeGold, primary: false),
          ])
        else if (!open20)
          Row(children: [
            btn('이 직업으로 바꾸기', mainCost <= 0 ? '무료' : '금화 ${comma(mainCost)}', const Key('jobAsMain'),
                mine || locked ? null : () => _change(j, null),
                cost: mine || locked ? 0 : mainCost),
          ])
        else
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            btn(
                '주 직업으로',
                mine || locked
                    ? ' '
                    : '${mainCost <= 0 ? '무료' : '금화 ${comma(mainCost)}'}${sub != null ? ' · 보조가 비워져요' : ''}',
                const Key('jobAsMain'),
                mine || locked ? null : () => _change(j, sub),
                cost: mine || locked ? 0 : mainCost),
            const SizedBox(width: 8),
            btn('보조로', mine || locked ? ' ' : (subCost <= 0 ? '무료' : '금화 ${comma(subCost)}'), const Key('jobAsSub'),
                mine || locked ? null : () => _change(main, j),
                cost: mine || locked ? 0 : subCost, primary: false),
          ]),
      ]),
    );
  }
}

/// 묶음 77 #356 · 묶음 90 #450: 조합 직업 칸 (문장 · 이름 · 짧은 역할 · 주/보조 리본 · ★).
/// 아직 없는 직업은 점선 + 「곧 열려요」 숙련도 막대
class _GuildCell extends StatelessWidget {
  const _GuildCell(
      {super.key,
      required this.job,
      required this.role,
      required this.selected,
      required this.onTap,
      this.locked = false,
      this.progress = 0,
      this.ribbon,
      this.star = false,
      this.fresh = false});

  final JobId job;
  final String role;
  final bool selected;
  final bool locked;
  final double progress;
  final String? ribbon;
  final bool star;
  final bool fresh;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: '${JobRules.info(job).name} 고르기',
        child: GestureDetector(
          onTap: onTap,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned.fill(
              child: Opacity(
                opacity: locked ? 0.65 : 1,
                child: CustomPaint(
                  foregroundPainter: locked ? _DashBorder(color: AppColors.gold.withValues(alpha: 0.6)) : null,
                  child: Container(
                    decoration: BoxDecoration(
                      color: selected ? AppColors.gold.withValues(alpha: 0.18) : const Color(0xCC1C2140),
                      borderRadius: BorderRadius.circular(14),
                      border: locked
                          ? null
                          : Border.all(
                              color: selected || fresh ? AppColors.goldBright : const Color(0xFF47507E),
                              width: selected ? 2.2 : 1.4),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      JobEmblem(job, size: 38),
                      const SizedBox(height: 3),
                      Text(JobRules.info(job).name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: selected ? AppColors.goldBright : AppColors.text,
                              fontSize: 13,
                              fontWeight: FontWeight.w800)),
                      if (locked) ...[
                        const Text('곧 열려요', style: TextStyle(color: AppColors.textMuted, fontSize: 10)),
                        const SizedBox(height: 2),
                        SizedBox(
                          width: 56,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(3),
                            child: LinearProgressIndicator(
                              key: Key('guildSoon_${job.name}'),
                              value: progress,
                              minHeight: 5,
                              backgroundColor: const Color(0xFF0D0F26),
                              color: const Color(0xFF7FD6A4),
                            ),
                          ),
                        ),
                      ] else
                        Text(role,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: AppColors.textMuted, fontSize: 10)),
                    ]),
                  ),
                ),
              ),
            ),
            if (ribbon != null)
              Positioned(
                right: -1,
                top: -1,
                child: Container(
                  key: Key('guildRibbon_${job.name}'),
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                    color: ribbon == '보조' ? const Color(0xFF8FA0D8) : AppColors.gold,
                    borderRadius: const BorderRadius.only(topRight: Radius.circular(14), bottomLeft: Radius.circular(8)),
                  ),
                  child: Text(ribbon!,
                      style: const TextStyle(color: AppColors.goldInk, fontSize: 10, fontWeight: FontWeight.w900)),
                ),
              ),
            if (star)
              Positioned(
                left: 4,
                top: 2,
                child: Icon(Icons.star_rounded, key: Key('guildStar_${job.name}'), color: AppColors.goldBright, size: 18),
              ),
          ]),
        ),
      );
}

/// 점선 테 (아직 없는 직업 칸)
class _DashBorder extends CustomPainter {
  _DashBorder({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(14)));
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 10) {
        canvas.drawPath(m.extractPath(d, d + 5), p);
      }
    }
  }

  @override
  bool shouldRepaint(_DashBorder old) => old.color != color;
}

/// 특별 짝 미리보기의 반짝임
class _Sparkle extends StatelessWidget {
  const _Sparkle({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 1400),
        builder: (_, t, c) => DecoratedBox(
          decoration: BoxDecoration(boxShadow: [
            BoxShadow(color: AppColors.goldBright.withValues(alpha: 0.55 * (1 - (t - 0.5).abs() * 2)), blurRadius: 16),
          ]),
          child: c,
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.auto_awesome_rounded, color: AppColors.goldBright, size: 18),
          const SizedBox(width: 4),
          child,
          const SizedBox(width: 4),
          const Icon(Icons.auto_awesome_rounded, color: AppColors.goldBright, size: 18),
        ]),
      );
}

/// Lv.15 직업 각성 (묶음 30 #55): 첫 펫 한마디 → 직업 고르기(묶음 76 #340 한 화면) → MP
class JobAwakenScreen extends StatefulWidget {
  const JobAwakenScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<JobAwakenScreen> createState() => _JobAwakenScreenState();
}

class _JobAwakenScreenState extends State<JobAwakenScreen> {
  AppController get c => widget.controller;
  int _step = 0;
  JobId? _main;
  late final bool _repick = c.jobRepick;

  /// 직업을 고른 순간 금빛 터짐 (묶음 35, 고를 때마다 1씩)
  int _burst = 0;

  /// 묶음 76 #340: 보조 직업 단계는 뺌 — 보조는 조합에서만 더한다
  Future<void> _finish() async {
    await c.awakenJob(_main!, subs: const []);
    if (mounted) {
      setState(() {
        _step = 3;
        _burst++;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final pet = c.voicePet;
    final Widget body = switch (_step) {
      0 => Column(mainAxisSize: MainAxisSize.min, children: [
          if (pet != null) PetArt.of(pet, size: 140),
          const SizedBox(height: 14),
          // 묶음 57: 개편 전 각성 계정은 다시 고르기 (한 번)
          if (_repick) ...[
            Text('직업이 새로 정리됐어요',
                key: const Key('jobRepickTitle'),
                textAlign: TextAlign.center,
                style: AppText.title(21, color: AppColors.goldBright)),
            const SizedBox(height: 10),
          ],
          _Bubble(
              name: c.companionName,
              line: _repick
                  ? '조합의 직업이 전투 · 생산 · 히든으로 다시 나뉘었어. 주 직업 하나를 대가 없이 새로 골라 봐! 쓴 스킬 포인트도 모두 돌려받았어.'
                  : JobRules.awakenLine),
          const SizedBox(height: 22),
          GoldButton(
              key: const Key('jobAwakenGo'),
              label: '조합에 가기',
              onPressed: () => setState(() => _step = 1)),
        ]),
      1 => JobPicker(
          controller: c,
          onPick: (j) {
            _main = j;
            _finish();
          }),
      _ => Column(mainAxisSize: MainAxisSize.min, children: [
          if (pet != null) PetArt.of(pet, size: 120),
          const SizedBox(height: 12),
          Text('${c.pairName ?? c.mainJobLabel ?? ''}의 길이 열렸어요!',
              textAlign: TextAlign.center,
              style: AppText.title(21, color: AppColors.goldBright)),
          const SizedBox(height: 10),
          const KText('직업 스킬에 쓰는 MP가 생겼어요. 걸으면 차고, 여관에서 쉬거나 레벨이 오르면 가득 차요.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textMuted, fontSize: 14)),
          const SizedBox(height: 10),
          JobMpBar(controller: c),
          const SizedBox(height: 22),
          GoldButton(
              key: const Key('jobAwakenDone'),
              label: '좋아요',
              onPressed: () => Navigator.of(context).pop()),
        ]),
    };
    return PopScope(
      canPop: _step == 3,
      child: Scaffold(
        key: const Key('jobAwakenScreen'),
        backgroundColor: AppColors.deepNight,
        // 묶음 35: 각성 배경 (가운데가 밝아 카드가 잘 읽히게 살짝 어둡게) + 고를 때 금빛 터짐
        body: Stack(fit: StackFit.expand, children: [
          Image.asset('assets/images/bg_job_awaken.webp',
              key: const Key('jobAwakenBg'),
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) =>
                  const ColoredBox(color: AppColors.deepNight)),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                radius: 0.9,
                colors: [Color(0x99060818), Color(0x66060818)],
              ),
            ),
          ),
          SafeArea(
            child: _step == 1
                // 묶음 76 #340: 한 화면 (가운데만 내려감, 아래 버튼 고정)
                ? Padding(padding: const EdgeInsets.fromLTRB(14, 10, 14, 10), child: body)
                : Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
                      child: body,
                    ),
                  ),
          ),
          if (_burst > 0)
            IgnorePointer(
              child: TweenAnimationBuilder<double>(
                key: ValueKey('burst$_burst'),
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 1000),
                builder: (context, k, _) => k >= 1
                    ? const SizedBox.shrink()
                    : Center(
                        child: Opacity(
                          opacity: (1 - k) * (k < 0.15 ? k / 0.15 : 1),
                          child: Transform.scale(
                            scale: 0.6 + 0.8 * Curves.easeOut.transform(k),
                            child: Image.asset('assets/images/fx_job_awaken.webp',
                                key: const Key('jobAwakenFx'),
                                width: 360,
                                errorBuilder: (_, __, ___) => const SizedBox()),
                          ),
                        ),
                      ),
              ),
            ),
        ]),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.name, required this.line});

  final String name;
  final String line;

  @override
  Widget build(BuildContext context) => OrnatePanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(name,
                style: const TextStyle(
                    color: AppColors.goldBright,
                    fontSize: 14,
                    fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            KText(line,
                style: const TextStyle(
                    color: AppColors.text, fontSize: 16, height: 1.45)),
          ],
        ),
      );
}


/// 묶음 86 #425 · 묶음 90 #450: 조합 「스킬북」 — 책장(deco_guild_shelf 4단) 위에 책 카드 2열 × 4줄.
/// 산 책은 초록 「배움」 도장 + 버튼 흐리게, 금화가 모자라면 흐리게 + 「금화가 ○○ 더 필요해요」
class _BookList extends StatelessWidget {
  const _BookList({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    // 묶음 97 #488: 그 막이 열린 보통 책만
    final books = c.shownBooks;
    final rows = (books.length / 2).ceil();
    final pages = c.player.materialCount(MaterialId.oldPage);
    return Column(key: const Key('guildBooks'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const KText('스킬북을 사면 그 스킬을 Lv.1로 배워요. 스킬 포인트로 단계를 올리고, 직업을 바꿔도 남아요.',
          style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
      const SizedBox(height: 6),
      // 묶음 97 #488: 낡은 책장 20장 = 보통 책 한 권
      Row(key: const Key('guildPages'), children: [
        const MaterialIcon(MaterialId.oldPage, size: 26),
        const SizedBox(width: 6),
        Expanded(
          child: KText('낡은 책장 $pages장 · ${JobRules.pagesPerBook}장이면 보통 책 한 권',
              style: const TextStyle(color: AppColors.text, fontSize: 12.5, fontWeight: FontWeight.w700)),
        ),
      ]),
      const SizedBox(height: 8),
      AspectRatio(
        aspectRatio: 600 / 1000 * 4 / math.max(4, rows),
        child: Container(
          key: const Key('guildShelf'),
          padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: const Color(0xFF3D3026),
            image: const DecorationImage(image: AssetImage('assets/images/deco_guild_shelf.webp'), fit: BoxFit.fill),
          ),
          child: Column(children: [
            for (var r = 0; r < rows; r++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    for (var k = 0; k < 2; k++) ...[
                      if (k > 0) const SizedBox(width: 8),
                      Expanded(
                        child: r * 2 + k < books.length
                            ? _BookCard(c: c, skill: books[r * 2 + k].$1, price: books[r * 2 + k].$2)
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ]),
                ),
              ),
          ]),
        ),
      ),
      // 묶음 97 #488: 희귀 책 (조합에서 팔지 않음 · 조각 10장)
      const SizedBox(height: 14),
      Text('희귀 책', key: const Key('guildRareBooks'), style: AppText.title(16, color: AppColors.goldBright)),
      const SizedBox(height: 2),
      const KText('책마다 조각 10장을 모으면 책으로 만들 수 있어요.',
          style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
      const SizedBox(height: 8),
      for (var r = 0; r < (JobRules.rareBooks.length / 2).ceil(); r++) ...[
        EqualHeightRow(gap: 8, children: [
          for (var k = 0; k < 2; k++)
            r * 2 + k < JobRules.rareBooks.length
                ? RareBookCard(c: c, book: JobRules.rareBooks[r * 2 + k])
                : const SizedBox.shrink(),
        ]),
        const SizedBox(height: 8),
      ],
    ]);
  }
}

/// 묶음 97 #488 · 98 #501: 희귀 책 칸 — 아이콘 · 이름 · 「배움 · ○단계 · 가방에 책 ○권 · 조각 ○ / 10」 · 다 모으면 「책으로 만들기」
class RareBookCard extends StatelessWidget {
  const RareBookCard({super.key, required this.c, required this.book});

  final AppController c;
  final (JobSkill, MaterialId, String) book;

  @override
  Widget build(BuildContext context) {
    final (s, shard, where) = book;
    final info = JobRules.skill(s);
    final has = c.hasBook(s);
    final n = c.player.materialCount(shard);
    // 묶음 98 #501: 조각 10장 → 가방에 책 (배운 뒤에도 또 만들 수 있음 — 읽으면 단계 +1)
    final ready = n >= JobRules.shardsPerBook;
    final lv = has ? c.skillLevel(s) : 0;
    final inBag = c.rareBookCount(s);
    return Container(
      key: Key('rareBook_${s.name}'),
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
      decoration: BoxDecoration(
        color: const Color(0xE61C2140),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: ready
                ? AppColors.goldBright
                : has
                    ? const Color(0xFF7FD6A4)
                    : const Color(0xFF47507E),
            width: ready ? 1.8 : 1.2),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Opacity(
              opacity: has || n > 0 || inBag > 0 ? 1 : 0.55,
              child: switch (JobRules.rareItemOf(s)) {
                final m? => MaterialIcon(m, size: 40),
                null => SkillBookArt(s, size: 40),
              }),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(info.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.text, fontSize: 12.5, fontWeight: FontWeight.w800)),
              const SizedBox(height: 1),
              _BookTag(info.isBattle ? '액티브' : '패시브', active: info.isBattle),
            ]),
          ),
        ]),
        const SizedBox(height: 4),
        KText(info.text, style: const TextStyle(color: AppColors.textMuted, fontSize: 10.5, height: 1.3)),
        const SizedBox(height: 4),
        Row(children: [
          MaterialIcon(shard, size: 20),
          const SizedBox(width: 4),
          Text('조각 ${math.min(n, JobRules.shardsPerBook)} / ${JobRules.shardsPerBook}',
              key: Key('rareBookCount_${s.name}'),
              style: TextStyle(
                  color: ready ? AppColors.goldBright : AppColors.text, fontSize: 12, fontWeight: FontWeight.w800)),
        ]),
        const SizedBox(height: 3),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: (n / JobRules.shardsPerBook).clamp(0, 1).toDouble(),
            minHeight: 4,
            color: AppColors.goldBright,
            backgroundColor: const Color(0x33FFFFFF),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          '${has ? '배움 · $lv단계' : '아직 안 배움'} · 가방에 책 $inBag권',
          key: Key('rareBookState_${s.name}'),
          style: TextStyle(
              color: has ? const Color(0xFF7FD6A4) : AppColors.textMuted, fontSize: 11, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 2),
        KText('얻는 곳 · $where', style: const TextStyle(color: AppColors.textMuted, fontSize: 10.5, height: 1.3)),
        if (ready) ...[
          const SizedBox(height: 6),
          GoldButton(
            key: Key('rareBookMake_${s.name}'),
            label: '책으로 만들기',
            height: 32,
            fontSize: 12.5,
            onPressed: () async {
              final ok = await c.makeRareBook(s);
              if (!context.mounted) return;
              showTopNotice(context, ok ? '희귀 스킬북 「${info.name}」 · 가방에 넣었어요' : '만들 수 없어요',
                  icon: ok ? Icons.menu_book_rounded : Icons.info_outline_rounded);
            },
          ),
        ],
      ]),
    );
  }
}

class _BookCard extends StatelessWidget {
  const _BookCard({required this.c, required this.skill, required this.price});

  final AppController c;
  final JobSkill skill;
  final int price;

  @override
  Widget build(BuildContext context) {
    final s = skill;
    final info = JobRules.skill(s);
    final has = c.hasBook(s);
    final short = price - c.player.gold;
    return Container(
      key: Key('book_${s.name}'),
      padding: const EdgeInsets.fromLTRB(7, 6, 7, 6),
      decoration: BoxDecoration(
        color: const Color(0xE61C2140),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: has ? const Color(0xFF7FD6A4) : const Color(0xFF47507E), width: 1.2),
      ),
      child: Stack(clipBehavior: Clip.none, children: [
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SkillBookArt(s, size: 40),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(info.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: AppColors.text, fontSize: 12.5, fontWeight: FontWeight.w800)),
                const SizedBox(height: 1),
                _BookTag(info.isBattle ? '액티브' : '패시브', active: info.isBattle),
              ]),
            ),
          ]),
          const SizedBox(height: 3),
          Expanded(
            child: KText(info.text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppColors.textMuted, fontSize: 10.5, height: 1.3)),
          ),
          if (!has && short > 0 && c.player.materialCount(MaterialId.oldPage) < JobRules.pagesPerBook)
            Text('금화가 ${comma(short)} 더 필요해요',
                key: Key('bookShort_${s.name}'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppColors.danger, fontSize: 10, fontWeight: FontWeight.w700)),
          SizedBox(
            height: 30,
            child: has
                ? Container(
                    key: Key('bookOwned_${s.name}'),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.gold.withValues(alpha: 0.4)),
                    ),
                    child: const Text('배움',
                        style: TextStyle(color: AppColors.textMuted, fontSize: 12.5, fontWeight: FontWeight.w800)),
                  )
                : c.player.materialCount(MaterialId.oldPage) >= JobRules.pagesPerBook
                    // 묶음 97 #488: 책장이 20장이면 책장으로
                    ? GoldButton(
                        key: Key('bookPages_${s.name}'),
                        label: '책장 ${JobRules.pagesPerBook}장',
                        height: 30,
                        fontSize: 12.5,
                        onPressed: () async {
                          final ok = await c.pagesForBook(s);
                          if (!context.mounted) return;
                          showTopNotice(context,
                              ok ? '「${info.name}」${josa(info.name, '을/를').substring(info.name.length)} 배웠어요' : '바꿀 수 없어요',
                              icon: ok ? Icons.menu_book_rounded : Icons.info_outline_rounded);
                        },
                      )
                    : GoldButton(
                    key: Key('bookBuy_${s.name}'),
                    label: '금화 ${comma(price)}',
                    height: 30,
                    fontSize: 12.5,
                    onPressed: short > 0
                        ? null
                        : () async {
                            final ok = await c.buyBook(s);
                            if (!context.mounted) return;
                            showTopNotice(context,
                                ok ? '「${info.name}」${josa(info.name, '을/를').substring(info.name.length)} 배웠어요' : '살 수 없어요',
                                icon: ok ? Icons.menu_book_rounded : Icons.info_outline_rounded);
                          },
                  ),
          ),
        ]),
        if (has)
          Positioned(
            right: -2,
            top: 22,
            child: Transform.rotate(
              angle: -0.2,
              child: Container(
                key: Key('bookStamp_${s.name}'),
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 0),
                decoration: BoxDecoration(
                  color: const Color(0xFF0A2A1C),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: const Color(0xFF7FD6A4), width: 2),
                ),
                child: const Text('배움',
                    style: TextStyle(color: Color(0xFF7FD6A4), fontSize: 12, fontWeight: FontWeight.w900)),
              ),
            ),
          ),
      ]),
    );
  }
}

class _BookTag extends StatelessWidget {
  const _BookTag(this.text, {required this.active});
  final String text;
  final bool active;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        decoration: BoxDecoration(
          color: active ? const Color(0xFFE3B95A) : const Color(0xFF2E7A62),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(text,
            style: TextStyle(
                color: active ? const Color(0xFF2A1D05) : const Color(0xFFE6FFF3), fontSize: 10.5, fontWeight: FontWeight.w800)),
      );
}

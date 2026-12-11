import 'dart:math' as math;
import '../../theme/game_sheet.dart';

import 'equip_now_button.dart';
import 'package:flutter/material.dart' hide Element;

import '../../core/format.dart';
import '../../app_controller.dart';
import '../../core/models/armory.dart';
import '../../core/rules/rules.dart';
import '../../theme/app_colors.dart';
import '../../theme/ornaments.dart';
import '../town/material_view.dart';
import '../alchemy/alchemy_screen.dart' show ProcessPanel;
import '../alchemy/convert_panel.dart' show LockedJobPanel;
import '../village/scene_header.dart';
import 'boss_gear_tab.dart';
import 'equipment_view.dart';
import 'first_weapon_picker.dart';
import '../tutorial/feature_tour.dart';
import '../battle/element_view.dart';
import '../harvest/harvest_sheet.dart' show pickToolElement;
import '../../theme/top_notice.dart';
import '../../theme/bench_feedback.dart';
import '../../data/sound/bgm.dart';
import '../jobs/job_skill_bar.dart';

part 'smithy_screen/ui.dart';
part 'smithy_screen/craft.dart';
part 'smithy_screen/gear.dart';
part 'smithy_screen/repair.dart';

/// 대장간 기능 (#593 첫 화면의 여섯 칸 + 분해)
enum SmithyFn { craft, enhance, repair, element, process, refine, salvage }

extension SmithyFnInfo on SmithyFn {
  String get label => switch (this) {
        SmithyFn.craft => '제작',
        SmithyFn.enhance => '강화',
        SmithyFn.repair => '수리',
        SmithyFn.element => '속성',
        SmithyFn.process => '가공',
        SmithyFn.refine => '세공',
        SmithyFn.salvage => '분해',
      };

  /// 칸의 한 줄 설명
  String get line => switch (this) {
        SmithyFn.craft => '장비를 새로 만들어요',
        SmithyFn.enhance => '장비를 더 세게 해요',
        SmithyFn.repair => '닳은 장비를 고쳐요',
        SmithyFn.element => '속성을 입혀요',
        SmithyFn.process => '재료를 다듬어요',
        SmithyFn.refine => '추가 능력을 다시 뽑아요',
        SmithyFn.salvage => '안 쓰는 장비를 재료로',
      };

  String get icon => 'assets/images/icon_smithy_$name.webp';
}

/// 대장간 기능 화면을 바로 연다 (의뢰 · 안내 · 「재료 부족 → 가공」에서). 뒤로 가면 온 곳
Future<void> openSmithyFn(BuildContext context, AppController c, SmithyFn fn, {MaterialId? focus}) =>
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => SmithyFnScreen(controller: c, fn: fn, focus: focus)));

/// 마을 대장간 첫 화면 (#593): 도르군 무대 + 여섯 칸 (제작 · 강화 / 수리 · 속성 / 가공 · 세공) + 긴 「분해」 칸.
/// 장비는 대장간에서만 만든다. 칸을 누르면 그 기능만 있는 화면으로
class SmithyScreen extends StatefulWidget {
  const SmithyScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<SmithyScreen> createState() => _SmithyScreenState();
}

class _SmithyScreenState extends State<SmithyScreen> {
  AppController get c => widget.controller;

  /// 말풍선 (들어올 때 한 번 정함 · 도르군을 누르면 다음 말)
  late final ({String? auto, List<String> lines, String first}) _talk = c.npcTalk(Npc.dorgun,
      guide: VillageRules.smithyGuide(0), situation: c.firstWeaponFree ? VillageRules.smithyFree : null);
  late String _line = _talk.auto ?? (_talk.lines.isEmpty ? _talk.first : _talk.lines.first);
  var _turn = 0;

  @override
  void initState() {
    super.initState();
    Bgm.instance.push(this, BgmTrack.town);
  }

  @override
  void dispose() {
    Bgm.instance.pop(this);
    super.dispose();
  }

  void _nextLine() {
    final lines = _talk.lines.isEmpty ? [_talk.first] : _talk.lines;
    setState(() => _line = lines[++_turn % lines.length]);
  }

  void _open(SmithyFn fn) => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => SmithyFnScreen(controller: c, fn: fn)));

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return TourScreenMark(
      name: 'smithy',
      child: Scaffold(
        key: const Key('smithyHub'),
        backgroundColor: AppColors.deepNight,
        body: ListenableBuilder(
          listenable: c,
          builder: (context, _) => LayoutBuilder(builder: (context, box) {
            final w = box.maxWidth;
            final top = mq.padding.top;
            final bottom = math.max(mq.padding.bottom, 12.0);
            // 여섯 칸 · 분해 칸까지 스크롤 없이 — 모자라면 무대를 줄인다
            const gap = 10.0, salvageH = 56.0, minCell = 104.0, maxCell = 118.0;
            final rest = 14 + 2 * gap + 12 + salvageH + bottom;
            var stage = w / 2;
            var cell = (box.maxHeight - top - stage - rest) / 3;
            if (cell < minCell) {
              stage = math.max(w * 0.34, box.maxHeight - top - rest - 3 * minCell);
              cell = minCell;
            }
            cell = cell.clamp(minCell, maxCell);
            final craftable = _craftableCount(c);
            final brokenWorn = c.armory.worn.any((i) => i.durability <= 0);
            Widget cellOf(SmithyFn fn) => _HubCell(
                  key: Key('smithyCell_${fn.name}'),
                  fn: fn,
                  height: cell,
                  badge: switch (fn) {
                    SmithyFn.craft when craftable > 0 => craftable > 9 ? '9+' : '$craftable',
                    SmithyFn.repair when brokenWorn => '!',
                    // #602 다 된 가공이 있으면 빨간 점 (마을의 대장간 빨간 점과 짝)
                    SmithyFn.process when c.smithyProcessReady => _HubCell.dot,
                    _ => null,
                  },
                  onTap: () => _open(fn),
                );
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SceneHeader(
                key: const Key('smithyStage'),
                background: 'assets/images/bg_smithy_anvil.webp',
                npcArt: 'assets/images/npc_dorgun_anvil.webp',
                npcName: '도르군 · 대장장이',
                npcKey: const Key('smithyDorgun'),
                bubbleKey: const Key('smithyBubble'),
                title: '대장간',
                gold: c.player.gold,
                manaStones: c.player.manaStones,
                height: stage,
                onBack: () => Navigator.of(context).maybePop(),
                onNpcTap: _nextLine,
                bubble: _line,
              ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(16, 14, 16, bottom),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    for (final row in const [
                      [SmithyFn.craft, SmithyFn.enhance],
                      [SmithyFn.repair, SmithyFn.element],
                      [SmithyFn.process, SmithyFn.refine],
                    ]) ...[
                      Row(children: [
                        Expanded(child: cellOf(row[0])),
                        const SizedBox(width: gap),
                        Expanded(child: cellOf(row[1])),
                      ]),
                      if (row.first != SmithyFn.process) const SizedBox(height: gap),
                    ],
                    const SizedBox(height: 12),
                    _SalvageCell(
                      key: const Key('smithyCell_salvage'),
                      height: salvageH,
                      onTap: () => _open(SmithyFn.salvage),
                    ),
                  ]),
                ),
              ),
            ]);
          }),
        ),
      ),
    );
  }
}

/// 제작 칸 알림: 지금 재료가 다 있어 만들 수 있는 장비 수 (보이는 장비 기준)
int _craftableCount(AppController c) => _craftEntries(c).where((e) => e.ready).length;

/// 대장간 기능 화면: 제목 · 마석 · 금화 · 뒤로 (대장간 첫 화면으로). 탭 · 도르군 머리말 없음
class SmithyFnScreen extends StatefulWidget {
  const SmithyFnScreen({super.key, required this.controller, required this.fn, this.focus});

  final AppController controller;
  final SmithyFn fn;

  /// 가공 화면: 그 재료 줄로
  final MaterialId? focus;

  @override
  State<SmithyFnScreen> createState() => _SmithyFnScreenState();
}

class _SmithyFnScreenState extends State<SmithyFnScreen> {
  AppController get c => widget.controller;

  /// 가공 판의 화로 그림
  final _forgeKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final fn = widget.fn;
    return TourScreenMark(
      name: fn == SmithyFn.craft ? 'smithyCraft' : 'smithy_${fn.name}',
      child: Scaffold(
        key: Key('smithyFn_${fn.name}'),
        backgroundColor: AppColors.deepNight,
        body: NightBackground(
          header: true,
          interior: 'smithy',
          child: ListenableBuilder(
            listenable: c,
            builder: (context, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                key: const Key('smithyHeader'),
                padding: EdgeInsets.fromLTRB(10, pad.top + 4, 14, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  OrnateTopBar(
                    title: fn.label,
                    onBack: () => Navigator.of(context).maybePop(),
                    trailing: _WalletLine(manaStones: c.player.manaStones, gold: c.player.gold),
                  ),
                  // 대장간에서 쓰는 직업 스킬 (직업이 있을 때만)
                  if (fn == SmithyFn.craft || fn == SmithyFn.enhance || fn == SmithyFn.process)
                    Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: JobSkillBar(controller: c, places: const [
                        SkillPlace.smithyEnhance,
                        SkillPlace.smithyCraft,
                        SkillPlace.smithyWork,
                      ]),
                    ),
                ]),
              ),
              Expanded(
                child: switch (fn) {
                  SmithyFn.craft => _CraftBody(controller: c),
                  SmithyFn.enhance => _EnhanceBody(controller: c),
                  SmithyFn.repair => _RepairBody(controller: c),
                  SmithyFn.element => _ElementBody(controller: c),
                  SmithyFn.refine => _RefineList(controller: c),
                  SmithyFn.salvage => _SalvageBody(controller: c),
                  SmithyFn.process => ListView(
                      key: const Key('smithyList'),
                      padding: EdgeInsets.fromLTRB(14, 8, 14, 28 + pad.bottom),
                      children: [
                        // 위에 화로 그림 (시작하면 재료가 화로로 날아감)
                        BenchStage(
                          art: _forgeKey,
                          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            ForgeStage(key: _forgeKey, controller: c),
                            const SizedBox(height: 8),
                            ProcessPanel(controller: c, smithy: true, focus: widget.focus),
                          ]),
                        ),
                      ],
                    ),
                },
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

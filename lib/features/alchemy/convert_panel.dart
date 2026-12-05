import 'package:flutter/material.dart' hide Element;
import '../../theme/game_sheet.dart';

import '../../app_controller.dart';
import '../../core/format.dart';
import '../../core/rules/rules.dart';
import '../../theme/app_colors.dart';
import '../../theme/ornaments.dart';
import '../town/material_view.dart';
import 'craft_grid.dart';
import 'alchemy_screen.dart' show PotionIcon;
import '../../theme/top_notice.dart';
import '../../theme/bench_feedback.dart';

/// 공방 변환 (11-11 #74): 변환대 1칸 · 상위 변환 · 같은 등급 교환 · 마석 정제 · 분해.
/// 묶음 97 #491: 변환대는 얇은 한 줄 · 아래 탭 4개 · 탭 안 3열 격자 (되는 것 먼저)
class ConvertPanel extends StatefulWidget {
  const ConvertPanel({super.key, required this.controller});

  final AppController controller;

  /// 마지막에 본 탭 (앱을 켜 둔 동안)
  static int lastTab = 0;

  static const List<String> tabs = ['상위 변환', '교환', '정제', '분해'];

  @override
  State<ConvertPanel> createState() => _ConvertPanelState();
}

class _ConvertPanelState extends State<ConvertPanel> {
  AppController get c => widget.controller;
  int _tab = ConvertPanel.lastTab;

  /// 묶음 101 #528: 변환대 카드 (시작하면 반짝)
  final _card = GlobalKey<BenchPulseState>();

  /// 묶음 101 #528: 이유 · 바로 끝난 결과는 누른 칸 근처에
  void _snack(BuildContext cell, String text) => showNearNotice(cell, text);

  /// 돌아가는 중일 때 흐린 버튼의 이유
  String? _busyLine() {
    final job = c.convertJob;
    if (job == null || c.convertReady) return null;
    // 묶음 100 #526: 남은 시간은 위 진행 카드에 — 흐린 버튼을 누르면 이 한 줄만
    return '변환대가 돌아가는 중이에요';
  }

  /// [cell] 은 누른 칸 — 묶음 101 #528: 시작 알림은 위가 아니라 칸에서 변환대로 재료가 날아가고 카드가 반짝
  Future<void> _start(BuildContext cell, ConvertPlan p) async {
    final ok = await c.startConvert(p);
    if (!cell.mounted) return;
    if (!ok) {
      _snack(cell, '재료나 금화가 모자라요.');
    } else if (p.minutes == 0) {
      _snack(cell, '분해했어요. ${_outLabel(p)}');
    } else {
      final from = p.give.keys.isEmpty ? null : p.give.keys.first;
      await benchStarted(cell,
          card: _card,
          stage: BenchStage.artOf(context),
          icon: from == null
              ? const GameIcon('mana_stone', size: 40, fallback: Icons.diamond_rounded)
              : MaterialIcon(from, size: 40));
    }
  }

  static String _outLabel(ConvertPlan p) => [
        for (final e in p.get.entries) '${Materials.info(e.key).name} ${e.value}',
        if (p.getManaStones > 0) '마석 ${p.getManaStones}',
      ].join(' · ');

  List<CraftNeed> _needs(ConvertPlan p) => [
        for (final e in p.give.entries)
          CraftNeed(MaterialIcon(e.key, size: 18), c.player.materialCount(e.key), e.value),
        if (p.giveManaStones > 0)
          CraftNeed(const GameIcon('mana_stone', size: 18, fallback: Icons.diamond_rounded), c.player.manaStones,
              p.giveManaStones),
      ];

  /// 변환대가 비어 있어야 하는 칸 (분해는 바로라 늘 됨)
  Widget _cell(BuildContext context, ConvertPlan p,
      {required Key key, required Widget icon, required String name, required String button, int? have}) {
    final busy = _busyLine();
    final ok = busy == null && c.convertJob == null && c.canConvert(p);
    return CraftCell(
      key: key,
      icon: icon,
      name: name,
      have: have,
      needs: _needs(p),
      gold: p.gold,
      time: '${p.minutes}분',
      button: button,
      ready: ok,
      onTapAt: (cell) => _start(cell, p),
      onDisabledTapAt: busy == null ? null : (cell) => _snack(cell, busy),
    );
  }

  @override
  Widget build(BuildContext context) {
    final owned = c.player.materials;
    final commons = [
      for (final m in ConvertRules.commons)
        if ((owned[m] ?? 0) > 0) m,
    ];
    final rares = [
      for (final m in ConvertRules.rares)
        if ((owned[m] ?? 0) > 0) m,
    ];
    // 상위 변환은 몬스터 재료 그대로 (교환에서 빠진 광석도 상위 변환은 됨)
    final ups = [
      for (final m in ConvertRules.upgradeMap.keys)
        if ((owned[m] ?? 0) > 0) m,
    ];
    final busy = _busyLine();
    List<Widget> readyFirst(List<(bool, Widget)> cells) => [
          for (final x in cells)
            if (x.$1) x.$2,
          for (final x in cells)
            if (!x.$1) x.$2,
        ];
    bool free() => busy == null && c.convertJob == null;
    final (note, cells, empty) = switch (_tab) {
      0 => (
          '같은 재료 ${ConvertRules.upgradeCount}개 → 그 몬스터의 귀한 재료 1개',
          readyFirst([
            for (final m in ups)
              if (ConvertRules.upgrade(m) case final p?)
                (
                  free() && c.canConvert(p),
                  _cell(context, p,
                      key: Key('convUp_${m.name}'),
                      icon: MaterialIcon(p.get.keys.first, size: 44),
                      name: Materials.info(p.get.keys.first).name,
                      have: c.player.materialCount(p.get.keys.first),
                      button: '변환'),
                ),
          ]),
          '몬스터 재료를 모으면 여기에 보여요.'
        ),
      1 => (
          '남는 재료 ${ConvertRules.exchangeCount}개 → 고른 재료 1개 (일반은 일반끼리, 귀한 것은 귀한 것끼리)',
          readyFirst([
            for (final m in [...commons, ...rares])
              if ((owned[m] ?? 0) >= ConvertRules.exchangeCount)
                (
                  free(),
                  CraftCell(
                    key: Key('convEx_${m.name}'),
                    icon: MaterialIcon(m, size: 44),
                    name: Materials.info(m).name,
                    have: owned[m],
                    needs: [CraftNeed(MaterialIcon(m, size: 18), owned[m] ?? 0, ConvertRules.exchangeCount)],
                    gold: ConvertRules.isRare(m) ? ConvertRules.exchangeGoldRare : ConvertRules.exchangeGoldCommon,
                    time:
                        '${ConvertRules.isRare(m) ? ConvertRules.exchangeMinutesRare : ConvertRules.exchangeMinutesCommon}분',
                    button: '교환',
                    ready: free(),
                    onTapAt: (cell) => _pickExchange(cell, m),
                    onDisabledTapAt: busy == null ? null : (cell) => _snack(cell, busy),
                  ),
                ),
          ]),
          '같은 재료가 2개 이상 있으면 바꿀 수 있어요.'
        ),
      2 => (
          '마석 ${ConvertRules.refineManaStones} + 그 속성 코어 1 → 속성 마석 1. 속성 마석은 공방에서 공격 속성 물약을 만들 때 써요.',
          readyFirst([
            for (final e in Element.values)
              (
                free() && c.canConvert(ConvertRules.refine(e)),
                _cell(context, ConvertRules.refine(e),
                    key: Key('refine_${e.name}'),
                    icon: MaterialIcon(Materials.elementStone(e), size: 44),
                    name: Materials.info(Materials.elementStone(e)).name,
                    have: c.player.materialCount(Materials.elementStone(e)),
                    button: '정제'),
              ),
          ]),
          ''
        ),
      _ => (
          // 묶음 97 #491: 만든 물약만 분해 (재료 분해는 뺌)
          '쓰지 않는 물약 → 약초 (좋음 · 최상은 마석도) · 금화 없이 바로',
          [
            for (final e in c.alchemy.potions.entries)
              if (e.value > 0)
                CraftCell(
                  key: Key('decompose_${e.key}'),
                  icon: PotionIcon(
                      potion: AlchemyRules.parseKey(e.key)?.id, suspicious: e.key.startsWith('?:'), size: 44),
                  name: c.potionName(e.key),
                  have: e.value,
                  extra: '→ ${_outLabel(ConvertRules.decomposePotion(e.key))}',
                  button: '분해',
                  ready: true,
                  onTapAt: (cell) => _confirmDecompose(cell, ConvertRules.decomposePotion(e.key), c.potionName(e.key)),
                ),
          ],
          '공방에서 만든 물약이 있으면 여기에 보여요.'
        ),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BenchPulse(key: _card, child: _JobCard(controller: c)),
        const SizedBox(height: 10),
        // 탭 4개
        Row(key: const Key('convTabs'), children: [
          for (var i = 0; i < ConvertPanel.tabs.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: GestureDetector(
                key: Key('convTab_$i'),
                onTap: () => setState(() => _tab = ConvertPanel.lastTab = i),
                child: Container(
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _tab == i ? AppColors.gold : const Color(0xE61A1D44),
                    borderRadius: BorderRadius.circular(19),
                    border: Border.all(color: AppColors.gold.withValues(alpha: 0.7)),
                  ),
                  child: Text(ConvertPanel.tabs[i],
                      maxLines: 1,
                      style: TextStyle(
                          color: _tab == i ? const Color(0xFF2A1D05) : AppColors.text,
                          fontSize: 13,
                          fontWeight: FontWeight.w800)),
                ),
              ),
            ),
          ],
        ]),
        const SizedBox(height: 8),
        KText(note, key: const Key('convNote'), style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
        const SizedBox(height: 8),
        if (cells.isEmpty && empty.isNotEmpty) _Hint(empty) else CraftGrid(key: Key('convGrid_$_tab'), cells: cells),
        const SizedBox(height: 12),
        const _Locked(
          title: '연금술사 우대',
          lines: ['상위 변환에 재료가 덜 들어요 · 가끔 하나 더 나와요 · 변환 시간이 짧아요'],
        ),
      ],
    );
  }

  Future<void> _confirmDecompose(BuildContext context, ConvertPlan p, String name) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => GameAlert(
        title: Text('${josa(name, '을/를')} 분해할까요?'),
        content: KText('돌려받는 것: ${_outLabel(p)}\n분해한 것은 되돌릴 수 없어요.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('그만두기')),
          TextButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('분해하기')),
        ],
      ),
    );
    if (ok == true && context.mounted) await _start(context, p);
  }

  Future<void> _pickExchange(BuildContext context, MaterialId from) async {
    final rare = ConvertRules.isRare(from);
    final targets = [
      for (final m in rare ? ConvertRules.rares : ConvertRules.commons)
        if (m != from) m,
    ];
    await showGameSheet<void>(
      context: context,
      scroll: false,
      builder: (sheet) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * 0.75),
          child: ListView(
            key: const Key('convExchangeSheet'),
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            children: [
              Text('${Materials.info(from).name} ${ConvertRules.exchangeCount}개를 무엇으로?', style: AppText.title(19)),
              const SizedBox(height: 10),
              // 묶음 97 #491: 「무엇으로?」도 3열 격자
              CraftGrid(cells: [
                for (final to in targets)
                  if (ConvertRules.exchange(from, to) case final p?)
                    // 묶음 98 #506: 버튼 없이 칸을 누르면 고름 (금화가 모자라면 흐리게 · 알림)
                    PickCell(
                      key: Key('convPick_${to.name}'),
                      icon: MaterialIcon(to, size: 44),
                      name: Materials.info(to).name,
                      have: c.player.materialCount(to),
                      gold: p.gold,
                      time: '${p.minutes}분',
                      ready: c.canConvert(p),
                      onDisabledTapAt: (pick) => showNearNotice(
                          pick, c.player.gold < p.gold ? '금화가 모자라요' : _busyLine() ?? '지금은 바꿀 수 없어요'),
                      onTap: () async {
                        Navigator.of(sheet).pop();
                        await _start(context, p);
                      },
                    ),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}

/// 묶음 97 #491: 변환대 상태 — 얇은 한 줄 (아이콘 · 무엇 · 막대 · 남은 시간 / 다 되면 「꺼내기」 / 비면 안내)
class _JobCard extends StatelessWidget {
  const _JobCard({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final job = c.convertJob;
    final ready = c.convertReady;
    final what = job == null
        ? ''
        : [
            for (final e in job.get.entries)
              if (Materials.byName(e.key) case final m?) '${Materials.info(m).name} ${e.value}',
          ].join(' · ');
    return Container(
      key: const Key('convertTable'),
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
      decoration: BoxDecoration(
        color: const Color(0xE61A1636),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ready ? AppColors.goldBright : AppColors.gold.withValues(alpha: 0.6), width: 1.3),
      ),
      child: Row(children: [
        const GameIcon('convert_table', size: 32, fallback: Icons.science_rounded),
        const SizedBox(width: 8),
        if (job == null)
          const Expanded(
            child: Text('변환대가 비어 있어요',
                key: Key('convertEmpty'), style: TextStyle(color: AppColors.textMuted, fontSize: 13.5)),
          )
        else ...[
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(what,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.text, fontSize: 13.5, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              GlowBar(
                ratio: () {
                  final total = job.readyAt.difference(job.startedAt).inSeconds;
                  final done = c.now.difference(job.startedAt).inSeconds;
                  return total <= 0 ? 1.0 : (done / total).clamp(0.0, 1.0);
                }(),
                colors: BarColors.exp,
                height: 6,
              ),
            ]),
          ),
          const SizedBox(width: 8),
          if (ready)
            SizedBox(
              width: 92,
              child: GoldButton(
                key: const Key('collectConvert'),
                label: '꺼내기',
                height: 40,
                onPressed: () async {
                  final j = await c.collectConvert();
                  if (j == null || !context.mounted) return;
                  showTopNotice(context, '변환한 재료를 가방에 넣었어요.');
                },
              ),
            )
          else
            Text('${(job.readyAt.difference(c.now).inSeconds + 59) ~/ 60}분',
                key: const Key('convertLeft'),
                style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5, fontWeight: FontWeight.w700)),
        ],
      ]),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: KText(text, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
      );
}

/// 직업 각성 뒤에 열리는 것 (11-11 #74): 자물쇠와 함께 흐리게
class _Locked extends StatelessWidget {
  const _Locked({required this.title, required this.lines});

  final String title;
  final List<String> lines;

  @override
  Widget build(BuildContext context) => LockedJobPanel(title: title, lines: lines);
}

/// 직업 각성 뒤에 열리는 능력 목록
class LockedJobPanel extends StatelessWidget {
  const LockedJobPanel({super.key, required this.title, required this.lines});

  final String title;
  final List<String> lines;

  /// 직업 각성(#55)이 생기기 전에는 직업 이야기를 보이지 않는다 (묶음 26 #178:
  /// 정령 이별 전에는 펫·직업이 드러나지 않음)
  static bool jobsVisible = false;

  @override
  Widget build(BuildContext context) => !jobsVisible
      ? const SizedBox.shrink()
      : Opacity(
          opacity: 0.6,
          child: OrnatePanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [
                  const Icon(Icons.lock_rounded, color: AppColors.goldBright, size: 18),
                  const SizedBox(width: 6),
                  Expanded(child: Text(title, style: AppText.title(16))),
                  const Text('직업 각성 뒤 열림', style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
                ]),
                const SizedBox(height: 4),
                for (final l in lines) KText('· $l', style: const TextStyle(color: AppColors.text, fontSize: 12)),
              ],
            ),
          ),
        );
}

/// 연금술사 직업 (11-11 #74): 레벨로 열리는 능력과 숙련도 단계. 직업 각성 전에는 잠김.
class AlchemistPanel extends StatelessWidget {
  const AlchemistPanel({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) => LockedJobPanel(
        key: const Key('alchemistLocked'),
        title: '연금술사',
        lines: [
          '숙련도: 견습 → 숙련 → 장인 → 대가 (물약을 끓이고 변환할수록 올라요)',
          for (final a in AlchemistRules.abilities) '${a.label} · Lv.${a.level} · ${a.rank.label}',
          '호문쿨루스와 함께: 끓이기·변환이 빨라지고, 속성 마석을 먹이면 속성이 생겨요',
        ],
      );
}

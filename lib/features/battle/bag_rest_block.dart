import 'dart:async';

import 'package:flutter/material.dart';

import '../../app_controller.dart';
import '../../core/format.dart';
import '../../core/rules/rules.dart';
import '../../theme/app_colors.dart';
import '../../theme/ornaments.dart';
import '../pets/pet_art.dart' show EggArt;
import '../smithy/equipment_view.dart' show EquipIcon;
import '../town/material_view.dart' show MaterialIcon;

/// 묶음 95 #479: 가방이 가득해 들어가지 못한 보통 전투 보상 — 결과 창 안 한 덩어리.
/// 「가방이 가득해 ○개가 남았어요」 + 아이콘 줄 + [모두 팔기 · 금화 ○] [버리기(한 번 더)].
/// 고르지 않고 닫으면 부르는 쪽이 팔기로 마무리한다
class BagRestBlock extends StatefulWidget {
  const BagRestBlock({
    super.key,
    required this.rest,
    required this.onSell,
    required this.onDiscard,
  });

  final BagRest rest;
  final Future<int> Function() onSell;
  final Future<void> Function() onDiscard;

  static const String discardArm = '정말 버릴까요? 한 번 더';

  /// 다시 누르기까지 기다려 주는 시간
  static const Duration armFor = Duration(seconds: 3);

  @override
  State<BagRestBlock> createState() => _BagRestBlockState();
}

class _BagRestBlockState extends State<BagRestBlock> {
  bool _armed = false;
  bool _busy = false;
  String? _done;
  Timer? _disarm;

  @override
  void dispose() {
    _disarm?.cancel();
    super.dispose();
  }

  Future<void> _sell() async {
    if (_busy || _done != null) return;
    setState(() => _busy = true);
    final g = await widget.onSell();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _done = '팔았어요 · 금화 ${comma(g)}';
    });
  }

  Future<void> _discard() async {
    if (_busy || _done != null) return;
    if (!_armed) {
      setState(() => _armed = true);
      _disarm?.cancel();
      _disarm = Timer(BagRestBlock.armFor, () {
        if (mounted) setState(() => _armed = false);
      });
      return;
    }
    _disarm?.cancel();
    setState(() => _busy = true);
    await widget.onDiscard();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _done = '버렸어요';
    });
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.rest;
    if (_done != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.backpack_rounded, size: 18, color: AppColors.textMuted),
          const SizedBox(width: 6),
          Text(_done!,
              key: const Key('bagRestDone'),
              style: const TextStyle(color: AppColors.textMuted, fontSize: 13, fontWeight: FontWeight.w700)),
        ]),
      );
    }
    final icons = <Widget>[
      for (final e in r.mats.entries) _matChip(e.key, e.value),
      for (final it in r.equips) EquipIcon(base: it.base, grade: it.grade, size: 36),
    ];
    return Container(
      key: const Key('bagRest'),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: const Color(0xCC14102A),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.55), width: 1.2),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          const Icon(Icons.backpack_rounded, size: 20, color: AppColors.goldBright),
          const SizedBox(width: 6),
          Expanded(
            child: KText('가방이 가득해 ${r.count}개가 남았어요',
                key: const Key('bagRestTitle'),
                style: const TextStyle(color: AppColors.text, fontSize: 14, fontWeight: FontWeight.w800)),
          ),
        ]),
        if (icons.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: icons),
        ],
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            flex: 3,
            child: GoldButton(
              key: const Key('bagRestSell'),
              label: '모두 팔기 · 금화 ${comma(r.gold)}',
              height: 44,
              onPressed: _busy ? null : _sell,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: GestureDetector(
              key: const Key('bagRestDiscard'),
              behavior: HitTestBehavior.opaque,
              onTap: _busy ? null : _discard,
              child: Container(
                constraints: const BoxConstraints(minHeight: 44),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  color: _armed ? const Color(0x33C0473C) : null,
                  border: Border.all(
                      color: _armed ? const Color(0xFFE0574F) : AppColors.gold.withValues(alpha: 0.6),
                      width: _armed ? 2 : 1.2),
                ),
                child: Text(_armed ? BagRestBlock.discardArm : '버리기',
                    key: const Key('bagRestDiscardLabel'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: _armed ? const Color(0xFFFF8A80) : AppColors.text,
                        fontSize: _armed ? 12 : 14,
                        fontWeight: FontWeight.w800)),
              ),
            ),
          ),
        ]),
      ]),
    );
  }

  Widget _matChip(String key, int n) {
    final m = Materials.byName(key);
    final egg = EggGrade.ofKey(key);
    final Widget icon = m != null
        ? MaterialIcon(m, size: 30)
        : egg != null
            ? EggArt(grade: egg, size: 30)
            : const Icon(Icons.inventory_2_rounded, size: 26, color: AppColors.textMuted);
    return Container(
      padding: const EdgeInsets.fromLTRB(3, 3, 6, 3),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1D48),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        icon,
        const SizedBox(width: 3),
        Text('×$n', style: const TextStyle(color: AppColors.text, fontSize: 12.5, fontWeight: FontWeight.w800)),
      ]),
    );
  }
}

/// 보통 전투 결과 창에 붙이는 덩어리 (컨트롤러의 넘친 것). 창이 닫힐 때 고르지 않았으면 팔기 + 위 알림
class BattleRestBlock extends StatefulWidget {
  const BattleRestBlock({super.key, required this.controller});

  final AppController controller;

  @override
  State<BattleRestBlock> createState() => _BattleRestBlockState();
}

class _BattleRestBlockState extends State<BattleRestBlock> {
  late final BagRest? _rest = widget.controller.battleRest;

  @override
  void dispose() {
    // 고르지 않고 닫음 → 팔기 (위 알림은 홈에서)
    if (widget.controller.battleRest != null) unawaited(widget.controller.settleBattleRest());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = _rest;
    if (r == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: BagRestBlock(
        rest: r,
        onSell: widget.controller.sellBattleRest,
        onDiscard: widget.controller.discardBattleRest,
      ),
    );
  }
}

/// 결과 창이 따로 없는 보통 싸움 (하이랜드 돌 병사): 넘친 것이 있으면 작은 창으로
Future<void> showBattleRestDialog(BuildContext context, AppController c) async {
  if (c.battleRest == null) return;
  await showDialog<void>(
    context: context,
    builder: (d) => GameAlert(
      key: const Key('bagRestDialog'),
      title: Text('가방이 가득해요', style: AppText.title(18)),
      content: BattleRestBlock(controller: c),
      actions: [
        TextButton(key: const Key('bagRestClose'), onPressed: () => Navigator.pop(d), child: const Text('닫기')),
      ],
    ),
  );
}

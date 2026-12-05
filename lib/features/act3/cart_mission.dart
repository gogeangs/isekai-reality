import 'package:flutter/material.dart' hide Element;

import '../../app_controller.dart';
import '../../core/format.dart';
import '../../core/rules/rules.dart';
import '../../theme/app_colors.dart';
import '../../theme/game_sheet.dart';
import '../../theme/ornaments.dart';
import '../../theme/top_notice.dart';
import '../smithy/equipment_view.dart';
import '../town/material_view.dart';
import 'act3_screen.dart' show Act3BattleScreen, AllyFace;

/// 묶음 99 #518: 지역 화면 아래 마차 칸 — 쉬는 중이면 「마차 임무 ○ / 2」, 나가 있으면 남은 시간 · 「⚡ 바로」,
/// 돌아왔으면 금테 「돌아왔어요」. 누르면 보내기 · 상태 · 결과 창
class CartChip extends StatelessWidget {
  const CartChip({super.key, required this.controller, this.onChanged});

  final AppController controller;
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final away = c.cartAway;
    final ready = c.cartReady;
    final left = away && !ready ? c.cartReadyAt!.difference(c.now) : Duration.zero;
    final used = c.cartRunsToday >= Act3Rules.cartPerDay;
    final label = ready
        ? '돌아왔어요'
        : away
            ? '${left.inMinutes + 1}분 뒤'
            : used
                ? '내일 또'
                : '마차 임무';
    return Opacity(
      opacity: !away && used ? 0.5 : 1,
      child: GestureDetector(
        key: const Key('cartChip'),
        behavior: HitTestBehavior.opaque,
        onTap: () async {
          await openCart(context, c);
          onChanged?.call();
        },
        child: Container(
          width: 70,
          padding: const EdgeInsets.symmetric(vertical: 4),
          decoration: BoxDecoration(
            color: ready ? const Color(0x55E8C77A) : const Color(0x331A1424),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: ready || !used ? AppColors.gold : const Color(0xFF47507E), width: ready ? 1.6 : 1),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const GameIcon('carriage', size: 30, fallback: Icons.airport_shuttle_rounded),
            Text(label,
                maxLines: 1,
                style: TextStyle(
                    color: ready ? AppColors.goldBright : AppColors.text, fontSize: 10.5, fontWeight: FontWeight.w700)),
            Text(away ? (c.cartKind == 'explore' ? '탐색' : '호위') : '${c.cartRunsToday} / ${Act3Rules.cartPerDay}',
                style: const TextStyle(color: AppColors.textMuted, fontSize: 10)),
          ]),
        ),
      ),
    );
  }
}

/// 마차 칸을 눌렀을 때: 돌아왔으면 결과 · 나가 있으면 상태 · 아니면 보내기
Future<void> openCart(BuildContext context, AppController c) async {
  if (c.cartReady) {
    final r = await c.collectCart();
    if (r != null && context.mounted) await showCartResult(context, c, r);
    return;
  }
  if (c.cartAway) return showCartAway(context, c);
  if (c.cartRunsToday >= Act3Rules.cartPerDay) {
    showTopNotice(context, '오늘 마차는 다 썼어요 · 내일 또');
    return;
  }
  return showCartSend(context, c);
}

/// 보내기 창: 탐색 · 호위 고르기 + 동료 고르기
Future<void> showCartSend(BuildContext context, AppController c) => showGameSheet<void>(
      context: context,
      builder: (sheet) => _CartSend(controller: c),
    );

class _CartSend extends StatefulWidget {
  const _CartSend({required this.controller});

  final AppController controller;

  @override
  State<_CartSend> createState() => _CartSendState();
}

class _CartSendState extends State<_CartSend> {
  String _kind = 'explore';
  final List<String> _allies = [];

  AppController get c => widget.controller;
  int get _max => _kind == 'explore' ? 1 : 2;

  Widget _kindCard(String kind, String title, String line, Duration time) {
    final on = _kind == kind;
    return Expanded(
      child: GestureDetector(
        key: Key('cartKind_$kind'),
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() {
          _kind = kind;
          while (_allies.length > _max) {
            _allies.removeLast();
          }
        }),
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
          decoration: BoxDecoration(
            color: on ? const Color(0x33E9C46A) : const Color(0xE61C2140),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: on ? AppColors.goldBright : const Color(0xFF3E4475), width: on ? 2 : 1),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: AppText.title(16)),
            const SizedBox(height: 3),
            KText(line, style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5, height: 1.3)),
            const SizedBox(height: 6),
            Row(children: [
              const Icon(Icons.schedule_rounded, size: 13, color: AppColors.textMuted),
              const SizedBox(width: 3),
              Text('${time.inMinutes}분', style: const TextStyle(color: AppColors.text, fontSize: 11.5)),
            ]),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final allies = c.partyAllies;
    final block = c.cartBlock(_kind, _allies);
    return Padding(
      key: const Key('cartSend'),
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const GameIcon('carriage', size: 36, fallback: Icons.airport_shuttle_rounded),
          const SizedBox(width: 8),
          Expanded(child: Text('마차 임무', style: AppText.title(19))),
          Text('오늘 ${c.cartRunsToday} / ${Act3Rules.cartPerDay}',
              style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          _kindCard('explore', '탐색', '동료 한 명이 주변을 살펴요. 길의 단서 · 이 지역 재료를 찾아와요.', Act3Rules.cartExplore),
          const SizedBox(width: 8),
          _kindCard('escort', '호위', '상단 수레를 지켜요. 금화 · 장비를 받아 와요. 가끔 돌아와서 싸움이 붙어요.',
              Act3Rules.cartEscort),
        ]),
        const SizedBox(height: 12),
        Text(_kind == 'explore' ? '보낼 동료 · 한 명' : '보낼 동료 · 한두 명', style: AppText.title(14)),
        const SizedBox(height: 6),
        if (allies.isEmpty)
          const KText('함께 다니는 동료가 없어요. 주점에서 동료를 모아요.',
              style: TextStyle(color: AppColors.textMuted, fontSize: 12.5))
        else
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final a in allies)
              GestureDetector(
                key: Key('cartAlly_${a.id}'),
                onTap: () => setState(() {
                  if (_allies.contains(a.id)) {
                    _allies.remove(a.id);
                  } else {
                    if (_allies.length >= _max) _allies.removeAt(0);
                    _allies.add(a.id);
                  }
                }),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(4, 4, 10, 4),
                  decoration: BoxDecoration(
                    color: _allies.contains(a.id) ? const Color(0x55E8C77A) : const Color(0xCC1A1424),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                        color: _allies.contains(a.id) ? AppColors.goldBright : const Color(0xFF47507E),
                        width: _allies.contains(a.id) ? 1.6 : 1),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    AllyFace(look: c.allyLook(a), size: 34),
                    const SizedBox(width: 6),
                    Text(a.name, style: const TextStyle(color: AppColors.text, fontSize: 13, fontWeight: FontWeight.w700)),
                    Text(' Lv.${a.level}', style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
                  ]),
                ),
              ),
          ]),
        const SizedBox(height: 6),
        const KText('보낸 동료는 돌아올 때까지 이 지역 싸움에 데려갈 수 없어요.',
            style: TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
        const SizedBox(height: 12),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          const GameIcon('gold', size: 16, fallback: Icons.monetization_on_rounded),
          const SizedBox(width: 4),
          Text(comma(c.cartGold), style: const TextStyle(color: AppColors.goldBright, fontSize: 14, fontWeight: FontWeight.w800)),
        ]),
        const SizedBox(height: 6),
        GestureDetector(
          onTap: block == null ? null : () => showTopNotice(context, block),
          child: AbsorbPointer(
            absorbing: block != null,
            child: GoldButton(
              key: const Key('cartGo'),
              label: _kind == 'explore' ? '탐색 보내기' : '호위 보내기',
              height: 46,
              onPressed: block != null
                  ? null
                  : () async {
                      final ok = await c.sendCart(_kind, List.of(_allies));
                      if (!context.mounted) return;
                      Navigator.of(context).pop();
                      if (ok) showTopNotice(context, '마차가 떠났어요', icon: Icons.airport_shuttle_rounded);
                    },
            ),
          ),
        ),
      ]),
    );
  }
}

/// 나가 있는 동안: 남은 시간 · 보낸 동료 · 「⚡ 바로」
Future<void> showCartAway(BuildContext context, AppController c) => showGameSheet<void>(
      context: context,
      builder: (sheet) {
        final left = c.cartReadyAt!.difference(c.now);
        final cost = c.cartRushCost;
        final names = [for (final a in c.partyAllies) if (c.cartAllies.contains(a.id)) a.name];
        return Padding(
          key: const Key('cartAway'),
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              const GameIcon('carriage', size: 36, fallback: Icons.airport_shuttle_rounded),
              const SizedBox(width: 8),
              Expanded(child: Text(c.cartKind == 'explore' ? '탐색 나가는 중' : '호위 나가는 중', style: AppText.title(18))),
            ]),
            const SizedBox(height: 8),
            Text('${left.inMinutes + 1}분 뒤 돌아와요', style: const TextStyle(color: AppColors.goldBright, fontSize: 14)),
            if (names.isNotEmpty) ...[
              const SizedBox(height: 4),
              KText('${names.join(' · ')} 함께 갔어요 · 그 사이 싸움에 못 데려가요',
                  style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
            ],
            const SizedBox(height: 14),
            GoldButton(
              key: const Key('cartRush'),
              label: '바로 돌아오게 하기',
              height: 44,
              onPressed: c.player.manaStones < cost
                  ? null
                  : () async {
                      final ok = await c.rushCart();
                      if (!context.mounted) return;
                      Navigator.of(context).pop();
                      if (ok) showTopNotice(context, '마차가 돌아왔어요', icon: Icons.airport_shuttle_rounded);
                    },
            ),
            const SizedBox(height: 4),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const GameIcon('mana_stone', size: 14),
              const SizedBox(width: 3),
              Text('$cost', style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
            ]),
          ]),
        );
      },
    );

/// 돌아온 결과: 찾은 것 · 받은 것 · (호위) 싸움 붙음
Future<void> showCartResult(BuildContext context, AppController c, CartResult r) => showGameSheet<void>(
      context: context,
      builder: (sheet) => Padding(
        key: const Key('cartResult'),
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const GameIcon('carriage', size: 36, fallback: Icons.airport_shuttle_rounded),
            const SizedBox(width: 8),
            Expanded(child: Text(r.kind == 'explore' ? '탐색에서 돌아왔어요' : '호위에서 돌아왔어요', style: AppText.title(18))),
          ]),
          const SizedBox(height: 10),
          for (final l in r.lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: KText(l,
                  style: const TextStyle(color: AppColors.goldBright, fontSize: 13.5, fontWeight: FontWeight.w700)),
            ),
          if (r.gold > 0 || r.mats.isNotEmpty || r.gear != null)
            Wrap(spacing: 10, runSpacing: 8, children: [
              if (r.gold > 0)
                Row(mainAxisSize: MainAxisSize.min, children: [
                  const GameIcon('gold', size: 22, fallback: Icons.monetization_on_rounded),
                  const SizedBox(width: 4),
                  Text(comma(r.gold), style: const TextStyle(color: AppColors.text, fontSize: 13.5)),
                ]),
              for (final e in r.mats.entries)
                Row(mainAxisSize: MainAxisSize.min, children: [
                  MaterialIcon(e.key, size: 26),
                  const SizedBox(width: 4),
                  Text('${Materials.info(e.key).name} ${e.value}',
                      style: const TextStyle(color: AppColors.text, fontSize: 13)),
                ]),
              if (r.gear != null)
                Row(mainAxisSize: MainAxisSize.min, children: [
                  EquipIcon(base: r.gear!.base, grade: r.gear!.grade, size: 30),
                  const SizedBox(width: 4),
                  Text(EquipmentRules.info(r.gear!.base).name, style: const TextStyle(color: AppColors.text, fontSize: 13)),
                ]),
            ]),
          const SizedBox(height: 6),
          const Text('「또는 걸어서」 길이 조금 가까워졌어요',
              style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
          const SizedBox(height: 14),
          if (r.ambush && c.cartAmbushPlace != null) ...[
            const KText('돌아오는 길에 수레를 노리는 몬스터가 붙었어요!',
                style: TextStyle(color: Color(0xFFFF9C8A), fontSize: 13.5, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            GoldButton(
              key: const Key('cartFight'),
              label: '수레 지키기 · 싸우기',
              height: 46,
              onPressed: () {
                final nav = Navigator.of(context)..pop();
                nav.push(MaterialPageRoute<void>(
                    builder: (_) => Act3BattleScreen(controller: c, placeId: c.cartAmbushPlace)));
              },
            ),
            TextButton(
              onPressed: () {
                c.dropCartAmbush();
                Navigator.of(context).pop();
              },
              child: const Text('그냥 보내기', style: TextStyle(color: AppColors.textMuted)),
            ),
          ] else
            GoldButton(label: '좋아요', height: 44, onPressed: () => Navigator.of(context).pop()),
        ]),
      ),
    );

import 'package:flutter/material.dart';

import '../../app_controller.dart';
import '../../core/format.dart';
import '../../core/rules/pet_rules.dart';
import '../../core/rules/materials.dart';
import '../../theme/top_notice.dart';
import '../../theme/app_colors.dart';
import '../../theme/ornaments.dart';
import '../town/material_view.dart';
import 'pet_art.dart';

/// 묶음 91 #455: 마레가 물가에서 주워 온 것 — 「가방에 넣기」(가득하면 「우편함에 맡기기」) · 「팔기 · 금화 ○」.
/// 창을 닫거나 넘기면 가방에 넣기와 같다 (잃지 않음)
Future<void> showMareFindDialog(BuildContext context, AppController c) async {
  final x = c.mareFind;
  if (x == null) return;
  final item = Materials.info(x.material).name;
  final sold = await showDialog<bool>(
    context: context,
    builder: (d) => GameAlert(
      key: const Key('mareFind'),
      title: Row(children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFF1B2A4C),
            border: Border.all(color: AppColors.gold, width: 1.4),
          ),
          clipBehavior: Clip.antiAlias,
          child: x.pet != null
              ? PetArt.of(x.pet!, size: 50)
              : const PetArt(species: PetSpecies.leviathan, size: 50),
        ),
        const SizedBox(width: 10),
        Expanded(child: KText(x.name, style: AppText.title(18))),
      ]),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        MaterialIcon(x.material, size: 56),
        const SizedBox(height: 8),
        KText('물가에서 $item ${x.count}개를 주워 왔어요',
            key: const Key('mareFindText'),
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.text, fontSize: 15, fontWeight: FontWeight.w600)),
        if (!x.fits) ...[
          const SizedBox(height: 6),
          const KText('가방이 가득해서 넣으면 우편함에 맡겨 둬요',
              key: Key('mareFindFull'),
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
        ],
      ]),
      actions: [
        TextButton(
          key: const Key('mareKeep'),
          onPressed: () => Navigator.of(d).pop(false),
          child: Text(x.fits ? '가방에 넣기' : '우편함에 맡기기'),
        ),
        TextButton(
          key: const Key('mareSell'),
          onPressed: () => Navigator.of(d).pop(true),
          child: Text('팔기 · 금화 ${comma(x.gold)}'),
        ),
      ],
    ),
  );
  if (sold == true) {
    final g = await c.sellMareFind();
    if (context.mounted && g > 0) showTopNotice(context, '${josa(item, '을/를')} 팔아 금화 ${comma(g)}을 받았어요', icon: Icons.monetization_on_rounded);
  } else {
    // 닫거나 넘겨도 가방에 넣기와 같게 (가득하면 우편함)
    await c.keepMareFind();
  }
}

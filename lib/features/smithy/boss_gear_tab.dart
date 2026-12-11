import 'package:flutter/material.dart' hide Element;

import '../../app_controller.dart';
import '../../core/rules/rules.dart';
import '../../theme/app_colors.dart';
import '../../theme/ornaments.dart';
import 'equipment_view.dart';
import 'equip_now_button.dart';

/// #593 보스 장비 탭은 「제작」 화면과 「보스 세트」 화면(smithy_screen.dart)으로 옮겼다.
/// 여기에는 보스 장비 결과 창만 남는다.

/// 왕의 장비 · 보스 장비 만든 결과 창 (캡처에서도 씀)
Future<void> showBossMade(BuildContext context, AppController controller, EquipBase base, BossCraftResult r) async {
  await showDialog<void>(
    context: context,
    builder: (d) => GameAlert(
      title: KText(r.ok ? '${EquipmentRules.gradeLabel(r.item!.grade)} 등급!' : '만들지 못했어요',
          textAlign: TextAlign.center,
          style: AppText.title(19, color: r.ok ? equipGradeColor(r.item!.grade) : AppColors.text)),
      content: r.ok
          ? Column(mainAxisSize: MainAxisSize.min, children: [
              EquipIcon(base: base, grade: r.item!.grade, size: 88),
              const SizedBox(height: 8),
              EquipName(r.item!, size: 17),
              const SizedBox(height: 4),
              ItemStats(r.item!, fontSize: 14),
            ])
          : KText(r.line ?? '', style: const TextStyle(color: AppColors.text)),
      actions: [
        if (r.ok) EquipNowButton(key: const Key('bossEquipNow'), controller: controller, item: r.item!),
        TextButton(onPressed: () => Navigator.of(d).pop(), child: const Text('확인')),
      ],
    ),
  );
}

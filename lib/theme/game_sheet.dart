import 'package:flutter/material.dart';

import 'app_colors.dart';

/// 묶음 98 #497: 아래에서 올라오는 창 — 내용이 길어도 나갈 수 있게
/// 최대 높이 화면의 약 85% (위에 화면이 보이고 빈 곳을 누르면 닫힘) · 맨 위 끌어 내리기 손잡이 ·
/// 오른쪽 위 ✕ (누르는 범위 44) · SafeArea 안 · 안은 스크롤 · [bottom] 큰 버튼은 맨 아래 고정
const double gameSheetMaxRatio = 0.85;

Future<T?> showGameSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  Color backgroundColor = AppColors.night,

  /// 내용을 스크롤로 감쌀지 (내용이 스스로 ListView · Expanded 를 쓰면 false)
  bool scroll = true,

  /// 맨 아래 고정 (큰 버튼)
  WidgetBuilder? bottom,
  bool isDismissible = true,
  bool enableDrag = true,
  bool closeButton = true,
  RouteSettings? routeSettings,
}) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      isDismissible: isDismissible,
      enableDrag: enableDrag,
      backgroundColor: backgroundColor,
      routeSettings: routeSettings,
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * gameSheetMaxRatio),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (sheet) => GameSheetFrame(
        scroll: scroll,
        closeButton: closeButton,
        bottom: bottom == null ? null : Builder(builder: bottom),
        child: Builder(builder: builder),
      ),
    );

/// 창 틀: 손잡이 · ✕ · (스크롤) 내용 · 아래 고정
class GameSheetFrame extends StatelessWidget {
  const GameSheetFrame({super.key, required this.child, this.scroll = true, this.bottom, this.closeButton = true});

  final Widget child;
  final bool scroll;
  final Widget? bottom;
  final bool closeButton;

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: inset),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // 손잡이 + ✕ (내용 위 한 줄)
        SizedBox(
          height: 30,
          child: Stack(children: [
            Align(
              alignment: const Alignment(0, -0.2),
              child: Container(
                key: const Key('sheetHandle'),
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: const Color(0x66FFFFFF), borderRadius: BorderRadius.circular(2)),
              ),
            ),
            if (closeButton)
              Positioned(
                right: 2,
                top: -4,
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: IconButton(
                    key: const Key('sheetClose'),
                    padding: EdgeInsets.zero,
                    tooltip: '닫기',
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.close_rounded, color: AppColors.textMuted, size: 22),
                  ),
                ),
              ),
          ]),
        ),
        Flexible(child: scroll ? SingleChildScrollView(child: child) : child),
        if (bottom != null) bottom!,
      ]),
    );
  }
}

part of '../ornaments.dart';

/// 키보드 닫기 (11-11 #73): 입력칸 포커스를 풀고 키보드를 내린다.
void hideKeyboard() {
  FocusManager.instance.primaryFocus?.unfocus();
  SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
}

/// 입력칸 바깥을 누르면 키보드를 닫는다 (11-11 #73, 앱 전체).
/// 입력칸·복사/붙여넣기 메뉴를 누를 때는 그대로 둔다.
class TapOutsideToHideKeyboard extends StatelessWidget {
  const TapOutsideToHideKeyboard({super.key, required this.child});

  final Widget child;

  static void _onDown(PointerDownEvent e) {
    final ctx = FocusManager.instance.primaryFocus?.context;
    if (ctx == null) return;
    final typing = ctx.widget is EditableText ||
        ctx.findAncestorWidgetOfExactType<EditableText>() != null;
    if (!typing) return;
    final hit = HitTestResult();
    WidgetsBinding.instance.hitTestInView(hit, e.position, e.viewId);
    for (final h in hit.path) {
      final t = h.target;
      if (t is RenderTapRegion && t.groupId == EditableText) return;
    }
    hideKeyboard();
  }

  @override
  Widget build(BuildContext context) => Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _onDown,
        child: child,
      );
}

/// 화면을 옮기거나 창이 닫힐 때마다 키보드를 닫는다 (11-11 #73)
class KeyboardCloser extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      hideKeyboard();
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      hideKeyboard();
  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      hideKeyboard();
  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      hideKeyboard();
}

/// 버튼 모양 (금색 = 주된 버튼, 어두운 = 그만두기 등)
ButtonStyle gameButtonStyle({required bool gold}) => ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(88, 44)),
      padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 18, vertical: 10)),
      shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
      textStyle: const WidgetStatePropertyAll(TextStyle(
          fontFamily: 'Title', fontWeight: FontWeight.w700, fontSize: 16)),
      backgroundColor: WidgetStateProperty.resolveWith((s) {
        final off = s.contains(WidgetState.disabled);
        if (gold) {
          return off ? const Color(0xFF4A4330) : const Color(0xFFE2B856);
        }
        return off ? const Color(0xFF1A1E3E) : const Color(0xFF232A5C);
      }),
      foregroundColor: WidgetStateProperty.resolveWith((s) {
        final off = s.contains(WidgetState.disabled);
        if (gold) return off ? const Color(0xFF8C8370) : AppColors.goldInk;
        return off ? AppColors.textMuted : AppColors.goldBright;
      }),
      side: WidgetStateProperty.resolveWith((s) {
        final off = s.contains(WidgetState.disabled);
        return BorderSide(
            color: gold
                ? (off ? const Color(0xFF6E6248) : const Color(0xFFFBE7A6))
                : AppColors.gold.withValues(alpha: off ? 0.25 : 0.6),
            width: 1.2);
      }),
      overlayColor: WidgetStatePropertyAll(
          (gold ? Colors.white : AppColors.gold).withValues(alpha: 0.12)),
    );

/// 되돌릴 수 없는 행동 (버리기·분해·팔기): 어두운 바탕 + 붉은 테두리
ButtonStyle dangerButtonStyle() => gameButtonStyle(gold: false).copyWith(
      foregroundColor: const WidgetStatePropertyAll(Color(0xFFFFB0A4)),
      side: const WidgetStatePropertyAll(
          BorderSide(color: Color(0xFFE5484D), width: 1.6)),
    );

/// 취소: 작은 글자 버튼
ButtonStyle smallButtonStyle() => const ButtonStyle(
      minimumSize: WidgetStatePropertyAll(Size(64, 36)),
      // 묶음 71: 금빛 버튼과 같은 제목 글꼴 (글꼴을 비워 두면 버튼마다 다른 글꼴로 나옴)
      textStyle: WidgetStatePropertyAll(
          TextStyle(fontFamily: 'Title', fontSize: 14, fontWeight: FontWeight.w700)),
      foregroundColor: WidgetStatePropertyAll(AppColors.textMuted),
    );

/// 금테 공용 팝업 (11-11 #72). AlertDialog 와 같은 모양으로 쓴다.
/// 마지막 버튼은 금색, 나머지는 어두운 버튼. 닫히면 키보드도 닫는다 (#73).
class GameAlert extends StatelessWidget {
  const GameAlert({
    super.key,
    this.title,
    this.content,
    this.actions,
    this.alignment,
  });

  final Widget? title;
  final Widget? content;
  final List<Widget>? actions;

  /// 창 자리. 입력 창은 아래(키보드 바로 위)에 붙인다.
  final AlignmentGeometry? alignment;

  /// 묶음 19 6-1: 확인 창 버튼 규칙. 기본 행동은 금빛(크게), 되돌릴 수 없는
  /// 행동(버리기·분해·팔기·지우기)은 붉은 테두리, 취소는 아래에 작은 글자.
  /// 버튼 글자는 언제나 한 줄.
  static const _cancelWords = {
    '그만둘래요', '그만두기', '취소', '닫기', '나중에', '아니요', '허용 안 함',
    '다시 고를래요', '계속 쉬기', '기다릴게',
  };
  static const _dangerWords = ['버리기', '분해', '팔기', '판매', '지우기', '삭제', '포기'];

  static String? labelOf(Widget w) {
    Widget? child = w;
    if (w is ButtonStyleButton) child = w.child;
    if (child is Text) return child.data ?? child.textSpan?.toPlainText();
    if (child is FittedBox) return labelOf(child.child ?? const SizedBox());
    return null;
  }

  static List<Widget> _actionColumn(List<Widget> acts) {
    final kinds = [
      for (final a in acts)
        switch (labelOf(a)) {
          final t? when _cancelWords.contains(t.trim()) => 0,
          final t? when _dangerWords.any(t.contains) => 2,
          _ => 1,
        },
    ];
    final main = [
      for (var i = 0; i < acts.length; i++)
        if (kinds[i] != 0) i,
    ];
    // 금빛은 기본 행동 중 마지막 하나 (나머지는 어두운 버튼)
    final gold = main.lastWhere((i) => kinds[i] == 1, orElse: () => -1);
    return [
      for (final i in main) ...[
        if (i != main.first) const SizedBox(height: 8),
        TextButtonTheme(
          data: TextButtonThemeData(
              style: kinds[i] == 2
                  ? dangerButtonStyle()
                  : gameButtonStyle(gold: i == gold)),
          child: _oneLine(acts[i]),
        ),
      ],
      for (var i = 0; i < acts.length; i++)
        if (kinds[i] == 0) ...[
          SizedBox(height: main.isEmpty ? 0 : 4),
          TextButtonTheme(
            data: TextButtonThemeData(style: smallButtonStyle()),
            child: Center(child: _oneLine(acts[i])),
          ),
        ],
    ];
  }

  /// 버튼 글자가 줄바꿈되지 않게
  static Widget _oneLine(Widget w) => w;

  @override
  Widget build(BuildContext context) {
    final acts = actions ?? const <Widget>[];
    return PopScope(
      onPopInvokedWithResult: (_, __) => hideKeyboard(),
      child: Dialog(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        elevation: 0,
        alignment: alignment,
        insetPadding: alignment == Alignment.bottomCenter
            ? const EdgeInsets.fromLTRB(16, 24, 16, 10)
            : const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: OrnatePanel(
            art: false,
            ornament: true,
            radius: 18,
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (title != null)
                  DefaultTextStyle.merge(
                    style: AppText.title(19),
                    textAlign: TextAlign.center,
                    child: Center(child: title!),
                  ),
                if (title != null && content != null)
                  const SizedBox(height: 12),
                if (content != null)
                  Flexible(
                    child: SingleChildScrollView(
                      physics: const ClampingScrollPhysics(),
                      child: DefaultTextStyle.merge(
                        style: const TextStyle(
                            color: AppColors.text, fontSize: 14, height: 1.4),
                        child: content!,
                      ),
                    ),
                  ),
                if (acts.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  ..._actionColumn(acts),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 묶음 65 #253: 양피지 쪽지 (board_note 800×400) — 그림 비율 2:1 그대로, 네 모서리 장식 · 위아래 찢긴 테두리가 다 보이게.
/// 글은 안쪽 테두리 안 가운데 (넘치면 작게 줄임)
class ParchmentSheet extends StatelessWidget {
  const ParchmentSheet({super.key, required this.width, required this.child, this.tint, this.fallback = const Color(0xFFF1E0B8)});

  final double width;
  final Widget child;

  /// 물들이기 (잿빛 사연은 보랏빛)
  final Color? tint;
  final Color fallback;

  static const double ratio = 2.0;

  @override
  Widget build(BuildContext context) {
    final h = width / ratio;
    return SizedBox(
      width: width,
      height: h,
      child: Stack(children: [
        Positioned.fill(
          child: Image.asset('assets/images/board_note.webp',
              fit: BoxFit.fill,
              color: tint,
              colorBlendMode: tint == null ? null : BlendMode.modulate,
              errorBuilder: (_, __, ___) => DecoratedBox(
                    decoration: BoxDecoration(color: fallback, borderRadius: BorderRadius.circular(4)),
                  )),
        ),
        // 안쪽 테두리(그림 기준 가로 60~740 · 세로 55~345) 안
        Positioned(
          left: width * 0.085,
          right: width * 0.085,
          top: h * 0.15,
          bottom: h * 0.15,
          child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: SizedBox(width: width * 0.83, child: child))),
        ),
      ]),
    );
  }
}

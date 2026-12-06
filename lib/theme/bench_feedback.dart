// 묶음 101 #528: 작업대에서 일을 시작했을 때 눈이 있는 곳에서 바로 알 수 있게
//
// - 누른 칸에서 재료 그림이 무대 그림(변환대 · 증류기 · 화로) 쪽으로 날아가고 (0.5초)
// - 진행 카드가 반짝이며 나타남 (화면 밖이면 보이는 곳까지 부드럽게 올림)
// - 흐린 버튼의 이유는 위 알림 대신 누른 칸 근처에 짧게
import 'dart:async';

import 'package:flutter/material.dart';

import 'app_colors.dart';

/// 작업대 판의 무대 그림 (있으면 날아가는 재료가 그쪽으로)
class BenchStage extends InheritedWidget {
  const BenchStage({super.key, required this.art, required super.child});

  final GlobalKey art;

  static GlobalKey? artOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<BenchStage>()?.art;

  @override
  bool updateShouldNotify(BenchStage old) => old.art != art;
}

/// 진행 카드를 감싸 반짝이게 한다 ([BenchPulseState.pulse])
class BenchPulse extends StatefulWidget {
  const BenchPulse({super.key, required this.child, this.radius = 14});

  final Widget child;
  final double radius;

  @override
  State<BenchPulse> createState() => BenchPulseState();
}

class BenchPulseState extends State<BenchPulse> with SingleTickerProviderStateMixin {
  late final AnimationController _a =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  /// 두 번 반짝 (금빛 테 · 살짝 커짐)
  void pulse() {
    if (!mounted) return;
    _a.forward(from: 0);
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _a,
        child: widget.child,
        builder: (context, child) {
          final t = _a.value;
          // 0→1→0 을 두 번
          final wave = t == 0 || t == 1 ? 0.0 : (1 - ((t * 2 % 1) * 2 - 1).abs());
          final glow = _a.isAnimating ? wave : 0.0;
          return Transform.scale(
            scale: 1 + glow * 0.03,
            child: DecoratedBox(
              key: glow > 0 ? const Key('benchPulseGlow') : null,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(widget.radius),
                boxShadow: glow <= 0
                    ? null
                    : [
                        BoxShadow(
                            color: AppColors.goldBright.withValues(alpha: 0.75 * glow),
                            blurRadius: 18 * glow,
                            spreadRadius: 2 * glow),
                      ],
              ),
              child: child,
            ),
          );
        },
      );
}

Rect? _rectOf(BuildContext? context) {
  if (context == null || !context.mounted) return null;
  final box = context.findRenderObject();
  if (box is! RenderBox || !box.attached || !box.hasSize) return null;
  return box.localToGlobal(Offset.zero) & box.size;
}

/// 보이는 화면(가장 가까운 스크롤 영역) 안에 들어와 있는지
bool _inView(BuildContext context, Rect r) {
  final scroll = Scrollable.maybeOf(context);
  final view = _rectOf(scroll?.context) ?? (Offset.zero & MediaQuery.sizeOf(context));
  return r.top >= view.top - 1 && r.bottom <= view.bottom + 1;
}

/// 일을 시작한 뒤: (진행 카드가 화면 밖이면 올리고) 누른 칸 → 무대 그림으로 재료가 날아가고 → 진행 카드 반짝.
/// [from] 은 누른 칸, [card] 는 진행 카드의 [BenchPulse] 키, [icon] 은 날아갈 재료 그림
/// (재료가 이미 무대에 들어가 있는 가마솥처럼 [icon] 이 없으면 날지 않고 반짝만)
Future<void> benchStarted(
  BuildContext from, {
  required GlobalKey<BenchPulseState> card,
  Widget? icon,
  GlobalKey? stage,
}) async {
  try {
    final start = _rectOf(from);
    // 진행 카드는 다음 프레임에 생김
    await WidgetsBinding.instance.endOfFrame;
    final cardCtx = card.currentContext;
    if (cardCtx == null || !cardCtx.mounted) return;
    var cardRect = _rectOf(cardCtx);
    var startRect = _rectOf(from) ?? start;
    if (cardRect != null && !_inView(cardCtx, cardRect)) {
      final before = cardRect;
      await Scrollable.ensureVisible(cardCtx,
          alignment: 0.05, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
      cardRect = _rectOf(cardCtx);
      // 누른 칸도 같은 만큼 움직임 (화면 밖이 되었으면 아래 끝에서)
      if (startRect != null && cardRect != null) startRect = startRect.shift(cardRect.topLeft - before.topLeft);
    }
    final stageCtx = stage?.currentContext;
    final stageRect = _rectOf(stageCtx);
    final target = stageRect != null && stageCtx != null && _inView(stageCtx, stageRect)
        ? Rect.fromCenter(center: stageRect.center, width: 40, height: 40)
        : cardRect == null
            ? null
            : Rect.fromLTWH(cardRect.left + 12, cardRect.center.dy - 18, 36, 36);
    if (icon != null && startRect != null && target != null && from.mounted) {
      final overlay = Overlay.maybeOf(from, rootOverlay: true);
      if (overlay != null) {
        final size = MediaQuery.sizeOf(from);
        final s = Rect.fromCenter(
            center: Offset(startRect.center.dx.clamp(24, size.width - 24), startRect.center.dy.clamp(80, size.height - 40)),
            width: 44,
            height: 44);
        await _fly(overlay, icon, s, target);
      }
    }
    card.currentState?.pulse();
  } catch (_) {
    // 연출은 실패해도 일은 이미 시작됨 — 카드만 반짝
    card.currentState?.pulse();
  }
}

Future<void> _fly(OverlayState overlay, Widget icon, Rect from, Rect to) {
  final done = Completer<void>();
  late OverlayEntry entry;
  var removed = false;
  // 끝남 · 시간 넘김이 같은 프레임에 겹쳐도 한 번만 뗌
  void drop() {
    if (removed) return;
    removed = true;
    if (entry.mounted) entry.remove();
  }

  entry = OverlayEntry(
    builder: (_) => IgnorePointer(
      child: _Flight(
        icon: icon,
        from: from,
        to: to,
        onEnd: () {
          drop();
          if (!done.isCompleted) done.complete();
        },
      ),
    ),
  );
  overlay.insert(entry);
  return done.future.timeout(const Duration(seconds: 2), onTimeout: drop);
}

class _Flight extends StatefulWidget {
  const _Flight({required this.icon, required this.from, required this.to, required this.onEnd});

  final Widget icon;
  final Rect from;
  final Rect to;
  final VoidCallback onEnd;

  @override
  State<_Flight> createState() => _FlightState();
}

class _FlightState extends State<_Flight> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 520))
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) widget.onEnd();
    })
    ..forward();

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        key: const Key('benchFlight'),
        animation: _a,
        builder: (context, _) {
          final t = Curves.easeInOutCubic.transform(_a.value);
          final r = Rect.lerp(widget.from, widget.to, t)!;
          // 위로 살짝 굽은 길
          final lift = -60 * (1 - (2 * t - 1) * (2 * t - 1));
          final fade = _a.value > 0.85 ? (1 - _a.value) / 0.15 : 1.0;
          return Stack(children: [
            Positioned(
              left: r.left,
              top: r.top + lift,
              width: r.width,
              height: r.height,
              child: Opacity(
                opacity: fade.clamp(0.0, 1.0),
                child: DecoratedBox(
                  decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [
                    BoxShadow(color: AppColors.goldBright.withValues(alpha: 0.55), blurRadius: 14),
                  ]),
                  child: FittedBox(child: widget.icon),
                ),
              ),
            ),
          ]);
        },
      );
}

OverlayEntry? _nearNow;
Timer? _nearTimer;

/// 누른 칸 근처에 짧은 말풍선 (흐린 버튼의 이유 · 바로 끝난 결과). 위 알림 대신
void showNearNotice(BuildContext at, String text, {Duration duration = const Duration(milliseconds: 1800)}) {
  try {
    final r = _rectOf(at);
    final overlay = Overlay.maybeOf(at, rootOverlay: true);
    if (r == null || overlay == null) return;
    _nearTimer?.cancel();
    if (_nearNow?.mounted ?? false) _nearNow!.remove();
    final size = MediaQuery.sizeOf(at);
    const w = 220.0;
    final left = (r.center.dx - w / 2).clamp(12.0, size.width - w - 12);
    // 칸 위에 (위쪽이 모자라면 아래에)
    final above = r.top > 110;
    final entry = OverlayEntry(
      builder: (_) => Positioned(
        left: left,
        width: w,
        top: above ? null : r.bottom + 6,
        bottom: above ? size.height - r.top + 6 : null,
        child: IgnorePointer(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 160),
            builder: (_, v, child) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 6 * (1 - v)), child: child)),
            child: Center(
              child: Material(
                type: MaterialType.transparency,
                child: Container(
                  key: const Key('nearNotice'),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: const Color(0xF21A1636),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.gold, width: 1.2),
                    boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 10)],
                  ),
                  child: Text(text,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          color: AppColors.text, fontSize: 13, fontWeight: FontWeight.w700, height: 1.3)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    overlay.insert(entry);
    _nearNow = entry;
    _nearTimer = Timer(duration, () {
      if (entry.mounted) entry.remove();
      if (identical(_nearNow, entry)) _nearNow = null;
    });
  } catch (_) {}
}

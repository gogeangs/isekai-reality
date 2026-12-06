part of '../board_parchment.dart';

/// 9조각 그림 (귀퉁이·가장자리는 늘리지 않고 가운데만 늘림). [slice] 는 그림 픽셀,
/// 귀퉁이는 그림 픽셀 ÷ [scale] 크기로. 칸이 귀퉁이보다 작으면 귀퉁이를 함께 줄인다.
/// 그림을 못 읽으면 [fallback]
class NineSliceArt extends StatefulWidget {
  const NineSliceArt({
    super.key,
    required this.asset,
    required this.slice,
    required this.scale,
    this.fallback = const SizedBox.shrink(),
  });

  final String asset;
  final Rect slice;
  final double scale;
  final Widget fallback;

  @override
  State<NineSliceArt> createState() => _NineSliceArtState();
}

class _NineSliceArtState extends State<NineSliceArt> {
  ui.Image? _art;
  bool _failed = false;
  ImageStream? _stream;
  late final ImageStreamListener _listener = ImageStreamListener(
    (info, _) {
      if (mounted) setState(() => _art = info.image);
    },
    onError: (_, __) {
      if (mounted) setState(() => _failed = true);
    },
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final s = AssetImage(widget.asset)
        .resolve(createLocalImageConfiguration(context));
    if (s.key != _stream?.key) {
      _stream?.removeListener(_listener);
      _stream = s..addListener(_listener);
    }
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final art = _art;
    if (art == null) return _failed ? widget.fallback : const SizedBox.expand();
    return CustomPaint(
      size: Size.infinite,
      painter: _NineSlicePainter(art, widget.slice, widget.scale),
    );
  }
}

class _NineSlicePainter extends CustomPainter {
  _NineSlicePainter(this.art, this.slice, this.scale);

  final ui.Image art;
  final Rect slice;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    final w = art.width.toDouble(), h = art.height.toDouble();
    // 그림 픽셀 기준 네 귀퉁이 크기
    final l = slice.left, t = slice.top, r = w - slice.right, b = h - slice.bottom;
    // 화면 크기 (칸이 작으면 귀퉁이를 같은 비율로 줄임)
    var dl = l / scale, dr = r / scale, dt = t / scale, db = b / scale;
    final kx = math.min(1.0, size.width / (dl + dr));
    final ky = math.min(1.0, size.height / (dt + db));
    dl *= kx;
    dr *= kx;
    dt *= ky;
    db *= ky;
    final sx = [0.0, l, w - r, w];
    final sy = [0.0, t, h - b, h];
    final dx = [0.0, dl, size.width - dr, size.width];
    final dy = [0.0, dt, size.height - db, size.height];
    final paint = Paint()..filterQuality = FilterQuality.medium;
    for (var i = 0; i < 3; i++) {
      for (var j = 0; j < 3; j++) {
        final src = Rect.fromLTRB(sx[i], sy[j], sx[i + 1], sy[j + 1]);
        final dst = Rect.fromLTRB(dx[i], dy[j], dx[i + 1], dy[j + 1]);
        if (src.isEmpty || dst.isEmpty) continue;
        canvas.drawImageRect(art, src, dst, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_NineSlicePainter old) =>
      old.art != art || old.slice != slice || old.scale != scale;
}

/// 같은 줄 칸들을 같은 폭으로 놓고, 가장 높은 칸의 높이에 모두 맞춘다 (묶음 39 #218).
/// 칸마다 실제로 그려 본 높이로 정하므로(미리 재는 값이 아님) 어떤 칸도 줄 밖으로 넘치지 않는다
class EqualHeightRow extends MultiChildRenderObjectWidget {
  const EqualHeightRow({super.key, required super.children, this.gap = 0});

  final double gap;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderEqualRow(gap);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderEqualRow).gap = gap;
}

class _EqualRowData extends ContainerBoxParentData<RenderBox> {}

class _RenderEqualRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _EqualRowData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _EqualRowData> {
  _RenderEqualRow(this._gap);

  double _gap;
  set gap(double v) {
    if (v == _gap) return;
    _gap = v;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _EqualRowData) child.parentData = _EqualRowData();
  }

  double _cell(double width) =>
      childCount == 0 ? 0 : (width - _gap * (childCount - 1)) / childCount;

  @override
  void performLayout() {
    final w = constraints.maxWidth;
    final cw = _cell(w);
    var maxH = 0.0;
    var child = firstChild;
    while (child != null) {
      child.layout(BoxConstraints(minWidth: cw, maxWidth: cw),
          parentUsesSize: true);
      maxH = math.max(maxH, child.size.height);
      child = childAfter(child);
    }
    var x = 0.0;
    child = firstChild;
    while (child != null) {
      // 높이를 꼭 맞춘 제약(tight)이면 칸이 혼자서 다시 그려질 때 이 줄을 다시 재지 않아
      // 내용이 줄 밖으로 넘칠 수 있다 → 「최소 maxH」로만 준다
      child.layout(
          BoxConstraints(minWidth: cw, maxWidth: cw, minHeight: maxH),
          parentUsesSize: true);
      maxH = math.max(maxH, child.size.height);
      (child.parentData! as _EqualRowData).offset = Offset(x, 0);
      x += cw + _gap;
      child = childAfter(child);
    }
    size = constraints.constrain(Size(w, maxH));
  }

  double _maxChild(double Function(RenderBox) f) {
    var m = 0.0;
    var child = firstChild;
    while (child != null) {
      m = math.max(m, f(child));
      child = childAfter(child);
    }
    return m;
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      _maxChild((c) => c.getMinIntrinsicHeight(_cell(width)));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _maxChild((c) => c.getMaxIntrinsicHeight(_cell(width)));

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

/// 쪽지를 꽂은 핀
class BoardPin extends StatelessWidget {
  const BoardPin({super.key});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 30,
        height: 30,
        child: Image.asset(boardArt('board_pin'),
            errorBuilder: (_, __, ___) =>
                const CustomPaint(painter: _PinPainter())),
      );
}

class _PinPainter extends CustomPainter {
  const _PinPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    canvas.drawCircle(c + const Offset(1.5, 2.5), 7,
        Paint()..color = const Color(0x66000000));
    canvas.drawCircle(
        c,
        7,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(-0.4, -0.4),
            colors: [Color(0xFFE8746A), Color(0xFF8E1F18)],
          ).createShader(Rect.fromCircle(center: c, radius: 7)));
    canvas.drawCircle(c + const Offset(-2.2, -2.2), 1.8,
        Paint()..color = const Color(0xCCFFFFFF));
  }

  @override
  bool shouldRepaint(_PinPainter old) => false;
}

class _RibbonTail extends StatelessWidget {
  const _RibbonTail();

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        for (final a in [-0.35, 0.35])
          Transform.rotate(
            angle: a,
            child: Container(
              width: 9,
              height: 22,
              decoration: const BoxDecoration(gradient: kGoldGradient),
            ),
          ),
      ]);
}

/// 쪽지 아래 보상 띠
class NoteRewards extends StatelessWidget {
  const NoteRewards({super.key, required this.items, this.done = false});

  /// (아이콘, 글)
  final List<(Widget, String)> items;
  final bool done;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
        decoration: BoxDecoration(
          color: const Color(0x22704A20),
          borderRadius: BorderRadius.circular(3),
          border: const Border(
              top: BorderSide(color: Color(0x55704A20), width: 1)),
        ),
        child: Wrap(spacing: 10, runSpacing: 2, children: [
          for (final (icon, text) in items)
            Row(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(width: 15, height: 15, child: icon),
              const SizedBox(width: 3),
              Text(text,
                  style: TextStyle(
                      color: done ? kInkSoft : kInk,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      decoration: done ? TextDecoration.lineThrough : null,
                      decorationColor: kInkSoft)),
            ]),
        ]),
      );
}

/// 잉크 선 진행 막대
class InkBar extends StatelessWidget {
  const InkBar({super.key, required this.ratio});

  final double ratio;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 6,
        child: Stack(alignment: Alignment.centerLeft, children: [
          Container(height: 1.4, color: const Color(0x553A2614)),
          FractionallySizedBox(
            widthFactor: ratio.clamp(0.0, 1.0),
            child: Container(
              height: 4,
              decoration: BoxDecoration(
                color: kInk,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ]),
      );
}

/// 수락하면 찍히는 빨간 밀랍 도장. [stampIn] 이면 「쿵」 찍히며 나타난다
class WaxSeal extends StatefulWidget {
  const WaxSeal({super.key, this.stampIn = false, this.size = 50});

  final bool stampIn;
  final double size;

  @override
  State<WaxSeal> createState() => _WaxSealState();
}

class _WaxSealState extends State<WaxSeal> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 420));

  @override
  void initState() {
    super.initState();
    if (widget.stampIn) {
      _a.forward();
    } else {
      _a.value = 1;
    }
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return AnimatedBuilder(
      animation: _a,
      builder: (context, child) {
        final t = Curves.easeIn.transform(_a.value);
        // 크게 떠 있다가 내려앉으며 쿵 (마지막에 살짝 눌림)
        final scale = _a.value < 0.85
            ? 1.9 - 0.95 * (t / Curves.easeIn.transform(0.85))
            : 0.95 + (_a.value - 0.85) / 0.15 * 0.05;
        return Opacity(
          opacity: (_a.value * 2.5).clamp(0.0, 1.0),
          child: Transform.scale(scale: scale, child: child),
        );
      },
      child: SizedBox(
        key: const Key('waxSeal'),
        width: s,
        height: s,
        child: Image.asset(boardArt('board_seal'),
            errorBuilder: (_, __, ___) =>
                const CustomPaint(painter: _SealPainter())),
      ),
    );
  }
}

class _SealPainter extends CustomPainter {
  const _SealPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 * 0.86;
    // 울퉁불퉁한 밀랍 가장자리
    final blob = Path();
    for (var i = 0; i <= 48; i++) {
      final a = i / 48 * 2 * math.pi;
      final rr = r * (1 + 0.06 * math.sin(a * 7) + 0.03 * math.cos(a * 11));
      final p = c + Offset(math.cos(a) * rr, math.sin(a) * rr);
      i == 0 ? blob.moveTo(p.dx, p.dy) : blob.lineTo(p.dx, p.dy);
    }
    blob.close();
    canvas.drawShadow(blob, const Color(0xAA000000), 3, false);
    canvas.drawPath(
        blob,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(-0.3, -0.35),
            colors: [Color(0xFFD0483C), _sealRed, Color(0xFF6E130E)],
            stops: [0, 0.6, 1],
          ).createShader(Rect.fromCircle(center: c, radius: r)));
    // 안쪽 고리
    canvas.drawCircle(
        c,
        r * 0.62,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = const Color(0x88FFD2C4));
    // 가운데 별 무늬
    final star = Path();
    for (var i = 0; i < 10; i++) {
      final a = -math.pi / 2 + i * math.pi / 5;
      final rr = i.isEven ? r * 0.42 : r * 0.18;
      final p = c + Offset(math.cos(a) * rr, math.sin(a) * rr);
      i == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
    }
    star.close();
    canvas.drawPath(star, Paint()..color = const Color(0xAAFFD9CB));
  }

  @override
  bool shouldRepaint(_SealPainter old) => false;
}

/// 「완료」 인장 (비스듬히, 글자는 코드로)
class DoneStamp extends StatelessWidget {
  const DoneStamp({super.key, this.small = false});

  final bool small;

  @override
  Widget build(BuildContext context) {
    // 인장 그림(512×256) 비율에 맞춰
    final w = small ? 72.0 : 96.0;
    final h = small ? 30.0 : 40.0;
    return Transform.rotate(
      angle: -0.24,
      child: SizedBox(
        key: const Key('doneStamp'),
        width: w,
        height: h,
        child: Stack(alignment: Alignment.center, children: [
          Positioned.fill(
            child: Image.asset(boardArt('board_done'),
                fit: BoxFit.fill,
                errorBuilder: (_, __, ___) => Container(
                      decoration: BoxDecoration(
                        border: Border.all(
                            color: _stampRed.withValues(alpha: 0.85),
                            width: 2.4),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      padding: const EdgeInsets.all(2.5),
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border.all(
                              color: _stampRed.withValues(alpha: 0.7),
                              width: 1),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    )),
          ),
          Text('완료',
              style: AppText.title(small ? 14 : 19,
                      color: _stampRed.withValues(alpha: 0.9))
                  .copyWith(letterSpacing: small ? 3 : 5)),
        ]),
      ),
    );
  }
}

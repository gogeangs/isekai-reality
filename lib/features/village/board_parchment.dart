import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../core/format.dart';
import '../../theme/app_colors.dart';
import '../../theme/ornaments.dart';

part 'board_parchment/layout.dart';
part 'board_parchment/quest_card.dart';

/// 판타지 의뢰 게시판 (묶음 26 #180): 나무 게시판 위에 핀으로 꽂은 양피지 쪽지.
///
/// 그림(board_bg·board_note·board_pin·board_seal·board_done)이 들어오면 그것을 쓰고,
/// 없으면 코드로 그린 임시 그림을 쓴다.

/// 게시판 그림 자리. 그림이 아직 없으면 코드로 그린 임시 그림이 보인다
/// (그림 경로 점검 시험이 빠진 그림을 오류로 보지 않게 이름만 적는다)
String boardArt(String name) => 'assets/images/$name.webp';

/// 쪽지 글씨 (진한 갈색)
const Color kInk = Color(0xFF3A2614);

/// 쪽지 작은 글씨
const Color kInkSoft = Color(0xFF6E4C2C);

const Color _paperTop = Color(0xFFF4E4BE);
const Color _paperBottom = Color(0xFFE6CC98);
const Color _sealRed = Color(0xFFA3231C);
const Color _stampRed = Color(0xFFB0352B);

/// 쪽지 제목 글씨
TextStyle noteTitle([double size = 16]) =>
    AppText.title(size, color: kInk).copyWith(height: 1.3);

/// 나무 게시판: 판자 + 테두리 나무틀. 안쪽에 쪽지들을 놓는다.
/// 묶음 28: board_bg 그림은 위(문장·등불)·아래(나무틀 끝)를 그대로 두고
/// 가운데 판자만 세로로 이어 붙인다 (세로 9-slice). 그림이 없으면 코드로 그린 판자.
class WoodBoard extends StatefulWidget {
  const WoodBoard(
      {super.key, required this.child, this.topInset = 0, this.minHeight = 0});

  final Widget child;

  /// 묶음 39 #217 전체 화면: 위쪽에 얹은 버튼·마을 사람 아래부터 내용 (최소 위 여백)
  final double topInset;

  /// 게시판이 화면 끝까지 이어지게 하는 최소 높이
  final double minHeight;

  /// 내용이 시작 · 끝나는 위 · 아래 여백 (그림 픽셀)
  static const double artTop = 220, artBottom = 120, artWidth = 1024;

  /// 묶음 65 #259: 그림에서 늘리지 않는 위 · 아래 (등불 · 모서리 쇠 장식이 다 들어가게, 그림 픽셀)
  static const double fixedTop = 360, fixedBottom = 260;

  @override
  State<WoodBoard> createState() => _WoodBoardState();
}

class _WoodBoardState extends State<WoodBoard> {
  ui.Image? _art;
  ImageStream? _stream;
  late final ImageStreamListener _listener = ImageStreamListener(
    (info, _) {
      if (mounted) setState(() => _art = info.image);
    },
    onError: (_, __) {},
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final s = AssetImage(boardArt('board_bg'))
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
    if (art == null) return _fallback();
    return LayoutBuilder(builder: (context, box) {
      final s = box.maxWidth / art.width;
      return Container(
        key: const Key('woodBoard'),
        constraints: BoxConstraints(minHeight: widget.minHeight),
        child: CustomPaint(
          painter: _BoardArtPainter(art),
          child: Padding(
            // 위 문장·등불 아래부터(위에 얹은 것이 있으면 그 아래), 양옆 나무틀 안쪽에
            padding: EdgeInsets.fromLTRB(
                62 * s,
                math.max(WoodBoard.artTop * s, widget.topInset),
                62 * s,
                WoodBoard.artBottom * s + 6),
            child: widget.child,
          ),
        ),
      );
    });
  }

  Widget _fallback() => Container(
        key: const Key('woodBoard'),
        constraints: BoxConstraints(minHeight: widget.minHeight),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFF3B2410), width: 7),
          boxShadow: const [
            BoxShadow(
                color: Color(0x99000000), blurRadius: 16, offset: Offset(0, 6)),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: Stack(children: [
            const Positioned.fill(child: CustomPaint(painter: _WoodPainter())),
            Padding(
              padding: EdgeInsets.fromLTRB(12, math.max(14, widget.topInset), 12, 16),
              child: widget.child,
            ),
          ]),
        ),
      );
}

/// 게시판 그림: 위·아래는 그대로, 가운데 판자는 세로로 이어 붙인다
class _BoardArtPainter extends CustomPainter {
  _BoardArtPainter(this.art);

  final ui.Image art;

  @override
  void paint(Canvas canvas, Size size) {
    final w = art.width.toDouble(), h = art.height.toDouble();
    final s = size.width / w;
    // 판이 짧으면 위 · 아래 장식을 같은 비율로 줄여 겹치지 않게
    final fit = math.min(1.0, size.height / ((WoodBoard.fixedTop + WoodBoard.fixedBottom) * s));
    const top = WoodBoard.fixedTop, bottom = WoodBoard.fixedBottom;
    final paint = Paint()..filterQuality = FilterQuality.medium;
    final topDst = Rect.fromLTWH(0, 0, size.width, top * s * fit);
    final bottomDst = Rect.fromLTWH(0, size.height - bottom * s * fit, size.width, bottom * s * fit);
    // 가운데 판자 (장식 없는 판자만, 하나 걸러 위아래로 뒤집어 이어 붙여 이음매가 이어지게)
    final midSrcH = h - top - bottom;
    final midDstH = midSrcH * s;
    var y = topDst.bottom;
    var flip = false;
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, topDst.bottom, size.width, bottomDst.top));
    while (y < bottomDst.top) {
      final dst = Rect.fromLTWH(0, y, size.width, midDstH);
      if (flip) {
        canvas.save();
        canvas.translate(0, dst.top + dst.bottom);
        canvas.scale(1, -1);
        canvas.drawImageRect(art, Rect.fromLTWH(0, top, w, midSrcH), dst, paint);
        canvas.restore();
      } else {
        canvas.drawImageRect(art, Rect.fromLTWH(0, top, w, midSrcH), dst, paint);
      }
      flip = !flip;
      y += midDstH;
    }
    canvas.restore();
    canvas.drawImageRect(art, Rect.fromLTWH(0, 0, w, top), topDst, paint);
    canvas.drawImageRect(
        art, Rect.fromLTWH(0, h - bottom, w, bottom), bottomDst, paint);
  }

  @override
  bool shouldRepaint(_BoardArtPainter old) => old.art != art;
}

/// 가로 판자와 나뭇결 (임시 그림)
class _WoodPainter extends CustomPainter {
  const _WoodPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const plank = 58.0;
    final n = (size.height / plank).ceil();
    for (var i = 0; i < n; i++) {
      final top = i * plank;
      final rect = Rect.fromLTWH(0, top, size.width, plank);
      final shade = i.isEven ? 0.0 : 0.05;
      canvas.drawRect(
          rect,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color.lerp(const Color(0xFF7A4E28), Colors.black, shade)!,
                Color.lerp(const Color(0xFF61391A), Colors.black, shade)!,
              ],
            ).createShader(rect));
      // 나뭇결
      final rng = math.Random(i * 7919 + 13);
      final grain = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0x22000000);
      for (var g = 0; g < 4; g++) {
        final y = top + 8 + rng.nextDouble() * (plank - 16);
        final path = Path()..moveTo(0, y);
        for (var x = 0.0; x <= size.width; x += 24) {
          path.lineTo(x, y + math.sin(x / 40 + g + i) * 2.2);
        }
        canvas.drawPath(path, grain);
      }
      // 판자 사이 틈
      canvas.drawLine(Offset(0, top), Offset(size.width, top),
          Paint()
            ..color = const Color(0xFF2E1A0B)
            ..strokeWidth = 2);
      // 못
      for (final x in [10.0, size.width - 10]) {
        canvas.drawCircle(Offset(x, top + plank / 2), 2.4,
            Paint()..color = const Color(0xFF2A1A0E));
      }
    }
  }

  @override
  bool shouldRepaint(_WoodPainter old) => false;
}

/// 나무 이름판 (오늘의 의뢰 · 길드 의뢰 …)
class BoardPlaque extends StatelessWidget {
  const BoardPlaque(this.title, {super.key, this.note});

  final String title;
  final String? note;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF4E3018), Color(0xFF34200E)],
          ),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0xFF9A6C3E), width: 1.2),
          boxShadow: const [
            BoxShadow(color: Color(0x88000000), blurRadius: 6, offset: Offset(0, 2)),
          ],
        ),
        child: Row(children: [
          Expanded(
            child: Text(title,
                style: AppText.title(17, color: const Color(0xFFF3DFB0))),
          ),
          if (note != null)
            Text(note!,
                style: const TextStyle(
                    color: Color(0xFFD8C096),
                    fontSize: 12,
                    fontWeight: FontWeight.w700)),
        ]),
      );
}

/// 양피지 쪽지 한 장: 위에 핀, 살짝 기울어짐(±2° 안).
/// [faded] 면 다 한 쪽지처럼 흐리게 (단, [action] 버튼은 그대로 또렷하게).
class ParchmentNote extends StatelessWidget {
  const ParchmentNote({
    super.key,
    required this.child,
    this.seed = 0,
    this.faded = false,
    this.action,
    this.stamp,
    this.ribbon = false,
    this.edge,
    this.small = false,
  });

  final Widget child;

  /// 두 칸 쪽지 (묶음 37 #206): 세로 쪽지 그림 board_note_small, 높이는 내용만큼,
  /// 칸 높이가 정해지면(같은 줄의 높은 쪽) 그만큼 채운다
  final bool small;

  /// 기울기를 정하는 수 (쪽지마다 다르게)
  final int seed;
  final bool faded;
  final Widget? action;

  /// 오른쪽 아래에 찍는 도장·인장
  final Widget? stamp;

  /// 금색 리본 (모두 완료 보너스 쪽지)
  final bool ribbon;

  /// 테두리 색 (긴급 의뢰는 빨강)
  final Color? edge;

  /// 두 칸 쪽지 안 글·진행 줄의 좌우 여백 (보이는 종이 기준, 묶음 38 #215)
  static const double smallSide = 22;

  /// 이 쪽지의 기울기 (도)
  static double tiltOf(int seed) => ((seed * 37 + 11) % 9 - 4) * 0.45;

  @override
  Widget build(BuildContext context) {
    final tilt = tiltOf(seed) * (small ? 0.5 : 1) * math.pi / 180;
    // 그림이 없을 때 쓰는 종이 (코드로 그림)
    final drawn = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: faded
              ? [const Color(0xFFE9DDC3), const Color(0xFFD9C8A4)]
              : const [_paperTop, _paperBottom],
        ),
        borderRadius: BorderRadius.circular(3),
        border: Border.all(
            color: edge ?? const Color(0x66A07840), width: edge == null ? 1 : 2),
        boxShadow: const [
          BoxShadow(color: Color(0x88000000), blurRadius: 8, offset: Offset(2, 4)),
        ],
      ),
    );
    final paper = ConstrainedBox(
      // 늘린 쪽지의 귀퉁이 장식이 겹치지 않을 만큼은 높게
      constraints: BoxConstraints(minHeight: small ? 56 : 78),
      child: Stack(children: [
        // 묶음 28: 양피지 그림 (9-slice, 귀퉁이 장식은 늘리지 않음)
        Positioned.fill(
          child: Opacity(
            opacity: faded ? 0.82 : 1,
            // 묶음 39 #218·#219: 엔진의 9조각 그리기(centerSlice)는 실제 기기(Impeller)에서
            // 귀퉁이가 다르게 그려져 종이가 비뚤어지거나 잘려 보임 → 9조각을 직접 그린다
            child: small
                ? NineSliceArt(
                    asset: boardArt('board_note_small'),
                    slice: const Rect.fromLTRB(72, 72, 312, 408),
                    scale: 3.2,
                    fallback: drawn)
                : NineSliceArt(
                    asset: boardArt('board_note'),
                    slice: const Rect.fromLTRB(110, 92, 690, 308),
                    scale: 2.4,
                    fallback: drawn),
          ),
        ),
        if (edge != null)
          Positioned.fill(
            child: IgnorePointer(
              child: Container(
                margin: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: edge!, width: 2),
                ),
              ),
            ),
          ),
        if (ribbon)
          Positioned(
            top: 6,
            left: 10,
            right: 10,
            child: Container(
              height: 7,
              decoration: const BoxDecoration(gradient: kGoldGradient),
            ),
          ),
        Padding(
          // 묶음 38 #215: 둘레 투명 여백·찢긴 가장자리 안쪽 「보이는 종이」 기준으로
          padding: small
              ? const EdgeInsets.fromLTRB(
                  ParchmentNote.smallSide, 17, ParchmentNote.smallSide, 13)
              : EdgeInsets.fromLTRB(18, ribbon ? 22 : 16, 18, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Opacity(opacity: faded ? 0.72 : 1, child: child),
              if (action != null) ...[const SizedBox(height: 8), action!],
            ],
          ),
        ),
        if (stamp != null)
          Positioned(
              right: 10, bottom: 8, child: IgnorePointer(child: stamp!)),
        if (ribbon)
          const Positioned(top: -2, left: 10, child: _RibbonTail()),
      ]),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 4),
      child: Transform.rotate(
        angle: tilt,
        // passthrough: 칸 높이가 정해져 있으면 쪽지가 그만큼 채운다
        child: Stack(
            clipBehavior: Clip.none, fit: StackFit.passthrough, children: [
          paper,
          // 핀
          // 옆에서 본 핀: 머리는 쪽지 위 가장자리, 바늘 끝은 쪽지 안쪽으로 살짝
          const Positioned(
            top: -17,
            left: 0,
            right: 0,
            child: Center(child: BoardPin()),
          ),
        ]),
      ),
    );
  }
}

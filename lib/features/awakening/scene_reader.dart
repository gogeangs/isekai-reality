import 'package:flutter/material.dart';

import '../../app_controller.dart';
import '../../data/sound/bgm.dart';
import '../../theme/app_colors.dart';
import '../act3/act3_town.dart' show speakerOf;
import 'awakening_screen.dart' show IllustratedScene, SceneWho;

/// 묶음 102 #531: 그림 한 장 위에 대사 몇 줄을 다시 읽는 화면 (「흑등의 장부」 읽기 등). 기록을 남기지 않음
class IllustratedLines extends StatefulWidget {
  const IllustratedLines({super.key, required this.controller, required this.image, required this.place, required this.lines});

  final AppController controller;
  final String image;
  final String place;
  final List<(String, String)> lines;

  @override
  State<IllustratedLines> createState() => _IllustratedLinesState();
}

class _IllustratedLinesState extends State<IllustratedLines> {
  int _i = 0;

  @override
  void initState() {
    super.initState();
    Bgm.instance.push(this, BgmTrack.story);
  }

  @override
  void dispose() {
    Bgm.instance.pop(this);
    super.dispose();
  }

  void _next() {
    if (_i < widget.lines.length - 1) {
      setState(() => _i++);
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final (who, line) = widget.lines[_i];
    final sp = speakerOf(widget.controller, who);
    return Scaffold(
      key: const Key('illustratedLines'),
      backgroundColor: AppColors.deepNight,
      body: Stack(children: [
        Positioned.fill(
          child: IllustratedScene(
            key: ValueKey('lines$_i'),
            image: widget.image,
            speaker: sp.name,
            who: sp.face != null ? SceneWho.face(sp.face!) : null,
            line: line,
            lineKey: 'lines-${widget.place}-$_i',
            onNext: _next,
          ),
        ),
        Positioned(
          top: MediaQuery.paddingOf(context).top + 10,
          left: 14,
          child: IgnorePointer(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: const Color(0xAA000000), borderRadius: BorderRadius.circular(10)),
              child: Text(widget.place,
                  style: const TextStyle(color: AppColors.goldBright, fontSize: 12.5, fontWeight: FontWeight.w800)),
            ),
          ),
        ),
      ]),
    );
  }
}

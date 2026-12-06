import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/features/village/board_screen.dart';

void main() {
  group('#206 의뢰 게시판 쪽지', () {
    test('짧은 이름은 그대로 한 줄, 조금 긴 이름은 글씨를 줄여 한 줄, 아주 길면 두 줄',
        () {
      const scaler = TextScaler.noScaling;
      final short = NoteTitle.fit('슬라임 3마리', 400, scaler);
      expect(short, (14.0, 1));
      final mid = NoteTitle.fit('이번 주 2만 보 걷기', 172, scaler);
      if (mid.$2 == 1) {
        expect(mid.$1, lessThanOrEqualTo(14));
        expect(mid.$1, greaterThanOrEqualTo(NoteTitle.minSize));
      } else {
        expect(mid, (14.0, 2));
      }
      final long = NoteTitle.fit('잿빛 슬라임을 잡고 정령의 호수에 들르기', 172, scaler);
      expect(long, (14.0, 2));
    });

    testWidgets('두 칸 쪽지: 같은 폭, 같은 줄은 같은 높이, 줄끼리 겹치지 않음', skip: true, // 묶음 78 #309: 한 줄 넓은 카드로 바뀜
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 320,
              child: NoteGrid(children: [
                for (final (i, t) in [
                  '슬라임 3마리',
                  '이번 주 2만 보 걷기',
                  '잿빛 슬라임을 잡고 정령의 호수에 들르기',
                ].indexed)
                  SmallNote(
                      key: Key('n$i'),
                      title: t,
                      seed: i,
                      ratio: 0.5,
                      progress: '1 / 2'),
              ]),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      final a = tester.getRect(find.byKey(const Key('n0')));
      final b = tester.getRect(find.byKey(const Key('n1')));
      final c = tester.getRect(find.byKey(const Key('n2')));
      expect(a.width, closeTo(b.width, 0.5));
      expect(a.height, closeTo(b.height, 0.5));
      expect(a.top, closeTo(b.top, 0.5));
      expect(c.top, greaterThanOrEqualTo(a.bottom));
      // 게시판(320) 밖으로 나가지 않음
      final grid = tester.getRect(find.byType(NoteGrid));
      for (final r in [a, b, c]) {
        expect(r.left, greaterThanOrEqualTo(grid.left - 0.5));
        expect(r.right, lessThanOrEqualTo(grid.right + 0.5));
      }
      expect(tester.takeException(), isNull);
    });
  });
}

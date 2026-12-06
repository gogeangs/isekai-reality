part of '../feature_tour.dart';

/// 앱 껍데기(아래 메뉴)와 안내를 잇는 다리
class TourBridge extends ChangeNotifier {
  final GlobalKey<NavigatorState> navKey =
      GlobalKey<NavigatorState>(debugLabel: 'rootNav');

  int _tab = 2;
  int get tab => _tab;
  set tab(int t) {
    if (_tab == t) return;
    _tab = t;
    _later();
  }

  /// 아래 메뉴 칸 열기 (껍데기가 넣어 준다)
  void Function(int tab)? openTab;

  /// 껍데기 창(레벨업·칭호 등)이 떠 있으면 안내를 잠깐 숨긴다
  bool _paused = false;
  bool get paused => _paused;
  set paused(bool v) {
    if (_paused == v) return;
    _paused = v;
    _later();
  }

  /// 밀어 올린 화면 이름 (맨 위가 마지막)
  final Map<Route<dynamic>, String> _names = {};
  final List<Route<dynamic>> _stack = [];

  void _push(Route<dynamic> r) {
    _stack.add(r);
    _later();
  }

  void _pop(Route<dynamic> r) {
    _stack.remove(r);
    _names.remove(r);
    _later();
  }

  void name(Route<dynamic> r, String n) {
    if (_names[r] == n) return;
    _names[r] = n;
    _later();
  }

  /// 맨 위 화면: 'home' (아래 메뉴), 알려진 화면 이름, 모르는 화면이면 null
  String? get top {
    if (_stack.isEmpty) return 'home';
    final r = _stack.last;
    if (r.isFirst) return 'home';
    return _names[r];
  }

  /// 맨 위가 창(시트·대화창)인지
  bool get topIsPopup => _stack.isNotEmpty && _stack.last is PopupRoute;

  void popToRoot() =>
      navKey.currentState?.popUntil((r) => r.isFirst);

  /// 화면이 굴러가는 등 자리가 바뀌었을 때 다시 찾게
  void poke() => _later();

  bool _scheduled = false;
  void _later() {
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      notifyListeners();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }
}

final tourBridge = TourBridge();

/// 화면이 바뀌는 것을 안내에 알린다
class TourObserver extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      tourBridge._push(route);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      tourBridge._pop(route);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      tourBridge._pop(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (oldRoute != null) tourBridge._pop(oldRoute);
    if (newRoute != null) tourBridge._push(newRoute);
  }
}

/// 안내가 알아보는 화면에 이름표를 단다 (대장간·게시판·돋보기·앨범)
class TourScreenMark extends StatelessWidget {
  const TourScreenMark({super.key, required this.name, required this.child});

  final String name;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final r = ModalRoute.of(context);
    if (r != null) tourBridge.name(r, name);
    return child;
  }
}

/// 공방 첫 물약 판에서 회복 물약을 골랐는지 (묶음 28 #181)
final ValueNotifier<bool> firstPotionPicked = ValueNotifier<bool>(false);

/// 첫 물약을 만들었을 때 안내에 알린다 (공방 화면이 부른다)
final ValueNotifier<int> firstPotionMadeTick = ValueNotifier<int>(0);

/// 상태 화면에서 빛낼 장비 칸 (Lv.3 안내 끝)
final ValueNotifier<EquipSlot?> tourGlowSlot = ValueNotifier<EquipSlot?>(null);

/// 맨 위 화면에서 [key] 를 단 위젯 (가려졌으면 null)
Element? elementOfKey(Key key) {
  Element? found;
  void visit(Element e) {
    if (found != null) return;
    if (e.widget.key == key) {
      final route = ModalRoute.of(e);
      if (route == null || route.isCurrent) {
        found = e;
        return;
      }
    }
    e.visitChildElements(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildElements(visit);
  return found;
}

/// 맨 위 화면에서 [key] 를 단 위젯의 화면 위 자리
Rect? rectOfKey(Key key) {
  final e = elementOfKey(key);
  final box = e?.findRenderObject();
  if (box is! RenderBox || !box.hasSize || !box.attached) return null;
  // 묶음 26 #180: 살짝 기운 쪽지 안 버튼도 정확히 (돌린 모양을 감싸는 사각형)
  return MatrixUtils.transformRect(
      box.getTransformTo(null), Offset.zero & box.size);
}

/// 한 단계: 누를 곳·말·누르면 할 일
class TourStep {
  const TourStep(
    this.line, {
    this.hole,
    this.onTap,
    this.round = false,
    this.label = '눌러 보세요',
    this.button,
    this.scrollTo,
    this.wait = false,
    this.opened,
  });

  final String line;

  /// 「새로 열렸어요」 연출 (기능 이름, 그림 이름)
  final (String, String)? opened;

  /// 밝게 비출 곳. null 이면 어둡게 하지 않고 말풍선만
  final Rect? hole;

  /// null 이면 밝힌 곳 아래 실제 버튼을 그대로 누른다
  final VoidCallback? onTap;
  final bool round;
  final String label;

  /// 말풍선 아래 버튼 (글, 누르면)
  final (String, VoidCallback)? button;

  /// 밝힐 곳이 화면 밖이면 이 위젯이 보이게 굴린다
  final Key? scrollTo;

  /// 누를 곳이 아직 그려지지 않았다 (잠시 뒤 다시 찾는다)
  final bool wait;
}

// 묶음 102 #532: 배경음악 6곡 (기획이 작곡 · FluidR3 GM 악기 소리, MIT)
//
// - 화면마다 곡: 맨 위 [BgmScope] 의 곡, 없으면 탭으로 정한 바탕 곡
// - 곡이 바뀌면 0.8초 겹쳐 넘어감 (같은 곡이면 그대로 이어 감) · 반복 재생
// - 내 음악(유튜브 뮤직 등)이 나오고 있으면 틀지 않음 (멈추게 하지 않음)
//   iOS: 오디오 세션 ambient(다른 소리와 섞임), 다른 소리가 나는지 5초마다 확인
//   Android: 오디오 포커스를 요청하지 않음. 우리 곡이 멈춰 있을 때(켤 때 · 돌아올 때 · 쉬는 동안) 확인
// - 휴대폰 무음이면 소리 안 남 (효과음과 같음) · 앱이 뒤로 가면 멈추고 돌아오면 이어서
import 'dart:async';

import 'package:audio_session/audio_session.dart' show AVAudioSession, AndroidAudioManager;
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'sfx.dart';

enum BgmTrack {
  /// 「햇살 드는 마을」 — 마을 · 상점 · 작업대
  town,

  /// 「바람 따라 걷는 길」 — 지도 · 걷기 · 채집
  field,

  /// 「칼끝의 리듬」 — 사냥 · 던전 · 원정 전투
  battle,

  /// 「잿빛의 왕좌」 — 보스 · 레이드 · 공성전
  boss,

  /// 「다섯 등불의 노래」 — 이야기 장면 · 연대기 · 이별
  story,

  /// 「별 아래 쉼터」 — 밤 지도 · 여관 · 쉼터
  night,
}

extension BgmTrackInfo on BgmTrack {
  String get file => 'bgm/bgm_$name.mp3';

  String get title => switch (this) {
        BgmTrack.town => '햇살 드는 마을',
        BgmTrack.field => '바람 따라 걷는 길',
        BgmTrack.battle => '칼끝의 리듬',
        BgmTrack.boss => '잿빛의 왕좌',
        BgmTrack.story => '다섯 등불의 노래',
        BgmTrack.night => '별 아래 쉼터',
      };
}

/// 배경음악을 고르고 튼다. [init] 전(테스트 등)에는 곡만 고르고 소리는 내지 않는다.
class Bgm with WidgetsBindingObserver {
  Bgm._();

  static final Bgm instance = Bgm._();

  /// 출처 표기 (설정 · 법률 화면)
  static const String credit = '배경음악 악기 소리: FluidR3 GM (MIT)';

  /// 곡이 바뀔 때 겹치는 시간
  static const Duration crossfade = Duration(milliseconds: 800);

  /// 처음 값: 켬 · 60%
  static const double defaultVolume = 0.6;

  // ───────────── 곡 고르기 (소리와 따로, 시험에서 볼 수 있게)

  final List<(Object, BgmTrack)> _stack = [];
  BgmTrack Function()? _base;

  /// 탭으로 정한 바탕 곡 (지도 낮/밤처럼 시간에 따라 바뀌면 함수로)
  void setBase(BgmTrack Function() base) {
    _base = base;
    _apply();
  }

  void push(Object owner, BgmTrack t) {
    _stack.removeWhere((e) => identical(e.$1, owner));
    _stack.add((owner, t));
    _apply();
  }

  void pop(Object owner) {
    final before = _stack.length;
    _stack.removeWhere((e) => identical(e.$1, owner));
    if (_stack.length != before) _apply();
  }

  /// [owner] 를 빼고 맨 위 곡 (쌓인 화면이 없으면 null)
  BgmTrack? topExcept(Object owner) {
    for (final e in _stack.reversed) {
      if (!identical(e.$1, owner)) return e.$2;
    }
    return null;
  }

  /// 지금 틀어야 할 곡
  BgmTrack? get wanted {
    if (_stack.isNotEmpty) return _stack.last.$2;
    try {
      return _base?.call();
    } catch (_) {
      return null;
    }
  }

  /// 시험용: 고른 것을 모두 비움
  @visibleForTesting
  void resetForTest() {
    _stack.clear();
    _base = null;
    _enabled = true;
    _volume = defaultVolume;
    _otherAudio = false;
    _playing = null;
  }

  // ───────────── 설정

  bool _enabled = true;
  double _volume = defaultVolume;

  bool get enabled => _enabled;
  double get volume => _volume;

  void configure({required bool enabled, required double volume}) {
    final v = volume.clamp(0.0, 1.0).toDouble();
    if (enabled == _enabled && v == _volume) return;
    _enabled = enabled;
    _volume = v;
    _apply(fade: false);
  }

  /// 다른 앱 음악이 나오고 있는지 (마지막으로 본 값)
  bool get otherAudio => _otherAudio;
  bool _otherAudio = false;

  /// 지금 소리 내는 곡 (없으면 null)
  BgmTrack? get playing => _playing;
  BgmTrack? _playing;

  // ───────────── 소리

  bool _ready = false;
  bool _foreground = true;
  AudioPlayer? _a;
  AudioPlayer? _b;
  bool _useA = true;
  Timer? _fadeTimer;
  Timer? _watch;
  Timer? _tick;
  int _gen = 0;
  double _appliedVolume = defaultVolume;

  /// 효과음과 같이 쓰는 오디오 설정
  static AudioContext get context => AudioContext(
        android: const AudioContextAndroid(
          isSpeakerphoneOn: false,
          stayAwake: false,
          // 효과음과 같이 무음 모드를 따름 · 오디오 포커스는 요청하지 않음 (내 음악을 멈추지 않게)
          usageType: AndroidUsageType.notificationRingtone,
          contentType: AndroidContentType.music,
          audioFocus: AndroidAudioFocus.none,
        ),
        // ambient: 다른 앱 소리와 섞이고(mixWithOthers 와 같음) 무음 스위치를 따름
        iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
      );

  /// 앱 시작 때 한 번 (효과음 [Sfx.init] 뒤)
  Future<void> init() async {
    if (_ready) return;
    try {
      await AudioPlayer.global.setAudioContext(context);
      _a = AudioPlayer(playerId: 'bgm_a');
      _b = AudioPlayer(playerId: 'bgm_b');
      for (final p in [_a!, _b!]) {
        await p.setReleaseMode(ReleaseMode.loop);
        await p.setPlayerMode(PlayerMode.mediaPlayer);
      }
      _ready = true;
      WidgetsBinding.instance.addObserver(this);
      // 밤이 되면 지도 곡이 바뀌도록 1분마다 다시 봄
      _tick = Timer.periodic(const Duration(minutes: 1), (_) => _apply());
      _watch = Timer.periodic(const Duration(seconds: 5), (_) => _checkOther());
      await _checkOther();
      _apply();
    } catch (_) {
      _ready = false; // 소리를 못 내도 게임은 그대로
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final fg = state == AppLifecycleState.resumed;
    if (fg == _foreground) return;
    _foreground = fg;
    if (!fg) {
      _pauseAll();
    } else {
      // 돌아오면: 그사이 내 음악을 틀었는지 먼저 보고 이어서
      unawaited(_checkOther().then((_) => _apply(fade: false, resume: true)));
    }
  }

  /// 다른 앱 소리가 나는지 (iOS 언제나 · Android 우리 곡이 멈춰 있을 때만 알 수 있음)
  Future<void> _checkOther() async {
    if (!_foreground) return;
    bool? other;
    try {
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        other = await AVAudioSession().isOtherAudioPlaying;
      } else if (defaultTargetPlatform == TargetPlatform.android) {
        if (_playing == null) other = await AndroidAudioManager().isMusicActive();
      }
    } catch (_) {
      other = null;
    }
    if (other == null || other == _otherAudio) return;
    _otherAudio = other;
    Sfx.othersPlaying = other; // 효과음은 섞여서 작게
    _apply();
  }

  bool get _shouldPlay => _ready && _foreground && _enabled && !_otherAudio && _volume > 0;

  void _apply({bool fade = true, bool resume = false}) {
    if (!_ready) {
      // 소리 없이 고르기만 (시험)
      _playing = null;
      return;
    }
    final want = _shouldPlay ? wanted : null;
    if (want == _playing && !resume) {
      final cur = _useA ? _a : _b;
      if (want != null && _appliedVolume != _volume) {
        _appliedVolume = _volume;
        unawaited(_safe(() => cur!.setVolume(_volume)));
      }
      return;
    }
    if (want == _playing && resume && want != null) {
      final cur = _useA ? _a : _b;
      unawaited(_safe(() async {
        await cur!.setVolume(_volume);
        await cur.resume();
      }));
      return;
    }
    _switchTo(want, fade: fade);
  }

  void _switchTo(BgmTrack? t, {required bool fade}) {
    final gen = ++_gen;
    _fadeTimer?.cancel();
    final from = _useA ? _a! : _b!;
    final to = _useA ? _b! : _a!;
    _playing = t;
    _appliedVolume = _volume;
    if (t == null) {
      _fade(from, null, gen, fade: fade);
      return;
    }
    _useA = !_useA;
    unawaited(_safe(() async {
      await to.stop();
      await to.setVolume(fade ? 0 : _volume);
      await to.setSource(AssetSource(t.file));
      if (gen != _gen) return;
      await to.resume();
      if (gen != _gen) return;
      _fade(from, to, gen, fade: fade);
    }));
  }

  /// [out] 은 0으로 내려 멈추고, [into] 는 [_volume] 까지 올림 (0.8초)
  void _fade(AudioPlayer out, AudioPlayer? into, int gen, {required bool fade}) {
    if (!fade) {
      unawaited(_safe(() => out.stop()));
      if (into != null) unawaited(_safe(() => into.setVolume(_volume)));
      return;
    }
    const steps = 16;
    var i = 0;
    _fadeTimer = Timer.periodic(crossfade ~/ steps, (timer) {
      if (gen != _gen) {
        timer.cancel();
        return;
      }
      i++;
      final t = i / steps;
      unawaited(_safe(() => out.setVolume(_volume * (1 - t))));
      if (into != null) unawaited(_safe(() => into.setVolume(_volume * t)));
      if (i >= steps) {
        timer.cancel();
        unawaited(_safe(() => out.stop()));
      }
    });
  }

  void _pauseAll() {
    _fadeTimer?.cancel();
    for (final p in [_a, _b]) {
      if (p != null) unawaited(_safe(() => p.pause()));
    }
  }

  Future<void> _safe(Future<void> Function() f) async {
    try {
      await f();
    } catch (_) {}
  }

  /// 시험 · 다시 만들 때
  Future<void> dispose() async {
    _tick?.cancel();
    _watch?.cancel();
    _fadeTimer?.cancel();
    try {
      WidgetsBinding.instance.removeObserver(this);
    } catch (_) {}
    for (final p in [_a, _b]) {
      await _safe(() async => p?.dispose());
    }
    _ready = false;
  }
}

/// 이 화면이 떠 있는 동안 [track] 을 튼다 (위에 쌓인 화면이 이김)
class BgmScope extends StatefulWidget {
  const BgmScope({super.key, required this.track, required this.child, this.keepBoss = false});

  final BgmTrack track;
  final Widget child;

  /// 위 화면이 보스 곡이면 그대로 보스 곡 (레이드 · 공성전 안의 전투)
  final bool keepBoss;

  /// 가장 가까운 위 [BgmScope] 의 곡
  static BgmTrack? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_BgmMark>()?.track;

  @override
  State<BgmScope> createState() => _BgmScopeState();
}

class _BgmScopeState extends State<BgmScope> {
  BgmTrack? _pushed;

  BgmTrack _effective(BuildContext context) => widget.keepBoss &&
          (BgmScope.of(context) == BgmTrack.boss || Bgm.instance.topExcept(this) == BgmTrack.boss)
      ? BgmTrack.boss
      : widget.track;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(BgmScope old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final t = _effective(context);
    if (t == _pushed) return;
    _pushed = t;
    Bgm.instance.push(this, t);
  }

  @override
  void dispose() {
    Bgm.instance.pop(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _BgmMark(track: _effective(context), child: widget.child);
}

class _BgmMark extends InheritedWidget {
  const _BgmMark({required this.track, required super.child});

  final BgmTrack track;

  @override
  bool updateShouldNotify(_BgmMark old) => old.track != track;
}

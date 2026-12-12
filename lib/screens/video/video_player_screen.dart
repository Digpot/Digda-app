import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../theme/colors.dart';
import '../../widgets/ad_banner.dart';

/// 영상 재생 화면 — 시간 표시·시크바·10초 이동·배속·전체화면·저장을 지원한다.
class VideoPlayerScreen extends StatefulWidget {
  const VideoPlayerScreen({
    super.key,
    required this.url,
    required this.title,
    this.onDownload,
  });

  final String url;
  final String title;

  /// 저장 버튼을 눌렀을 때. null 이면 저장 버튼을 숨긴다.
  final Future<void> Function()? onDownload;

  @override
  State<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<VideoPlayerScreen> {
  static const _speeds = [0.5, 1.0, 1.5, 2.0];
  static const _autoHide = Duration(seconds: 3);

  late final VideoPlayerController _controller =
      VideoPlayerController.networkUrl(Uri.parse(widget.url));
  bool _failed = false;
  bool _showControls = true;
  bool _fullscreen = false;
  bool _dragging = false;
  double _dragValue = 0;
  double _speed = 1.0;
  Timer? _hideTimer;

  /// 더블탭으로 건너뛴 직후 화면 한쪽에 잠깐 보여 주는 표시(-1 왼쪽, 1 오른쪽).
  int _skipSide = 0;
  Timer? _skipTimer;

  @override
  void initState() {
    super.initState();
    unawaited(WakelockPlus.enable().catchError((_) {}));
    _controller.addListener(_refresh);
    _controller.initialize().then((_) {
      if (!mounted) return;
      setState(() {});
      _controller.play();
      _scheduleHide();
    }).catchError((Object _) {
      if (mounted) setState(() => _failed = true);
    });
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _skipTimer?.cancel();
    _controller.removeListener(_refresh);
    _controller.dispose();
    unawaited(WakelockPlus.disable().catchError((_) {}));
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _scheduleHide() {
    _hideTimer?.cancel();
    _hideTimer = Timer(_autoHide, () {
      if (mounted && _controller.value.isPlaying && !_dragging) {
        setState(() => _showControls = false);
      }
    });
  }

  void _toggleControls() {
    setState(() => _showControls = !_showControls);
    if (_showControls) _scheduleHide();
  }

  void _togglePlay() {
    final v = _controller.value;
    if (v.isPlaying) {
      _controller.pause();
      _hideTimer?.cancel();
    } else {
      // 끝까지 본 뒤에는 처음부터 다시 재생한다.
      if (_validDuration(v.duration) && v.position >= v.duration) {
        _controller.seekTo(Duration.zero);
      }
      _controller.play();
      _scheduleHide();
    }
  }

  Future<void> _skip(int seconds) async {
    final v = _controller.value;
    final target = v.position + Duration(seconds: seconds);
    final clamped = target < Duration.zero
        ? Duration.zero
        : (_validDuration(v.duration) && target > v.duration
            ? v.duration
            : target);
    await _controller.seekTo(clamped);
    if (_showControls) _scheduleHide();
  }

  void _doubleTapSkip(TapDownDetails d, double width) {
    final right = d.localPosition.dx > width / 2;
    _skip(right ? 10 : -10);
    HapticFeedback.selectionClick();
    _skipTimer?.cancel();
    setState(() => _skipSide = right ? 1 : -1);
    _skipTimer = Timer(const Duration(milliseconds: 600), () {
      if (mounted) setState(() => _skipSide = 0);
    });
  }

  void _cycleSpeed() {
    final next = _speeds[(_speeds.indexOf(_speed) + 1) % _speeds.length];
    _controller.setPlaybackSpeed(next);
    setState(() => _speed = next);
    _scheduleHide();
  }

  Future<void> _toggleFullscreen() async {
    final next = !_fullscreen;
    setState(() => _fullscreen = next);
    if (next) {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      final landscape = _controller.value.aspectRatio >= 1;
      await SystemChrome.setPreferredOrientations(landscape
          ? [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]
          : [DeviceOrientation.portraitUp]);
    } else {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      await SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    }
  }

  /// 길이를 모르는 영상(스트리밍 중이거나 메타데이터가 없는 파일)은 0 이하나 비정상 값이 온다.
  static bool _validDuration(Duration d) =>
      d > Duration.zero && d < const Duration(hours: 24);

  static String _fmt(Duration d) {
    if (d.isNegative) d = Duration.zero;
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '${d.inMinutes}:$s';
  }

  @override
  Widget build(BuildContext context) {
    final value = _controller.value;
    return PopScope(
      canPop: !_fullscreen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _fullscreen) _toggleFullscreen();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          top: !_fullscreen,
          bottom: !_fullscreen,
          child: _failed
              ? _buildFailed()
              : !value.isInitialized
                  ? const Center(
                      child:
                          CircularProgressIndicator(color: AppColors.primary))
                  : Column(
                      children: [
                        Expanded(child: _buildStage(value)),
                        if (!_fullscreen)
                          const ColoredBox(
                            color: Colors.black,
                            child: SizedBox(
                              width: double.infinity,
                              child: AdBanner(
                                  padding: EdgeInsets.symmetric(vertical: 6)),
                            ),
                          ),
                      ],
                    ),
        ),
      ),
    );
  }

  Widget _buildFailed() {
    return Stack(
      children: [
        Align(
            alignment: Alignment.topLeft,
            child: _topButton(Icons.arrow_back_ios_new_rounded,
                () => Navigator.pop(context))),
        const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline_rounded,
                  color: Colors.white54, size: 44),
              SizedBox(height: 12),
              Text('영상을 재생할 수 없어요',
                  style: TextStyle(color: Colors.white, fontSize: 15)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _topButton(IconData icon, VoidCallback onTap) => IconButton(
        onPressed: onTap,
        icon: Icon(icon, color: Colors.white, size: 22),
      );

  Widget _buildStage(VideoPlayerValue value) {
    return LayoutBuilder(builder: (context, box) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _toggleControls,
        onDoubleTapDown: (d) => _doubleTapSkip(d, box.maxWidth),
        onDoubleTap: () {},
        child: Stack(
          alignment: Alignment.center,
          children: [
            Center(
              child: AspectRatio(
                aspectRatio: value.aspectRatio,
                child: VideoPlayer(_controller),
              ),
            ),
            if (value.isBuffering)
              const CircularProgressIndicator(
                  color: Colors.white, strokeWidth: 3),
            if (_skipSide != 0)
              Align(
                alignment: _skipSide < 0
                    ? Alignment.centerLeft
                    : Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 48),
                  child: _SkipBadge(forward: _skipSide > 0),
                ),
              ),
            AnimatedOpacity(
              opacity: _showControls ? 1 : 0,
              duration: const Duration(milliseconds: 200),
              child: IgnorePointer(
                ignoring: !_showControls,
                child: _buildControls(value),
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildControls(VideoPlayerValue value) {
    final duration = value.duration;
    final knownLength = _validDuration(duration);
    final totalMs = knownLength ? duration.inMilliseconds.toDouble() : 0.0;
    final posMs = value.position.inMilliseconds
        .toDouble()
        .clamp(0, totalMs <= 0 ? 1 : totalMs)
        .toDouble();
    final sliderValue = _dragging ? _dragValue : posMs;
    final ended = knownLength && value.position >= duration;

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.black.withValues(alpha: 0.65),
            Colors.transparent,
            Colors.transparent,
            Colors.black.withValues(alpha: 0.75),
          ],
          stops: const [0, 0.25, 0.65, 1],
        ),
      ),
      child: Column(
        children: [
          // 상단 바
          Row(
            children: [
              _topButton(Icons.arrow_back_ios_new_rounded, () {
                if (_fullscreen) {
                  _toggleFullscreen();
                } else {
                  Navigator.pop(context);
                }
              }),
              Expanded(
                child: Text(
                  widget.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700),
                ),
              ),
              if (widget.onDownload != null)
                _topButton(Icons.download_rounded, () {
                  _controller.pause();
                  widget.onDownload!();
                }),
              const SizedBox(width: 4),
            ],
          ),
          // 가운데 재생 컨트롤
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _RoundControl(
                    icon: Icons.replay_10_rounded,
                    size: 34,
                    onTap: () => _skip(-10)),
                const SizedBox(width: 28),
                _RoundControl(
                  icon: ended
                      ? Icons.replay_rounded
                      : (value.isPlaying
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded),
                  size: 52,
                  filled: true,
                  onTap: _togglePlay,
                ),
                const SizedBox(width: 28),
                _RoundControl(
                    icon: Icons.forward_10_rounded,
                    size: 34,
                    onTap: () => _skip(10)),
              ],
            ),
          ),
          // 하단: 시크바 + 시간 + 배속 + 전체화면
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 8, 6),
            child: Column(
              children: [
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 3.5,
                    thumbShape:
                        const RoundSliderThumbShape(enabledThumbRadius: 7),
                    overlayShape:
                        const RoundSliderOverlayShape(overlayRadius: 16),
                    activeTrackColor: AppColors.primary,
                    inactiveTrackColor: Colors.white24,
                    thumbColor: Colors.white,
                    overlayColor: AppColors.primary.withValues(alpha: 0.2),
                  ),
                  child: Slider(
                    min: 0,
                    max: totalMs <= 0 ? 1 : totalMs,
                    value: sliderValue
                        .clamp(0, totalMs <= 0 ? 1 : totalMs)
                        .toDouble(),
                    onChangeStart: !knownLength
                        ? null
                        : (v) {
                            _hideTimer?.cancel();
                            setState(() {
                              _dragging = true;
                              _dragValue = v;
                            });
                          },
                    onChanged: !knownLength
                        ? null
                        : (v) => setState(() => _dragValue = v),
                    onChangeEnd: !knownLength
                        ? null
                        : (v) async {
                            await _controller
                                .seekTo(Duration(milliseconds: v.round()));
                            if (mounted) setState(() => _dragging = false);
                            _scheduleHide();
                          },
                  ),
                ),
                Row(
                  children: [
                    const SizedBox(width: 4),
                    Text(
                      knownLength
                          ? '${_fmt(Duration(milliseconds: sliderValue.round()))} / ${_fmt(duration)}'
                          : _fmt(value.position),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    const Spacer(),
                    GestureDetector(
                      onTap: _cycleSpeed,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          '${_speed == _speed.roundToDouble() ? _speed.toInt() : _speed}x',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: _toggleFullscreen,
                      icon: Icon(
                        _fullscreen
                            ? Icons.fullscreen_exit_rounded
                            : Icons.fullscreen_rounded,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RoundControl extends StatelessWidget {
  const _RoundControl(
      {required this.icon,
      required this.size,
      required this.onTap,
      this.filled = false});

  final IconData icon;
  final double size;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size + 22,
        height: size + 22,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: filled
              ? Colors.white.withValues(alpha: 0.22)
              : Colors.transparent,
        ),
        child: Icon(icon, color: Colors.white, size: size),
      ),
    );
  }
}

class _SkipBadge extends StatelessWidget {
  const _SkipBadge({required this.forward});

  final bool forward;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(forward ? Icons.fast_forward_rounded : Icons.fast_rewind_rounded,
              color: Colors.white, size: 20),
          const SizedBox(width: 4),
          const Text('10초',
              style:
                  TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

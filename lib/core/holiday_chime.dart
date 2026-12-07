import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import '../theme/season.dart';

/// 겨울 시즌 첫 진입 인사 — 종소리로 치는 징글벨 첫 소절.
///
/// 앱을 새로 켤 때 한 번만 낸다. 다른 앱의 음악은 끊지 않고,
/// iOS 무음 스위치와 Android 벨소리 모드를 따른다.
class HolidayChime {
  HolidayChime._();

  static bool _played = false;

  static Future<void> playOnce() async {
    if (!kWinterSeason || _played) return;
    _played = true;
    AudioPlayer? player;
    try {
      player = AudioPlayer();
      await player.setAudioContext(AudioContext(
        android: const AudioContextAndroid(
          contentType: AndroidContentType.sonification,
          usageType: AndroidUsageType.notificationRingtone,
          audioFocus: AndroidAudioFocus.none,
        ),
        iOS: AudioContextIOS(
          category: AVAudioSessionCategory.ambient,
          options: const {},
        ),
      ));
      final playing = player;
      playing.onPlayerComplete.first.then((_) => playing.dispose()).ignore();
      await playing.play(AssetSource('sounds/christmas_bells.wav'), volume: 0.7);
    } catch (e) {
      // 소리는 장식이라 실패해도 앱 시작을 막지 않는다.
      debugPrint('holiday chime failed: $e');
      await player?.dispose().catchError((Object _) {});
    }
  }
}

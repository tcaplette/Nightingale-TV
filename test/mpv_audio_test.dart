// mpv's audio track choice (audio-tracks D3), on real mpv decks playing
// clips with several audio tracks.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:media_kit/media_kit.dart' hide AudioTrack;
import 'package:nightingale_tv/playback/audio_tracks.dart';
import 'package:nightingale_tv/playback/tuner_player.dart';

import 'media_files.dart';

void main() {
  late MediaKitTunerPlayer mpv;
  late ({File audioTest, File commentaryFirst}) clips;
  var ffmpeg = false;

  setUpAll(() async {
    MediaKit.ensureInitialized();
    try {
      clips = await audioTestVideos();
      ffmpeg = true;
    } on Object {
      ffmpeg = false;
    }
  });

  setUp(() => mpv = MediaKitTunerPlayer(verboseLog: false, video: false));
  tearDown(() => mpv.dispose());

  Future<String> prop(Player p, String name) => (p.platform as NativePlayer).getProperty(name);

  /// Silent decks (no window or sound device in tests).
  Future<void> quiet() async {
    for (final p in mpv.debugDecks) {
      final native = p.platform as NativePlayer;
      await native.setProperty('ao', 'null');
      await native.setProperty('vo', 'null');
    }
  }

  /// Waits until [p]'s `aid` is [want] (up to 5 s); returns the last value.
  Future<String> aidBecomes(Player p, String want) async {
    var aid = '';
    for (var i = 0; i < 100; i++) {
      aid = await prop(p, 'aid');
      if (aid == want) return aid;
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    return aid;
  }

  test('a commentary-default file opens on the main track', () async {
    if (!ffmpeg) return markTestSkipped('ffmpeg is not installed');
    await quiet();
    await mpv.open(Uri.file(clips.commentaryFirst.path), headers: const {}, audio: const AudioRule(preferred: 'eng'));
    final deck = mpv.debugDecks.single;
    expect(await aidBecomes(deck, '2'), '2');
    expect(mpv.audioTracks.value, hasLength(2));
    final selected = mpv.audioTracks.value.where((t) => t.selected).single;
    expect(selected.position, 1);
    expect(mpv.audioTracks.value.first.isCommentary, isTrue, reason: 'by its title');
  });

  test('the Audio Test clip: the main track, then setAudio switches in place', () async {
    if (!ffmpeg) return markTestSkipped('ffmpeg is not installed');
    await quiet();
    await mpv.open(Uri.file(clips.audioTest.path), headers: const {});
    final deck = mpv.debugDecks.single;
    expect(await aidBecomes(deck, '1'), '1');
    final before = double.tryParse(await prop(deck, 'time-pos')) ?? 0;
    final clock = Stopwatch()..start();
    await mpv.setAudio(const AudioRule(preferred: 'spa'));
    expect(await aidBecomes(deck, '3'), '3');
    expect(clock.elapsed, lessThan(const Duration(seconds: 2)), reason: 'heard within 2 seconds');
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(double.tryParse(await prop(deck, 'time-pos')) ?? 0, greaterThanOrEqualTo(before), reason: 'no re-open');
    expect(mpv.audioTracks.value.where((t) => t.selected).single.language, 'spa');
    // Audio description on: the described track.
    await mpv.setAudio(const AudioRule(preferred: 'eng', description: true));
    expect(await aidBecomes(deck, '4'), '4');
    // A commentary pick.
    await mpv.setAudio(const AudioRule(preferred: 'eng', picked: AudioPick(1, language: 'eng')));
    expect(await aidBecomes(deck, '2'), '2');
  });

  test('an enqueued deck gets its own track before it takes over', () async {
    if (!ffmpeg) return markTestSkipped('ffmpeg is not installed');
    await quiet();
    await mpv.open(Uri.file(clips.audioTest.path), headers: const {},
        audio: const AudioRule(picked: AudioPick(1, language: 'eng')));
    final onAir = mpv.debugDecks.single;
    expect(await aidBecomes(onAir, '2'), '2', reason: 'the commentary pick');
    // The next program: its own rule, without the pick.
    await mpv.enqueue(Uri.file(clips.commentaryFirst.path), headers: const {}, audio: const AudioRule());
    await quiet();
    final spare = mpv.debugDecks.last;
    expect(await aidBecomes(spare, '2'), '2', reason: 'the main track, set while paused');
    expect(await mpv.advance(), isTrue);
    expect(mpv.audioTracks.value.where((t) => t.selected).single.position, 1);
    expect(mpv.audioTracks.value, hasLength(2), reason: 'the list follows the deck on air');
  });
}

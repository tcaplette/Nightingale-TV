// ExoTunerPlayer's audio messages to and from ExoTunerHost (audio-tracks
// D2, D3): the rule on open, enqueue and setAudio, and the tracks event.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/playback/audio_tracks.dart';
import 'package:nightingale_tv/playback/exo_tuner_player.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const player = MethodChannel('nightingale_tv/player');
  const events = EventChannel('nightingale_tv/player/7');
  final calls = <MethodCall>[];
  late MockStreamHandlerEventSink sink;

  setUp(() {
    calls.clear();
    messenger.setMockMethodCallHandler(player, (call) async {
      calls.add(call);
      return switch (call.method) { 'create' => 7, 'advance' => true, _ => null };
    });
    messenger.setMockStreamHandler(events, MockStreamHandler.inline(onListen: (_, s) => sink = s));
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(player, null);
    messenger.setMockStreamHandler(events, null);
  });

  Map<Object?, Object?> argsOf(String method) => calls.lastWhere((c) => c.method == method).arguments as Map<Object?, Object?>;

  test("open and enqueue carry each item's rule; setAudio sends a new one", () async {
    final exo = ExoTunerPlayer();
    await exo.open(Uri.parse('http://s/a.mkv'), headers: const {},
        audio: const AudioRule(preferred: 'spa', picked: AudioPick(1, language: 'eng')));
    expect(argsOf('open')['audio'], {
      'preferred': 'spa',
      'description': false,
      'picked': {'position': 1, 'language': 'eng'},
    });
    await exo.enqueue(Uri.parse('http://s/b.mkv'), headers: const {}, audio: const AudioRule(preferred: 'spa'));
    expect(argsOf('enqueue')['audio'], {'preferred': 'spa', 'description': false}, reason: "the next program's own rule, without the pick");
    await exo.setAudio(const AudioRule(preferred: 'eng', description: true));
    expect(argsOf('audio'), {
      'id': 7,
      'audio': {'preferred': 'eng', 'description': true},
    });
    exo.dispose();
  });

  test('the tracks event, as ExoTunerHost.sendAudioTracks sends it', () async {
    final exo = ExoTunerPlayer();
    await exo.open(Uri.parse('http://s/a.mkv'), headers: const {});
    sink.success({
      'e': 'audio',
      'tracks': [
        {'position': 0, 'language': 'en', 'title': 'Main', 'channels': 2, 'codec': 'mp4a.40.2', 'default': true, 'selected': true, 'supported': true},
        {'position': 1, 'language': 'en', 'title': "Director's commentary", 'channels': 2, 'commentary': true, 'supported': true},
        {'position': 2, 'language': 'es', 'channels': 6, 'supported': true},
        {'position': 3, 'language': 'en', 'description': true, 'supported': true},
        {'position': 4, 'language': 'fr', 'codec': 'audio/vnd.dts', 'supported': false},
      ],
    });
    await pumpEventQueue();
    final tracks = exo.audioTracks.value;
    expect([for (final t in tracks) (t.position, t.language, t.isDefault, t.selected, t.isCommentary, t.isDescription, t.supported)], [
      (0, 'eng', true, true, false, false, true),
      (1, 'eng', false, false, true, false, true),
      (2, 'spa', false, false, false, false, true),
      (3, 'eng', false, false, false, true, true),
      (4, 'fre', false, false, false, false, false),
    ]);
    expect(audioLabel(tracks[2]), 'Spanish · 5.1');
    // A new open clears the list until its tracks come.
    await exo.open(Uri.parse('http://s/b.mkv'), headers: const {});
    expect(exo.audioTracks.value, isEmpty);
    exo.dispose();
  });

  test('a tracks event with nothing usable is an empty list', () {
    expect(ExoTunerPlayer.audioTracksFrom(null), isEmpty);
    expect(ExoTunerPlayer.audioTracksFrom(const ['x', 3]), isEmpty);
  });
}

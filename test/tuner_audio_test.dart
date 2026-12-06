// The tuner's audio tracks (audio-tracks D4): the choice for direct play and
// conversions, picks and the preferences they save, a commentary pick that
// stays with its program, and reopening a conversion.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/app_state.dart';
import 'package:nightingale_tv/channels/channel.dart';
import 'package:nightingale_tv/channels/schedule.dart';
import 'package:nightingale_tv/commercials/break_plan.dart';
import 'package:nightingale_tv/playback/audio_tracks.dart';
import 'package:nightingale_tv/playback/tuner.dart';

import 'fake_playback.dart';
import 'fixtures.dart';

/// The Audio Test clip's tracks, as a server lists them (stream indexes 1–4).
final mainTrack = AudioTrack(position: 0, serverId: '1', language: 'eng', title: 'Main', channels: 2, isDefault: true);
final commentary =
    AudioTrack(position: 1, serverId: '2', language: 'eng', title: "Director's commentary", channels: 2, isCommentary: true);
final spanish = AudioTrack(position: 2, serverId: '3', language: 'spa', channels: 2);
final described = AudioTrack(position: 3, serverId: '4', language: 'eng', title: 'Audio Description', channels: 2);
final audioTest = [mainTrack, commentary, spanish, described];

void main() {
  late Directory dir;
  late AppState app;
  late List<String> log;
  late FakeClient client;
  late FakePlayer player;
  late Tuner tuner;
  late DateTime now;

  final library = fakeLibrary(
    shows: {'Alpha': 59, 'Beta': 59, 'Gamma': 59, 'Delta': 59, 'Echo': 66},
    genres: {
      'Alpha': ['Comedy'],
      'Beta': ['Comedy'],
      'Gamma': ['Drama'],
      'Delta': ['Drama'],
    },
    commercials: const [Duration(seconds: 30), Duration(seconds: 15)],
  );

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('nightingale_tv_audio');
    app = await signedInApp(dir, library);
    log = [];
    client = FakeClient(log, userId: 'u1');
    app.client = client;
    player = FakePlayer(log);
    // Every program has the Audio Test clip's tracks; commercials have one.
    bool isProgram(String path) => !path.contains('/ad-');
    player.audioFor = (url) => isProgram(url.path) ? audioTest : [AudioTrack(position: 0, language: 'eng')];
    client.audioFor = (_) => audioTest;
    now = DateTime.now();
    tuner = Tuner(app, player: player, clock: () => now)
      ..prefetch = false
      ..preload = false
      ..sampleEvery = const Duration(hours: 1);
  });

  tearDown(() async {
    tuner.dispose();
    await app.close();
    await app.storage.flush();
    await dir.delete(recursive: true);
  });

  Future<void> settle() => pumpEventQueue();

  ChannelSchedule scheduleOf(Channel ch) => app.scheduleFor(ch)! as ChannelSchedule;

  bool inPart(ScheduledProgram seg) =>
      !seg.isBreak && !seg.isCommercial && seg.item != null && seg.duration >= const Duration(minutes: 1);

  /// Tunes [ch] 20 s into a program part; with [nextToo], at a moment the
  /// next channel is in a part of another program too.
  Future<ScheduledProgram> tuneIntoPart(Channel ch, {bool nextToo = false}) async {
    final s = scheduleOf(ch);
    final next = app.channels[(app.channels.indexOf(ch) + 1) % app.channels.length];
    bool nextInPart(DateTime t) {
      final n = scheduleOf(next).playbackAt(t);
      return inPart(n) && n.end.difference(t) >= const Duration(minutes: 1) && n.item!.sourceId != s.playbackAt(t).item?.sourceId;
    }

    var seg = s.playbackAt(now);
    for (var i = 0; i < 500 && (!inPart(seg) || (nextToo && !nextInPart(seg.start.add(const Duration(seconds: 20))))); i++) {
      seg = s.playbackAt(seg.end);
    }
    expect(inPart(seg), isTrue);
    now = seg.start.add(const Duration(seconds: 20));
    await tuner.tune(ch);
    await settle();
    return seg;
  }

  AudioTrack heard() => tuner.audioTracks.where((t) => t.selected).single;

  test('direct play opens on the main track, not the commentary or description', () async {
    await tuneIntoPart(app.channels.first);
    expect(player.openAudio.last, const AudioRule());
    expect(player.audioPlaying!.position, 0);
    expect(tuner.audioTracks, hasLength(4));
    expect(heard().title, 'Main');
  });

  test('a picked Spanish track is saved and carries to the next program', () async {
    await tuneIntoPart(app.channels.first, nextToo: true);
    await tuner.pickAudio(tuner.audioTracks[2]);
    expect(app.settings.playback.audioLanguage, 'spa');
    expect(app.settings.playback.audioDescription, isFalse);
    expect(player.audioChanges, hasLength(1), reason: 'switched in place, no reopen');
    expect(player.audioPlaying!.language, 'spa');
    final opens = player.opens.length;
    await tuner.channelUp();
    await settle();
    expect(player.opens.length, opens + 1);
    expect(player.openAudio.last.preferred, 'spa');
    expect(player.openAudio.last.picked, isNull, reason: 'the pick stays with its program');
    expect(player.audioPlaying!.language, 'spa');
  });

  test('a description pick turns the preference on for later programs', () async {
    await tuneIntoPart(app.channels.first, nextToo: true);
    await tuner.pickAudio(tuner.audioTracks[3]);
    expect(app.settings.playback.audioDescription, isTrue);
    expect(app.settings.playback.audioLanguage, 'eng');
    await tuner.channelUp();
    await settle();
    expect(player.audioPlaying!.title, 'Audio Description');
    // A regular pick turns it off again.
    await tuner.pickAudio(tuner.audioTracks[0]);
    expect(app.settings.playback.audioDescription, isFalse);
  });

  test("the system's audio description setting decides for a profile that never chose", () async {
    app.systemAudioDescription = true;
    await tuneIntoPart(app.channels.first);
    expect(player.audioPlaying!.title, 'Audio Description');
  });

  test('a commentary pick survives a break and not the next program', () async {
    await app.setGlobalPlan(BreakPlan.automatic);
    final ch = app.channels.first;
    final s = scheduleOf(ch);
    // A part whose program comes back after a break, and a later program.
    ScheduledProgram? first, breakSeg, again, other;
    var seg = s.playbackAt(now);
    for (var i = 0; i < 2000 && other == null; i++) {
      if (first == null) {
        if (inPart(seg)) first = seg;
      } else if (again == null) {
        if (seg.isCommercial || seg.isBreak) {
          breakSeg ??= seg;
        } else if (inPart(seg)) {
          if (seg.item!.sourceId == first.item!.sourceId && breakSeg != null) {
            again = seg;
          } else {
            first = seg;
            breakSeg = null;
          }
        }
      } else if (inPart(seg) && seg.item!.sourceId != first.item!.sourceId) {
        other = seg;
      }
      seg = s.playbackAt(seg.end);
    }
    expect([first, breakSeg, again, other], everyElement(isNotNull));
    now = first!.start.add(const Duration(seconds: 20));
    await tuner.tune(ch);
    await settle();
    await tuner.pickAudio(tuner.audioTracks[1]);
    expect(player.audioPlaying!.isCommentary, isTrue);
    expect(app.settings.playback.audioLanguage, isNull, reason: 'a commentary pick saves nothing');

    // The break: a commercial with its own single track.
    now = breakSeg!.start.add(const Duration(seconds: 2));
    await tuner.retune();
    await settle();
    expect(player.openAudio.last.picked, isNull);

    // The movie resumes with the commentary.
    now = again!.start.add(const Duration(seconds: 5));
    await tuner.retune();
    await settle();
    expect(player.openAudio.last.picked, const AudioPick(1, language: 'eng'));
    expect(player.audioPlaying!.isCommentary, isTrue);

    // The next program: the automatic choice.
    now = other!.start.add(const Duration(seconds: 5));
    await tuner.retune();
    await settle();
    expect(player.openAudio.last.picked, isNull);
    expect(player.audioPlaying!.title, 'Main');
  });

  test('converting: the chosen track is asked for, and a pick reopens at the position', () async {
    await app.setPlayback(const PlaybackSettings(transcodeIfNeeded: true, maxKbps: 4000));
    final part = await tuneIntoPart(app.channels.first);
    expect(tuner.converting, isTrue);
    expect(player.opens.last.url.queryParameters['AudioStreamIndex'], '1', reason: 'the main track, not the server default');
    expect(heard().serverId, '1');
    final opens = player.opens.length;
    now = now.add(const Duration(seconds: 10));
    await tuner.pickAudio(tuner.audioTracks[2]);
    await settle();
    expect(player.opens.length, opens + 1, reason: 'the conversion reopened');
    final url = player.opens.last.url;
    expect(url.queryParameters['AudioStreamIndex'], '3');
    expect(url.queryParameters['StartTimeTicks'], '${part.positionAt(now).inMicroseconds * 10}');
    expect(heard().language, 'spa');
    expect(client.transcodeAudio.last, spanish);
  });

  test('a pick while the conversion is still opening reopens once its picture is up', () async {
    await app.setPlayback(const PlaybackSettings(transcodeIfNeeded: true, maxKbps: 4000));
    player.onOpen = (_) => OpenResult.noPicture;
    await tuneIntoPart(app.channels.first);
    expect(tuner.status, TunerStatus.tuning);
    final opens = player.opens.length;
    await tuner.pickAudio(tuner.audioTracks[2]);
    await settle();
    expect(player.opens.length, opens, reason: 'not while opening');
    player.onOpen = (_) => OpenResult.plays;
    player.showPicture(Duration.zero);
    await settle();
    expect(player.opens.length, opens + 1);
    expect(player.opens.last.url.queryParameters['AudioStreamIndex'], '3');
  });

  test('a track the device cannot play as it is converts', () async {
    player.audioFor = (url) => [mainTrack, AudioTrack(position: 1, language: 'spa', codec: 'dts', supported: false)];
    await tuneIntoPart(app.channels.first);
    expect(tuner.converting, isFalse);
    await tuner.pickAudio(tuner.audioTracks[1]);
    await settle();
    expect(tuner.converting, isTrue);
    expect(client.decisions.last.force, isTrue);
  });

  test('the Audio key steps through the tracks and wraps; one track says so', () async {
    await tuneIntoPart(app.channels.first);
    expect(await tuner.nextAudio(), "Audio: English · Director's commentary · Stereo");
    expect(await tuner.nextAudio(), 'Audio: Spanish · Stereo');
    expect(await tuner.nextAudio(), 'Audio: English · Audio Description · Stereo');
    expect(await tuner.nextAudio(), 'Audio: English · Main · Stereo');
    player.audioFor = (_) => [mainTrack];
    await tuner.retune();
    await settle();
    expect(await tuner.nextAudio(), 'Only one audio track');
  });

  test('presses faster than the player switches each step on from the one before', () async {
    await tuneIntoPart(app.channels.first);
    // Two presses before either pick lands.
    final first = tuner.nextAudio(), second = tuner.nextAudio();
    expect(await first, "Audio: English · Director's commentary · Stereo");
    expect(await second, 'Audio: Spanish · Stereo');
    expect(player.audioPlaying!.language, 'spa');
  });

  test('ten channel changes make no audio-track requests', () async {
    await tuneIntoPart(app.channels.first);
    for (var i = 0; i < 10; i++) {
      await tuner.channelUp();
      await settle();
    }
    expect(client.audioRequests, isEmpty);
    expect(client.subtitleRequests, isEmpty);
    expect(player.opens.length, greaterThanOrEqualTo(11));
  });

  test('the audio preferences round-trip and old settings load without them', () {
    const p = PlaybackSettings(audioLanguage: 'spa', audioDescription: true);
    expect(PlaybackSettings.fromJson(p.toJson()), p);
    final old = PlaybackSettings.fromJson(const {'captions': true, 'bitrate': 'original'});
    expect((old.audioLanguage, old.audioDescription), (null, null));
    expect(const PlaybackSettings().toJson().containsKey('audioDescription'), isFalse, reason: 'never chosen is absent');
    expect(p.decidesLike(const PlaybackSettings()), isFalse, reason: 'a share decides by the chosen track');
  });
}

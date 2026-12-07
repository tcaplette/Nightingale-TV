import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/app_state.dart';
import 'package:nightingale_tv/channels/channel.dart';
import 'package:nightingale_tv/channels/schedule.dart';
import 'package:nightingale_tv/l10n/tr.dart';
import 'package:nightingale_tv/playback/caption_size.dart';
import 'package:nightingale_tv/playback/caption_style.dart';
import 'package:nightingale_tv/playback/subtitles.dart';
import 'package:nightingale_tv/playback/tuner.dart';
import 'package:nightingale_tv/server/languages.dart';
import 'package:nightingale_tv/server/media_server.dart';

import 'fake_playback.dart';
import 'fixtures.dart';

const english = SubtitleTrack(id: '2', codec: 'subrip', language: 'eng', position: 0);
const spanish = SubtitleTrack(id: '3', codec: 'subrip', language: 'spa', position: 1);
const frenchFile = SubtitleTrack(id: '0', codec: 'srt', language: 'fre', isExternal: true);
const pgs = SubtitleTrack(id: '4', codec: 'pgssub', language: 'eng', position: 2, burnsWhenConverting: true);

void main() {
  late Directory dir;
  late AppState app;
  late List<String> log;
  late FakeClient client;
  late FakePlayer player;
  late Tuner tuner;
  late DateTime now;

  // Three channels of a day each (lineup-rewrite): All Shows (Echo), 2000s

  // Comedy TV and 2000s Drama TV.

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
    dir = await Directory.systemTemp.createTemp('nightingale_tv_subtitles');
    app = await signedInApp(dir, library);
    log = [];
    client = FakeClient(log, userId: 'u1');
    app.client = client;
    player = FakePlayer(log);
    now = DateTime.now();
    tuner = Tuner(app, player: player, clock: () => now)
      ..prefetch = false
      ..preload = false
      ..sampleEvery = const Duration(hours: 1)
      ..deviceLanguage = () => 'en';
  });

  tearDown(() async {
    tuner.dispose();
    await app.close();
    await app.storage.flush();
    await dir.delete(recursive: true);
  });

  Future<void> settle() => pumpEventQueue();

  Future<void> captionsOn({String? language}) =>
      app.setPlayback(app.settings.playback.copyWith(captions: true, captionLanguage: () => language));

  ChannelSchedule scheduleOf(Channel ch) => app.scheduleFor(ch)! as ChannelSchedule;

  bool inPart(ScheduledProgram seg) =>
      !seg.isBreak && !seg.isCommercial && seg.item != null && seg.duration >= const Duration(minutes: 1);

  /// Tunes [ch] in the middle of a program part (not a break). With
  /// [nextToo], at a moment when the next channel (where Channel Up goes) is
  /// in one too, with another program: which programs line up depends on
  /// the time of day the test runs, a break there has no subtitles to test,
  /// and the same episode there has the subtitle list already known.
  Future<ScheduledProgram> tuneIntoPart(Channel ch, {bool nextToo = false}) async {
    final s = scheduleOf(ch);
    final next = app.channels[(app.channels.indexOf(ch) + 1) % app.channels.length];
    // ...and showing another program: a channel airing the same episode
    // has the same (already known) subtitle tracks.
    bool nextInPart(DateTime t) {
      final n = scheduleOf(next).playbackAt(t);
      return inPart(n) &&
          n.end.difference(t) >= const Duration(minutes: 1) &&
          n.item!.sourceId != s.playbackAt(t).item?.sourceId;
    }

    var seg = s.playbackAt(now);
    for (var i = 0;
        i < 500 && (!inPart(seg) || (nextToo && !nextInPart(seg.start.add(const Duration(seconds: 20)))));
        i++) {
      seg = s.playbackAt(seg.end);
    }
    expect(inPart(seg) && (!nextToo || nextInPart(seg.start.add(const Duration(seconds: 20)))), isTrue,
        reason: 'no moment found with ${nextToo ? 'both channels' : 'the channel'} in a program part');
    now = seg.start.add(const Duration(seconds: 20));
    await tuner.tune(ch);
    await settle();
    return seg;
  }

  group('the app\'s language (app-languages D11)', () {
    tearDown(() => activeLanguage = 'en');

    test('with no caption language set, the app language picks the track', () {
      const german = SubtitleTrack(id: '5', codec: 'subrip', language: 'ger', position: 3);
      expect(chooseSubtitle(const [english, german], preferred: null, device: 'de'), german);
      expect(chooseSubtitle(const [english, german], preferred: null, device: 'en'), english);
      activeLanguage = 'de';
      expect(Tuner(app, player: player, clock: () => now).deviceLanguage(), 'de');
    });

    group('Chinese tracks in the app\'s script (cjk-languages D6)', () {
      const simplified = SubtitleTrack(id: '10', codec: 'subrip', language: 'chi', languageTag: 'zh-Hans', title: 'Chinese (Simplified)', position: 0);
      const traditional = SubtitleTrack(id: '11', codec: 'subrip', language: 'chi', title: 'Chinese (Traditional)', position: 1);
      const taiwan = SubtitleTrack(id: '12', codec: 'subrip', language: 'chi', languageTag: 'zh-TW', position: 2);
      const hongKong = SubtitleTrack(id: '13', codec: 'subrip', language: 'chi', languageTag: 'zh-HK', position: 3);
      const cantonese = SubtitleTrack(id: '14', codec: 'subrip', language: 'yue', position: 4);
      const untagged = SubtitleTrack(id: '15', codec: 'subrip', language: 'chi', languageTag: 'chi', position: 5);
      const titledSimplified = SubtitleTrack(id: '16', codec: 'subrip', language: 'chi', title: '简体中文', position: 6);

      test('Traditional over Simplified', () {
        expect(chooseSubtitle(const [simplified, traditional], device: 'zh-Hant'), traditional);
        expect(chooseSubtitle(const [titledSimplified, taiwan], device: 'zh-Hant'), taiwan);
      });

      test('Simplified over Traditional', () {
        expect(chooseSubtitle(const [traditional, simplified], device: 'zh-Hans'), simplified);
        expect(chooseSubtitle(const [taiwan, titledSimplified], device: 'zh-Hans'), titledSimplified);
      });

      test('Hong Kong, then Traditional, then Cantonese', () {
        expect(chooseSubtitle(const [simplified, taiwan, cantonese, hongKong], device: 'zh-Hant-HK'), hongKong);
        expect(chooseSubtitle(const [simplified, cantonese, taiwan], device: 'zh-Hant-HK'), taiwan);
        expect(chooseSubtitle(const [english, simplified, cantonese], device: 'zh-Hant-HK'), cantonese);
        expect(chooseSubtitle(const [english, untagged, cantonese], device: 'zh-Hant-HK'), cantonese);
      });

      test('an untagged Chinese track before the other script, and still chosen alone', () {
        expect(chooseSubtitle(const [simplified, untagged], device: 'zh-Hant'), untagged);
        expect(chooseSubtitle(const [traditional, untagged], device: 'zh-Hans'), untagged);
        expect(chooseSubtitle(const [english, untagged], device: 'zh-Hans'), untagged);
        expect(chooseSubtitle(const [english, untagged], device: 'zh-Hant-HK'), untagged);
      });

      test('a set caption language of Chinese also goes by script', () {
        expect(chooseSubtitle(const [simplified, traditional], preferred: 'chi', device: 'zh-Hant'), traditional);
      });

      test('other app languages keep the server\'s order', () {
        expect(chooseSubtitle(const [traditional, simplified], preferred: 'chi', device: 'en'), traditional);
      });
    });

    test('language names follow the app language', () {
      expect(languageName('ger'), 'German');
      activeLanguage = 'fr';
      expect(languageName('ger'), 'Allemand');
      expect(languageName('de'), 'Allemand');
      expect(languageName('zzz'), 'ZZZ');
      activeLanguage = 'ja';
      expect(languageName('ger'), 'ドイツ語');
      activeLanguage = 'zh-Hant-HK';
      expect(languageName('ger'), '德文');
    });

    test('an Arabic profile: the Arabic track, named in Arabic (arabic-language)', () {
      const arabic = SubtitleTrack(id: '20', codec: 'subrip', language: 'ara', position: 4);
      expect(chooseSubtitle(const [english, arabic], preferred: null, device: 'ar'), arabic);
      activeLanguage = 'ar';
      expect(Tuner(app, player: player, clock: () => now).deviceLanguage(), 'ar');
      expect(languageName('eng'), 'الإنجليزية');
      expect(languageName('ara'), 'العربية');
      expect(languageName('ar'), 'العربية');
    });
  });

  test('captions off: channel surfing asks for no subtitles at all', () async {
    client.subtitlesFor = (_) => const [english];
    for (var i = 0; i < 10; i++) {
      await tuner.channelUp();
      await settle();
    }
    expect(player.opens, isNotEmpty);
    expect(client.subtitleRequests, isEmpty);
    expect(player.subtitles, isNull);
  });

  test("captions on: the picture doesn't wait for the track list; the track goes on when it arrives", () async {
    await captionsOn(language: 'spa');
    client.subtitlesFor = (_) => const [english, spanish];
    final hold = client.holdSubtitles = Completer<void>();
    final part = await tuneIntoPart(app.channels.first);
    expect(player.opens, hasLength(1), reason: 'opened without the list');
    expect(player.subtitles, isNull);
    hold.complete();
    await settle();
    expect(client.subtitleRequests, [part.item!.sourceId]);
    expect(player.subtitles, const EmbeddedSubtitle(1, language: 'spa'));
    expect(tuner.shownSubtitle, spanish);
  });

  test('one request per item per session, and a known list goes on with the open', () async {
    await captionsOn();
    client.subtitlesFor = (_) => const [english];
    final ch = app.channels.first;
    final part = await tuneIntoPart(ch, nextToo: true);
    await tuner.channelUp();
    await settle();
    await tuner.tune(ch);
    await settle();
    expect(client.subtitleRequests.where((id) => id == part.item!.sourceId), hasLength(1));
    expect(player.openSubtitles.last, const EmbeddedSubtitle(0, language: 'eng'),
        reason: 'the second open knew the list');
  });

  test('an external track loads beside the stream from the server, auth in headers', () async {
    await captionsOn(language: 'fre');
    client.subtitlesFor = (_) => const [english, frenchFile];
    final part = await tuneIntoPart(app.channels.first);
    final side = player.subtitles! as SideLoadedSubtitle;
    final id = part.item!.sourceId;
    expect(side.uri.path, '/Videos/$id/$id/Subtitles/0/0/Stream.srt');
    expect(side.headers['Authorization'], contains('Token="t"'));
    expect(side.uri.queryParameters.keys.map((k) => k.toLowerCase()), isNot(contains('api_key')));
    expect(side.format, 'srt');
  });

  test('converting: a text track loads timed to the join; an image track is burned in', () async {
    await app.setPlayback(const PlaybackSettings(transcodeIfNeeded: true, maxKbps: 4000, captions: true, captionsChosen: true));
    client.subtitlesFor = (_) => const [english];
    final part = await tuneIntoPart(app.channels.first, nextToo: true);
    // Captions came on after the open (the list wasn't known).
    final side = player.subtitles! as SideLoadedSubtitle;
    final join = part.positionAt(now);
    expect(side.uri.path, endsWith('/Subtitles/2/${join.inMicroseconds * 10}/Stream.vtt'));
    expect(player.opens.last.url.queryParameters.containsKey('SubtitleStreamIndex'), isFalse);

    // An image track has to be drawn in by the server: the conversion opens
    // again where it is, burning it.
    client.subtitlesFor = (_) => const [pgs];
    await tuner.channelUp();
    await settle();
    final opens = player.opens.length;
    final burned = player.opens.last.url;
    expect(burned.queryParameters['SubtitleStreamIndex'], '4', reason: 'opened ${player.opens.length} times; $opens');
    expect(burned.queryParameters['SubtitleMethod'], 'Encode');
    expect(player.subtitles, isNull, reason: "it's in the picture");

    // Off: the burn goes, so the conversion opens again without it.
    await tuner.toggleCaptions();
    await settle();
    expect(player.opens.length, opens + 1);
    expect(player.opens.last.url.queryParameters.containsKey('SubtitleStreamIndex'), isFalse);
  });

  test('captionsBurnedIn: while a conversion draws the track in', () async {
    await app.setPlayback(const PlaybackSettings(transcodeIfNeeded: true, maxKbps: 4000, captions: true, captionsChosen: true));
    client.subtitlesFor = (_) => const [pgs];
    await tuneIntoPart(app.channels.first);
    expect(tuner.captionsBurnedIn, isTrue);
    await tuner.toggleCaptions();
    await settle();
    expect(tuner.captionsBurnedIn, isFalse);
  });

  test('not burned in: direct play, or a text track while converting', () async {
    client.subtitlesFor = (_) => const [pgs];
    await captionsOn();
    await tuneIntoPart(app.channels.first, nextToo: true);
    expect(tuner.captionsBurnedIn, isFalse);
    await app.setPlayback(const PlaybackSettings(transcodeIfNeeded: true, maxKbps: 4000, captions: true, captionsChosen: true));
    client.subtitlesFor = (_) => const [english];
    await tuner.channelUp();
    await settle();
    expect(tuner.converting, isTrue);
    expect(tuner.captionsBurnedIn, isFalse);
  });

  test('the size in force reaches the player, at the start and on a change', () async {
    expect(player.captionSizes, [CaptionSize.medium]);
    await app.setPlayback(app.settings.playback.copyWith(captionSize: () => CaptionSize.large));
    expect(player.captionSizes, [CaptionSize.medium, CaptionSize.large]);
  });

  test('the style in force reaches the player, at the start and on a change', () async {
    expect(player.captionLooks, [CaptionLook.standard]);
    await app.setPlayback(app.settings.playback.copyWith(captionStyle: () => const CaptionStyle(CaptionPreset.yellowOnBlack)));
    expect(player.captionLooks.last, CaptionStyle(CaptionPreset.yellowOnBlack).resolve(null));
    expect(player.captionSizes, [CaptionSize.medium], reason: 'the size is its own setting');
  });

  test('C / CC: on by the saved language, with the toast naming it; off', () async {
    client.subtitlesFor = (_) => const [english, spanish];
    await app.setPlayback(app.settings.playback.copyWith(captionLanguage: () => 'spa'));
    await tuneIntoPart(app.channels.first);
    expect(await tuner.toggleCaptions(), 'Captions on: Spanish');
    expect(player.subtitles, const EmbeddedSubtitle(1, language: 'spa'));
    expect(app.settings.playback.captions, isTrue);
    expect(await tuner.toggleCaptions(), 'Captions off');
    expect(player.subtitles, isNull);
    expect(app.settings.playback.captionLanguage, 'spa', reason: 'Off keeps the language');
  });

  group('following the system\'s Captions switch and language (caption-style D4)', () {
    test('switch on with Spanish: captions on, the Spanish track, for a profile that never chose', () async {
      app.systemCaptionsEnabled = true;
      app.systemCaptionLanguage = 'spa';
      client.subtitlesFor = (_) => const [english, spanish];
      await tuneIntoPart(app.channels.first);
      await settle();
      expect(tuner.captions, isTrue);
      expect(player.subtitles, const EmbeddedSubtitle(1, language: 'spa'));
      expect(app.settings.playback.captionsChosen, isFalse, reason: 'nothing chosen, nothing saved');
    });

    test('CC off wins over the switch, after a restart too', () async {
      app.systemCaptionsEnabled = true;
      client.subtitlesFor = (_) => const [english, spanish];
      await tuneIntoPart(app.channels.first);
      expect(await tuner.toggleCaptions(), 'Captions off');
      expect(player.subtitles, isNull);
      expect(app.settings.playback.captionsChosen, isTrue);
      await app.storage.flush();
      final again = AppState(app.storage);
      await again.start();
      again.systemCaptionsEnabled = true;
      expect(again.captionsOn, isFalse, reason: 'the profile\'s own choice');
      await again.close();
    });

    test('a profile saved before this change follows the switch until it turns captions off', () async {
      final json = (await app.storage.readJson('settings.json'))! as Map<String, Object?>;
      json['playback'] = {'transcodeIfNeeded': false, 'bitrate': 'original', 'captions': false};
      await app.storage.writeJson('settings.json', json);
      await app.reloadSynced({'settings.json'});
      expect(app.settings.playback.captionsChosen, isFalse);
      app.systemCaptionsEnabled = true;
      expect(app.captionsOn, isTrue);
      client.subtitlesFor = (_) => const [english, spanish];
      await tuneIntoPart(app.channels.first);
      await settle();
      expect(player.subtitles, const EmbeddedSubtitle(0, language: 'eng'), reason: 'the device language');
      await tuner.toggleCaptions();
      expect(app.captionsOn, isFalse);
    });

    test('the switch turned on while away: what plays follows on return', () async {
      client.subtitlesFor = (_) => const [english, spanish];
      await tuneIntoPart(app.channels.first);
      await settle();
      expect(player.subtitles, isNull);
      app.systemCaptionsEnabled = true;
      app.systemCaptionLanguage = 'spa';
      app.notifyListeners();
      await settle();
      expect(player.subtitles, const EmbeddedSubtitle(1, language: 'spa'));
    });

    test('Linux: off, as before', () async {
      await app.readSystemCaptions();
      expect(app.captionsOn, isFalse);
      client.subtitlesFor = (_) => const [english, spanish];
      await tuneIntoPart(app.channels.first);
      await settle();
      expect(player.subtitles, isNull);
    });
  });

  test('C on a program without subtitles says so', () async {
    await tuneIntoPart(app.channels.first);
    expect(await tuner.toggleCaptions(), 'Captions on: no subtitles for this program');
    expect(player.subtitles, isNull);
  });

  test("the picker's track is saved as the language and carries to the next program", () async {
    client.subtitlesFor = (_) => const [english, spanish];
    await tuneIntoPart(app.channels.first, nextToo: true);
    expect(await tuner.loadSubtitleTracks(), const [english, spanish]);
    await tuner.pickSubtitle(spanish);
    expect((app.settings.playback.captions, app.settings.playback.captionLanguage), (true, 'spa'));
    expect(player.subtitles, const EmbeddedSubtitle(1, language: 'spa'));

    // Another channel's program, its Spanish track listed first.
    client.subtitlesFor = (_) => const [
          SubtitleTrack(id: '5', codec: 'subrip', language: 'spa', position: 0),
          SubtitleTrack(id: '6', codec: 'subrip', language: 'eng', position: 1, isDefault: true),
        ];
    await tuner.channelUp();
    await settle();
    expect(player.subtitles, const EmbeddedSubtitle(0, language: 'spa'));

    await tuner.pickSubtitle(null);
    expect((app.settings.playback.captions, app.settings.playback.captionLanguage), (false, 'spa'));
    expect(player.subtitles, isNull);
  });

  test('the next segment is preloaded with its subtitles', () async {
    tuner.preload = true;
    await captionsOn();
    client.subtitlesFor = (_) => const [english];
    final ch = app.channels.first;
    final s = scheduleOf(ch);
    // Near the end of a segment whose next one plays from a file.
    var seg = s.playbackAt(now);
    for (var i = 0;
        i < 100 && (seg.item == null || s.playbackAt(seg.end).item == null || s.playbackAt(seg.end).duration < const Duration(seconds: 10));
        i++) {
      seg = s.playbackAt(seg.end);
    }
    final next = s.playbackAt(seg.end);
    // The next item's tracks known already (it was watched this session).
    now = next.start.add(const Duration(seconds: 2));
    await tuner.tune(ch);
    await settle();
    expect(client.subtitleRequests, contains(next.item!.sourceId));
    now = seg.end.subtract(const Duration(seconds: 20));
    await tuner.retune();
    await settle();
    expect(player.queued, isNotNull);
    expect(player.queuedSubtitles, isNotNull);
  });
}

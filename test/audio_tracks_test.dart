import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/playback/audio_tracks.dart';

AudioTrack track(int position, String? language,
        {bool isDefault = false,
        bool commentary = false,
        bool description = false,
        String? title,
        int? channels}) =>
    AudioTrack(
        position: position,
        language: language,
        title: title,
        channels: channels,
        isDefault: isDefault,
        isCommentary: commentary,
        isDescription: description);

/// The shared test vectors (audio-tracks D3), as Android's AudioChoiceTest
/// reads them.
List<Map<String, Object?>> audioChoiceCases() {
  final json = jsonDecode(File('test/fixtures/audio_choice_cases.json').readAsStringSync()) as Map<String, Object?>;
  return (json['cases'] as List).cast<Map<String, Object?>>();
}

void main() {
  group('automatic choice (audio-tracks spec)', () {
    test('commentary flagged default: the main audio plays', () {
      final tracks = [track(0, 'eng', isDefault: true, commentary: true), track(1, 'eng')];
      expect(chooseAudio(tracks)!.position, 1);
    });

    test('preferred language: Spanish over the default English', () {
      final tracks = [track(0, 'eng', isDefault: true), track(1, 'spa')];
      expect(chooseAudio(tracks, preferred: 'spa')!.position, 1);
    });

    test('no preference: the default-flagged French', () {
      final tracks = [track(0, 'eng'), track(1, 'fre', isDefault: true)];
      expect(chooseAudio(tracks)!.position, 1);
    });

    test('audio description on: the described track', () {
      final tracks = [track(0, 'eng', isDefault: true), track(1, 'eng', description: true)];
      expect(chooseAudio(tracks, description: true)!.position, 1);
      expect(chooseAudio(tracks)!.position, 0);
    });

    test('nothing but commentary and description left: they are used', () {
      expect(chooseAudio([track(0, 'eng', commentary: true)])!.position, 0);
      expect(chooseAudio(const []), isNull);
    });
  });

  group('a pick', () {
    final tracks = [track(0, 'eng', isDefault: true), track(1, 'eng', commentary: true), track(2, 'spa')];

    test('matches by position', () {
      expect(chooseAudio(tracks, picked: const AudioPick(1, language: 'eng'))!.position, 1);
    });

    test('then by language when the position holds another language', () {
      expect(chooseAudio(tracks, picked: const AudioPick(0, language: 'spa'))!.position, 2);
      expect(chooseAudio(tracks, picked: const AudioPick(9, language: 'spa'))!.position, 2);
    });

    test('that matches nothing: the automatic choice', () {
      expect(chooseAudio(tracks, picked: const AudioPick(9, language: 'jpn'))!.position, 0);
    });
  });

  group('track labels', () {
    test('a plain track', () {
      expect(audioLabel(track(0, 'spa', channels: 6)), 'Spanish · 5.1');
    });

    test('a titled commentary', () {
      expect(audioLabel(track(0, 'eng', channels: 2, title: "Director's commentary", commentary: true)),
          "English · Director's commentary · Stereo");
    });

    test('a flagged commentary without a title', () {
      final t = track(1, 'eng', channels: 2, commentary: true);
      expect(t.isCommentary, isTrue);
      expect(audioLabel(t), 'English · Commentary · Stereo');
    });

    test('a described track without a title', () {
      expect(audioLabel(track(0, 'eng', channels: 6, description: true)), 'English · Audio description · 5.1');
    });

    test('a title that says the layout or the language adds nothing again', () {
      expect(audioLabel(track(0, 'eng', channels: 6, title: 'Surround 5.1')), 'English · Surround 5.1');
      expect(audioLabel(track(0, 'eng', channels: 2, title: 'English')), 'English · Stereo');
      expect(audioLabel(track(0, 'eng', channels: 1, title: 'Mono mix')), 'English · Mono mix');
    });

    test('no language', () {
      expect(audioLabel(track(0, null, channels: 2)), 'Unknown language · Stereo');
      expect(audioLabel(track(0, null)), 'Unknown language');
    });
  });

  group('recognizing commentary and audio description', () {
    test('a title without a flag', () {
      expect(track(0, 'eng', title: 'Audio Description').isDescription, isTrue);
      expect(track(0, 'eng', title: 'Commentary with the cast').isCommentary, isTrue);
    });

    test('commentary words in each language', () {
      for (final title in [
        'Commentary', 'Kommentar des Regisseurs', 'Commentaire audio', 'Comentario del director', 'Comentário',
        'Commento del regista', 'オーディオコメンタリー', '导演评论', '導演評論',
      ]) {
        expect(isCommentaryTitle(title), isTrue, reason: title);
      }
      expect(isCommentaryTitle('Main'), isFalse);
      expect(isCommentaryTitle(null), isFalse);
    });

    test('audio description words in each language', () {
      for (final title in [
        'Audio Description', 'Descriptive Video Service', 'Described video', 'DVS', 'English AD', 'AD',
        'Audiodeskription', 'Hörfilm', 'Audiodescription', 'Audiodescripción', 'Audiodescrizione', 'Audiodescrição',
        '音声解説', '口述影像', '音频描述',
      ]) {
        expect(isDescriptionTitle(title), isTrue, reason: title);
      }
    });

    test('AD only as a whole word', () {
      for (final title in ['Ladder', 'Adventure mix', 'Headphones', 'Made for TV', 'Dolby Digital']) {
        expect(isDescriptionTitle(title), isFalse, reason: title);
      }
      expect(isDescriptionTitle('Stereo (AD)'), isTrue);
      expect(isDescriptionTitle('ad'), isTrue);
    });

    test('a described commentary counts as description only', () {
      final t = track(0, 'eng', commentary: true, description: true);
      expect(t.isDescription, isTrue);
      expect(t.isCommentary, isFalse);
    });
  });

  test('JSON round trip keeps the source flags', () {
    final t = AudioTrack(
        position: 2,
        serverId: '7',
        language: 'en-US',
        title: 'Main',
        channels: 6,
        codec: 'ac3',
        isDefault: true,
        isCommentary: true,
        selected: true);
    final back = AudioTrack.fromJson(t.toJson());
    expect(back, t);
    expect(back.language, 'eng');
    expect(back.languageTag, 'en-US');
  });

  group('shared test vectors (audio-tracks D3)', () {
    final cases = audioChoiceCases();

    test('at least 20 cases', () => expect(cases.length, greaterThanOrEqualTo(20)));

    for (final c in cases) {
      test(c['name']! as String, () {
        final tracks = [
          for (final (i, t) in (c['tracks'] as List).cast<Map<String, Object?>>().indexed) AudioTrack.fromJson(t, position: i)
        ];
        final picked = c['picked'] as Map<String, Object?>?;
        final chosen = chooseAudio(tracks,
            preferred: c['preferred'] as String?,
            description: c['description'] == true,
            picked: picked == null ? null : AudioPick.fromJson(picked));
        expect(chosen?.position, c['expect']);
      });
    }
  });
}

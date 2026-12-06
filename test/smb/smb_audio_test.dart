// Audio tracks on SMB shares (audio-tracks D5, D6): what a probe reads of
// each track, probes made before that, and conversions of the chosen track.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/convert/conversion.dart';
import 'package:nightingale_tv/convert/device_fit.dart';
import 'package:nightingale_tv/playback/android_device_profile.dart';
import 'package:nightingale_tv/playback/audio_tracks.dart';
import 'package:nightingale_tv/server/smb/smb_probe.dart';

import '../media_files.dart';

void main() {
  group('probe', () {
    test("ffprobe's answer for the Audio Test clip: languages, titles and flags", () async {
      if (Process.runSync('which', ['ffprobe']).exitCode != 0) return markTestSkipped('ffprobe is not installed');
      final clips = await audioTestVideos();
      Future<SmbProbe> probe(File f) async {
        // As FfmpegPrograms.probe asks.
        final r = await Process.run(
            'ffprobe', ['-v', 'error', '-show_format', '-show_streams', '-show_chapters', '-of', 'json', '-i', f.path]);
        expect(r.exitCode, 0, reason: '${r.stderr}');
        return SmbProbe.parse(jsonDecode(r.stdout as String) as Map<String, Object?>, size: 1, modified: 1);
      }

      final p = await probe(clips.audioTest);
      expect([for (final t in p.audioTracks) (t.position, t.language, t.title, t.isDefault, t.isCommentary, t.isDescription)], [
        (0, 'eng', 'Main', true, false, false),
        (1, 'eng', "Director's commentary", false, true, false),
        (2, 'spa', null, false, false, false),
        (3, 'eng', 'Audio Description', false, false, true),
      ]);
      expect(p.audioDetails, isTrue);
      expect(p.staleAudio, isFalse);
      final first = await probe(clips.commentaryFirst);
      expect(first.audio.first.isCommentary, isTrue, reason: 'the comment disposition');
      expect(chooseAudio(first.audioTracks)!.position, 1);
    });

    test('JSON keeps what is set, and only that', () {
      const p = SmbProbe(size: 5, modified: 6, audio: [
        ProbeAudio(codec: 'aac', channels: 2, language: 'eng', tag: 'en', title: 'Main', isDefault: true),
        ProbeAudio(codec: 'ac3', channels: 6, isCommentary: true),
        ProbeAudio(codec: 'aac', isDescription: true),
        ProbeAudio(codec: 'aac'),
      ], audioDetails: true);
      final json = p.toJson();
      expect(json['audio'], [
        ['aac', 2, {'lang': 'eng', 'tag': 'en', 'title': 'Main', 'default': true}],
        ['ac3', 6, {'comment': true}],
        ['aac', 2, {'ad': true}],
        ['aac', 2],
      ]);
      expect(json['audioDetails'], isTrue);
      final back = SmbProbe.fromJson(jsonDecode(jsonEncode(json)) as Map<String, Object?>);
      expect([for (final a in back.audio) a.toJson()], json['audio']);
      expect(back.audioDetails, isTrue);
      // One track: nothing to choose, so nothing more is written.
      const one = SmbProbe(size: 1, modified: 1, audio: [ProbeAudio(codec: 'aac')], audioDetails: true);
      expect(one.toJson().containsKey('audioDetails'), isFalse);
    });

    test('a probe saved before audio details loads, and several tracks make it stale', () {
      final old = SmbProbe.fromJson(const {
        'size': 10,
        'm': 20,
        'audio': [
          ['dts', 6],
          ['ac3', 6],
        ],
      });
      expect([for (final a in old.audio) (a.codec, a.channels, a.language, a.isDefault)], [('dts', 6, null, false), ('ac3', 6, null, false)]);
      expect(old.staleAudio, isTrue);
      final single = SmbProbe.fromJson(const {
        'size': 10,
        'm': 20,
        'audio': [
          ['aac', 2],
        ],
      });
      expect(single.staleAudio, isFalse, reason: 'one track: kept');
    });

    test('a scan reads files never read, changed, or with a stale multi-track probe', () {
      final stale = SmbProbe.fromJson(const {
        'size': 10,
        'm': 20,
        'audio': [
          ['aac', 2],
          ['aac', 2],
        ],
      });
      final single = SmbProbe.fromJson(const {
        'size': 10,
        'm': 20,
        'audio': [
          ['aac', 2],
        ],
      });
      const fresh = SmbProbe(size: 10, modified: 20, audio: [ProbeAudio(codec: 'aac'), ProbeAudio(codec: 'aac')], audioDetails: true);
      expect(SmbProbe.wanted(null, size: 10, modified: 20), isTrue);
      expect(SmbProbe.wanted(stale, size: 10, modified: 20), isTrue);
      expect(SmbProbe.wanted(single, size: 10, modified: 20), isFalse);
      expect(SmbProbe.wanted(fresh, size: 10, modified: 20), isFalse);
      expect(SmbProbe.wanted(fresh, size: 11, modified: 20), isTrue, reason: 'changed');
    });
  });

  group('conversion', () {
    test('maps the chosen track, optional, and the request carries it', () {
      const spec = ConversionSpec(copyVideo: true, audio: 2, job: 'j');
      final args = spec.arguments('/in.mkv', encoder: ConversionEncoder.x264);
      final maps = [for (final (i, a) in args.indexed) if (a == '-map') args[i + 1]];
      expect(maps, ['0:v:0', '0:a:2?']);
      expect(spec.toQuery()['au'], '2');
      // A paired TV reads the same request.
      final helper = ConversionSpec.fromQuery(spec.toQuery());
      expect(helper.audio, 2);
      expect(helper.arguments('/in.mkv', encoder: ConversionEncoder.x264), contains('0:a:2?'));
      // The first track isn't written.
      expect(const ConversionSpec(job: 'j').toQuery().containsKey('au'), isFalse);
      expect(ConversionSpec.fromQuery(const {}).audio, 0);
    });

    test('a DTS commentary first and an AC-3 main track on a TV without DTS: plays as it is', () {
      const avc = VideoDecoderCaps(codec: 'h264', profiles: ['high', 'main'], maxWidth: 1920, maxHeight: 1080, maxFps: 60);
      final tv = androidDeviceProfile(const DeviceCapabilities(video: [avc], audio: {'aac', 'ac3'}));
      const p = SmbProbe(
        size: 1,
        modified: 1,
        duration: Duration(minutes: 1),
        container: 'matroska,webm',
        video: ProbeVideo(codec: 'h264', profile: 'high', width: 1920, height: 1080, fps: 23.976, bitDepth: 8),
        audio: [
          ProbeAudio(codec: 'dts', channels: 6, language: 'eng', title: 'Commentary', isDefault: true, isCommentary: true),
          ProbeAudio(codec: 'ac3', channels: 6, language: 'eng'),
        ],
        audioDetails: true,
      );
      final chosen = chooseAudio(p.audioTracks)!.position;
      expect(chosen, 1);
      expect(DeviceFit.decide(p, 'mkv', tv, audio: chosen), FitMethod.direct, reason: 'the AC-3 main plays');
      expect(DeviceFit.decide(p, 'mkv', tv), FitMethod.directStream, reason: 'the DTS commentary would convert');
      expect(DeviceFit.keepsAudio(p, tv, audio: 0), isFalse);
    });
  });
}

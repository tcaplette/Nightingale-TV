import 'package:flutter/material.dart';

import '../l10n/tr.dart';
import '../playback/audio_tracks.dart';
import '../playback/tuner.dart';
import '../server/languages.dart';
import '../theme/tv_theme.dart';
import 'widgets/tv_focus.dart';

/// Whether the Audio button can be pressed: not on a YouTube channel, where
/// YouTube chooses the audio (audio-tracks, as Quality).
bool audioAvailable(Tuner tuner) => tuner.channel?.isYouTube != true;

/// The Audio button's label: "Audio: English" (the track playing's
/// language), or "Audio" before the tracks are known.
String audioButtonLabel(Tuner tuner) {
  final playing = tuner.audioTracks.where((t) => t.selected).firstOrNull;
  if (playing == null) return tr.audioButton;
  return tr.audioValue(languageName(playing.language) ?? tr.unknownLanguage);
}

/// The audio picker (audio-tracks, "Audio picker"), modelled on the
/// captions picker: every audio track of the program on screen, labelled
/// by [audioLabel], focus on the one playing. With one track, it's shown
/// selected with a disabled "Only one audio track" row. Choosing a track
/// plays it as a pick (Tuner.pickAudio) and closes the picker. D-pad,
/// pointer and touch all work it (TvToggle rows). True when a track was
/// chosen.
Future<bool> showAudioPicker(BuildContext context, Tuner tuner) async {
  if (!audioAvailable(tuner)) return false;
  final chosen = await showDialog<AudioTrack>(
    context: context,
    barrierColor: Colors.black87,
    builder: (context) => ListenableBuilder(listenable: tuner, builder: (context, _) => _AudioDialog(tuner: tuner)),
  );
  if (chosen == null) return false;
  await tuner.pickAudio(chosen);
  return true;
}

class _AudioDialog extends StatelessWidget {
  const _AudioDialog({required this.tuner});

  final Tuner tuner;

  @override
  Widget build(BuildContext context) {
    final g = context.guide;
    final tracks = tuner.audioTracks;
    final playing = tracks.where((t) => t.selected).firstOrNull ?? tracks.firstOrNull;
    final rows = <Widget>[];
    void row(Widget child) => rows.addAll([Align(alignment: AlignmentDirectional.centerStart, child: child), const SizedBox(height: 10)]);
    for (final t in tracks) {
      row(TvToggle(
        key: ValueKey('audio-track-${t.position}'),
        label: audioLabel(t),
        radio: true,
        on: identical(t, playing),
        autofocus: identical(t, playing),
        // The one track: nothing else to choose.
        onPressed: tracks.length < 2 ? null : () => Navigator.pop(context, t),
      ));
    }
    if (tracks.length < 2) row(TvToggle(label: tr.audioOnlyOne, radio: true, on: false, onPressed: null));

    return Dialog(
      backgroundColor: g.panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(g.radius * 2),
        side: BorderSide(color: g.cellBorder, width: 2),
      ),
      child: Padding(
        padding: EdgeInsets.all(dialogPadding(context)),
        child: SizedBox(
          width: dialogWidth(context, 1040, padding: dialogPadding(context)),
          // Scrolls on every platform: a disc rip can have a dozen tracks.
          child: SingleChildScrollView(
            child: FocusTraversalGroup(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr.audioButton, style: g.display(48, weight: FontWeight.w800)),
                  const SizedBox(height: 24),
                  ...rows,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

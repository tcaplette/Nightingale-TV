import 'package:flutter/foundation.dart';

import '../l10n/tr.dart';
import '../server/languages.dart';

/// One audio track of a program (audio-tracks spec), from its server's
/// playback decision, a share's probe, or the player's own list.
@immutable
class AudioTrack {
  /// [isCommentary] and [isDescription] are the file's or server's flags;
  /// a title that names either counts too (`isCommentaryTitle`,
  /// `isDescriptionTitle`).
  AudioTrack({
    required this.position,
    this.serverId,
    this.source,
    String? language,
    String? languageTag,
    this.title,
    this.channels,
    this.codec,
    this.isDefault = false,
    bool isCommentary = false,
    bool isDescription = false,
    this.selected = false,
    this.supported = true,
  })  : language = normalizeLanguage(language ?? languageTag),
        languageTag = languageTag ?? language,
        commentaryFlag = isCommentary,
        descriptionFlag = isDescription,
        isDescription = isDescription || isDescriptionTitle(title),
        isCommentary = !(isDescription || isDescriptionTitle(title)) && (isCommentary || isCommentaryTitle(title));

  /// Its place among the file's audio tracks, 0 for the first: the order
  /// players list them in, and what a direct conversion maps.
  final int position;

  /// The server's id for it: the stream index on Jellyfin and Emby, the
  /// stream id on Plex. Null from a player's or a probe's list.
  final String? serverId;

  /// What the server's selection names besides the item: the part on Plex.
  final String? source;

  /// ISO 639-2/B (`eng`), null when unknown.
  final String? language;

  /// The language as the source wrote it (`en-US`, `spa`).
  final String? languageTag;
  final String? title;
  final int? channels;

  /// Lower case, in the source's words (`aac`, `ac3`, `dts`, `audio/mp4a-latm`).
  final String? codec;
  final bool isDefault;

  /// The flags as the source gave them, before the title was read.
  final bool commentaryFlag;
  final bool descriptionFlag;

  /// A commentary track: flagged, or titled so. A track that is also
  /// audio description counts as description only.
  final bool isCommentary;

  /// An audio description track (for the visually impaired): flagged, or
  /// titled so.
  final bool isDescription;

  /// The track the player is playing (a player's list only).
  final bool selected;

  /// The device plays it as it is (false only in ExoPlayer's list, for a
  /// codec it can't decode or pass through): picking it converts.
  final bool supported;

  /// A regular track: neither commentary nor audio description.
  bool get isRegular => !isCommentary && !isDescription;

  AudioTrack copyWith({bool? selected, int? position}) => AudioTrack(
        position: position ?? this.position,
        serverId: serverId,
        source: source,
        language: language,
        languageTag: languageTag,
        title: title,
        channels: channels,
        codec: codec,
        isDefault: isDefault,
        isCommentary: commentaryFlag,
        isDescription: descriptionFlag,
        selected: selected ?? this.selected,
        supported: supported,
      );

  /// Its fields as the shared test vectors and the Android channel write
  /// them (flags as the source gave them).
  Map<String, Object?> toJson() => {
        'position': position,
        if (serverId != null) 'serverId': serverId,
        if (source != null) 'source': source,
        if (languageTag != null) 'language': languageTag,
        if (title != null) 'title': title,
        if (channels != null) 'channels': channels,
        if (codec != null) 'codec': codec,
        if (isDefault) 'default': true,
        if (commentaryFlag) 'commentary': true,
        if (descriptionFlag) 'description': true,
        if (selected) 'selected': true,
        if (!supported) 'supported': false,
      };

  /// [toJson]'s fields; [position] when the map has none.
  factory AudioTrack.fromJson(Map<String, Object?> json, {int position = 0}) => AudioTrack(
        position: (json['position'] as num?)?.toInt() ?? position,
        serverId: json['serverId']?.toString(),
        source: json['source']?.toString(),
        language: json['language'] as String?,
        title: _text(json['title']),
        channels: (json['channels'] as num?)?.toInt(),
        codec: (json['codec'] as String?)?.toLowerCase(),
        isDefault: json['default'] == true,
        isCommentary: json['commentary'] == true,
        isDescription: json['description'] == true,
        selected: json['selected'] == true,
        supported: json['supported'] != false,
      );

  static String? _text(Object? v) => v is String && v.trim().isNotEmpty ? v.trim() : null;

  @override
  bool operator ==(Object other) =>
      other is AudioTrack &&
      other.position == position &&
      other.serverId == serverId &&
      other.source == source &&
      other.languageTag == languageTag &&
      other.title == title &&
      other.channels == channels &&
      other.codec == codec &&
      other.isDefault == isDefault &&
      other.commentaryFlag == commentaryFlag &&
      other.descriptionFlag == descriptionFlag &&
      other.selected == selected &&
      other.supported == supported;

  @override
  int get hashCode => Object.hash(position, serverId, source, languageTag, title, channels, codec, isDefault, commentaryFlag,
      descriptionFlag, selected, supported);

  @override
  String toString() => 'audio #$position ${language ?? '-'}${title == null ? '' : ' "$title"'}'
      '${isCommentary ? ' commentary' : ''}${isDescription ? ' description' : ''}${isDefault ? ' default' : ''}'
      '${selected ? ' selected' : ''}';
}

/// A track picked for one program (audio-tracks D4): its place and
/// language, which a list from another source is matched by.
@immutable
class AudioPick {
  const AudioPick(this.position, {this.language});

  AudioPick.of(AudioTrack track)
      : position = track.position,
        language = track.language;

  final int position;
  final String? language;

  Map<String, Object?> toJson() => {'position': position, if (language != null) 'language': language};

  factory AudioPick.fromJson(Map<String, Object?> json) =>
      AudioPick((json['position'] as num).toInt(), language: json['language'] as String?);

  @override
  bool operator ==(Object other) => other is AudioPick && other.position == position && other.language == language;

  @override
  int get hashCode => Object.hash(position, language);

  @override
  String toString() => 'pick #$position ${language ?? '-'}';
}

/// What a player chooses an audio track by (audio-tracks D3): the
/// profile's preferred language, its Audio description preference, and a
/// per-program pick.
@immutable
class AudioRule {
  const AudioRule({this.preferred, this.description = false, this.picked});

  /// The preferred language (any code `normalizeLanguage` reads).
  final String? preferred;
  final bool description;
  final AudioPick? picked;

  /// [tracks]' choice under this rule.
  AudioTrack? choose(List<AudioTrack> tracks) =>
      chooseAudio(tracks, preferred: preferred, description: description, picked: picked);

  Map<String, Object?> toJson() => {
        if (normalizeLanguage(preferred) != null) 'preferred': normalizeLanguage(preferred),
        'description': description,
        if (picked != null) 'picked': picked!.toJson(),
      };

  @override
  bool operator ==(Object other) =>
      other is AudioRule && other.preferred == preferred && other.description == description && other.picked == picked;

  @override
  int get hashCode => Object.hash(preferred, description, picked);

  @override
  String toString() => 'rule ${preferred ?? '-'}${description ? ' +AD' : ''}${picked == null ? '' : ' $picked'}';
}

/// The track a program opens on (audio-tracks spec, "Automatic choice"):
/// [picked] when it matches a track; else
/// 1. with [description], an audio description track in [preferred], then
///    any audio description track;
/// 2. a track in [preferred], default-flagged first, then in listed order;
/// 3. the default-flagged track;
/// 4. the first track.
///
/// Steps 2–4 skip commentary and audio description tracks unless nothing
/// else is left. [picked] matches by position, then by language when the
/// track at that position is in another language. Null when there are no
/// tracks.
///
/// test/fixtures/audio_choice_cases.json is this rule's definition, shared
/// with Android's AudioChoice.kt.
AudioTrack? chooseAudio(List<AudioTrack> tracks, {String? preferred, bool description = false, AudioPick? picked}) {
  if (tracks.isEmpty) return null;
  if (picked != null) {
    final match = matchPick(tracks, picked);
    if (match != null) return match;
  }
  final want = normalizeLanguage(preferred);
  // Default-flagged first, then in listed order.
  AudioTrack? best(Iterable<AudioTrack> ts) => ts.where((t) => t.isDefault).firstOrNull ?? ts.firstOrNull;

  if (description) {
    final described = tracks.where((t) => t.isDescription);
    final found = (want == null ? null : best(described.where((t) => t.language == want))) ?? best(described);
    if (found != null) return found;
  }
  final regular = tracks.where((t) => t.isRegular).toList();
  final pool = regular.isEmpty ? tracks : regular;
  if (want != null) {
    final inLanguage = best(pool.where((t) => t.language == want));
    if (inLanguage != null) return inLanguage;
  }
  return best(pool);
}

/// The track of [tracks] that [pick] names: by position, unless that one
/// is in another known language, when the first in [pick]'s language is
/// taken instead. Null when nothing matches.
AudioTrack? matchPick(List<AudioTrack> tracks, AudioPick pick) {
  final at = tracks.where((t) => t.position == pick.position).firstOrNull;
  final language = pick.language;
  if (at != null && (language == null || at.language == null || at.language == language)) return at;
  if (language != null) {
    final same = tracks.where((t) => t.language == language).firstOrNull;
    if (same != null) return same;
  }
  return at;
}

/// Words that name a commentary track, lower case: English, German,
/// French, Spanish, Italian, Portuguese, Japanese, Chinese.
const commentaryWords = [
  'commentary', 'commentaries', 'kommentar', 'commentaire', 'comentario', 'comentário', 'commento',
  'コメンタリー', '评论', '評論', '评述', '評述',
];

/// Words that name an audio description track, lower case, in the same
/// languages; [descriptionWholeWords] only as whole words.
const descriptionWords = [
  'audio description', 'audio-description', 'audiodescription', 'description audio', 'descriptive',
  'described video', 'video described', 'visually impaired', 'audio described',
  'audiodeskription', 'audio-deskription', 'hörfilm', 'hoerfilm', 'bildbeschreibung',
  'audiodescripción', 'audiodescripcion', 'audio descripción', 'audio descripcion', 'descripción de audio',
  'audiodescrizione', 'audio descrizione', 'audiodescrição', 'audiodescricao', 'audio descrição',
  '音声解説', '解説放送', '口述影像', '音频描述', '音訊描述', '口述音轨', '口述音軌',
];

/// Abbreviations that name audio description only as whole words.
const descriptionWholeWords = ['ad', 'dvs'];

final _wholeWord = RegExp(r'\b(' + descriptionWholeWords.join('|') + r')\b', caseSensitive: false);

/// Whether [title] names a commentary track.
bool isCommentaryTitle(String? title) {
  if (title == null) return false;
  final t = title.toLowerCase();
  return commentaryWords.any(t.contains);
}

/// Whether [title] names an audio description track.
bool isDescriptionTitle(String? title) {
  if (title == null) return false;
  final t = title.toLowerCase();
  return descriptionWords.any(t.contains) || _wholeWord.hasMatch(title);
}

/// A channel count as the picker writes it; null for one it has no name for.
String? channelLayout(int? channels) => switch (channels) {
      1 => tr.audioMono,
      2 => tr.audioStereo,
      3 => '2.1',
      6 => '5.1',
      7 => '6.1',
      8 => '7.1',
      _ => null,
    };

/// [track] as the picker lists it (audio-tracks spec, "Track labels"):
/// "Spanish · 5.1", "English · Director's commentary · Stereo",
/// "English · Audio description · 5.1", "Unknown language · Stereo".
String audioLabel(AudioTrack track) {
  final language = languageName(track.language) ?? tr.unknownLanguage;
  final title = track.title;
  final lower = title?.toLowerCase() ?? '';
  // A title that only repeats the language adds nothing.
  final extra = title != null && lower != language.toLowerCase() && lower != (track.languageTag ?? '').toLowerCase()
      ? title
      : null;
  final saysCommentary = isCommentaryTitle(extra);
  final saysDescription = isDescriptionTitle(extra);
  final layout = channelLayout(track.channels);
  final saysLayout = layout != null &&
      extra != null &&
      (lower.contains(layout.toLowerCase()) ||
          (track.channels == 1 && lower.contains('mono')) ||
          (track.channels == 2 && lower.contains('stereo')));
  return [
    language,
    ?extra,
    if (track.isCommentary && !saysCommentary) tr.audioCommentary,
    if (track.isDescription && !saysDescription) tr.audioDescriptionTrack,
    if (layout != null && !saysLayout) layout,
  ].join(' · ');
}

import '../channels/channel.dart';
import '../channels/schedule.dart';
import '../library/library_index.dart';

/// What the watch screen offers on demand (on-demand D2): [item] is the
/// episode (More of this show) or movie (Watch on demand) it's for.
/// [carried]: an episode that ended in the last 10 minutes, the channel
/// having moved on to another show or a movie; its button names the show.
typedef OnDemandOffer = ({MediaEntry item, bool carried});

/// How long after an episode ends More of this show stays for it.
const onDemandCarryOver = Duration(minutes: 10);

/// Whether [item] can be watched on demand: a library episode or movie
/// (not YouTube, music, commercials or bumpers), and not an episode with no
/// show name, which the On Demand screen doesn't list.
bool playableOnDemand(MediaEntry? item) =>
    item != null &&
    (item.kind == MediaKind.movie || (item.kind == MediaKind.episode && item.seriesKey != SeriesEntry.unknownKey)) &&
    !item.isClip;

/// What [channel] offers at [now] (the viewing time), with [program] the
/// slot on (its item is the program during its breaks). None on live and
/// YouTube channels, music, in a watch party, or while on demand.
OnDemandOffer? onDemandOffer(
    {required Channel? channel,
    required ProgramSchedule? schedule,
    required ScheduledProgram? program,
    required DateTime now,
    required bool inParty,
    required bool onDemand}) {
  if (channel == null || schedule == null || channel.isLive || channel.isYouTube || inParty || onDemand) return null;
  final on = program ?? schedule.programAt(now);
  final current = on.isMusicHour ? null : on.item;
  // The episode before, if it ended within 10 minutes.
  final before = schedule.programAt(on.start.subtract(const Duration(milliseconds: 1)));
  final ended = before.item;
  if (ended != null &&
      ended.kind == MediaKind.episode &&
      playableOnDemand(ended) &&
      !before.end.isAfter(now) &&
      now.difference(before.end) < onDemandCarryOver &&
      !(current?.kind == MediaKind.episode && current?.seriesKey == ended.seriesKey)) {
    return (item: ended, carried: true);
  }
  if (playableOnDemand(current)) return (item: current!, carried: false);
  return null;
}

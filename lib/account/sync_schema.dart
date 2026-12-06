/// What Account knows about synced data (2026-11-29-household-sync design D5,
/// D10): the record kinds, the files they come from, and the JSON keys this
/// version of the app writes for each kind.
abstract final class SyncSchema {
  /// The backend schema this app needs (`acct_schema_version()`, account
  /// design D9: 2 since the acct_* names).
  static const requiredVersion = 2;

  static const profile = 'profile';
  static const setting = 'setting';
  static const pool = 'pool';
  static const group = 'group';
  static const channel = 'channel';
  static const block = 'block';
  static const liveSource = 'live_source';
  static const serverSet = 'server_set';
  static const smbShare = 'smb_share';
  static const watch = 'watch';

  /// The device-kept watch history (lineup-rewrite D8): one record per
  /// watched program, the newest time winning.
  static const seen = 'seen';
  static const smbPlay = 'smb_play';
  static const file = 'file';

  /// Every kind, in the order a full upload sends them: profiles first, so a
  /// device that receives a profile's channels already has the profile.
  static const kinds = [
    profile, setting, pool, group, block, channel, liveSource, serverSet, smbShare, watch, seen, smbPlay, file, //
  ];

  // ---- Files ---------------------------------------------------------------

  /// The household's top-level file that syncs.
  static const profilesFile = 'profiles.json';

  /// The profile files that sync (in `profiles/<id>/`).
  static const settingsFile = 'settings.json';
  static const channelsFile = 'channels.json';
  static const blocksFile = 'blocks.json';
  static const liveSourcesFile = 'live_sources.json';
  static const smbSharesFile = 'smb_shares.json';
  static const serversFile = 'servers.json';
  static const sessionFile = 'session.json';
  static const signInHintFile = 'sign_in_hint.json';
  static const smbHistoryFolder = 'smb_history';
  static const watchHistoryFile = 'watch_history.json';

  /// Profile files a write of which is reported to Account.
  static const profileFiles = {
    settingsFile, channelsFile, blocksFile, liveSourcesFile, smbSharesFile, serversFile, sessionFile, signInHintFile, //
    watchHistoryFile,
  };

  /// Whether [name] (a profile file's name, as `AppStorage` writes it) syncs.
  static bool syncsProfileFile(String name) =>
      profileFiles.contains(name) || (name.startsWith('$smbHistoryFolder/') && name.endsWith('.json'));

  // ---- Settings ------------------------------------------------------------

  /// `settings.json` keys that never sync: the device id, where this device
  /// is watching, the parts that are records of their own, and the legacy
  /// mirrors rebuilt from the pools when the file is written (D5).
  static const settingsNotSynced = {
    'installId', 'lastChannelId', 'guideTab', 'lineupRewriteNotice', 'lineupRewriteBanner', //
    'commercialPools', 'groups', 'onDemandHistory', //
    'commercialsEnabled', 'commercialLibraryIds', //
  };

  /// Settings whose fields are separate settings, so two devices changing
  /// two of them both keep their change (the clock on one TV, captions on
  /// another: "The newer change wins", one setting at a time).
  static const splitSettings = {'playback', 'serverColors'};

  /// A lineup reset writes this setting; other devices save an undo point
  /// before applying it (D15).
  static const lineupResetAt = 'lineupResetAt';

  // ---- Keys this version writes (D10) ----------------------------------------

  /// The JSON keys this version writes for each kind's data. Keys a newer
  /// version added are kept as they were when this one edits the item.
  static const knownKeys = <String, Set<String>>{
    profile: {'id', 'name', 'kind', 'rating', 'color', 'language', 'pinHash', 'pinSalt'},
    pool: {'id', 'name', 'roots', 'kind'},
    group: {'id', 'name', 'channels'},
    channel: {
      'id', 'number', 'name', 'icon', 'source', 'order', 'playlist', 'anchor', 'hidden', 'favorite', 'auto', //
      'blockOnly', 'commercialPlan', 'commercials', 'logoMode', 'retro', 'premieres', 'slot', 'slotCarry', //
      'generation', 'share', 'youtube', //
    },
    block: {
      'id', 'title', 'channelId', 'days', 'start', 'end', 'seasonStart', 'seasonEnd', 'source', 'order', //
      'lineup', 'playlist', 'anchor', 'enabled', 'generated', //
    },
    liveSource: {
      'id', 'kind', 'name', 'serverKind', 'serverId', 'playlistUrl', 'playlistFile', 'guideUrl', 'guideFile', //
      'guideFromPlaylist', 'chosen', 'departed', //
    },
    smbShare: {'folders', 'historyName', 'keepLocal', 'smb1'},
    watch: {'id', 'show', 'pos', 'len', 'at'},
    seen: {'at', 'show'},
    serverSet: {'main', 'servers'},
    smbPlay: {'mine'},
    file: {'sha256', 'size'},
  };

  /// Kinds whose data is a JSON object with an item's own keys, so keys a
  /// newer version wrote can be carried over (settings are a value each).
  static bool keepsUnknownKeys(String kind) => knownKeys.containsKey(kind) && kind != file;

  /// Picked Live TV files bigger than this stay on each device (D5).
  static const maxFileBytes = 5 * 1024 * 1024;

  /// Continue watching keeps this many marks per profile (D9).
  static const watchMarks = 20;
}

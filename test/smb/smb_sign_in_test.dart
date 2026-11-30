import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/app_state.dart';
import 'package:nightingale_tv/data/app_storage.dart';
import 'package:nightingale_tv/server/media_server.dart';
import 'package:nightingale_tv/server/sign_in_flow.dart';
import 'package:nightingale_tv/server/smb/smb_discovery.dart';
import 'package:nightingale_tv/server/smb/smb_gateway.dart';
import 'package:nightingale_tv/server/smb/smb_library.dart';
import 'package:nightingale_tv/server/smb/smb_share.dart';

import 'smb_fakes.dart';

void main() {
  late Directory dir;
  late AppState app;
  late List<ServerSession> signedIn;
  late FakeShare media;
  late List<String> opened;

  setUpAll(() => SmbGateway.inIsolate = false);
  tearDownAll(SmbGateway.stop);

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('smb_sign_in');
    app = AppState(await AppStorage.at(Directory('${dir.path}/p'), logosDir: Directory('${dir.path}/logos')),
        runAnalysis: false, profileName: () => 'Mom');
    await app.start();
    signedIn = [];
    opened = [];
    media = FakeShare({'TV/Show/S01E01.mkv': 10, 'Movies/Heat (1995).mkv': 10, 'Music/a.mp3': 1, 'Backups/x.zip': 1});
  });
  tearDown(() async {
    await app.close();
    await dir.delete(recursive: true);
  });

  SignInFlow flow({bool adding = false, String password = 'pw'}) => SignInFlow(app,
      adding: adding, completeSignIn: (session, _) async => signedIn.add(session))
    ..openShare = (address, who) async {
      opened.add('${address.url} ${who.isGuest ? 'guest' : who.user}');
      if (address.share != 'media') throw const SmbException(SmbErrorKind.gone, 'no share');
      if (who.isGuest) throw const SmbException(SmbErrorKind.guestsRefused, 'no guests');
      if (who.password != password) throw const SmbException(SmbErrorKind.wrongSignIn, 'wrong');
      return media;
    }
    ..listShares = (address, who) async {
      if (who.isGuest) throw const SmbException(SmbErrorKind.guestsRefused, 'no guests');
      return (shares: const [SmbShareInfo('media'), SmbShareInfo('music')], smb1: false);
    };

  test('an SMB address goes to the share, a sign-in, and its folders', () async {
    final f = flow();
    addTearDown(f.dispose);
    await f.connect(r'\\nas\media');
    // A guest first; the share wants a sign-in.
    expect(f.step.stage, SignInStage.smbSignIn);
    expect(opened, ['smb://nas/media guest']);
    await f.smbSignIn('alice', 'nope');
    expect(f.step.error, 'Wrong username or password, or the session expired.');
    expect(f.step.stage, SignInStage.smbSignIn);
    await f.smbSignIn('alice', 'pw');
    expect(f.step.stage, SignInStage.smbFolders);
    // TV, Movies and Music are suggested; Backups isn't.
    expect(f.step.smb.mappings, {'TV': SmbFolderType.tvShows, 'Movies': SmbFolderType.movies, 'Music': SmbFolderType.music});
    expect(f.step.smb.historyName, 'Mom');
    // A folder inside a mapped one takes its own type.
    await f.openSmbFolder('TV');
    expect(f.step.smb.folders, ['Show']);
    f.mapSmbFolder('TV/Show', SmbFolderType.homeVideos);
    f.back();
    await Future<void>.delayed(Duration.zero);
    expect(f.step.smb.folder, '');
    await f.finishSmb(historyName: 'Mom');
    expect(f.finished, isTrue);
    final s = signedIn.single;
    expect((s.kind, s.serverUrl, s.serverName, s.userName), (ServerKind.smb, 'smb://nas/media', 'media on nas', 'alice'));
    expect(s.accessToken, isNot(contains('pw')));
    expect(await app.smb.credentials(s.accessToken), isA<SmbCredentials>().having((c) => c.password, 'password', 'pw'));
    final config = app.smb.configOf(s.serverId!);
    expect({for (final m in config.mappings) m.path: m.type},
        {'TV': SmbFolderType.tvShows, 'Movies': SmbFolderType.movies, 'Music': SmbFolderType.music, 'TV/Show': SmbFolderType.homeVideos});
    // The share's own id, kept on it.
    expect(media.files.keys, contains('.nightingale/share.json'));
    expect(config.historyName, isNull, reason: "the profile's name is the default");
    // Nothing saved holds the password.
    for (final file in dir.listSync(recursive: true).whereType<File>()) {
      expect(String.fromCharCodes(file.readAsBytesSync()), isNot(contains('"pw"')), reason: file.path);
    }
  });

  test('a host: its shares, after a sign-in', () async {
    final f = flow();
    addTearDown(f.dispose);
    await f.connect('smb://nas');
    expect(f.step.stage, SignInStage.smbSignIn);
    await f.smbSignIn('alice', 'pw');
    expect(f.step.stage, SignInStage.smbShares);
    expect([for (final s in f.step.smb.shares) s.name], ['media', 'music']);
    await f.pickSmbShare('media');
    expect(f.step.stage, SignInStage.smbFolders);
    await f.finishSmb();
    expect(f.finished, isTrue);
  });

  test('no folder mapped: Done says so', () async {
    final f = flow();
    addTearDown(f.dispose);
    await f.connect('smb://nas/media');
    await f.smbSignIn('alice', 'pw');
    for (final p in [...f.step.smb.mappings.keys]) {
      f.mapSmbFolder(p, null);
    }
    await f.finishSmb();
    expect(f.step.error, 'Choose what at least one folder holds.');
    expect(f.finished, isFalse);
  });

  test("a read-only share gets an id from its root folder, and keeps history on the device", () async {
    media = FakeShare({'Movies/a.mkv': 1}, writable: false);
    final f = flow();
    addTearDown(f.dispose);
    await f.connect('smb://nas/media');
    await f.smbSignIn('alice', 'pw');
    expect(f.step.smb.writable, isFalse);
    await f.finishSmb();
    final id = signedIn.single.serverId!;
    expect(id, startsWith('smb-'));
    expect(app.smb.configOf(id).keepLocal, isTrue);
    // The same share at another address is the same share.
    final again = FakeShare({'Movies/a.mkv': 1}, writable: false);
    media = again;
    final f2 = flow();
    addTearDown(f2.dispose);
    await f2.connect('smb://192.168.1.5/media');
    await f2.smbSignIn('alice', 'pw');
    await f2.finishSmb();
    expect(signedIn.last.serverId, id);
  });

  test('a read-only share whose folder another share wrote its id in keeps that id, and history on the device', () async {
    media = FakeShare({'Movies/a.mkv': 1}, writable: false)
      ..files['.nightingale/share.json'] = Uint8List.fromList(utf8.encode('{"id":"smb-written-elsewhere"}'));
    final f = flow();
    addTearDown(f.dispose);
    await f.connect('smb://nas/media');
    await f.smbSignIn('alice', 'pw');
    expect(f.step.smb.writable, isFalse);
    await f.finishSmb();
    expect(signedIn.single.serverId, 'smb-written-elsewhere');
    expect(app.smb.configOf('smb-written-elsewhere').keepLocal, isTrue);
    expect(media.files.keys.where((k) => k.endsWith('.tmp')), isEmpty);
  });

  test('an address that is no address', () async {
    final f = flow();
    addTearDown(f.dispose);
    await f.connect('smb://');
    expect(f.step.error, contains("isn't a share's address"));
  });

  group('a host that hides shares from guests (smb-legacy-hosts)', () {
    late List<String> tried;

    /// A router: a guest is told Media isn't there, and gets a list without
    /// it ([guestList]) or none at all; the user sees and opens Media.
    SignInFlow router({List<SmbShareInfo>? guestList = const [SmbShareInfo('public')]}) {
      tried = [];
      return SignInFlow(app, adding: true, completeSignIn: (session, _) async => signedIn.add(session))
        ..newDiscovery = _NoHosts.new
        ..openShare = (address, who) async {
          tried.add('open ${address.share} ${who.isGuest ? 'guest' : who.user}');
          if (address.share == 'down') throw const SmbException(SmbErrorKind.unreachable, 'no answer');
          if (who.isGuest || address.share != 'Media') {
            throw SmbException(SmbErrorKind.gone, 'BAD_NETWORK_NAME',
                protocol: SmbProtocol.smb1, status: 0xC00000CC, guest: who.isGuest);
          }
          if (who.password != 'pw') throw const SmbException(SmbErrorKind.wrongSignIn, 'wrong');
          return media;
        }
        ..listShares = (address, who) async {
          tried.add('list ${who.isGuest ? 'guest' : who.user}');
          if (who.isGuest) {
            if (guestList == null) throw SmbException(SmbErrorKind.gone, 'no IPC', guest: true);
            return (shares: guestList, smb1: true);
          }
          return (shares: const [SmbShareInfo('public'), SmbShareInfo('Media')], smb1: true);
        };
    }

    test("a guest's 'not there' on a typed share asks for a sign-in, which opens it", () async {
      final f = router();
      addTearDown(f.dispose);
      await f.connect(r'\\192.168.1.1\Media');
      expect(f.step.stage, SignInStage.smbSignIn);
      expect(f.step.error, isNull, reason: 'nothing is wrong yet');
      expect(f.step.smb.share, 'Media');
      await f.smbSignIn('alice', 'pw');
      expect(f.step.stage, SignInStage.smbFolders);
      expect(tried, ['open Media guest', 'open Media alice']);
    });

    test("a guest's 'not there' on a host's list asks for a sign-in, which lists the shares", () async {
      final f = router(guestList: null);
      addTearDown(f.dispose);
      await f.connect('smb://192.168.1.1');
      expect(f.step.stage, SignInStage.smbSignIn);
      expect(f.step.error, isNull);
      await f.smbSignIn('alice', 'pw');
      expect(f.step.stage, SignInStage.smbShares);
      expect([for (final s in f.step.smb.shares) s.name], ['public', 'Media']);
      expect(f.step.smb.listedAsGuest, isFalse, reason: 'read with the credentials: no Sign in');
      await f.pickSmbShare('Media');
      expect(f.step.stage, SignInStage.smbFolders);
    });

    test("the user's own 'not there' is final, on the sign-in step", () async {
      final f = router();
      addTearDown(f.dispose);
      await f.connect(r'\\192.168.1.1\Typo');
      expect(f.step.stage, SignInStage.smbSignIn);
      await f.smbSignIn('alice', 'pw');
      expect(f.step.stage, SignInStage.smbSignIn);
      expect(f.step.error, "Typo isn't there any more.");
    });

    test('a host that cannot be reached still says so', () async {
      final f = router();
      addTearDown(f.dispose);
      await f.connect(r'\\192.168.1.1\down');
      expect(f.step.stage, isNot(SignInStage.smbSignIn));
      expect(f.step.error, "Couldn't reach 192.168.1.1.");
      expect(tried, ['open down guest']);
    });

    test('Connect as guest that the host turns down says so', () async {
      final f = router();
      addTearDown(f.dispose);
      await f.connect(r'\\192.168.1.1\Media');
      await f.smbAsGuest();
      expect(f.step.stage, SignInStage.smbSignIn);
      expect(f.step.error, "This computer doesn't let guests in. Enter a user name and password.");
    });

    test('Sign in on a list read as a guest reads it again with the credentials; Back returns to the list', () async {
      final f = router();
      addTearDown(f.dispose);
      await f.connect('smb://192.168.1.1');
      expect(f.step.stage, SignInStage.smbShares);
      expect(f.step.smb.listedAsGuest, isTrue);
      expect([for (final s in f.step.smb.shares) s.name], ['public']);

      // Back from that sign-in: the list again.
      f.smbSignInToHost();
      expect(f.step.stage, SignInStage.smbSignIn);
      expect(f.step.smb.share, isNull);
      f.back();
      expect(f.step.stage, SignInStage.smbShares);
      expect([for (final s in f.step.smb.shares) s.name], ['public']);

      f.smbSignInToHost();
      await f.smbSignIn('alice', 'pw');
      expect(f.step.stage, SignInStage.smbShares);
      expect([for (final s in f.step.smb.shares) s.name], ['public', 'Media']);
      expect(f.step.smb.listedAsGuest, isFalse);
      expect(tried, ['list guest', 'list alice']);
      await f.pickSmbShare('Media');
      expect(f.step.stage, SignInStage.smbFolders);
      expect(tried.last, 'open Media alice');
    });

    test("Back from a share's sign-in returns to the list it was picked from", () async {
      final f = router(guestList: const [SmbShareInfo('public'), SmbShareInfo('Media')]);
      addTearDown(f.dispose);
      await f.connect('smb://192.168.1.1');
      await f.pickSmbShare('Media');
      expect(f.step.stage, SignInStage.smbSignIn);
      f.back();
      expect(f.step.stage, SignInStage.smbShares);
    });

    test("another host's list isn't kept when a host is picked", () async {
      final f = router(guestList: null);
      addTearDown(f.dispose);
      await f.connect('smb://192.168.1.1');
      await f.smbSignIn('alice', 'pw');
      expect(f.step.smb.shares, isNotEmpty);
      f.back();
      expect(f.step.stage, SignInStage.smbFind);
      await f.connect('smb://192.168.1.2');
      expect(f.step.stage, SignInStage.smbSignIn);
      f.back();
      expect(f.step.stage, SignInStage.smbFind, reason: "192.168.1.2's shares were never listed");
    });
  });
}

class _NoHosts extends SmbDiscovery {
  final _out = StreamController<List<SmbHost>>.broadcast();

  @override
  Stream<List<SmbHost>> get hosts => _out.stream;
  @override
  List<SmbHost> get current => const [];
  @override
  bool get running => false;
  @override
  Future<void> start() async {}
  @override
  Future<void> stop() async {}
  @override
  Future<void> dispose() => _out.close();
}

import 'package:dart_smb2/dart_smb2.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/server/smb/smb1_client.dart';
import 'package:nightingale_tv/server/smb/smb2_share.dart';
import 'package:nightingale_tv/server/smb/smb_share.dart';

/// The SMB facts a failure carries for reports (smb-legacy-hosts D4).
void main() {
  const user = SmbCredentials(user: 'someone', password: 'secret');
  const guest = SmbCredentials.guest();

  group('SMB1', () {
    test('a status answer carries the protocol and the status', () {
      final e = Smb1Client.failure(0xC00000CC);
      expect(e.kind, SmbErrorKind.gone);
      expect(e.protocol, SmbProtocol.smb1);
      expect(e.status, 0xC00000CC);
      expect(e.guest, isNull);
    });

    test("whose try it was comes from the sign-in", () {
      expect(Smb1Client.failure(0xC00000CC).asTryOf(guest).guest, isTrue);
      final asUser = Smb1Client.failure(0xC000006D).asTryOf(user);
      expect(asUser.guest, isFalse);
      expect(asUser.kind, SmbErrorKind.wrongSignIn);
      expect(asUser.status, 0xC000006D);
      expect(asUser.protocol, SmbProtocol.smb1);
    });

    test('a refused guest stays a refused guest', () {
      final e = Smb1Client.failure(0xC0000022, guest: true);
      expect(e.kind, SmbErrorKind.guestsRefused);
      expect(e.status, 0xC0000022);
    });
  });

  group('SMB 2 and 3', () {
    test('a status answer carries the protocol, the status and whose try it was', () {
      final e = Smb2Share.failure(
          const Smb2Exception('tree connect failed', type: Smb2ErrorType.notFound, ntStatus: 0xC00000CC), who: guest);
      expect(e.kind, SmbErrorKind.gone);
      expect(e.protocol, SmbProtocol.smb2);
      expect(e.status, 0xC00000CC);
      expect(e.guest, isTrue);
      expect(Smb2Share.failure(const Smb2Exception('x', type: Smb2ErrorType.auth, ntStatus: 0xC000006D), who: user).guest,
          isFalse);
    });

    test('a negative status is read as the unsigned code', () {
      final e = Smb2Share.failure(const Smb2Exception('x', type: Smb2ErrorType.notFound, ntStatus: -1073741620));
      expect(e.status, 0xC00000CC);
      expect(e.guest, isNull);
    });

    test('a transport failure has no protocol and no status', () {
      final e = Smb2Share.failure(const Smb2Exception('refused', type: Smb2ErrorType.connection), who: user);
      expect(e.kind, SmbErrorKind.unreachable);
      expect(e.protocol, isNull);
      expect(e.status, isNull);
      expect(e.guest, isFalse);
    });
  });

  group('report detail', () {
    test('protocol, status as 8 lower-case hex digits, and whose try', () {
      expect(Smb1Client.failure(0xC00000CC).asTryOf(user).reportDetail,
          {'smb': 'smb1', 'status': '0xc00000cc', 'who': 'user'});
      expect(Smb2Share.failure(const Smb2Exception('x', type: Smb2ErrorType.notFound, ntStatus: 0x22), who: guest).reportDetail,
          {'smb': 'smb2', 'status': '0x00000022', 'who': 'guest'});
    });

    test('what is not known is left out, and never the message', () {
      const e = SmbException(SmbErrorKind.unreachable, r'could not reach \\NAS\Media as someone');
      expect(e.reportDetail, isEmpty);
      expect(Smb2Share.failure(const Smb2Exception(r'\\NAS\Media', type: Smb2ErrorType.connection)).reportDetail, isEmpty);
    });
  });
}

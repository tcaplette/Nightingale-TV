import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/server/smb/smb_discovery.dart';

void main() {
  test('a WS-Discovery answer, with and without its addresses', () {
    const match = '<soap:Envelope><soap:Body><wsd:ProbeMatches><wsd:ProbeMatch><wsa:EndpointReference>'
        '<wsa:Address>urn:uuid:1dae16f7-478d</wsa:Address></wsa:EndpointReference>'
        '<wsd:XAddrs>http://192.168.1.9:5357/1dae16f7-478d</wsd:XAddrs></wsd:ProbeMatch></wsd:ProbeMatches></soap:Body></soap:Envelope>';
    final m = SmbDiscovery.parseProbeMatch(match)!;
    expect(m.endpoint, 'urn:uuid:1dae16f7-478d');
    expect(m.addresses.single.toString(), 'http://192.168.1.9:5357/1dae16f7-478d');
    final bare = SmbDiscovery.parseProbeMatch(match.replaceAll(RegExp(r'<wsd:XAddrs>.*</wsd:XAddrs>'), ''), from: '10.0.0.5')!;
    expect(bare.addresses.single.toString(), 'http://10.0.0.5:5357/1dae16f7-478d');
    expect(SmbDiscovery.parseProbeMatch('<wsd:Hello/>'), isNull);
    expect(SmbDiscovery.parseComputerName('<pub:Computer>OFFICE-PC/Workgroup:WORKGROUP</pub:Computer>'), 'OFFICE-PC');
    expect(SmbDiscovery.parseComputerName('<x/>'), isNull);
    expect(SmbDiscovery.probe('id'), contains('<wsd:Types>wsdp:Device</wsd:Types>'));
  });

  test('a NetBIOS node status answer', () {
    Uint8List answer(List<(String, int, bool)> names) {
      final b = BytesBuilder()
        ..add([0, 1, 0x84, 0, 0, 0, 0, 1, 0, 0, 0, 0])
        ..addByte(0x20)
        ..add([0x43, 0x4B, ...List.filled(30, 0x41)])
        ..addByte(0)
        ..add([0, 0x21, 0, 1, 0, 0, 0, 0])
        ..add([0, names.length * 18 + 47])
        ..addByte(names.length);
      for (final (name, suffix, group) in names) {
        b
          ..add(name.padRight(15).codeUnits)
          ..addByte(suffix)
          ..add([group ? 0x84 : 0x04, 0]);
      }
      b.add(List.filled(46, 0));
      return b.toBytes();
    }

    expect(SmbDiscovery.parseNodeStatus(answer([('NAS', 0x00, false), ('WORKGROUP', 0x00, true), ('NAS', 0x20, false)])), 'NAS');
    expect(SmbDiscovery.parseNodeStatus(answer([('WORKGROUP', 0x00, true), ('PRINTER', 0x00, false)])), 'PRINTER');
    expect(SmbDiscovery.parseNodeStatus(Uint8List(10)), isNull);
    final q = SmbDiscovery.nodeStatus(0x1234);
    expect((q[0], q[1], q.length), (0x12, 0x34, 50));
  });

  test('default gateways from ip and from the route table', () {
    expect(SmbDiscovery.parseIpRoute('default via 192.168.1.1 dev wlan0 proto dhcp metric 600\n'
        'default via 10.0.0.1 dev eth0\ndefault via 192.168.1.1 dev wlan1\n'), ['192.168.1.1', '10.0.0.1']);
    expect(SmbDiscovery.parseIpRoute(''), isEmpty);
    const table = 'Iface\tDestination\tGateway \tFlags\tRefCnt\tUse\tMetric\tMask\t\tMTU\tWindow\tIRTT\n'
        'eth0\t00000000\t010011AC\t0003\t0\t0\t0\t00000000\t0\t0\t0\n'
        'eth0\t000011AC\t00000000\t0001\t0\t0\t0\t0000FFFF\t0\t0\t0\n';
    expect(SmbDiscovery.parseProcRoute(table), ['172.17.0.1']);
  });

  group('the gateway', () {
    late RawDatagramSocket names;
    late int quietPort;
    String? answerWith;

    /// A NetBIOS node status answer naming [name].
    Uint8List nameAnswer(String name) {
      final b = BytesBuilder()
        ..add([0, 1, 0x84, 0, 0, 0, 0, 1, 0, 0, 0, 0])
        ..addByte(0x20)
        ..add([0x43, 0x4B, ...List.filled(30, 0x41)])
        ..addByte(0)
        ..add([0, 0x21, 0, 1, 0, 0, 0, 0])
        ..add([0, 18 + 47])
        ..addByte(1)
        ..add(name.padRight(15).codeUnits)
        ..addByte(0x20)
        ..add([0x04, 0])
        ..add(List.filled(46, 0));
      return b.toBytes();
    }

    setUp(() async {
      answerWith = null;
      // NetBIOS on loopback, answering a name query when it has a name.
      names = await RawDatagramSocket.bind(InternetAddress.loopbackIPv4, 0);
      names.listen((e) {
        if (e != RawSocketEvent.read) return;
        final d = names.receive();
        if (d != null && answerWith != null) names.send(nameAnswer(answerWith!), d.address, d.port);
      });
      // A port nothing listens on, for the searches this test isn't about.
      final free = await RawDatagramSocket.bind(InternetAddress.loopbackIPv4, 0);
      quietPort = free.port;
      free.close();
    });
    tearDown(() => names.close());

    SmbDiscovery discovery(List<String> gateways, int port, {Duration duration = const Duration(seconds: 3)}) => SmbDiscovery(
          duration: duration,
          mdnsPort: quietPort,
          wsdPort: quietPort,
          netbiosPort: names.port,
          gatewayPort: port,
          gateways: () async => gateways,
        );

    Future<ServerSocket> listener() async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((s) => s.destroy());
      return server;
    }

    test('a listening gateway is listed by its address', () async {
      final server = await listener();
      addTearDown(server.close);
      final d = discovery(['127.0.0.1'], server.port);
      addTearDown(d.dispose);
      unawaited(d.start());
      final host = await d.hosts.map((h) => h.where((x) => x.address == '127.0.0.1')).firstWhere((h) => h.isNotEmpty);
      expect(host.single.label, '127.0.0.1');
      expect(host.single.port, server.port);
    });

    test('a NetBIOS answer then names it, and it stays listed once', () async {
      answerWith = 'ROUTER';
      final server = await listener();
      addTearDown(server.close);
      final d = discovery(['127.0.0.1'], server.port);
      addTearDown(d.dispose);
      unawaited(d.start());
      final named = await d.hosts
          .map((h) => h.where((x) => x.address == '127.0.0.1'))
          .firstWhere((h) => h.isNotEmpty && h.single.name == 'ROUTER')
          .timeout(const Duration(seconds: 3));
      expect(named.single.port, server.port, reason: 'the port it was found on is kept');
      expect(d.current.where((h) => h.address == '127.0.0.1'), hasLength(1));
    });

    test("a closed port isn't listed", () async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final closed = server.port;
      await server.close();
      final d = discovery(['127.0.0.1'], closed, duration: const Duration(seconds: 1));
      addTearDown(d.dispose);
      await d.start();
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      expect(d.current.where((h) => h.address == '127.0.0.1'), isEmpty);
      expect(d.running, isFalse);
    });

    test("a gateway that never answers doesn't hold the search past 8 seconds", () async {
      // Not routed anywhere that answers: the connection hangs.
      final d = discovery(['10.255.255.1'], 445, duration: const Duration(seconds: 8));
      addTearDown(d.dispose);
      final clock = Stopwatch()..start();
      unawaited(d.start());
      await Future<void>.delayed(SmbDiscovery.probeTimeout + const Duration(milliseconds: 500));
      expect(d.openProbes, 0, reason: 'given up after ${SmbDiscovery.probeTimeout.inSeconds} s');
      while (d.running) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      expect(clock.elapsed, lessThan(const Duration(milliseconds: 8600)));
      expect(d.current.where((h) => h.address == '10.255.255.1'), isEmpty);
    }, timeout: const Timeout(Duration(seconds: 20)));

    test('stop() closes the probe', () async {
      // A connection that never completes, whatever the machine's routing (a
      // real unroutable address can fail at once where Docker or a VPN owns
      // the route).
      var cancelled = false;
      final d = SmbDiscovery(
        duration: const Duration(seconds: 8),
        mdnsPort: quietPort,
        wsdPort: quietPort,
        netbiosPort: names.port,
        gatewayPort: 445,
        gateways: () async => ['10.255.255.1'],
        connect: (address, port) async =>
            ConnectionTask.fromSocket(Completer<Socket>().future, () => cancelled = true),
      );
      addTearDown(d.dispose);
      unawaited(d.start());
      for (var i = 0; i < 200 && d.openProbes == 0; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 25));
      }
      expect(d.openProbes, 1, reason: 'the connection is under way');
      await d.stop();
      expect(d.openProbes, 0);
      expect(cancelled, isTrue, reason: 'stop() cancels the connection');
      expect(d.current, isEmpty);
    });
  });
}

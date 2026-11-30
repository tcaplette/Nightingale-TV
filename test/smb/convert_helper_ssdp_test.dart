import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/convert/convert_helper.dart';
import 'package:nightingale_tv/data/app_storage.dart';

/// "Convert for other TVs" with no multicast interface (offline, or the
/// network changing): joinMulticast throws a bare OSError (ENODEV), which
/// must not escape. The helper still starts, answers its typed address, and
/// starts answering searches once the network is back.
void main() {
  late Directory dir;
  late ConvertHelper helper;
  final realOpen = ConvertHelper.debugOpenSsdp;
  final realRetry = ConvertHelper.ssdpRetry;
  var opens = 0;
  var networkUp = false;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('helper_ssdp');
    opens = 0;
    networkUp = false;
    ConvertHelper.ssdpRetry = const Duration(milliseconds: 50);
    ConvertHelper.debugOpenSsdp = () async {
      opens++;
      if (!networkUp) throw const OSError('No such device', 19);
      return RawDatagramSocket.bind(InternetAddress.loopbackIPv4, 0);
    };
    helper = ConvertHelper(await AppStorage.at(Directory('${dir.path}/h')), deviceName: 'Test', port: 0);
    await helper.load();
  });

  tearDown(() async {
    await helper.stop();
    ConvertHelper.debugOpenSsdp = realOpen;
    ConvertHelper.ssdpRetry = realRetry;
    await dir.delete(recursive: true);
  });

  test('turning it on offline works, and searches are answered once the network is back', () async {
    await helper.setOn(true);
    expect(helper.on, isTrue);
    expect(helper.code, isNotNull, reason: 'pairable by its typed address');
    expect(helper.answersSearches, isFalse);

    networkUp = true;
    final until = DateTime.now().add(const Duration(seconds: 5));
    while (!helper.answersSearches && DateTime.now().isBefore(until)) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    expect(helper.answersSearches, isTrue);
  });

  test('turning it off stops the retries', () async {
    await helper.setOn(true);
    await helper.setOn(false);
    final before = opens;
    networkUp = true;
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(opens, before);
    expect(helper.answersSearches, isFalse);
  });
}

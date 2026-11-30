// What a text field tells the keyboard (arabic-language D6). Flutter turns
// suggestions off on Android by declaring a visible-password field, which
// keyboards answer with Latin letters only: a name field must not, or Arabic,
// Japanese and Chinese can't be typed into it. Addresses, codes and passwords
// keep suggestions off.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/ui/widgets/tv_focus.dart';

import 'portrait_harness.dart';

void main() {
  Future<Map<String, dynamic>> clientOf(WidgetTester tester, Widget field) async {
    runAs(TargetPlatform.android);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: field)));
    await tester.tap(find.byType(EditableText));
    await tester.pump();
    return (tester.testTextInput.setClientArgs!).cast<String, dynamic>();
  }

  testWidgets('a name field is an ordinary text field: suggestions on, no password variation', (tester) async {
    final args = await clientOf(tester, TvTextField(controller: TextEditingController(), label: 'Name'));
    expect(args['enableSuggestions'], isTrue);
    expect(args['obscureText'], isFalse);
    expect((args['inputType'] as Map)['name'], isNot('TextInputType.visiblePassword'));
  });

  testWidgets('an address field keeps suggestions off and reads left to right', (tester) async {
    final args = await clientOf(tester, TvTextField(controller: TextEditingController(), label: 'Address', leftToRight: true));
    expect(args['enableSuggestions'], isFalse);
    expect(tester.widget<EditableText>(find.byType(EditableText)).textDirection, TextDirection.ltr);
  });

  testWidgets('a password field is a password field', (tester) async {
    final args = await clientOf(tester, TvTextField(controller: TextEditingController(), label: 'Password', obscure: true));
    expect(args['obscureText'], isTrue);
  });
}

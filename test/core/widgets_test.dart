import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guidebook/core/theme/app_theme.dart';
import 'package:guidebook/core/theme/tokens.dart';
import 'package:guidebook/core/widgets/buttons.dart';
import 'package:guidebook/core/widgets/dialogs.dart';
import 'package:guidebook/core/widgets/gb_sheet.dart';
import 'package:guidebook/core/widgets/top_bars.dart';

Widget host(Widget child, {GbAccent accent = GbAccent.boards}) =>
    MaterialApp(theme: buildTheme(accent: accent), home: Scaffold(body: child));

void main() {
  testWidgets('Save pill is 56 px and dashed add is 52 px', (t) async {
    await t.pumpWidget(host(Column(children: [
      SavePill(onPressed: () {}),
      DashedAddButton(label: 'Add', onPressed: () {}),
    ])));
    expect(t.getSize(find.byType(SavePill)).height, 56);
    expect(t.getSize(find.descendant(
            of: find.byType(DashedAddButton), matching: find.byType(SizedBox)).first).height,
        52);
  });

  testWidgets('accent follows the shelf type', (t) async {
    late BuildContext ctx;
    await t.pumpWidget(host(Builder(builder: (c) { ctx = c; return const SizedBox(); }),
        accent: GbAccent.watches));
    expect(ctx.accent.main, const Color(0xFFD2A94F));
  });

  testWidgets('radio card and chip report taps', (t) async {
    String? picked;
    var chip = false;
    await t.pumpWidget(host(Column(children: [
      RadioCard<String>(value: 'a', groupValue: null, title: 'Book', onChanged: (v) => picked = v),
      GbChoiceChip(label: 'Text', selected: chip, onSelected: () => chip = true),
    ])));
    await t.tap(find.text('Book'));
    await t.tap(find.text('Text'));
    expect(picked, 'a');
    expect(chip, true);
  });

  testWidgets('confirm dialog returns the button pressed', (t) async {
    bool? result;
    await t.pumpWidget(host(Builder(builder: (c) => TextButton(
        onPressed: () async => result = await showConfirmDialog(c, title: 'Delete step?'),
        child: const Text('go')))));
    await t.tap(find.text('go'));
    await t.pumpAndSettle();
    await t.tap(find.text('Delete'));
    await t.pumpAndSettle();
    expect(result, true);
  });

  testWidgets('sheet closes with X', (t) async {
    await t.pumpWidget(host(Builder(builder: (c) => TextButton(
        onPressed: () => showGbSheet<void>(c, title: 'References', builder: (_) => const Text('row')),
        child: const Text('open')))));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    expect(find.text('References'), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Close'));
    await t.pumpAndSettle();
    expect(find.text('References'), findsNothing);
  });

  testWidgets('page and form bars render', (t) async {
    await t.pumpWidget(host(Column(children: [
      PageTopBar(title: 'ESP32', context_: 'Electronic boards', actions: const []),
      FormTopBar(title: 'Edit step 2a', context_: 'ESP32 · Setup'),
    ])));
    expect(find.text('ESP32'), findsOneWidget);
    expect(find.bySemanticsLabel('Back'), findsOneWidget);
  });
}

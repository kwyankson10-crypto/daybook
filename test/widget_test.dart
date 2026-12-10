import 'package:daybook/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('write, search, edit and delete an entry', (tester) async {
    await tester.pumpWidget(const DaybookApp(skipSplash: true));
    await tester.pumpAndSettle();
    expect(find.text('Your first page awaits'), findsOneWidget);

    await tester.tap(find.text('Write today'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(find.text('Write a few words first'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('entryTitle')), 'Beach day');
    await tester.enterText(
        find.byKey(const Key('entryBody')), 'Swam in the sea at Labadi.');
    await tester.tap(find.text('Great'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Beach day'), findsOneWidget);
    expect(find.text('😄'), findsOneWidget);
    expect(find.text('1'), findsWidgets); // 1 entry, 1-day streak

    await tester.enterText(find.byType(TextField), 'mountains');
    await tester.pumpAndSettle();
    expect(find.text('No entries found'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'labadi');
    await tester.pumpAndSettle();
    expect(find.text('Beach day'), findsOneWidget);

    await tester.tap(find.text('Beach day'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete entry'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(await Store.load(), isEmpty);
  });
}

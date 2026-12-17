import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ppl_tracker/core/database/database_helper.dart';
import 'package:ppl_tracker/core/providers/app_providers.dart';
import 'package:ppl_tracker/main.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  Future<DatabaseHelper> createInMemoryHelper() async {
    final helper = DatabaseHelper(
      customDbPath: inMemoryDatabasePath,
      customFactory: databaseFactoryFfi,
    );
    await helper.database;
    return helper;
  }

  Future<void> pumpRealAsync(WidgetTester tester) async {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    await tester.pump();
  }

  testWidgets('App renders all 6 tabs without overflow on iPhone SE size', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(375 * 2, 667 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);

    final helper = await tester.runAsync(createInMemoryHelper);
    addTearDown(() async => tester.runAsync(() => helper!.close()));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseHelperProvider.overrideWithValue(helper!),
          selectedWeekdayProvider.overrideWith((ref) => DateTime.monday),
        ],
        child: const PplTrackerApp(skipSplash: true),
      ),
    );
    await pumpRealAsync(tester);

    expect(find.text('PUSH A'), findsOneWidget);
    expect(find.text('Start Workout'), findsOneWidget);

    await tester.tap(find.text('History'));
    await pumpRealAsync(tester);
    expect(find.text('Calendar'), findsOneWidget);

    await tester.tap(find.text('Nutrition'));
    await pumpRealAsync(tester);
    expect(find.text('Water'), findsOneWidget);

    await tester.tap(find.text('Progress'));
    await pumpRealAsync(tester);
    expect(find.text('Weekly'), findsOneWidget);
    expect(find.text('Monthly'), findsOneWidget);
    expect(find.text('Workout Analytics'), findsOneWidget);

    await tester.tap(find.text('Body'));
    await pumpRealAsync(tester);
    expect(find.text('My Body'), findsOneWidget);
    expect(find.text('Measurements'), findsOneWidget);

    await tester.tap(find.text('Plan'));
    await pumpRealAsync(tester);
    expect(find.textContaining('6-Day PPL Plan'), findsOneWidget);
  });

  testWidgets('Sunday displays dedicated rest day screen', (tester) async {
    final helper = await tester.runAsync(createInMemoryHelper);
    addTearDown(() async => tester.runAsync(() => helper!.close()));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseHelperProvider.overrideWithValue(helper!),
          selectedWeekdayProvider.overrideWith((ref) => DateTime.sunday),
        ],
        child: const PplTrackerApp(skipSplash: true),
      ),
    );
    await pumpRealAsync(tester);

    expect(find.text('Rest / Light Walking'), findsOneWidget);
    expect(find.text('Start Workout'), findsNothing);
  });
}

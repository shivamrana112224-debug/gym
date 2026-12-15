import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ppl_tracker/core/database/database_helper.dart';
import 'package:ppl_tracker/core/providers/app_providers.dart';
import 'package:ppl_tracker/main.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  testWidgets('End-to-end workout start and navigation flow', (tester) async {
    final helper = DatabaseHelper(
      customDbPath: inMemoryDatabasePath,
      customFactory: databaseFactoryFfi,
    );
    await helper.database;
    addTearDown(helper.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseHelperProvider.overrideWithValue(helper),
          selectedWeekdayProvider.overrideWith((ref) => DateTime.monday),
        ],
        child: const PplTrackerApp(skipSplash: true),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Start Workout'));
    await tester.pumpAndSettle();

    expect(find.text('Flat Barbell Bench Press'), findsOneWidget);
    expect(find.text('0/14 sets'), findsOneWidget);
  });
}

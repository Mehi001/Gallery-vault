import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:galeri_tool_for_you/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:galeri_tool_for_you/core/api/api_client.dart';

void main() {
  testWidgets('App initialization test', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
        child: const GalleryVaultApp(),
      ),
    );

    expect(find.byType(GalleryVaultApp), findsOneWidget);
  });
}

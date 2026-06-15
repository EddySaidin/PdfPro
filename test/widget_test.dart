import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf_pro/app.dart';
import 'package:pdf_pro/services/settings_service.dart';

void main() {
  testWidgets('PDF Pro home screen smoke test', (WidgetTester tester) async {
    final settings = SettingsService();
    await settings.init();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          // Use a test settings instance
        ],
        child: const PdfProApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Professional PDF Editor'), findsOneWidget);
  });
}

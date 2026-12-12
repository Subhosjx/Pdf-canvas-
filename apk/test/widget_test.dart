import 'package:flutter_test/flutter_test.dart';
import 'package:pdf_canvas/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('shows an empty canvas and PDF import action', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const PdfCanvasApp());
    await tester.pumpAndSettle();

    expect(find.text('PDF CANVAS'), findsOneWidget);
    expect(find.text('Make room for ideas.'), findsOneWidget);
    expect(find.text('Choose PDF files'), findsOneWidget);
  });
}

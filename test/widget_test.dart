import 'package:flutter_test/flutter_test.dart';
import 'package:docnexa/app.dart';

void main() {
  testWidgets('DocNexa dashboard displays all three tools', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const DocNexaApp());

    expect(find.text('DocNexa'), findsOneWidget);
    expect(find.text('Image to PDF'), findsOneWidget);
    expect(find.text('Image Compressor'), findsOneWidget);
    expect(find.text('PDF to Image'), findsOneWidget);
  });
}

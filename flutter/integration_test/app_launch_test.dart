import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:x_sign/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Android launch renders the Xsign home screen', (tester) async {
    await app.launchXSignApp(includeOfficialSource: false);
    await tester.pumpAndSettle();

    expect(find.text('Xsign'), findsOneWidget);
    expect(find.bySemanticsLabel('اليوم'), findsOneWidget);
    expect(find.bySemanticsLabel('الألعاب'), findsOneWidget);
    expect(find.bySemanticsLabel('التطبيقات'), findsOneWidget);
    expect(find.bySemanticsLabel('التوقيع'), findsOneWidget);
    expect(find.bySemanticsLabel('بحث'), findsOneWidget);
  });
}

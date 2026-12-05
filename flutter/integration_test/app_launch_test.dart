import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:x_sign/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Android launch renders the Xsign home screen', (tester) async {
    await app.launchXSignApp(includeOfficialSource: false);
    await tester.pumpAndSettle();

    expect(find.text('Xsign'), findsOneWidget);
    expect(find.text('اليوم'), findsWidgets);
    expect(find.text('الألعاب'), findsOneWidget);
    expect(find.text('التطبيقات'), findsOneWidget);
    expect(find.text('التوقيع'), findsOneWidget);
    expect(find.text('بحث'), findsOneWidget);
  });
}

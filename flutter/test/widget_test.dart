import 'package:flutter_test/flutter_test.dart';
import 'package:x_sign/data/xsign_source_service.dart';
import 'package:x_sign/domain/dashboard_models.dart';
import 'package:x_sign/main.dart';

class _MemoryRepository implements XSignSourceRepository {
  @override
  Future<List<XSignManagedSource>> readSources() async => const [];

  @override
  Future<void> writeSources(List<XSignManagedSource> sources) async {}

  @override
  Future<String?> readCatalog(String sourceId) async => null;

  @override
  Future<void> writeCatalog(String sourceId, String json) async {}
}

void main() {
  testWidgets('starts with the original five primary navigation areas',
      (tester) async {
    final service = XSignSourceService(repository: _MemoryRepository());
    await tester.pumpWidget(XSignApp(service: service));
    await tester.pumpAndSettle();

    expect(find.text('X-SIGN'), findsOneWidget);
    expect(find.text('اليوم'), findsWidgets);
    expect(find.text('الألعاب'), findsOneWidget);
    expect(find.text('التطبيقات'), findsOneWidget);
    expect(find.text('التوقيع'), findsOneWidget);
    expect(find.text('بحث'), findsOneWidget);

    service.dispose();
  });
}

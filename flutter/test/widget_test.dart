import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:x_sign/data/xsign_library_store.dart';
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
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final service = XSignSourceService(
      repository: _MemoryRepository(),
      includeOfficialSource: false,
    );
    final library = XSignLibraryStore(preferences);
    await tester.pumpWidget(
      XSignApp(service: service, libraryStore: library),
    );
    await tester.pumpAndSettle();

    expect(find.text('Xsign'), findsOneWidget);
    expect(find.text('اليوم'), findsWidgets);
    expect(find.bySemanticsLabel('الألعاب'), findsOneWidget);
    expect(find.bySemanticsLabel('التطبيقات'), findsOneWidget);
    expect(find.bySemanticsLabel('التوقيع'), findsOneWidget);
    expect(find.bySemanticsLabel('بحث'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('التوقيع'));
    await tester.pumpAndSettle();
    expect(find.text('مكتبة التوقيع'), findsOneWidget);

    service.dispose();
  });
}

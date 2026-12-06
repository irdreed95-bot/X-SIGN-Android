// The stable Flutter SDK still ships this API; silence its transitional deprecation notice.
// ignore: deprecated_member_use
import 'dart:io';
import 'dart:math';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/xsign_source_service.dart';
import 'data/xsign_library_store.dart';
import 'data/xsign_private_file_store.dart';
import 'data/xsign_signing_options_store.dart';
import 'domain/library_models.dart';
import 'domain/catalog_models.dart';
import 'domain/catalogue_endpoint.dart';
import 'domain/dashboard_models.dart';
import 'domain/signing_options.dart';

Future<void> main() => launchXSignApp();

/// Shared launch path for the production entry point and platform smoke tests.
Future<void> launchXSignApp({bool includeOfficialSource = true}) async {
  WidgetsFlutterBinding.ensureInitialized();
  // Render a visible bootstrap screen immediately. Plugin initialization must
  // never leave the user staring at Android's black launch window.
  runApp(XSignBootstrapApp(includeOfficialSource: includeOfficialSource));
}

class XSignAppDependencies {
  const XSignAppDependencies({
    required this.service,
    required this.libraryStore,
  });

  final XSignSourceService service;
  final XSignLibraryStore libraryStore;

  static Future<XSignAppDependencies> create({
    bool includeOfficialSource = true,
  }) async {
    final preferences = await SharedPreferences.getInstance();
    return XSignAppDependencies(
      service: XSignSourceService(
        repository: SharedPreferencesXSignSourceRepository(preferences),
        includeOfficialSource: includeOfficialSource,
      ),
      libraryStore: XSignLibraryStore(preferences),
    );
  }
}

ThemeData _xSignTheme() => ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF168BFF),
        brightness: Brightness.dark,
        surface: const Color(0xFF111A27),
      ),
      scaffoldBackgroundColor: const Color(0xFF080D15),
      canvasColor: const Color(0xFF101824),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF080D15),
        foregroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: const Color(0xFF121D2B),
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: Colors.white.withValues(alpha: .055)),
        ),
      ),
      dividerTheme: DividerThemeData(color: Colors.white.withValues(alpha: .07)),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF121D2B),
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: .06)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: Color(0xFF168BFF), width: 1.2),
        ),
      ),
    );

class XSignBootstrapApp extends StatelessWidget {
  const XSignBootstrapApp({
    super.key,
    this.includeOfficialSource = true,
  });

  final bool includeOfficialSource;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Xsign',
        debugShowCheckedModeBanner: false,
        theme: _xSignTheme(),
        home: _XSignBootstrapPage(
          includeOfficialSource: includeOfficialSource,
        ),
      );
}

class _XSignBootstrapPage extends StatefulWidget {
  const _XSignBootstrapPage({required this.includeOfficialSource});

  final bool includeOfficialSource;

  @override
  State<_XSignBootstrapPage> createState() => _XSignBootstrapPageState();
}

class _XSignBootstrapPageState extends State<_XSignBootstrapPage> {
  late Future<XSignAppDependencies> _startup;

  @override
  void initState() {
    super.initState();
    _startup = XSignAppDependencies.create(
      includeOfficialSource: widget.includeOfficialSource,
    );
  }

  void _retry() {
    setState(() => _startup = XSignAppDependencies.create(
          includeOfficialSource: widget.includeOfficialSource,
        ));
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<XSignAppDependencies>(
        future: _startup,
        builder: (context, snapshot) {
          if (snapshot.hasData) {
            return XSignHomePage(
              service: snapshot.data!.service,
              libraryStore: snapshot.data!.libraryStore,
            );
          }
          if (snapshot.hasError) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.error_outline,
                            size: 52, color: Colors.orangeAccent),
                        const SizedBox(height: 16),
                        const Text('تعذّر بدء Xsign',
                            style: TextStyle(fontSize: 20,
                                fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        const Text(
                          'حدث خطأ أثناء تهيئة التخزين. أعد المحاولة لعرض التطبيق.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        Text(snapshot.error.toString(),
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall),
                        const SizedBox(height: 18),
                        FilledButton.icon(
                          onPressed: _retry,
                          icon: const Icon(Icons.refresh),
                          label: const Text('إعادة المحاولة'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }
          return const Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 72,
                    height: 72,
                    child: Image(image: AssetImage('assets/xsign.png')),
                  ),
                  SizedBox(height: 22),
                  CircularProgressIndicator(),
                ],
              ),
            ),
          );
        },
      );
}

class XSignApp extends StatelessWidget {
  const XSignApp({super.key, required this.service, required this.libraryStore});

  final XSignSourceService service;
  final XSignLibraryStore libraryStore;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Xsign',
        debugShowCheckedModeBanner: false,
        theme: _xSignTheme(),
        home: XSignHomePage(service: service, libraryStore: libraryStore),
      );
}

class XSignHomePage extends StatefulWidget {
  const XSignHomePage({super.key, required this.service, required this.libraryStore});

  final XSignSourceService service;
  final XSignLibraryStore libraryStore;

  @override
  State<XSignHomePage> createState() => _XSignHomePageState();
}

class _XSignHomePageState extends State<XSignHomePage> {
  int _selectedIndex = 0;
  bool _loadingSources = true;
  bool _loadingLibrary = true;
  String? _sourceLoadError;
  String? _libraryLoadError;
  List<XSignImportedAppRecord> _importedApps = const [];
  List<XSignSignedAppRecord> _signedApps = const [];
  List<XSignCertificateRecord> _certificates = const [];
  bool _refreshing = false;
  bool _downloading = false;
  List<XSignManagedSource> _sources = const [];
  final Map<String, XSignCatalog> _catalogs = {};
  final Map<String, String> _sourceErrors = {};
  String _search = '';
  final XSignPrivateFileStore _privateFiles = XSignPrivateFileStore();

  static const _tabs = <XSignTab>[
    XSignTab.today,
    XSignTab.games,
    XSignTab.sources,
    XSignTab.library,
    XSignTab.search,
  ];

  @override
  void initState() {
    super.initState();
    _loadSources();
    _loadLibrary();
  }

  Future<void> _loadSources() async {
    try {
      final sources = await widget.service.sources();
      if (!mounted) return;
      setState(() {
        _sources = sources;
        _sourceLoadError = null;
      });
      // Show the official catalogue as soon as it is ready; larger community
      // feeds continue loading afterwards without blocking the first screen.
      for (final source in sources) {
        await _refreshSource(source);
        if (mounted && _loadingSources) {
          setState(() => _loadingSources = false);
        }
      }
      if (mounted && _loadingSources) {
        setState(() => _loadingSources = false);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingSources = false;
        _sourceLoadError = error.toString();
      });
    }
  }

  Future<void> _retrySourceLoad() async {
    setState(() {
      _loadingSources = true;
      _sourceLoadError = null;
    });
    await _loadSources();
  }

  Future<void> _loadLibrary() async {
    try {
      final values = await Future.wait([
        widget.libraryStore.importedApps(),
        widget.libraryStore.signedApps(),
        widget.libraryStore.certificates(),
      ]);
      if (!mounted) return;
      setState(() {
        _importedApps = values[0] as List<XSignImportedAppRecord>;
        _signedApps = values[1] as List<XSignSignedAppRecord>;
        _certificates = values[2] as List<XSignCertificateRecord>;
        _loadingLibrary = false;
        _libraryLoadError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingLibrary = false;
        _libraryLoadError = error.toString();
      });
    }
  }

  Future<void> _retryLibraryLoad() async {
    setState(() {
      _loadingLibrary = true;
      _libraryLoadError = null;
    });
    await _loadLibrary();
  }

  Future<void> _downloadCatalogApp(
    XSignCatalogApp app,
    Uri url,
    String version,
  ) async {
    if (_downloading) return;
    setState(() => _downloading = true);
    _showMessage('جاري تنزيل ${app.name}…');
    XSignStoredPrivateFile? downloaded;
    try {
      final requestedName = '${app.name}-${version}.ipa';
      downloaded = await _privateFiles.downloadFromUri(
        url,
        fileName: requestedName,
      );
      final uuid = List.generate(
        32,
        (_) => Random.secure().nextInt(16).toRadixString(16),
      ).join();
      await widget.libraryStore.addImported(XSignImportedAppRecord(
        uuid: uuid,
        date: DateTime.now(),
        identifier: app.bundleIdentifier ?? app.catalogId,
        name: app.name,
        version: version,
        icon: app.iconUrl?.toString(),
        localFilePath: downloaded.file.path,
        originalFileName: downloaded.originalName,
      ));
      await _loadLibrary();
      if (mounted) _showMessage('اكتمل التنزيل وحُفظ الملف داخل المكتبة.');
    } catch (error) {
      if (downloaded != null && await downloaded.file.exists()) {
        await _privateFiles.deleteStored(downloaded.file);
      }
      if (mounted) _showMessage('تعذّر تنزيل التطبيق: $error');
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  Future<void> _importIpa() async {
    XSignStoredPrivateFile? stored;
    try {
      stored = await _privateFiles.pickAndStoreWithMetadata(
        XSignPrivateFileKind.ipa,
      );
      if (stored == null) return;
      final uuid = List.generate(
        32,
        (_) => Random.secure().nextInt(16).toRadixString(16),
      ).join();
      await widget.libraryStore.addImported(XSignImportedAppRecord(
        uuid: uuid,
        date: DateTime.now(),
        identifier: 'IPA',
        name: stored.originalName,
        version: 'لم تُحلّل البيانات بعد',
        localFilePath: stored.file.path,
        originalFileName: stored.originalName,
      ));
      await _loadLibrary();
      if (mounted) _showMessage('تم حفظ ملف IPA داخل مساحة Xsign الخاصة.');
    } catch (error) {
      if (stored != null && await stored.file.exists()) {
        await _privateFiles.deleteStored(stored.file);
      }
      if (mounted) _showMessage('تعذّر استيراد الملف: $error');
    }
  }

  Future<void> _deleteImported(XSignImportedAppRecord app) async {
    final path = app.localFilePath;
    if (path != null && path.isNotEmpty) {
      final file = File(path);
      if (await file.exists()) await _privateFiles.deleteStored(file);
    }
    await widget.libraryStore.deleteImported(app.uuid);
    await _loadLibrary();
  }

  Future<void> _deleteSigned(XSignSignedAppRecord app) async {
    await widget.libraryStore.deleteSigned(app.uuid);
    await _loadLibrary();
  }

  List<XSignCatalogApp> get _allApps {
    final seen = <String>{};
    final result = <XSignCatalogApp>[];
    for (final catalog in _catalogs.values) {
      for (final app in catalog.apps) {
        final key = app.bundleIdentifier?.trim().toLowerCase();
        final identity = key == null || key.isEmpty ? app.catalogId : key;
        if (seen.add(identity)) result.add(app);
      }
    }
    return result;
  }

  List<XSignCatalogApp> get _todayApps {
    final items = [..._allApps];
    items.sort((a, b) {
      final aDate = a.versions.isEmpty ? '' : (a.versions.first.date ?? '');
      final bDate = b.versions.isEmpty ? '' : (b.versions.first.date ?? '');
      return bDate.compareTo(aDate);
    });
    return items.take(12).toList(growable: false);
  }

  Future<void> _addSource() async {
    final result = await showDialog<XSignManagedSource>(
      context: context,
      builder: (context) => const _AddSourceDialog(),
    );
    if (result == null) return;
    try {
      await widget.service.addSource(result);
      await _loadSources();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تمت إضافة السورس')),
        );
      }
      await _refreshSource(result);
    } catch (error) {
      if (mounted) _showMessage(error.toString());
    }
  }

  Future<void> _refreshSource(XSignManagedSource source) async {
    if (_refreshing) return;
    setState(() {
      _refreshing = true;
      _sourceErrors.remove(source.id);
    });
    try {
      final result = await widget.service.refresh(source);
      if (!mounted) return;
      setState(() {
        _catalogs[source.id] = result.catalog;
        if (result.refreshError != null) {
          _sourceErrors[source.id] = result.refreshError!;
        } else {
          _sourceErrors.remove(source.id);
        }
      });
      if (result.refreshError != null) {
        _showMessage('تعذّر التحديث؛ عُرضت آخر نسخة محفوظة.');
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _sourceErrors[source.id] = error.toString());
      _showMessage(error.toString());
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<void> _refreshAll() async {
    for (final source in _sources) {
      await _refreshSource(source);
    }
  }

  Future<void> _removeSource(XSignManagedSource source) async {
    await widget.service.removeSource(source.id);
    if (!mounted) return;
    setState(() {
      _sources = _sources.where((item) => item.id != source.id).toList();
      _catalogs.remove(source.id);
      _sourceErrors.remove(source.id);
    });
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = _tabs[_selectedIndex].arabicTitle;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 76,
          titleSpacing: 18,
          title: Row(
            children: [
              Container(
                width: 43,
                height: 43,
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(15),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF268FFF), Color(0xFF104A91)],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF168BFF).withValues(alpha: .22),
                      blurRadius: 18,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Image.asset('assets/xsign.png', fit: BoxFit.contain),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('Xsign',
                      style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900,
                          letterSpacing: .2)),
                  Text(title,
                      style: const TextStyle(fontSize: 11, color: Color(0xFF8FA7C2),
                          fontWeight: FontWeight.w600)),
                ],
              ),
              const Spacer(),
              Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF142235),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white.withValues(alpha: .06)),
                ),
                child: IconButton(
                  tooltip: 'الإعدادات',
                  onPressed: _showSettings,
                  icon: const Icon(Icons.tune_rounded, size: 21),
                ),
              ),
            ],
          ),
        ),
        body: IndexedStack(
          index: _selectedIndex,
          children: [
            _catalogPage(
              title: 'اليوم',
              apps: _todayApps,
              emptyTitle: 'مكتبتك بانتظار السورسات',
              emptyMessage: 'سيظهر هنا أحدث ما نُشر في السورسات الرسمية.',
            ),
            _catalogPage(
              title: 'الألعاب',
              apps: _allApps.where((app) => app.isGame == true).toList(growable: false),
              emptyTitle: 'لا توجد ألعاب بعد',
              emptyMessage: 'ستظهر الألعاب عندما يجلب التطبيق بيانات السورسات.',
            ),
            _catalogPage(
              title: 'التطبيقات',
              apps: _allApps.where((app) => app.isGame != true).toList(growable: false),
              emptyTitle: 'لا توجد تطبيقات بعد',
              emptyMessage: 'ستظهر التطبيقات عندما يجلب التطبيق بيانات السورسات.',
            ),
            _libraryPage(),
            _searchPage(),
          ],
        ),
        bottomNavigationBar: _XSignBottomBar(
          selectedIndex: _selectedIndex,
          onSelected: (index) => setState(() => _selectedIndex = index),
        ),
      ),
    );
  }

  Widget _catalogPage({
    required String title,
    required List<XSignCatalogApp> apps,
    required String emptyTitle,
    required String emptyMessage,
  }) {
    if (_loadingSources) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_sourceLoadError != null) {
      return _EmptyState(
        icon: Icons.error_outline,
        title: 'تعذّر تحميل السورسات',
        message: _sourceLoadError!,
        actionLabel: 'إعادة المحاولة',
        onAction: _retrySourceLoad,
      );
    }
    if (apps.isEmpty) {
      return _EmptyState(
        icon: Icons.grid_view_rounded,
        title: emptyTitle,
        message: emptyMessage,
        actionLabel: 'إضافة سورس',
        onAction: _addSource,
      );
    }
    return RefreshIndicator(
      onRefresh: _refreshAll,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
        itemCount: apps.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _SectionHeading(title: title, count: apps.length),
            );
          }
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _CatalogAppTile(
              app: apps[index - 1],
              onDownload: (url, version) =>
                  _downloadCatalogApp(apps[index - 1], url, version),
            ),
          );
        },
      ),
    );
  }

  Widget _libraryPage() {
    if (_loadingLibrary) return const Center(child: CircularProgressIndicator());
    if (_libraryLoadError != null) {
      return _EmptyState(
        icon: Icons.error_outline,
        title: 'تعذّر تحميل المكتبة',
        message: _libraryLoadError!,
        actionLabel: 'إعادة المحاولة',
        onAction: _retryLibraryLoad,
      );
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _importIpa,
              icon: const Icon(Icons.file_open_outlined),
              label: const Text('استيراد ملف IPA'),
            ),
          ),
        ),
        Expanded(
          child: _importedApps.isEmpty && _signedApps.isEmpty
              ? const _EmptyState(
                  icon: Icons.folder_special_outlined,
                  title: 'مكتبة التوقيع',
                  message:
                      'يمكنك حفظ ملفات IPA هنا. تحليل الحزمة وتوقيعها يحتاجان إلى محرك iOS متوافق لم يُنقل بعد.',
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  children: [
                    _SectionHeading(
                      title: 'التطبيقات المستوردة',
                      count: _importedApps.length,
                    ),
                    for (final app in _importedApps)
                      Card(
                        child: ListTile(
                          leading: const Icon(Icons.inventory_2_outlined),
                          title: Text(app.name),
                          subtitle: Text(
                            '${app.identifier} • ${app.version}',
                            textDirection: TextDirection.ltr,
                          ),
                          trailing: IconButton(
                            tooltip: 'حذف',
                            onPressed: () => _deleteImported(app),
                            icon: const Icon(Icons.delete_outline),
                          ),
                        ),
                      ),
                    const SizedBox(height: 16),
                    _SectionHeading(
                      title: 'النسخ الموقّعة',
                      count: _signedApps.length,
                    ),
                    for (final app in _signedApps)
                      Card(
                        child: ListTile(
                          title: Text(app.name),
                          subtitle: Text(
                            '${app.identifier} • ${app.version}',
                            textDirection: TextDirection.ltr,
                          ),
                          trailing: IconButton(
                            tooltip: 'حذف',
                            onPressed: () => _deleteSigned(app),
                            icon: const Icon(Icons.delete_outline),
                          ),
                        ),
                      ),
                    const SizedBox(height: 12),
                    Text(
                      'الشهادات المحفوظة: ${_certificates.length}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _searchPage() {
    final query = _search.trim().toLowerCase();
    final results = query.isEmpty
        ? const <XSignCatalogApp>[]
        : _allApps.where((app) {
            return app.name.toLowerCase().contains(query) ||
                (app.developerName ?? '').toLowerCase().contains(query) ||
                (app.bundleIdentifier ?? '').toLowerCase().contains(query);
          }).toList(growable: false);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            onChanged: (value) => setState(() => _search = value),
            decoration: InputDecoration(
              hintText: 'ابحث عن تطبيق أو لعبة',
              prefixIcon: const Icon(Icons.search),
              filled: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        Expanded(
          child: query.isEmpty
              ? const Center(child: Text('اكتب اسم التطبيق للبحث'))
              : results.isEmpty
                  ? const Center(child: Text('لا توجد نتائج'))
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      itemCount: results.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, index) => _CatalogAppTile(
                        app: results[index],
                        onDownload: (url, version) =>
                            _downloadCatalogApp(results[index], url, version),
                      ),
                    ),
        ),
      ],
    );
  }

  void _showSourcesManager() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setModalState) => Directionality(
          textDirection: TextDirection.rtl,
          child: SafeArea(
            child: SizedBox(
              height: MediaQuery.of(context).size.height * 0.72,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('إدارة السورسات',
                        style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 8),
                    const Text('السورسات الرسمية محمية ولا يمكن حذفها.'),
                    const SizedBox(height: 10),
                    Expanded(
                      child: ListView.builder(
                        itemCount: _sources.length,
                        itemBuilder: (context, index) {
                          final source = _sources[index];
                          final protected =
                              XSignCatalogueEndpoint.isProtectedId(source.id);
                          return Card(
                            child: ListTile(
                              title: Text(source.name),
                              subtitle: Text(
                                source.url,
                                textDirection: TextDirection.ltr,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: 'تحديث',
                                    onPressed: _refreshing
                                        ? null
                                        : () async {
                                            await _refreshSource(source);
                                            if (sheetContext.mounted) {
                                              setModalState(() {});
                                            }
                                          },
                                    icon: const Icon(Icons.refresh),
                                  ),
                                  IconButton(
                                    tooltip: protected ? 'سورس رسمي محمي' : 'حذف',
                                    onPressed: protected
                                        ? null
                                        : () async {
                                            await _removeSource(source);
                                            if (sheetContext.mounted) {
                                              setModalState(() {});
                                            }
                                          },
                                    icon: const Icon(Icons.delete_outline),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        _addSource();
                      },
                      icon: const Icon(Icons.add),
                      label: const Text('إضافة سورس'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showSigningOptions() async {
    final preferences = await SharedPreferences.getInstance();
    if (!mounted) return;
    final store = XSignSigningOptionsStore(preferences);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _SigningOptionsPanel(store: store),
    );
  }

  void _showCertificates() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: SizedBox(
            height: MediaQuery.of(sheetContext).size.height * .65,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('الشهادات', style: Theme.of(sheetContext).textTheme.titleLarge),
                  const SizedBox(height: 12),
                  if (_certificates.isEmpty)
                    const Expanded(
                      child: _EmptyState(
                        icon: Icons.verified_user_outlined,
                        title: 'لا توجد شهادات محفوظة',
                        message: 'إضافة الشهادات والتحقق من ملفات P12 وMobileProvision ما زالت ضمن الأجزاء التي تحتاج إلى نقل محرك الشهادات الأصلي.',
                      ),
                    )
                  else
                    Expanded(
                      child: ListView.separated(
                        itemCount: _certificates.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final cert = _certificates[index];
                          final status = cert.revoked
                              ? 'ملغاة'
                              : cert.isExpired
                                  ? 'منتهية الصلاحية'
                                  : 'صالحة حسب التاريخ المحفوظ';
                          return Card(
                            child: ListTile(
                              leading: const Icon(Icons.verified_user_outlined),
                              title: Text(cert.nickname?.isNotEmpty == true
                                  ? cert.nickname!
                                  : 'شهادة ${index + 1}'),
                              subtitle: Text(
                                'الانتهاء: ${cert.expiration.toLocal()} • $status',
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showSettings() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('الإعدادات', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 10),
                const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.info_outline),
                  title: Text('حول X-SIGN'),
                  subtitle: Text('نسخة Flutter قيد نقل الوظائف الأصلية.'),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.tune),
                  title: const Text('خيارات التوقيع'),
                  subtitle: const Text('حفظ تفضيلات التخصيص محلياً'),
                  onTap: () {
                    Navigator.pop(context);
                    _showSigningOptions();
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.verified_user_outlined),
                  title: const Text('الشهادات'),
                  subtitle: Text('المحفوظة: ${_certificates.length}'),
                  onTap: () {
                    Navigator.pop(context);
                    _showCertificates();
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.source_outlined),
                  title: const Text('إدارة السورسات'),
                  onTap: () {
                    Navigator.pop(context);
                    _showSourcesManager();
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.sync),
                  title: const Text('تحديث جميع السورسات'),
                  onTap: () {
                    Navigator.pop(context);
                    _refreshAll();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SigningOptionsPanel extends StatefulWidget {
  const _SigningOptionsPanel({required this.store});

  final XSignSigningOptionsStore store;

  @override
  State<_SigningOptionsPanel> createState() => _SigningOptionsPanelState();
}

class _SigningOptionsPanelState extends State<_SigningOptionsPanel> {
  XSignSigningOptions? _options;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final options = await widget.store.load();
      if (mounted) setState(() => _options = options);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  Future<void> _setBoolean(String key, bool value) async {
    final current = _options;
    if (current == null || _saving) return;
    setState(() => _saving = true);
    try {
      final json = <String, dynamic>{...current.toJson(), key: value};
      final updated = XSignSigningOptions.fromJson(json);
      await widget.store.save(updated);
      if (mounted) setState(() => _options = updated);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _reset() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final defaults = XSignSigningOptions.defaults();
      await widget.store.save(defaults);
      if (mounted) {
        setState(() {
          _options = defaults;
          _error = null;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final options = _options;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: SizedBox(
          height: MediaQuery.of(context).size.height * .78,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
            child: options == null
                ? Center(
                    child: _error == null
                        ? const CircularProgressIndicator()
                        : Text('تعذّر تحميل الخيارات: $_error'),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'خيارات التوقيع',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                          ),
                          TextButton(
                            onPressed: _saving ? null : _reset,
                            child: const Text('استعادة الافتراضي'),
                          ),
                        ],
                      ),
                      const Text(
                        'هذه التفضيلات تُحفظ محلياً. تفعيلها لا يعني أن محرك توقيع iOS أصبح متاحاً على أندرويد.',
                        style: TextStyle(color: Color(0xFF91A5BC), fontSize: 12),
                      ),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(_error!, style: const TextStyle(color: Colors.orangeAccent)),
                        ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: ListView(
                          children: [
                            _option('حماية PPQ', options.ppqProtection, 'ppqProtection'),
                            _option('الحماية الديناميكية', options.dynamicProtection, 'dynamicProtection'),
                            _option('مشاركة الملفات', options.fileSharing, 'fileSharing'),
                            _option('مشاركة ملفات iTunes', options.itunesFileSharing, 'itunesFileSharing'),
                            _option('إزالة ملف Provisioning', options.removeProvisioning, 'removeProvisioning'),
                            _option('حقن المكتبات داخل الإضافات', options.injectIntoExtensions, 'injectIntoExtensions'),
                            _option('دمج Entitlements', options.mergeEntitlements, 'mergeEntitlements'),
                            _option('التثبيت بعد التوقيع', options.postInstallAppAfterSigned, 'post_installAppAfterSigned'),
                            _option('حذف التطبيق بعد التوقيع', options.postDeleteAppAfterSigned, 'post_deleteAppAfterSigned'),
                            _option('دعم ProMotion', options.proMotion, 'proMotion'),
                            _option('وضع الألعاب', options.gameMode, 'gameMode'),
                            _option('ملء الشاشة على iPad', options.ipadFullscreen, 'ipadFullscreen'),
                            _option('إزالة URL Scheme', options.removeUrlScheme, 'removeURLScheme'),
                            _option('تغيير ملفات اللغة للاسم المخصص', options.changeLanguageFilesForCustomDisplayName, 'changeLanguageFilesForCustomDisplayName'),
                            _option('تجربة Liquid Glass', options.experimentSupportLiquidGlass, 'experiment_supportLiquidGlass'),
                            _option('تعطيل Liquid Glass', options.experimentDisableLiquidGlass, 'experiment_disableLiquidGlass'),
                            _option('استبدال Substrate بـ Ellekit', options.experimentReplaceSubstrateWithEllekit, 'experiment_replaceSubstrateWithEllekit'),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _option(String title, bool value, String key) => SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(title),
        value: value,
        onChanged: _saving ? null : (next) => _setBoolean(key, next),
      );
}

class _XSignBottomBar extends StatelessWidget {
  const _XSignBottomBar({
    required this.selectedIndex,
    required this.onSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  static const _items = <(IconData, IconData, String)>[
    (Icons.today_outlined, Icons.today_rounded, 'اليوم'),
    (Icons.sports_esports_outlined, Icons.sports_esports_rounded, 'الألعاب'),
    (Icons.apps_outlined, Icons.apps_rounded, 'التطبيقات'),
    (Icons.draw_outlined, Icons.draw_rounded, 'التوقيع'),
    (Icons.search_rounded, Icons.search_rounded, 'بحث'),
  ];

  @override
  Widget build(BuildContext context) => SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(14, 4, 14, 10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xF0121D2B),
            borderRadius: BorderRadius.circular(25),
            border: Border.all(color: Colors.white.withValues(alpha: .075)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: .34),
                blurRadius: 26,
                offset: const Offset(0, 9),
              ),
            ],
          ),
          child: Row(
            children: List.generate(_items.length, (index) {
              final item = _items[index];
              final selected = selectedIndex == index;
              return Expanded(
                child: Semantics(
                  button: true,
                  selected: selected,
                  label: item.$3,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(19),
                    onTap: () => onSelected(index),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 240),
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        gradient: selected
                            ? const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [Color(0xFF1B82E8), Color(0xFF1055A5)],
                              )
                            : null,
                        boxShadow: selected
                            ? [
                                BoxShadow(
                                  color: const Color(0xFF168BFF).withValues(alpha: .22),
                                  blurRadius: 14,
                                  offset: const Offset(0, 4),
                                ),
                              ]
                            : null,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(selected ? item.$2 : item.$1,
                              size: 21,
                              color: selected
                                  ? Colors.white
                                  : const Color(0xFF8295AB)),
                          AnimatedSize(
                            duration: const Duration(milliseconds: 180),
                            curve: Curves.easeOut,
                            child: selected
                                ? Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(item.$3,
                                        maxLines: 1,
                                        style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w800)),
                                  )
                                : const SizedBox(height: 0),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      );
}

class _AddSourceDialog extends StatefulWidget {
  const _AddSourceDialog();

  @override
  State<_AddSourceDialog> createState() => _AddSourceDialogState();
}

class _AddSourceDialogState extends State<_AddSourceDialog> {
  final _id = TextEditingController();
  final _name = TextEditingController();
  final _url = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _id.dispose();
    _name.dispose();
    _url.dispose();
    super.dispose();
  }

  void _submit() {
    final source = XSignManagedSource(
      id: _id.text.trim(),
      name: _name.text.trim(),
      url: _url.text.trim(),
    );
    if (source.id.isEmpty || source.name.isEmpty || source.safeUri == null) {
      setState(() => _error = 'أدخل معرّفاً واسماً ورابط HTTPS صالحاً.');
      return;
    }
    Navigator.pop(context, source);
  }

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('إضافة سورس'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: _id,
                  decoration: const InputDecoration(labelText: 'معرّف السورس'),
                ),
                TextField(
                  controller: _name,
                  decoration: const InputDecoration(labelText: 'اسم السورس'),
                ),
                TextField(
                  controller: _url,
                  keyboardType: TextInputType.url,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(labelText: 'رابط HTTPS'),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(_error!,
                        style: const TextStyle(color: Colors.redAccent)),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('إلغاء'),
            ),
            FilledButton(onPressed: _submit, child: const Text('إضافة')),
          ],
        ),
      );
}

class _CatalogAppTile extends StatelessWidget {
  const _CatalogAppTile({required this.app, this.onDownload});

  final XSignCatalogApp app;
  final Future<void> Function(Uri url, String version)? onDownload;

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            showDragHandle: true,
            backgroundColor: const Color(0xFF101A27),
            builder: (context) => _CatalogAppDetails(
              app: app,
              onDownload: onDownload,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(13, 13, 12, 13),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF3D9FFF), Color(0xFF183B69)],
                    ),
                  ),
                  child: _AppIcon(uri: app.iconUrl),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(app.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 5),
                      Text(
                        [
                          if (app.developerName != null) app.developerName!,
                          if (app.version != null) 'الإصدار ${app.version}',
                          if (app.isGame == true) 'لعبة',
                        ].join('  •  '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 11, color: Color(0xFF91A5BC)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: const Color(0xFF1A2B40),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.arrow_back_ios_new_rounded,
                      size: 14, color: Color(0xFF91BDEB)),
                ),
              ],
            ),
          ),
        ),
      );
}

class _AppIcon extends StatelessWidget {
  const _AppIcon({this.uri});

  final Uri? uri;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: SizedBox(
          width: 54,
          height: 54,
          child: uri == null
              ? const ColoredBox(
                  color: Color(0xFF26364A),
                  child: Icon(Icons.apps),
                )
              : Image.network(
                  uri.toString(),
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const ColoredBox(
                    color: Color(0xFF26364A),
                    child: Icon(Icons.apps),
                  ),
                ),
        ),
      );
}

class _CatalogAppDetails extends StatelessWidget {
  const _CatalogAppDetails({required this.app, this.onDownload});

  final XSignCatalogApp app;
  final Future<void> Function(Uri url, String version)? onDownload;

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _AppIcon(uri: app.iconUrl),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(app.name,
                          style: Theme.of(context).textTheme.titleLarge),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (app.subtitle != null) Text(app.subtitle!),
                if (app.developerName != null)
                  Text('المطوّر: ${app.developerName!}'),
                if (app.bundleIdentifier != null)
                  Text('Bundle ID: ${app.bundleIdentifier!}',
                      textDirection: TextDirection.ltr),
                const SizedBox(height: 12),
                Text(app.description),
                const SizedBox(height: 18),
                Text('الإصدارات',
                    style: Theme.of(context).textTheme.titleMedium),
                if (app.versions.isNotEmpty)
                  for (final release in app.versions)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(release.version),
                      subtitle: Text(release.date ?? ''),
                      trailing: IconButton(
                        tooltip: 'تنزيل إلى المكتبة',
                        onPressed: onDownload == null
                            ? null
                            : () => onDownload!(release.downloadUrl, release.version),
                        icon: const Icon(Icons.download_outlined),
                      ),
                    )
                else
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(app.version ?? 'الإصدار الحالي'),
                    trailing: IconButton(
                      tooltip: 'تنزيل إلى المكتبة',
                      onPressed: onDownload == null
                          ? null
                          : () => onDownload!(app.currentDownloadUrl, app.version ?? 'latest'),
                      icon: const Icon(Icons.download_outlined),
                    ),
                  ),
                const SizedBox(height: 12),
                const Text(
                  'يُحفظ ملف IPA داخل مكتبة Xsign. تثبيت حزم iOS على أندرويد غير مدعوم.',
                  style: TextStyle(color: Colors.orangeAccent),
                ),
              ],
            ),
          ),
        ),
      );
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 7, bottom: 4),
        child: Row(
          children: [
            Container(
              width: 4,
              height: 23,
              decoration: BoxDecoration(
                color: const Color(0xFF2694FF),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(width: 10),
            Text(title,
                style: const TextStyle(
                    fontSize: 19, fontWeight: FontWeight.w900)),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFF142A42),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFF25486B)),
              ),
              child: Text('$count',
                  style: const TextStyle(
                      color: Color(0xFF9ACBFF),
                      fontSize: 11,
                      fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 48, color: const Color(0xFF77AEF2)),
              const SizedBox(height: 16),
              Text(title, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(message, textAlign: TextAlign.center),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: onAction,
                  icon: const Icon(Icons.add),
                  label: Text(actionLabel!),
                ),
              ],
            ],
          ),
        ),
      );
}

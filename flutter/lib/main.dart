// The stable Flutter SDK still ships this API; silence its transitional deprecation notice.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/xsign_source_service.dart';
import 'data/xsign_library_store.dart';
import 'domain/library_models.dart';
import 'domain/catalog_models.dart';
import 'domain/catalogue_endpoint.dart';
import 'domain/dashboard_models.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Render a visible bootstrap screen immediately. Plugin initialization must
  // never leave the user staring at Android's black launch window.
  runApp(const XSignBootstrapApp());
}

class XSignAppDependencies {
  const XSignAppDependencies({
    required this.service,
    required this.libraryStore,
  });

  final XSignSourceService service;
  final XSignLibraryStore libraryStore;

  static Future<XSignAppDependencies> create() async {
    final preferences = await SharedPreferences.getInstance();
    return XSignAppDependencies(
      service: XSignSourceService(
        repository: SharedPreferencesXSignSourceRepository(preferences),
      ),
      libraryStore: XSignLibraryStore(preferences),
    );
  }
}

ThemeData _xSignTheme() => ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF2878D0),
        brightness: Brightness.dark,
      ),
      scaffoldBackgroundColor: const Color(0xFF0D1118),
      cardTheme: const CardThemeData(
        color: Color(0xFF171E29),
        elevation: 0,
        margin: EdgeInsets.zero,
      ),
    );

class XSignBootstrapApp extends StatelessWidget {
  const XSignBootstrapApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Xsign',
        debugShowCheckedModeBanner: false,
        theme: _xSignTheme(),
        home: const _XSignBootstrapPage(),
      );
}

class _XSignBootstrapPage extends StatefulWidget {
  const _XSignBootstrapPage();

  @override
  State<_XSignBootstrapPage> createState() => _XSignBootstrapPageState();
}

class _XSignBootstrapPageState extends State<_XSignBootstrapPage> {
  late Future<XSignAppDependencies> _startup;

  @override
  void initState() {
    super.initState();
    _startup = XSignAppDependencies.create();
  }

  void _retry() {
    setState(() => _startup = XSignAppDependencies.create());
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
  List<XSignManagedSource> _sources = const [];
  final Map<String, XSignCatalog> _catalogs = {};
  final Map<String, String> _sourceErrors = {};
  String _search = '';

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
        _loadingSources = false;
        _sourceLoadError = null;
      });
      await _refreshAll();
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

  Future<void> _deleteImported(XSignImportedAppRecord app) async {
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
          title: Row(
            children: [
              Image.asset('assets/xsign.png', width: 30, height: 30),
              const SizedBox(width: 9),
              const Text('Xsign', style: TextStyle(fontWeight: FontWeight.w800)),
              const Spacer(),
              Text(title, style: Theme.of(context).textTheme.labelLarge),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'الإعدادات',
              onPressed: _showSettings,
              icon: const Icon(Icons.settings_outlined),
            ),
          ],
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
        bottomNavigationBar: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: (index) =>
              setState(() => _selectedIndex = index),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.today_outlined),
              selectedIcon: Icon(Icons.today),
              label: 'اليوم',
            ),
            NavigationDestination(
              icon: Icon(Icons.sports_esports_outlined),
              selectedIcon: Icon(Icons.sports_esports),
              label: 'الألعاب',
            ),
            NavigationDestination(
              icon: Icon(Icons.apps_outlined),
              selectedIcon: Icon(Icons.apps),
              label: 'التطبيقات',
            ),
            NavigationDestination(
              icon: Icon(Icons.folder_open_outlined),
              selectedIcon: Icon(Icons.folder),
              label: 'التوقيع',
            ),
            NavigationDestination(
              icon: Icon(Icons.search),
              label: 'بحث',
            ),
          ],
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
            child: _CatalogAppTile(app: apps[index - 1]),
          );
        },
      ),
    );
  }

  Widget _sourcesPage() {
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
    if (_sources.isEmpty) {
      return _EmptyState(
        icon: Icons.source_outlined,
        title: 'لا توجد سورسات مضافة',
        message: 'أضف رابط سورس HTTPS متوافق لبدء تحميل كتالوج التطبيقات.',
        actionLabel: 'إضافة سورس',
        onAction: _addSource,
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
      children: [
        _SectionHeading(title: 'السورسات', count: _sources.length),
        const SizedBox(height: 12),
        for (final source in _sources) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.storage_rounded, color: Color(0xFF80B8FF)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(source.name,
                            style: const TextStyle(fontWeight: FontWeight.bold)),
                      ),
                      IconButton(
                        tooltip: 'تحديث',
                        onPressed: _refreshing ? null : () => _refreshSource(source),
                        icon: const Icon(Icons.refresh),
                      ),
                      IconButton(
                        tooltip: 'حذف',
                        onPressed: XSignCatalogueEndpoint.isProtectedId(source.id)
                            ? null
                            : () => _removeSource(source),
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(source.url,
                      textDirection: TextDirection.ltr,
                      style: Theme.of(context).textTheme.bodySmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis),
                  if (_catalogs[source.id] case final catalog?) ...[
                    const SizedBox(height: 10),
                    Text('${catalog.apps.length} تطبيق / لعبة',
                        style: const TextStyle(color: Color(0xFF91BFFF))),
                  ],
                  if (_sourceErrors[source.id] case final error?) ...[
                    const SizedBox(height: 8),
                    Text(error, style: const TextStyle(color: Colors.orangeAccent)),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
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
    if (_importedApps.isEmpty && _signedApps.isEmpty) {
      return const _EmptyState(
        icon: Icons.folder_special_outlined,
        title: 'مكتبة التوقيع',
        message:
            'ستظهر هنا التطبيقات المستوردة والنسخ الموقّعة. استيراد الحزم والتوقيع الفعلي يحتاجان إلى محرك النظام الخاص بالمنصة.',
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        _SectionHeading(title: 'التطبيقات المستوردة', count: _importedApps.length),
        for (final app in _importedApps)
          Card(
            child: ListTile(
              title: Text(app.name),
              subtitle: Text('${app.identifier} • ${app.version}', textDirection: TextDirection.ltr),
              trailing: IconButton(
                tooltip: 'حذف',
                onPressed: () => _deleteImported(app),
                icon: const Icon(Icons.delete_outline),
              ),
            ),
          ),
        const SizedBox(height: 16),
        _SectionHeading(title: 'النسخ الموقّعة', count: _signedApps.length),
        for (final app in _signedApps)
          Card(
            child: ListTile(
              title: Text(app.name),
              subtitle: Text('${app.identifier} • ${app.version}', textDirection: TextDirection.ltr),
              trailing: IconButton(
                tooltip: 'حذف',
                onPressed: () => _deleteSigned(app),
                icon: const Icon(Icons.delete_outline),
              ),
            ),
          ),
        const SizedBox(height: 12),
        Text('الشهادات المحفوظة: ${_certificates.length}',
            style: Theme.of(context).textTheme.bodySmall),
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
                      itemBuilder: (_, index) => _CatalogAppTile(app: results[index]),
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
  const _CatalogAppTile({required this.app});

  final XSignCatalogApp app;

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          leading: _AppIcon(uri: app.iconUrl),
          title: Text(app.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(
            [
              if (app.developerName != null) app.developerName!,
              if (app.version != null) 'الإصدار ${app.version}',
              if (app.isGame == true) 'لعبة',
            ].join(' • '),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: const Icon(Icons.chevron_left),
          onTap: () => showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            showDragHandle: true,
            builder: (context) => _CatalogAppDetails(app: app),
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
  const _CatalogAppDetails({required this.app});

  final XSignCatalogApp app;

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
                if (app.versions.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Text('الإصدارات',
                      style: Theme.of(context).textTheme.titleMedium),
                  for (final release in app.versions)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(release.version),
                      subtitle: Text(release.date ?? ''),
                      trailing: const Icon(Icons.download_outlined),
                    ),
                ],
                const SizedBox(height: 12),
                const Text(
                  'تنزيل وتثبيت الحزم سيُفعّل بعد اكتمال طبقة إدارة الملفات والتثبيت الخاصة بالمنصة.',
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
  Widget build(BuildContext context) => Row(
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const Spacer(),
          Text('$count', style: Theme.of(context).textTheme.labelLarge),
        ],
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

import 'dart:io';
import 'dart:math';

import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

enum XSignPrivateFileKind {
  ipa,
  certificate,
  provisioningProfile,
  tweak,
}

class XSignPickedFile {
  const XSignPickedFile({
    required this.path,
    required this.name,
    required this.size,
  });

  final String path;
  final String name;
  final int size;
}

abstract interface class XSignFilePicker {
  Future<XSignPickedFile?> pick(List<String> extensions);
}

class PlatformXSignFilePicker implements XSignFilePicker {
  const PlatformXSignFilePicker();

  @override
  Future<XSignPickedFile?> pick(List<String> extensions) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: extensions,
      allowMultiple: false,
      withData: false,
    );
    if (result == null || result.files.isEmpty) return null;
    final file = result.files.single;
    final path = file.path;
    if (path == null || path.isEmpty) return null;
    return XSignPickedFile(path: path, name: file.name, size: file.size);
  }
}

abstract interface class XSignPrivateDirectoryProvider {
  Future<Directory> applicationSupportDirectory();
  Future<Directory> temporaryDirectory();
}

class PlatformXSignPrivateDirectoryProvider
    implements XSignPrivateDirectoryProvider {
  const PlatformXSignPrivateDirectoryProvider();

  @override
  Future<Directory> applicationSupportDirectory() =>
      getApplicationSupportDirectory();

  @override
  Future<Directory> temporaryDirectory() => getTemporaryDirectory();
}

/// Copies user-selected IPA and certificate files into app-private storage.
/// The source file is never moved or deleted.
class XSignPrivateFileStore {
  XSignPrivateFileStore({
    XSignPrivateDirectoryProvider? directories,
    XSignFilePicker? picker,
  })  : _directories =
            directories ?? const PlatformXSignPrivateDirectoryProvider(),
        _picker = picker ?? const PlatformXSignFilePicker();

  final XSignPrivateDirectoryProvider _directories;
  final XSignFilePicker _picker;

  static const maximumIpaBytes = 8 * 1024 * 1024 * 1024;
  static const maximumCertificateBytes = 8 * 1024 * 1024;

  List<String> extensionsFor(XSignPrivateFileKind kind) => switch (kind) {
        XSignPrivateFileKind.ipa => const ['ipa', 'tipa', 'zip'],
        XSignPrivateFileKind.certificate => const ['p12', 'pfx'],
        XSignPrivateFileKind.provisioningProfile => const ['mobileprovision'],
        XSignPrivateFileKind.tweak => const ['dylib', 'deb'],
      };

  int maximumBytesFor(XSignPrivateFileKind kind) => switch (kind) {
        XSignPrivateFileKind.ipa => maximumIpaBytes,
        XSignPrivateFileKind.certificate ||
        XSignPrivateFileKind.provisioningProfile => maximumCertificateBytes,
        XSignPrivateFileKind.tweak => 256 * 1024 * 1024,
      };

  String directoryName(XSignPrivateFileKind kind) => switch (kind) {
        XSignPrivateFileKind.ipa => 'Unsigned',
        XSignPrivateFileKind.certificate => 'Certificates',
        XSignPrivateFileKind.provisioningProfile => 'Certificates',
        XSignPrivateFileKind.tweak => 'Tweaks',
      };

  Future<File?> pickAndStore(XSignPrivateFileKind kind) async =>
      (await pickAndStoreWithMetadata(kind))?.file;

  Future<XSignStoredPrivateFile?> pickAndStoreWithMetadata(
    XSignPrivateFileKind kind,
  ) async {
    final picked = await _picker.pick(extensionsFor(kind));
    if (picked == null) return null;
    final file = await storePicked(picked, kind);
    return XSignStoredPrivateFile(
      file: file,
      originalName: picked.name,
      size: await file.length(),
    );
  }

  /// Downloads a catalogue IPA over HTTPS, verifies the streamed size,
  /// then copies it into the same private directory used by manual imports.
  Future<XSignStoredPrivateFile> downloadFromUri(
    Uri uri, {
    required String fileName,
  }) async {
    Uri current = uri;
    bool safe(Uri value) =>
        value.scheme.toLowerCase() == 'https' &&
        value.host.isNotEmpty &&
        value.userInfo.isEmpty &&
        !value.hasFragment &&
        (!value.hasPort || value.port == 443);
    if (!safe(current)) {
      throw const XSignPrivateFileException.invalidFile();
    }

    final temporary = await _directories.temporaryDirectory();
    final tempFile = File('${temporary.path}/xsign-download-${_newId()}.ipa');
    final client = http.Client();
    try {
      http.StreamedResponse response;
      var redirects = 0;
      while (true) {
        final request = http.Request('GET', current)
          ..followRedirects = false
          ..headers['Accept'] = 'application/octet-stream';
        response = await client.send(request).timeout(
              const Duration(seconds: 30),
            );
        if (response.statusCode >= 300 && response.statusCode < 400) {
          final location = response.headers['location'];
          await response.stream.drain<void>();
          if (location == null || redirects >= 5) {
            throw const HttpException('رابط التنزيل أعاد تحويلاً غير صالح.');
          }
          final next = current.resolve(location);
          if (!safe(next)) {
            throw const XSignPrivateFileException.invalidFile();
          }
          current = next;
          redirects++;
          continue;
        }
        break;
      }

      if (response.statusCode != 200) {
        await response.stream.drain<void>();
        throw HttpException('فشل التنزيل برمز HTTP ${response.statusCode}.');
      }
      final declaredLength = response.contentLength;
      if (declaredLength != null && declaredLength > maximumIpaBytes) {
        await response.stream.drain<void>();
        throw const XSignPrivateFileException.tooLarge();
      }

      var received = 0;
      final sink = tempFile.openWrite(mode: FileMode.writeOnly);
      try {
        await for (final chunk in response.stream.timeout(
          const Duration(seconds: 60),
        )) {
          received += chunk.length;
          if (received > maximumIpaBytes) {
            throw const XSignPrivateFileException.tooLarge();
          }
          sink.add(chunk);
        }
        await sink.flush();
      } catch (_) {
        await sink.close();
        if (await tempFile.exists()) await tempFile.delete();
        rethrow;
      }
      await sink.close();

      if (received <= 0 ||
          (declaredLength != null && received != declaredLength)) {
        throw const XSignPrivateFileException.corruptCopy();
      }
      var safeName = fileName.trim();
      final extension = _safeExtension(safeName);
      if (extension == null || !extensionsFor(XSignPrivateFileKind.ipa).contains(extension)) {
        safeName = 'download.ipa';
      }
      final stored = await storePicked(
        XSignPickedFile(
          path: tempFile.path,
          name: safeName,
          size: received,
        ),
        XSignPrivateFileKind.ipa,
      );
      return XSignStoredPrivateFile(
        file: stored,
        originalName: safeName,
        size: received,
      );
    } finally {
      client.close();
      if (await tempFile.exists()) await tempFile.delete();
    }
  }

  Future<File> storePicked(
    XSignPickedFile picked,
    XSignPrivateFileKind kind,
  ) async {
    final sourcePath = picked.path;
    final sourceType = await FileSystemEntity.type(
      sourcePath,
      followLinks: false,
    );
    if (sourceType != FileSystemEntityType.file) {
      throw const XSignPrivateFileException.unsafeSource();
    }

    final source = File(sourcePath);
    final sourceLength = await source.length();
    final extension = _safeExtension(picked.name);
    final allowed = extensionsFor(kind);
    if (extension == null ||
        !allowed.contains(extension) ||
        sourceLength <= 0 ||
        sourceLength > maximumBytesFor(kind) ||
        (picked.size > 0 && picked.size != sourceLength)) {
      throw const XSignPrivateFileException.invalidFile();
    }

    final root = await _privateRoot();
    final directory = Directory(
      '${root.path}/${directoryName(kind)}',
    );
    await directory.create(recursive: true);
    final id = _newId();
    final destination = File('${directory.path}/$id.$extension');
    if (await destination.exists()) {
      throw const XSignPrivateFileException.unsafeSource();
    }

    var copied = 0;
    final sink = destination.openWrite(mode: FileMode.writeOnly);
    try {
      await for (final chunk in source.openRead()) {
        copied += chunk.length;
        if (copied > maximumBytesFor(kind)) {
          throw const XSignPrivateFileException.tooLarge();
        }
        sink.add(chunk);
      }
      await sink.flush();
    } catch (_) {
      await sink.close();
      if (await destination.exists()) await destination.delete();
      rethrow;
    }
    await sink.close();

    if (copied != sourceLength || await destination.length() != sourceLength) {
      if (await destination.exists()) await destination.delete();
      throw const XSignPrivateFileException.corruptCopy();
    }
    return destination;
  }

  Future<void> deleteStored(File file) async {
    final root = await _privateRoot();
    final canonicalRoot = _normalize(root.absolute.path);
    final canonicalFile = _normalize(file.absolute.path);
    if (!canonicalFile.startsWith('$canonicalRoot/') ||
        await FileSystemEntity.type(file.path, followLinks: false) !=
            FileSystemEntityType.file) {
      throw const XSignPrivateFileException.unsafeSource();
    }
    await file.delete();
  }

  Future<Directory> _privateRoot() async {
    final support = await _directories.applicationSupportDirectory();
    final root = Directory('${support.path}/XSignPrivate');
    await root.create(recursive: true);
    return root;
  }

  String? _safeExtension(String name) {
    final leaf = name.split(RegExp(r'[/\\]')).last;
    final dot = leaf.lastIndexOf('.');
    if (dot <= 0 || dot == leaf.length - 1) return null;
    final extension = leaf.substring(dot + 1).toLowerCase();
    return RegExp(r'^[a-z0-9]{1,16}$').hasMatch(extension)
        ? extension
        : null;
  }

  String _normalize(String path) =>
      path.replaceAll('\\', '/').replaceAll(RegExp(r'/+'), '/');

  String _newId() {
    final random = Random.secure();
    return List.generate(
      32,
      (_) => random.nextInt(16).toRadixString(16),
    ).join();
  }
}

class XSignPrivateFileException implements Exception {
  const XSignPrivateFileException.invalidFile()
      : kind = XSignPrivateFileFailure.invalidFile;
  const XSignPrivateFileException.unsafeSource()
      : kind = XSignPrivateFileFailure.unsafeSource;
  const XSignPrivateFileException.tooLarge()
      : kind = XSignPrivateFileFailure.tooLarge;
  const XSignPrivateFileException.corruptCopy()
      : kind = XSignPrivateFileFailure.corruptCopy;

  final XSignPrivateFileFailure kind;

  @override
  String toString() => switch (kind) {
        XSignPrivateFileFailure.invalidFile =>
          'نوع الملف أو حجمه غير مقبول.',
        XSignPrivateFileFailure.unsafeSource =>
          'مسار الملف غير آمن أو ليس ملفاً عادياً.',
        XSignPrivateFileFailure.tooLarge => 'تجاوز الملف الحد المسموح.',
        XSignPrivateFileFailure.corruptCopy =>
          'لم تتطابق النسخة الخاصة مع الملف الأصلي.',
      };
}

enum XSignPrivateFileFailure {
  invalidFile,
  unsafeSource,
  tooLarge,
  corruptCopy,
}

class XSignStoredPrivateFile {
  const XSignStoredPrivateFile({
    required this.file,
    required this.originalName,
    required this.size,
  });

  final File file;
  final String originalName;
  final int size;
}

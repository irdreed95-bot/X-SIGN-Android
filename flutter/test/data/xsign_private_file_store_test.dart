import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:x_sign/data/xsign_private_file_store.dart';

class _FakeDirectories implements XSignPrivateDirectoryProvider {
  _FakeDirectories(this.root);
  final Directory root;

  @override
  Future<Directory> applicationSupportDirectory() async => root;

  @override
  Future<Directory> temporaryDirectory() async => root;
}

class _FakePicker implements XSignFilePicker {
  _FakePicker(this.file);
  final XSignPickedFile? file;

  @override
  Future<XSignPickedFile?> pick(List<String> extensions) async => file;
}

void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('xsign-private-test-');
  });

  tearDown(() async {
    if (await temp.exists()) await temp.delete(recursive: true);
  });

  test('copies a selected IPA into app-private storage and preserves source', () async {
    final source = File('${temp.path}/original.ipa');
    await source.writeAsBytes([1, 2, 3, 4, 5]);
    final store = XSignPrivateFileStore(
      directories: _FakeDirectories(temp),
      picker: _FakePicker(XSignPickedFile(
        path: source.path,
        name: 'original.ipa',
        size: 5,
      )),
    );
    final stored = await store.pickAndStore(XSignPrivateFileKind.ipa);
    expect(stored, isNotNull);
    expect(await source.exists(), isTrue);
    expect(await stored!.readAsBytes(), [1, 2, 3, 4, 5]);
    expect(stored.path, contains('/XSignPrivate/Unsigned/'));
    await store.deleteStored(stored);
    expect(await stored.exists(), isFalse);
  });

  test('rejects an unsupported extension and symlink source', () async {
    final source = File('${temp.path}/payload.txt');
    await source.writeAsString('not an ipa');
    final store = XSignPrivateFileStore(directories: _FakeDirectories(temp));
    await expectLater(
      store.storePicked(
        XSignPickedFile(path: source.path, name: 'payload.txt', size: 10),
        XSignPrivateFileKind.ipa,
      ),
      throwsA(isA<XSignPrivateFileException>()),
    );

    final link = Link('${temp.path}/linked.ipa');
    await link.create(source.path);
    await expectLater(
      store.storePicked(
        XSignPickedFile(path: link.path, name: 'linked.ipa', size: 10),
        XSignPrivateFileKind.ipa,
      ),
      throwsA(isA<XSignPrivateFileException>()),
    );
  });

  test('refuses deletion outside the private app directory', () async {
    final external = File('${temp.path}/external.ipa');
    await external.writeAsString('keep');
    final store = XSignPrivateFileStore(directories: _FakeDirectories(temp));
    await expectLater(
      store.deleteStored(external),
      throwsA(isA<XSignPrivateFileException>()),
    );
    expect(await external.exists(), isTrue);
  });
}

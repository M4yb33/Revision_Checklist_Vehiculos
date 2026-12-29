import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vehicle_inspection_app/core/storage/secure_token_storage.dart';
import 'package:vehicle_inspection_app/main.dart';

class _FakeFlutterSecureStorage extends FlutterSecureStorage {
  _FakeFlutterSecureStorage();

  final Map<String, String> _store = <String, String>{};
  bool throwOnRead = false;
  bool throwOnWrite = false;
  bool throwOnDelete = false;

  @override
  Future<void> write({
    required String key,
    required String? value,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (throwOnWrite) {
      throw PlatformException(code: 'WRITE_ERROR', message: 'Keystore write failed');
    }
    if (value == null) {
      _store.remove(key);
    } else {
      _store[key] = value;
    }
  }

  @override
  Future<String?> read({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (throwOnRead) {
      throw PlatformException(code: 'READ_ERROR', message: 'Keystore read failed');
    }
    return _store[key];
  }

  @override
  Future<void> delete({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (throwOnDelete) {
      throw PlatformException(code: 'DELETE_ERROR', message: 'Keystore delete failed');
    }
    _store.remove(key);
  }
}

void main() {
  late _FakeFlutterSecureStorage fakeStorage;
  late SecureTokenStorage tokenStorage;

  setUp(() {
    fakeStorage = _FakeFlutterSecureStorage();
    tokenStorage = SecureTokenStorage(storage: fakeStorage);
  });

  test('reports absence of token initially', () async {
    expect(await tokenStorage.readToken(), isNull);
    expect(await tokenStorage.hasToken(), isFalse);
  });

  test('saves, reads, and deletes JWT access token', () async {
    await tokenStorage.saveToken('fake-jwt-token-value');

    expect(await tokenStorage.hasToken(), isTrue);
    expect(await tokenStorage.readToken(), 'fake-jwt-token-value');

    await tokenStorage.deleteToken();

    expect(await tokenStorage.hasToken(), isFalse);
    expect(await tokenStorage.readToken(), isNull);
  });

  test('trims surrounding whitespace on save and rejects empty token', () async {
    await tokenStorage.saveToken('  trimmed-token  ');
    expect(await tokenStorage.readToken(), 'trimmed-token');

    expect(
      () => tokenStorage.saveToken('   '),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('treats blank stored value as absent token', () async {
    await fakeStorage.write(key: SecureTokenStorage.tokenKey, value: '   ');

    expect(await tokenStorage.readToken(), isNull);
    expect(await tokenStorage.hasToken(), isFalse);
  });

  test('handles platform storage errors safely on read, write, and delete',
      () async {
    fakeStorage.throwOnWrite = true;
    expect(
      () => tokenStorage.saveToken('fake-jwt'),
      throwsA(isA<TokenStorageException>()),
    );
    fakeStorage.throwOnWrite = false;

    await tokenStorage.saveToken('fake-jwt');

    fakeStorage.throwOnRead = true;
    expect(await tokenStorage.readToken(), isNull);
    expect(await tokenStorage.hasToken(), isFalse);
    fakeStorage.throwOnRead = false;

    fakeStorage.throwOnDelete = true;
    await tokenStorage.deleteToken(); // does not throw
  });

  test('production default token storage uses SecureTokenStorage', () {
    final storage = createDefaultTokenStorage();
    expect(storage, isA<SecureTokenStorage>());
  });
}

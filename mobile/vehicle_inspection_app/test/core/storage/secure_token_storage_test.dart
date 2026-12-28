import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vehicle_inspection_app/core/storage/secure_token_storage.dart';

class _FakeFlutterSecureStorage extends FlutterSecureStorage {
  _FakeFlutterSecureStorage();

  final Map<String, String> _store = <String, String>{};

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
}

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Manages the AES-256 master key (stored in platform KeyStore / Keychain)
/// and provides authenticated AES-256-GCM encryption for `.txt` files and logs,
/// plus the derived password for SQLCipher (`personal_memory.db`).
class EncryptionService {
  EncryptionService({
    FlutterSecureStorage? secureStorage,
    Uint8List? inMemoryKeyBytes,
  }) : _secureStorage = secureStorage ?? const FlutterSecureStorage(),
       // ignore: prefer_initializing_formals
       _inMemoryKeyBytes = inMemoryKeyBytes;

  static const String _masterKeyStorageKey = 'personal_ai_master_key_v1';
  static const String _cipherPrefix = 'ENC1:';

  final FlutterSecureStorage _secureStorage;
  final AesGcm _aesGcm = AesGcm.with256bits();

  final Uint8List? _inMemoryKeyBytes;
  SecretKey? _fileSecretKey;
  String? _dbPassword;

  /// Loads or creates the 256-bit master key.
  Future<void> initialize() async {
    if (_fileSecretKey != null && _dbPassword != null) return;

    Uint8List masterBytes;
    if (_inMemoryKeyBytes != null) {
      masterBytes = _inMemoryKeyBytes;
    } else {
      final stored = await _secureStorage.read(key: _masterKeyStorageKey);
      if (stored != null && stored.isNotEmpty) {
        masterBytes = Uint8List.fromList(base64Decode(stored));
      } else {
        final random = Random.secure();
        masterBytes = Uint8List.fromList(
          List<int>.generate(32, (_) => random.nextInt(256)),
        );
        await _secureStorage.write(
          key: _masterKeyStorageKey,
          value: base64Encode(masterBytes),
        );
      }
    }

    final fileKeyBytes = crypto.sha256
        .convert([...utf8.encode('personal-ai-file-v1:'), ...masterBytes])
        .bytes;
    final dbKeyBytes = crypto.sha256
        .convert([...utf8.encode('personal-ai-db-v1:'), ...masterBytes])
        .bytes;

    _fileSecretKey = SecretKey(fileKeyBytes);
    _dbPassword = base64UrlEncode(dbKeyBytes);
  }

  /// Password for `sqflite_sqlcipher`.
  Future<String> getDatabasePassword() async {
    await initialize();
    return _dbPassword!;
  }

  /// Encrypts [plaintext] using AES-256-GCM with a fresh random 96-bit nonce.
  /// Output format: `ENC1:<base64(nonce[12] + ciphertext + mac[16])>`.
  Future<String> encryptText(String plaintext) async {
    await initialize();
    final nonce = _aesGcm.newNonce();
    final secretBox = await _aesGcm.encrypt(
      utf8.encode(plaintext),
      secretKey: _fileSecretKey!,
      nonce: nonce,
    );
    final combined = Uint8List(
      secretBox.nonce.length +
          secretBox.cipherText.length +
          secretBox.mac.bytes.length,
    );
    var offset = 0;
    combined.setRange(offset, offset + secretBox.nonce.length, secretBox.nonce);
    offset += secretBox.nonce.length;
    combined.setRange(
      offset,
      offset + secretBox.cipherText.length,
      secretBox.cipherText,
    );
    offset += secretBox.cipherText.length;
    combined.setRange(
      offset,
      offset + secretBox.mac.bytes.length,
      secretBox.mac.bytes,
    );
    return '$_cipherPrefix${base64Encode(combined)}';
  }

  /// Decrypts a string created by [encryptText].
  /// Throws [FormatException] if the payload is not encrypted with `ENC1:`.
  Future<String> decryptText(String encrypted) async {
    await initialize();
    final trimmed = encrypted.trim();
    if (!trimmed.startsWith(_cipherPrefix)) {
      throw const FormatException(
        'File is not in expected encrypted ENC1 format.',
      );
    }
    final payload = base64Decode(trimmed.substring(_cipherPrefix.length));
    if (payload.length < 12 + 16) {
      throw const FormatException('Encrypted payload is truncated.');
    }
    final nonce = payload.sublist(0, 12);
    final macStart = payload.length - 16;
    final cipherText = payload.sublist(12, macStart);
    final mac = Mac(payload.sublist(macStart));

    final clearBytes = await _aesGcm.decrypt(
      SecretBox(cipherText, nonce: nonce, mac: mac),
      secretKey: _fileSecretKey!,
    );
    return utf8.decode(clearBytes);
  }

  /// SHA-256 content hash used for basic duplicate prevention.
  static String sha256Hex(String input) {
    return crypto.sha256.convert(utf8.encode(input.trim())).toString();
  }
}

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

/// Thrown when a sealed backup cannot be authenticated with the supplied
/// passphrase (wrong passphrase or tampered ciphertext).
class BackupPassphraseException implements Exception {
  const BackupPassphraseException([
    this.message = 'The passphrase is incorrect or the backup is damaged.',
  ]);

  final String message;

  @override
  String toString() => message;
}

/// Thrown when a sealed backup requires a passphrase but none was supplied.
class BackupPassphraseRequiredException implements Exception {
  const BackupPassphraseRequiredException([
    this.message = 'This backup is sealed. Enter its passphrase to continue.',
  ]);

  final String message;

  @override
  String toString() => message;
}

/// Seals and opens ZayMax backup files.
///
/// Format: magic `ZMXBAK1` (7 bytes) + salt (16 bytes) + nonce (12 bytes) +
/// AES-GCM ciphertext + 16-byte authentication tag. The 256-bit key is derived
/// from the passphrase with PBKDF2-HMAC-SHA256 and 120,000 iterations.
class BackupCipher {
  const BackupCipher({this.iterations = 120000});

  static const magic = 'ZMXBAK1';
  static const saltLength = 16;
  static const nonceLength = 12;
  static const macLength = 16;

  final int iterations;

  static bool looksSealed(List<int> bytes) {
    if (bytes.length < magic.length) return false;
    return String.fromCharCodes(bytes.take(magic.length)) == magic;
  }

  Future<Uint8List> seal({
    required List<int> plaintext,
    required String passphrase,
  }) async {
    final salt = _randomBytes(saltLength);
    final nonce = _randomBytes(nonceLength);
    final key = await _deriveKey(passphrase, salt);
    final box = await AesGcm.with256bits().encrypt(
      plaintext,
      secretKey: key,
      nonce: nonce,
    );
    final builder = BytesBuilder(copy: false)
      ..add(ascii.encode(magic))
      ..add(salt)
      ..add(box.nonce)
      ..add(box.cipherText)
      ..add(box.mac.bytes);
    return builder.toBytes();
  }

  Future<Uint8List> open({
    required List<int> sealed,
    required String passphrase,
  }) async {
    final headerLength = magic.length + saltLength + nonceLength + macLength;
    if (sealed.length < headerLength || !looksSealed(sealed)) {
      throw const FormatException('Not a valid sealed ZayMax backup.');
    }
    final saltStart = magic.length;
    final nonceStart = saltStart + saltLength;
    final cipherStart = nonceStart + nonceLength;
    final macStart = sealed.length - macLength;
    if (macStart < cipherStart) {
      throw const FormatException('Sealed backup is truncated.');
    }
    final salt = sealed.sublist(saltStart, nonceStart);
    final nonce = sealed.sublist(nonceStart, cipherStart);
    final cipherText = sealed.sublist(cipherStart, macStart);
    final mac = sealed.sublist(macStart);
    final key = await _deriveKey(passphrase, salt);
    try {
      final clear = await AesGcm.with256bits().decrypt(
        SecretBox(cipherText, nonce: nonce, mac: Mac(mac)),
        secretKey: key,
      );
      return Uint8List.fromList(clear);
    } on SecretBoxAuthenticationError {
      throw const BackupPassphraseException();
    } catch (_) {
      throw const BackupPassphraseException();
    }
  }

  Future<SecretKey> _deriveKey(String passphrase, List<int> salt) {
    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: iterations,
      bits: 256,
    );
    return pbkdf2.deriveKeyFromPassword(password: passphrase, nonce: salt);
  }

  Uint8List _randomBytes(int length) {
    final random = Random.secure();
    return Uint8List.fromList(
      List<int>.generate(length, (_) => random.nextInt(256)),
    );
  }
}

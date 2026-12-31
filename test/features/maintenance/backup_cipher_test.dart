import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:zaymax/features/maintenance/data/backup_cipher.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('BackupCipher', () {
    const passphrase = 'test-passphrase-123';

    test('round-trip seals and opens correctly', () async {
      final cipher = BackupCipher();
      final original = Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8, 9, 10]);
      final sealed = await cipher.seal(plaintext: original, passphrase: passphrase);
      expect(sealed, isNotEmpty);

      final opened = await cipher.open(sealed: sealed, passphrase: passphrase);
      expect(opened, equals(original));
    });

    test('wrong passphrase throws BackupPassphraseException', () async {
      final cipher = BackupCipher();
      final original = Uint8List.fromList([1, 2, 3, 4, 5]);
      final sealed = await cipher.seal(plaintext: original, passphrase: passphrase);

      expect(
        () async => await cipher.open(sealed: sealed, passphrase: 'wrong-passphrase'),
        throwsA(isA<BackupPassphraseException>()),
      );
    });

    test('tampered ciphertext throws BackupPassphraseException', () async {
      final cipher = BackupCipher();
      final original = Uint8List.fromList([1, 2, 3, 4, 5]);
      final sealed = await cipher.seal(plaintext: original, passphrase: passphrase);

      final tampered = Uint8List.fromList(sealed);
      tampered[30] = tampered[30] ^ 0xFF;

      expect(
        () async => await cipher.open(sealed: tampered, passphrase: passphrase),
        throwsA(isA<BackupPassphraseException>()),
      );
    });

    test('empty plaintext seals and opens', () async {
      final cipher = BackupCipher();
      final original = Uint8List.fromList([]);
      final sealed = await cipher.seal(plaintext: original, passphrase: passphrase);
      final opened = await cipher.open(sealed: sealed, passphrase: passphrase);
      expect(opened, equals(original));
    });

    test('different passphrases produce different ciphertext', () async {
      final cipher = BackupCipher();
      final original = Uint8List.fromList([1, 2, 3, 4, 5]);
      final sealed1 = await cipher.seal(plaintext: original, passphrase: 'pass-one');
      final sealed2 = await cipher.seal(plaintext: original, passphrase: 'pass-two');
      expect(sealed1, isNot(equals(sealed2)));
    });

    test('large plaintext seals and opens', () async {
      final cipher = BackupCipher();
      final original = Uint8List.fromList(List.generate(100000, (i) => i % 256));
      final sealed = await cipher.seal(plaintext: original, passphrase: passphrase);
      final opened = await cipher.open(sealed: sealed, passphrase: passphrase);
      expect(opened, equals(original));
    });
  });
}

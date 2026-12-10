import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

class PasswordHasher {
  static const int _iterations = 100000;
  static const int _bits = 256;

  Future<String> hash(String password) async {
    final random = Random.secure();
    final salt = List<int>.generate(16, (_) => random.nextInt(256));
    final bytes = await _derive(password, salt, _iterations);
    return 'pbkdf2\$$_iterations\$${base64Encode(salt)}\$${base64Encode(bytes)}';
  }

  Future<bool> verify(String password, String storedHash) async {
    final parts = storedHash.split(r'$');
    if (parts.length != 4 || parts.first != 'pbkdf2') return false;
    final iterations = int.tryParse(parts[1]);
    if (iterations == null) return false;
    final salt = base64Decode(parts[2]);
    final actual = base64Encode(await _derive(password, salt, iterations));
    return _constantTimeEquals(actual, parts[3]);
  }

  Future<List<int>> _derive(
    String password,
    List<int> salt,
    int iterations,
  ) async {
    final algorithm = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: iterations,
      bits: _bits,
    );
    final key = await algorithm.deriveKey(
      secretKey: SecretKey(utf8.encode(password)),
      nonce: salt,
    );
    return key.extractBytes();
  }

  bool _constantTimeEquals(String left, String right) {
    if (left.length != right.length) return false;
    var difference = 0;
    for (var index = 0; index < left.length; index++) {
      difference |= left.codeUnitAt(index) ^ right.codeUnitAt(index);
    }
    return difference == 0;
  }
}

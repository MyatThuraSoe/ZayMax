import 'package:flutter_test/flutter_test.dart';
import 'package:zaymax/core/security/password_hasher.dart';

void main() {
  test('hashes and verifies a local password without storing plaintext',
      () async {
    final hasher = PasswordHasher();
    const password = 'strong-password';

    final hash = await hasher.hash(password);

    expect(hash, startsWith(r'pbkdf2$'));
    expect(hash, isNot(contains(password)));
    expect(await hasher.verify(password, hash), isTrue);
    expect(await hasher.verify('wrong-password', hash), isFalse);
  });
}

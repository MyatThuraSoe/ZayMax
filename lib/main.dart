import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'app/bootstrap/bootstrap.dart';

Future<void> main() async {
  await bootstrap(() => const ProviderScope(child: ZayMaxApp()));
}

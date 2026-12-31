import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaymax/core/widgets/app_widgets.dart';

void main() {
  testWidgets('PageHeader displays its title and subtitle', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: PageHeader(
            title: 'Cash shift',
            subtitle: 'Manage the cash drawer.',
          ),
        ),
      ),
    );

    expect(find.text('Cash shift'), findsOneWidget);
    expect(find.text('Manage the cash drawer.'), findsOneWidget);
  });
}

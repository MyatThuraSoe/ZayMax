import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zaymax/features/sales/domain/entities/sales_entities.dart';
import 'package:zaymax/features/sales/presentation/pages/pos_page.dart';

void main() {
  testWidgets('quick cash buttons adjust cash and Exact resets to amount due',
      (tester) async {
    await _openCheckout(tester);

    final amountField = find.byType(TextField).first;
    expect(_amount(tester, amountField), '5000');

    await tester.tap(find.text('+1,000'));
    await tester.pump();
    expect(_amount(tester, amountField), '6000');

    await tester.tap(find.text('+5,000'));
    await tester.pump();
    expect(_amount(tester, amountField), '11000');

    await tester.tap(find.text('+10,000'));
    await tester.pump();
    expect(_amount(tester, amountField), '21000');

    await tester.tap(find.text('Exact'));
    await tester.pump();
    expect(_amount(tester, amountField), '5000');
  });

  testWidgets('numeric keypad appends digits and backspace removes them',
      (tester) async {
    await _openCheckout(tester);
    await tester.tap(find.text('Exact'));
    await tester.pump();
    final amountField = find.byType(TextField).first;
    await tester.tap(find.text('1'));
    await tester.pump();
    expect(_amount(tester, amountField), '50001');
    await tester.tap(find.byIcon(Icons.backspace_outlined));
    await tester.pump();
    expect(_amount(tester, amountField), '5000');
  });

  testWidgets('comma-separated cash amount is accepted at checkout',
      (tester) async {
    final payments = await _openCheckout(tester);
    await tester.enterText(find.byType(TextField).first, '5,000');
    await tester.tap(find.widgetWithText(FilledButton, 'Complete sale'));
    await tester.pumpAndSettle();

    expect(payments(), hasLength(1));
    expect(payments()!.single.paymentMethod, SalePaymentMethod.cash);
    expect(payments()!.single.amountMinor, 5000);
  });

  testWidgets('partial tender requires account-credit opt-in', (tester) async {
    final payments = await _openCheckout(tester, creditAvailableMinor: 5000);
    await tester.enterText(find.byType(TextField).first, '3,000');
    await tester.tap(find.text('Charge remaining balance to customer account'));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Complete sale'));
    await tester.pumpAndSettle();

    expect(payments(), hasLength(1));
    expect(payments()!.single.amountMinor, 3000);
  });

  testWidgets('split cash and card tender remains supported', (tester) async {
    final payments = await _openCheckout(tester);
    await tester.tap(find.text('Add payment method'));
    await tester.pump();

    final amountFields = find.byType(TextField);
    expect(amountFields, findsNWidgets(2));
    await tester.enterText(amountFields.at(0), '2,000');
    await tester.enterText(amountFields.at(1), '3,000');
    await tester.tap(find.widgetWithText(FilledButton, 'Complete sale'));
    await tester.pumpAndSettle();

    expect(payments(), hasLength(2));
    expect(payments()![0].paymentMethod, SalePaymentMethod.cash);
    expect(payments()![0].amountMinor, 2000);
    expect(payments()![1].paymentMethod, SalePaymentMethod.card);
    expect(payments()![1].amountMinor, 3000);
  });
}

String _amount(WidgetTester tester, Finder field) =>
    tester.widget<TextField>(field).controller!.text;

typedef _PaymentCapture = List<SalePaymentDraft>? Function();

Future<_PaymentCapture> _openCheckout(
  WidgetTester tester, {
  int creditAvailableMinor = 0,
}) async {
  List<SalePaymentDraft>? submittedPayments;
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () async {
                submittedPayments = await showDialog<List<SalePaymentDraft>>(
                  context: context,
                  builder: (_) => PosCheckoutDialog(
                    totalMinor: 5000,
                    creditAvailableMinor: creditAvailableMinor,
                  ),
                );
              },
              child: const Text('Open checkout'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open checkout'));
  await tester.pumpAndSettle();
  return () => submittedPayments;
}

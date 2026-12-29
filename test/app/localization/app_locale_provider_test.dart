import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zaymax/app/localization/app_locale_provider.dart';
import 'package:zaymax/l10n/app_localizations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('defaults to English and persists the selected language', () async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(container.read(appLocaleProvider), const Locale('en'));
    await container
        .read(appLocaleProvider.notifier)
        .setLocale(const Locale('my'));

    expect(container.read(appLocaleProvider), const Locale('my'));
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString(appLocalePreferenceKey), 'my');
  });

  test('restores a supported saved language', () async {
    SharedPreferences.setMockInitialValues({appLocalePreferenceKey: 'my'});
    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(container.read(appLocaleProvider), const Locale('en'));
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(container.read(appLocaleProvider), const Locale('my'));
  });

  test('generated catalogs translate representative feature screens', () async {
    final burmese = await AppLocalizations.delegate.load(const Locale('my'));
    final english = await AppLocalizations.delegate.load(const Locale('en'));

    expect(burmese.navDashboard, 'ခြုံငုံသုံးသပ်ချက်');
    expect(burmese.navInventory, 'လက်ကျန်စာရင်း');
    expect(burmese.noSalesYet, 'အရောင်းမရှိသေးပါ');
    expect(burmese.newPurchase, 'ဝယ်ယူမှုအသစ်');
    expect(burmese.noCustomersYet, 'ဖောက်သည်မရှိသေးပါ');
    expect(burmese.newProduct, 'ကုန်ပစ္စည်းအသစ်');
    expect(burmese.noOrdersYet, 'အမှာစာမရှိသေးပါ');
    expect(burmese.receiptTitle, 'ပြေစာ');
    expect(burmese.completeReturn, 'ပြန်အပ်မှု ပြီးစီးရန်');
    expect(burmese.recordExpense, 'အသုံးစရိတ် မှတ်တမ်းတင်ရန်');
    expect(burmese.closeMonth, 'ဤလကို ပိတ်ရန်');
    expect(burmese.shopName, 'ဆိုင်အမည်');
    expect(english.noSalesYet, 'No sales yet');
    expect(english.newPurchase, 'New purchase');
  });

  testWidgets('language change updates localized widget text', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const ProviderScope(child: _LocaleHarness()));

    expect(find.text('Sales'), findsOneWidget);
    await tester.tap(find.text('Change language'));
    await tester.pumpAndSettle();
    expect(find.text('အရောင်း'), findsOneWidget);
  });
}

class _LocaleHarness extends ConsumerWidget {
  const _LocaleHarness();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(appLocaleProvider);
    return MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: supportedAppLocales,
      home: Builder(
        builder: (context) => Scaffold(
          body: Column(
            children: [
              Text(AppLocalizations.of(context)!.navSales),
              TextButton(
                onPressed: () => ref
                    .read(appLocaleProvider.notifier)
                    .setLocale(const Locale('my')),
                child: const Text('Change language'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

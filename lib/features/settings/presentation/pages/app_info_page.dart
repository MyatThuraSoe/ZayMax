import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/config/app_config.dart';
import '../../../../app/localization/app_locale_provider.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../l10n/app_localizations.dart';

class AppInfoPage extends ConsumerWidget {
  const AppInfoPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final locale = ref.watch(appLocaleProvider);
    return ListView(
      children: [
        const PageHeader(
          title: 'App information',
          subtitle: 'ZayMax application and MegaCode company details.',
        ),
        const SizedBox(height: AppSpacing.lg),
        ZxCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.languageTitle,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(l10n.languageDescription),
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<Locale>(
                key: ValueKey(locale.languageCode),
                initialValue: locale,
                decoration: InputDecoration(labelText: l10n.languageTitle),
                items: [
                  DropdownMenuItem(
                    value: supportedAppLocales[0],
                    child: Text(l10n.languageEnglish),
                  ),
                  DropdownMenuItem(
                    value: supportedAppLocales[1],
                    child: Text(l10n.languageBurmese),
                  ),
                ],
                onChanged: (value) async {
                  if (value == null) return;
                  try {
                    await ref.read(appLocaleProvider.notifier).setLocale(value);
                  } catch (_) {
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(l10n.localeSaveFailed)),
                    );
                  }
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        ZxCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(
                Icons.business_center_outlined,
                size: 64,
                color: AppColors.primary,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                AppConfig.appName,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              Text(
                AppConfig.tagline,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: AppSpacing.lg),
              const Wrap(
                alignment: WrapAlignment.center,
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  Chip(label: Text('Version ${AppConfig.appVersion}')),
                  Chip(label: Text('Built ${AppConfig.buildDate}')),
                  Chip(label: Text('Offline-first')),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        ZxCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Developed by ${AppConfig.company}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.md),
              const Text(
                'MegaCode builds practical, reliable software for local '
                'businesses. ZayMax combines POS, inventory, purchasing, '
                'orders, delivery, accounting and reporting in one offline-first '
                'application.',
              ),
              const SizedBox(height: AppSpacing.md),
              const Text(
                'Our focus is to give shop owners clear control over their '
                'products, stock, sales, staff and financial information.',
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        ZxCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Connect with MegaCode',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.md),
              const _SocialLink(
                label: 'Facebook · facebook.com/MegaCodemm',
                url: 'https://www.facebook.com/MegaCodemm',
                icon: Icons.facebook,
              ),
              const _SocialLink(
                label: 'TikTok · tiktok.com/@megacodemm',
                url: 'https://www.tiktok.com/@megacodemm',
                icon: Icons.music_note_outlined,
              ),
              const _SocialLink(
                label: 'Telegram · t.me/megacodemm',
                url: 'https://t.me/megacodemm',
                icon: Icons.send_outlined,
              ),
              const _SocialLink(
                label: 'LinkedIn · MegaCode Software Development',
                url:
                    'https://www.linkedin.com/company/megacode-software-development',
                icon: Icons.business_outlined,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        ZxCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'What ZayMax provides',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.md),
              for (final feature in const [
                'Point-of-sale and receipt workflows',
                'Product, variant, SKU and barcode management',
                'Inventory, stock adjustments and transfers',
                'Purchases, suppliers and supplier returns',
                'Customer, order and delivery management',
                'Accounting ledger and monthly close',
                'Revenue, profit, cash-flow and branch reports',
                'Offline-first local database and backup',
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.check_circle_outline, size: 18),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(child: Text(feature)),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        Text(
          '© ${DateTime.now().year} MegaCode. Made for local businesses.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 40),
      ],
    );
  }
}

class _SocialLink extends StatelessWidget {
  const _SocialLink({
    required this.label,
    required this.url,
    required this.icon,
  });

  final String label;
  final String url;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: OutlinedButton.icon(
          onPressed: () => _open(context, url),
          icon: Icon(icon),
          label: Text(label),
        ),
      );

  Future<void> _open(BuildContext context, String url) async {
    try {
      final opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (!opened && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open this link.')),
        );
      }
    } catch (Exception) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open this link.')),
      );
    }
  }
}

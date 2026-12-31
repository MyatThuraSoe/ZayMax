import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/config/app_config.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../domain/entities/session_entities.dart';
import '../../domain/repositories/auth_repository.dart';
import '../providers/auth_providers.dart';

class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(
        body: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              AppConfig.appName,
              style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700),
            ),
            SizedBox(height: 8),
            Text(AppConfig.tagline),
            SizedBox(height: 24),
            ZxLoading(message: 'Opening local workspace...'),
          ],
        ),
      );
}

class OwnerSetupPage extends ConsumerStatefulWidget {
  const OwnerSetupPage({super.key});
  @override
  ConsumerState<OwnerSetupPage> createState() => _OwnerSetupPageState();
}

class _OwnerSetupPageState extends ConsumerState<OwnerSetupPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _recoveryCode = TextEditingController();
  final _business = TextEditingController();
  final _branch = TextEditingController(text: 'Main Branch');
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _username.dispose();
    _password.dispose();
    _recoveryCode.dispose();
    _business.dispose();
    _branch.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    final result =
        await ref.read(sessionControllerProvider.notifier).registerOwner(
              OwnerRegistration(
                displayName: _name.text,
                username: _username.text,
                password: _password.text,
                recoveryCode: _recoveryCode.text,
                businessName: _business.text,
                branchName: _branch.text,
              ),
            );
    if (!mounted) return;
    setState(() => _busy = false);
    result.fold(
      (failure) => ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(failure.message))),
      (_) {},
    );
  }

  @override
  Widget build(BuildContext context) => _AuthShell(
        title: 'Create your ZayMax workspace',
        subtitle:
            'Set up the owner account and first shop. All data stays on this device.',
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              _field(_name, 'Your name'),
              _field(_username, 'Username'),
              _field(_password, 'Password', obscure: true, minLength: 8),
              _field(
                _recoveryCode,
                'Owner recovery code',
                obscure: true,
                minLength: 8,
              ),
              const Padding(
                padding: EdgeInsets.only(bottom: AppSpacing.lg),
                child: Text(
                  'Keep this code somewhere safe. It can reset the owner password while offline.',
                ),
              ),
              _field(_business, 'Business name'),
              _field(_branch, 'Main branch name'),
              const SizedBox(height: AppSpacing.xl),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: Text(_busy ? 'Creating...' : 'Create workspace'),
                ),
              ),
            ],
          ),
        ),
      );
}

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});
  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    final result = await ref
        .read(sessionControllerProvider.notifier)
        .login(_username.text, _password.text);
    if (!mounted) return;
    setState(() => _busy = false);
    result.fold(
      (failure) => ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(failure.message))),
      (_) {},
    );
  }

  Future<void> _recoverOwner() async {
    final username = TextEditingController(text: _username.text);
    final recoveryCode = TextEditingController();
    final newPassword = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Recover owner password'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: username,
                decoration: const InputDecoration(labelText: 'Owner username'),
              ),
              TextField(
                controller: recoveryCode,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Recovery code'),
              ),
              TextField(
                controller: newPassword,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'New password (8+ characters)',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final result =
                  await ref.read(authRepositoryProvider).recoverOwnerPassword(
                        username: username.text,
                        recoveryCode: recoveryCode.text,
                        newPassword: newPassword.text,
                      );
              if (!dialogContext.mounted) return;
              result.fold(
                (failure) => ScaffoldMessenger.of(dialogContext)
                    .showSnackBar(SnackBar(content: Text(failure.message))),
                (_) => Navigator.pop(dialogContext, true),
              );
            },
            child: const Text('Reset password'),
          ),
        ],
      ),
    );
    username.dispose();
    recoveryCode.dispose();
    newPassword.dispose();
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Owner password reset.')));
    }
  }

  @override
  Widget build(BuildContext context) => _AuthShell(
        title: 'Welcome back',
        subtitle: 'Sign in to use your local ZayMax workspace.',
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              _field(_username, 'Username'),
              _field(_password, 'Password', obscure: true),
              const SizedBox(height: AppSpacing.xl),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: Text(_busy ? 'Signing in...' : 'Sign in'),
                ),
              ),
              TextButton(
                onPressed: _recoverOwner,
                child: const Text('Recover owner password'),
              ),
            ],
          ),
        ),
      );
}

class BusinessSelectionPage extends ConsumerWidget {
  const BusinessSelectionPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Select business'),
        actions: [
          TextButton.icon(
            onPressed: ref.read(sessionControllerProvider.notifier).logout,
            icon: const Icon(Icons.logout),
            label: const Text('Sign out'),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: FutureBuilder<List<BusinessSummary>>(
        future:
            ref.read(sessionControllerProvider.notifier).availableBusinesses(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const ZxLoading();
          final businesses = snapshot.data!;
          if (businesses.isEmpty) {
            return const ZxEmptyState(
              title: 'No business access',
              message: 'This user is not assigned to an active business.',
            );
          }
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.all(AppSpacing.xl),
                itemCount: businesses.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final business = businesses[index];
                  return ZxCard(
                    child: ListTile(
                      leading: const Icon(Icons.storefront_outlined),
                      title: Text(business.name),
                      subtitle: Text(business.currencyCode),
                      trailing: const Icon(Icons.arrow_forward),
                      onTap: () => ref
                          .read(sessionControllerProvider.notifier)
                          .selectBusiness(business),
                    ),
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }
}

Widget _field(
  TextEditingController controller,
  String label, {
  bool obscure = false,
  int? minLength,
}) =>
    Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: TextFormField(
        controller: controller,
        obscureText: obscure,
        decoration: InputDecoration(labelText: label),
        validator: (value) {
          if (value == null || value.trim().isEmpty) return 'Required';
          if (minLength != null && value.length < minLength) {
            return 'Use at least $minLength characters';
          }
          return null;
        },
      ),
    );

class _AuthShell extends StatelessWidget {
  const _AuthShell({
    required this.title,
    required this.subtitle,
    required this.child,
  });
  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: ZxCard(
                padding: const EdgeInsets.all(AppSpacing.xxl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppConfig.appName,
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      title,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(subtitle),
                    const SizedBox(height: AppSpacing.xl),
                    child,
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

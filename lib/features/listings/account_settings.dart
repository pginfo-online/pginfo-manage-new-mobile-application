import 'package:mobile/shared/components/pg_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/di/providers.dart';
import '../../core/design_system/theme.dart';
import '../../core/network/api_client.dart';
import 'listings_models.dart';

final themeModeProvider = AsyncNotifierProvider<ThemePreference, ThemeMode>(
  ThemePreference.new,
);

class ThemePreference extends AsyncNotifier<ThemeMode> {
  @override
  Future<ThemeMode> build() async {
    final stored = await ref.watch(storageProvider).read(key: 'displayTheme');
    return ThemeMode.values.where((v) => v.name == stored).firstOrNull ??
        ThemeMode.system;
  }

  Future<void> select(ThemeMode value) async {
    await ref
        .read(storageProvider)
        .write(key: 'displayTheme', value: value.name);
    state = AsyncData(value);
  }
}

class ExploreAccountScreen extends ConsumerWidget {
  const ExploreAccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final signedIn = ref.watch(sessionProvider).value != null;
    final mode = ref.watch(themeModeProvider).value ?? ThemeMode.system;
    final linkAsync = ref.watch(listingsAccountStatusProvider);
    final linked = linkAsync.value?['linked'] == true;
    final linkedPhone = linkAsync.value?['phone'] as String?;

    return Scaffold(
      appBar: AppBar(title: const Text('Account')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: scheme.primaryContainer,
                    child: Icon(Icons.person_outline, color: scheme.primary),
                  ),
                  title: Text(signedIn ? 'Profile & settings' : 'Sign in'),
                  subtitle: Text(
                    signedIn
                        ? 'Manage your PGInfo account and security'
                        : 'Sign in with mobile OTP to save & list properties',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push(
                    signedIn ? '/profile' : '/login?next=/explore/account',
                  ),
                ),
                if (signedIn) ...[
                  const Divider(height: 1),
                  ListTile(
                    leading: CircleAvatar(
                      backgroundColor: linked
                          ? PgTheme.availableBedBg(context)
                          : scheme.surfaceContainerHigh,
                      child: Icon(
                        linked ? Icons.verified_user : Icons.phonelink_lock,
                        color: linked
                            ? PgTheme.availableBedFg(context)
                            : scheme.primary,
                      ),
                    ),
                    title: const Text('Listings Mobile Verification'),
                    subtitle: Text(
                      linked
                          ? 'Linked via mobile ${linkedPhone != null ? '+91 $linkedPhone' : ''}'
                          : 'Verify your mobile number (no password needed)',
                    ),
                    trailing: Chip(
                      label: Text(linked ? 'Linked' : 'Verify'),
                      backgroundColor: linked
                          ? PgTheme.availableBedBg(context)
                          : scheme.primaryContainer,
                    ),
                    onTap: () => context.push('/listings/link'),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.favorite_outline),
                  title: const Text('Saved Listings'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/listings/wishlist'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.storefront_outlined),
                  title: const Text('My Published Listings'),
                  subtitle: const Text('Track approval status & enquiries'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/listings/my'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.add_home_work_outlined),
                  title: const Text('Publish a New Listing'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/listings/new'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.brightness_6_outlined),
              title: const Text('App Theme'),
              trailing: DropdownButton<ThemeMode>(
                value: mode,
                underline: const SizedBox.shrink(),
                items: const [
                  DropdownMenuItem(
                    value: ThemeMode.system,
                    child: Text('System'),
                  ),
                  DropdownMenuItem(
                    value: ThemeMode.light,
                    child: Text('Light'),
                  ),
                  DropdownMenuItem(value: ThemeMode.dark, child: Text('Dark')),
                ],
                onChanged: (value) async {
                  if (value == null) return;
                  try {
                    await ref.read(themeModeProvider.notifier).select(value);
                  } catch (_) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        pgToast(ToastKind.error, content: Text('Could not save theme')),
                      );
                    }
                  }
                },
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            color: scheme.primaryContainer.withValues(alpha: 0.45),
            child: ListTile(
              contentPadding: const EdgeInsets.all(16),
              leading: CircleAvatar(
                radius: 24,
                backgroundColor: scheme.primary,
                child: Icon(Icons.apartment, color: scheme.onPrimary),
              ),
              title: Text(
                'Open PG Management',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              subtitle: const Text(
                'Manage properties, tenants, rooms, dues & rent collection',
              ),
              trailing: const Icon(Icons.arrow_forward),
              onTap: () => context.push('/home'),
            ),
          ),
        ],
      ),
    );
  }
}

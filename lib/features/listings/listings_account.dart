import 'package:mobile/shared/components/pg_toast.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/design_system/theme.dart';
import '../../core/network/api_client.dart';
import 'listings_models.dart';

class LinkListingsScreen extends ConsumerStatefulWidget {
  const LinkListingsScreen({super.key});

  @override
  ConsumerState<LinkListingsScreen> createState() => _LinkListingsScreenState();
}

class _LinkListingsScreenState extends ConsumerState<LinkListingsScreen> {
  final _mobileController = TextEditingController();
  final _otpController = TextEditingController();
  bool _busy = false;
  bool _otpSent = false;
  int _resendSeconds = 0;
  Timer? _cooldownTimer;
  String? _error;

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _mobileController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  void _startCooldown(int seconds) {
    _cooldownTimer?.cancel();
    setState(() => _resendSeconds = seconds);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _resendSeconds <= 1) {
        timer.cancel();
        if (mounted) setState(() => _resendSeconds = 0);
      } else {
        setState(() => _resendSeconds--);
      }
    });
  }

  Future<void> _linkWithCentralMobile() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(apiClientProvider)
          .put('/listings/account/link-by-mobile', {});
      ref.invalidate(listingsAccountStatusProvider);
      if (mounted) context.pop(true);
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = e is ApiFailure
              ? e.message
              : 'Could not verify your mobile number',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendOtp() async {
    final mobile = _mobileController.text.replaceAll(RegExp(r'\D'), '');
    if (!RegExp(r'^(?:\+?91|0)?[6-9]\d{9}$').hasMatch(mobile)) {
      setState(() => _error = 'Enter a valid 10-digit Indian mobile number');
      return;
    }
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final res = await ref.read(apiClientProvider).post(
        '/listings/account/link-mobile/send-otp',
        {'mobile': mobile},
      ) as Json;
      if (!mounted) return;
      setState(() => _otpSent = true);
      _startCooldown((res['resendAfterSeconds'] as num?)?.toInt() ?? 30);
      ScaffoldMessenger.of(context).showSnackBar(
        pgToast(ToastKind.success,
          content: Text(
            'Verification code sent to ${res['maskedMobile'] ?? mobile}',
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = e is ApiFailure ? e.message : 'Could not send OTP',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verifyOtp() async {
    final mobile = _mobileController.text.replaceAll(RegExp(r'\D'), '');
    final otp = _otpController.text.trim();
    if (!RegExp(r'^\d{4}$').hasMatch(otp)) {
      setState(() => _error = 'Enter the 4-digit OTP sent to your mobile');
      return;
    }
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(apiClientProvider).post(
        '/listings/account/link-mobile/verify',
        {'mobile': mobile, 'otp': otp},
      );
      ref.invalidate(listingsAccountStatusProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          pgToast(ToastKind.success, content: Text('Listings account linked via mobile')),
        );
        context.pop(true);
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = e is ApiFailure ? e.message : 'Invalid or expired OTP',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final statusAsync = ref.watch(listingsAccountStatusProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Link Listings Account')),
      body: statusAsync.when(
        loading: () => ListView(
          padding: const EdgeInsets.all(20),
          children: const [
            PgShimmerBox(height: 110, radius: 16),
            SizedBox(height: 16),
            PgShimmerBox(height: 180, radius: 16),
          ],
        ),
        error: (_, _) => Center(
          child: TextButton(
            onPressed: () => ref.invalidate(listingsAccountStatusProvider),
            child: const Text('Could not check link status · Retry'),
          ),
        ),
        data: (status) {
          final linked = status?['linked'] == true;
          final linkedPhone = status?['phone'] as String?;
          final centralMobile = status?['centralMobile'] as String?;
          final centralVerified = status?['centralMobileVerified'] == true;
          final hasExisting = status?['hasExistingListingsAccount'] == true;

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (linked) ...[
                Card(
                  color: PgTheme.availableBedBg(context),
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Row(
                      children: [
                        Icon(
                          Icons.verified_user,
                          color: PgTheme.availableBedFg(context),
                          size: 32,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Listings Account Linked',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                linkedPhone != null
                                    ? 'Verified mobile: +91 $linkedPhone'
                                    : 'Your listings profile is active',
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => context.pop(true),
                  child: const Text('Continue'),
                ),
              ] else ...[
                Text(
                  'Verify your mobile number',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'No password required. Link your PGInfo Listings account or create a profile with mobile verification alone.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 20),
                if (centralVerified && centralMobile != null) ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.phone_android, color: scheme.primary),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  hasExisting
                                      ? 'Existing Listings account found'
                                      : 'Instant mobile linking',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Your signed-in mobile +91 $centralMobile is already verified.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 14),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              onPressed: _busy ? null : _linkWithCentralMobile,
                              icon: const Icon(Icons.verified_outlined),
                              label: Text(
                                _busy
                                    ? 'Linking...'
                                    : 'Link with +91 $centralMobile',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Expanded(child: Divider()),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          'OR VERIFY ANOTHER MOBILE',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      const Expanded(child: Divider()),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: _mobileController,
                          enabled: !_busy,
                          keyboardType: TextInputType.phone,
                          maxLength: 10,
                          decoration: const InputDecoration(
                            labelText: 'Mobile number',
                            hintText: '10-digit Indian mobile',
                            prefixText: '+91 ',
                            counterText: '',
                          ),
                        ),
                        if (_otpSent) ...[
                          const SizedBox(height: 14),
                          TextField(
                            controller: _otpController,
                            enabled: !_busy,
                            keyboardType: TextInputType.number,
                            maxLength: 4,
                            decoration: const InputDecoration(
                              labelText: '4-digit OTP',
                              hintText: 'Enter OTP',
                              counterText: '',
                            ),
                            onSubmitted: (_) => _verifyOtp(),
                          ),
                        ],
                        if (_error != null) ...[
                          const SizedBox(height: 10),
                          Text(
                            _error!,
                            style: TextStyle(color: scheme.error),
                          ),
                        ],
                        const SizedBox(height: 16),
                        if (!_otpSent)
                          FilledButton(
                            onPressed: _busy ? null : _sendOtp,
                            child: Text(_busy ? 'Sending OTP...' : 'Send OTP'),
                          )
                        else ...[
                          FilledButton(
                            onPressed: _busy ? null : _verifyOtp,
                            child: Text(
                              _busy ? 'Verifying...' : 'Verify & Link Account',
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: _busy || _resendSeconds > 0
                                ? null
                                : _sendOtp,
                            child: Text(
                              _resendSeconds > 0
                                  ? 'Resend OTP in ${_resendSeconds}s'
                                  : 'Resend OTP',
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class WishlistScreen extends ConsumerStatefulWidget {
  const WishlistScreen({super.key});

  @override
  ConsumerState<WishlistScreen> createState() => _WishlistScreenState();
}

class _WishlistScreenState extends ConsumerState<WishlistScreen> {
  final _rows = <Json>[];
  String? _after;
  String? _error;
  bool _busy = false;
  bool _needsLink = false;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  Future<void> _load({bool reset = false}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _needsLink = false;
      if (reset) {
        _rows.clear();
        _after = null;
      }
    });
    try {
      final response = await ref.read(apiClientProvider).get(
        '/listings/account/wishlist',
        query: {'after': ?_after},
      ) as Json;
      if (mounted) {
        setState(() {
          _rows.addAll((response['items'] as List).cast<Json>());
          _after = response['nextCursor'] as String?;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _needsLink = e is ApiFailure && e.status == 403;
          _error = e is ApiFailure
              ? e.message
              : 'Could not load saved listings';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(Json row) async {
    try {
      await ref
          .read(apiClientProvider)
          .delete('/listings/account/wishlist/${row['_id']}');
      if (mounted) setState(() => _rows.remove(row));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          pgToast(ToastKind.error, content: Text('Could not remove saved listing')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Saved Listings')),
      body: RefreshIndicator(
        onRefresh: () => _load(reset: true),
        child: ListView(
          padding: const EdgeInsets.all(16),
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            if (_busy && _rows.isEmpty)
              for (var i = 0; i < 4; i++)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: PgShimmerBox(height: 84, radius: 14),
                ),
            for (final row in _rows)
              Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  contentPadding: const EdgeInsets.all(10),
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(
                      width: 64,
                      height: 64,
                      child: (row['photos'] as List? ?? [])
                                  .whereType<Map>()
                                  .firstOrNull?['thumbnailUrl']
                              is String
                          ? Image.network(
                              (row['photos'] as List).first['thumbnailUrl']
                                  as String,
                              cacheWidth: 220,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Container(
                                color: scheme.primaryContainer,
                                child: Icon(
                                  Icons.apartment,
                                  color: scheme.primary,
                                ),
                              ),
                            )
                          : Container(
                              color: scheme.primaryContainer,
                              child: Icon(
                                Icons.apartment,
                                color: scheme.primary,
                              ),
                            ),
                    ),
                  ),
                  title: Text(
                    row['title'] as String? ?? 'Property',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    [
                      formatLocationLabel(row),
                      if (row['pricing']?['expectedPrice'] is num &&
                          (row['pricing']['expectedPrice'] as num) > 0)
                        formatInr(row['pricing']['expectedPrice'] as num),
                    ].where((s) => s.isNotEmpty).join(' · '),
                  ),
                  onTap: () => context.push('/explore/property/${row['_id']}'),
                  trailing: IconButton(
                    tooltip: 'Remove from wishlist',
                    icon: Icon(Icons.favorite, color: scheme.error),
                    onPressed: () => _remove(row),
                  ),
                ),
              ),
            if (_needsLink)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    children: [
                      const Text(
                        'Verify your mobile number to view your saved listings.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: () async {
                          if (await context.push<bool>('/listings/link') ==
                                  true &&
                              mounted) {
                            await _load(reset: true);
                          }
                        },
                        child: const Text('Verify Mobile & Link'),
                      ),
                    ],
                  ),
                ),
              ),
            if (_error != null && !_needsLink)
              TextButton(
                onPressed: () => _load(reset: _rows.isEmpty),
                child: Text('$_error · Retry'),
              ),
            if (!_busy && _error == null && _rows.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 64),
                child: Center(child: Text('No saved properties yet')),
              ),
            if (_after != null && !_busy && _error == null)
              OutlinedButton(
                onPressed: () => _load(reset: false),
                child: const Text('Load more'),
              ),
          ],
        ),
      ),
    );
  }
}

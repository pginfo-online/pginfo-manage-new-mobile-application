import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/design_system/theme.dart';
import '../core/network/api_client.dart';

int _compareSemver(String a, String b) {
  final pa = a.split('.').map((n) => int.tryParse(n) ?? 0).toList();
  final pb = b.split('.').map((n) => int.tryParse(n) ?? 0).toList();
  final len = [pa.length, pb.length, 3].reduce((x, y) => x > y ? x : y);
  for (var i = 0; i < len; i++) {
    final da = i < pa.length ? pa[i] : 0;
    final db = i < pb.length ? pb[i] : 0;
    if (da > db) return 1;
    if (da < db) return -1;
  }
  return 0;
}

class ReleaseGate extends ConsumerStatefulWidget {
  const ReleaseGate({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<ReleaseGate> createState() => _ReleaseGateState();
}

class _ReleaseGateState extends ConsumerState<ReleaseGate>
    with WidgetsBindingObserver {
  Map<String, dynamic>? _policy;
  String? _activeMode;
  String _currentVersion = '';
  int _currentBuild = 0;
  DateTime? _checked;
  bool _checking = false;
  Timer? _timer;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(check());
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(check());
    }
  }

  String _asString(dynamic v, [String fallback = '']) =>
      v is String ? v : fallback;

  int _asInt(dynamic v, [int fallback = 0]) =>
      v is int ? v : (v is num ? v.toInt() : fallback);

  List<String> _asStringList(dynamic v) => v is List
      ? v.whereType<String>().where((s) => s.trim().isNotEmpty).toList()
      : const [];

  String _evaluateEffectiveMode(
    Map<String, dynamic> p,
    String appVersion,
    int appBuild,
  ) {
    final rawMode = _asString(p['mode'], 'off');
    if (rawMode == 'maintenance') return 'maintenance';
    if (rawMode == 'off') return 'off';

    final minBuild = _asInt(p['minSupportedBuild'], 1);
    final latestBuild = _asInt(p['latestBuild'] ?? p['build'], 1);
    final minVersion = _asString(p['minSupportedVersion'], '1.0.0');
    final latestVersion = _asString(p['latestVersion'], '');
    final effectiveAction = _asString(p['effectiveAction']);
    if (effectiveAction == 'none') return 'off';
    if (['remind', 'optional', 'mandatory', 'maintenance'].contains(effectiveAction)) {
      return effectiveAction;
    }

    final minVersionComparison = appVersion.isNotEmpty && minVersion.isNotEmpty
        ? _compareSemver(appVersion, minVersion)
        : 0;
    final belowMinBuild = appBuild > 0 && appBuild < minBuild;
    final belowMinimum =
        (appVersion.isNotEmpty && minVersion.isNotEmpty &&
            minVersionComparison < 0) ||
        (appVersion.isNotEmpty &&
            minVersion.isNotEmpty &&
            minVersionComparison == 0 &&
            belowMinBuild) ||
        belowMinBuild;

    if (belowMinimum) {
      return 'mandatory';
    }

    final latestVersionComparison =
        appVersion.isNotEmpty && latestVersion.isNotEmpty
            ? _compareSemver(appVersion, latestVersion)
            : 0;
    final belowLatest = appVersion.isNotEmpty && latestVersion.isNotEmpty
        ? latestVersionComparison < 0 ||
            (latestVersionComparison == 0 &&
                appBuild > 0 &&
                appBuild < latestBuild)
        : appBuild > 0 && appBuild < latestBuild;

    if (belowLatest) {
      return rawMode;
    }
    return 'off';
  }

  Future<void> check({bool force = false}) async {
    final platform = defaultTargetPlatform.name;
    if (kIsWeb || !['android', 'iOS'].contains(platform) || _checking) return;
    if (!force &&
        _checked != null &&
        DateTime.now().difference(_checked!) < const Duration(minutes: 5)) {
      return;
    }
    _checking = true;
    try {
      final api = ref.read(apiClientProvider);
      final store = ref.read(storageProvider);
      final info = await PackageInfo.fromPlatform();
      final currentBuild = int.tryParse(info.buildNumber) ?? 0;
      final currentVersion = info.version;
      final cacheKey = 'releasePolicy:${platform.toLowerCase()}';
      var bucketStr = await store.read(key: 'releaseBucket');
      if (bucketStr == null || int.tryParse(bucketStr) == null) {
        bucketStr = '${Random().nextInt(100)}';
        await store.write(key: 'releaseBucket', value: bucketStr);
      }

      Map<String, dynamic> p;
      try {
        final raw = await api
            .get(
              '/mobile/releases/${platform.toLowerCase()}',
              query: {
                if (currentVersion.isNotEmpty) 'version': currentVersion,
                if (currentBuild > 0) 'build': '$currentBuild',
                'bucket': bucketStr,
              },
            )
            .timeout(const Duration(seconds: 6));
        if (raw is! Map<String, dynamic>) return;
        p = raw;
        await store.write(
          key: cacheKey,
          value: jsonEncode({
            'saved': DateTime.now().millisecondsSinceEpoch,
            'policy': p,
          }),
        );
      } catch (_) {
        final cached = await store.read(key: cacheKey);
        if (cached == null) return;
        final entry = jsonDecode(cached);
        if (entry is! Map<String, dynamic>) return;
        final savedMs = _asInt(entry['saved']);
        final age = DateTime.now().difference(
          DateTime.fromMillisecondsSinceEpoch(savedMs),
        );
        if (age > const Duration(hours: 24)) {
          if (mounted) {
            setState(() {
              _policy = null;
              _activeMode = null;
            });
          }
          return;
        }
        final cachedPolicy = entry['policy'];
        if (cachedPolicy is! Map<String, dynamic>) return;
        p = cachedPolicy;
      }

      var mode = _evaluateEffectiveMode(p, currentVersion, currentBuild);
      var show = ['remind', 'optional', 'mandatory', 'maintenance'].contains(mode);

      if (show && (mode == 'optional' || mode == 'remind')) {
        final rev = _asInt(p['revision']);
        final latestBuild = _asInt(p['latestBuild'] ?? p['build'], 1);
        final dismissKey = mode == 'optional'
            ? 'releaseSkipped:$rev:$latestBuild'
            : 'releaseSnoozed:$rev';
        final until = await store.read(key: dismissKey);
        show =
            (int.tryParse(until ?? '') ?? 0) <
            DateTime.now().millisecondsSinceEpoch;
      }

      if (!mounted) return;
      setState(() {
        _currentVersion = currentVersion;
        _currentBuild = currentBuild;
        _policy = show ? p : null;
        _activeMode = show ? mode : null;
        _error = null;
      });
      _checked = DateTime.now();
      _timer?.cancel();
      if (show && (mode == 'maintenance' || mode == 'mandatory')) {
        _timer = Timer(
          const Duration(minutes: 2),
          () => unawaited(check(force: true)),
        );
      }
    } catch (_) {
      if (mounted && _policy != null) {
        setState(() => _error = 'Could not refresh release status.');
      }
    } finally {
      _checking = false;
    }
  }

  Future<void> _dismissSoftPrompt() async {
    final p = _policy;
    final mode = _activeMode;
    if (p == null || mode == null) return;
    final rev = _asInt(p['revision']);
    final latestBuild = _asInt(p['latestBuild'] ?? p['build'], 1);
    final remindHours = _asInt(p['remindIntervalHours'], 24).clamp(1, 720);

    final store = ref.read(storageProvider);
    if (mode == 'remind') {
      final until = DateTime.now()
          .add(Duration(hours: remindHours))
          .millisecondsSinceEpoch;
      await store.write(key: 'releaseSnoozed:$rev', value: '$until');
    } else {
      await store.write(
        key: 'releaseSkipped:$rev:$latestBuild',
        value: '8640000000000000',
      );
    }

    if (mounted && identical(_policy, p)) {
      setState(() {
        _policy = null;
        _activeMode = null;
      });
    }
  }

  Future<void> _openStore(String rawUrl) async {
    final fallbackUrl = defaultTargetPlatform == TargetPlatform.iOS
        ? 'https://apps.apple.com'
        : 'https://play.google.com/store/apps/details?id=com.pginfo.onlinee';
    final target = rawUrl.trim().isNotEmpty ? rawUrl.trim() : fallbackUrl;
    try {
      final uri = Uri.parse(target);
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        return;
      }
    } catch (_) {}
    if (mounted) {
      setState(() => _error = 'Unable to open the app store on this device.');
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = _policy;
    final mode = _activeMode;
    if (p == null || mode == null) return widget.child;

    final isBlocking = mode == 'maintenance' || mode == 'mandatory';
    final isMaintenance = mode == 'maintenance';

    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;

    final title = _asString(
      p['title'],
      isMaintenance
          ? 'Under Maintenance'
          : mode == 'mandatory'
          ? 'Update Required'
          : 'New Update Available',
    );
    final message = _asString(
      p['message'],
      isMaintenance
          ? 'We are upgrading our servers to serve you better. Please check back shortly.'
          : 'A newer version of PgInfo is ready with improvements and fixes.',
    );
    final latestVersion = _asString(p['latestVersion']);
    final latestBuild = _asInt(p['latestBuild'] ?? p['build'], 1);
    final releaseNotes = _asStringList(p['releaseNotes']);
    final storeUrl = _asString(p['storeUrl'] ?? p['url']);
    final remindHours = _asInt(p['remindIntervalHours'], 24);
    final etaRaw = p['maintenanceEta'];
    final etaDate = etaRaw is String ? DateTime.tryParse(etaRaw)?.toLocal() : null;

    final card = _ReleaseCard(
      mode: mode,
      title: title,
      message: message,
      currentVersion: _currentVersion,
      currentBuild: _currentBuild,
      latestVersion: latestVersion,
      latestBuild: latestBuild,
      releaseNotes: releaseNotes,
      etaDate: etaDate,
      remindHours: remindHours,
      error: _error,
      isBlocking: isBlocking,
      onUpdate: () => unawaited(_openStore(storeUrl)),
      onCheckAgain: () => unawaited(check(force: true)),
      onDismiss: isBlocking ? null : () => unawaited(_dismissSoftPrompt()),
    );

    if (isBlocking) {
      return PopScope(
        canPop: false,
        child: Scaffold(
          backgroundColor: PgTheme.secondaryBg(context),
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: card,
                ),
              ),
            ),
          ),
        ),
      );
    }

    // Soft update ('remind' / 'optional') overlays cleanly without blocking
    // router/navigation or auth state underneath.
    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: ColoredBox(
            color: Colors.black.withValues(alpha: dark ? 0.65 : 0.45),
            child: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 400),
                    child: Material(
                      color: Colors.transparent,
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0.94, end: 1.0),
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        builder: (_, scale, child) =>
                            Transform.scale(scale: scale, child: child),
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(24),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.25),
                                blurRadius: 24,
                                offset: const Offset(0, 12),
                              ),
                            ],
                          ),
                          child: card,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ReleaseCard extends StatelessWidget {
  const _ReleaseCard({
    required this.mode,
    required this.title,
    required this.message,
    required this.currentVersion,
    required this.currentBuild,
    required this.latestVersion,
    required this.latestBuild,
    required this.releaseNotes,
    required this.etaDate,
    required this.remindHours,
    required this.error,
    required this.isBlocking,
    required this.onUpdate,
    required this.onCheckAgain,
    this.onDismiss,
  });

  final String mode;
  final String title;
  final String message;
  final String currentVersion;
  final int currentBuild;
  final String latestVersion;
  final int latestBuild;
  final List<String> releaseNotes;
  final DateTime? etaDate;
  final int remindHours;
  final String? error;
  final bool isBlocking;
  final VoidCallback onUpdate;
  final VoidCallback onCheckAgain;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final isMaintenance = mode == 'maintenance';
    final isMandatory = mode == 'mandatory';

    final accentColor = isMaintenance
        ? PgTheme.warningFg(context)
        : isMandatory
        ? scheme.error
        : scheme.primary;
    final accentBg = isMaintenance
        ? PgTheme.warningBg(context)
        : isMandatory
        ? scheme.errorContainer
        : scheme.primaryContainer;

    final storeLabel = defaultTargetPlatform == TargetPlatform.iOS
        ? 'Update on App Store'
        : 'Update on Google Play';

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: PgTheme.cardBg(context),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: dark ? 0.75 : 0.55),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: accentBg,
                shape: BoxShape.circle,
              ),
              child: Icon(
                isMaintenance
                    ? Icons.engineering_rounded
                    : isMandatory
                    ? Icons.system_security_update_rounded
                    : Icons.rocket_launch_rounded,
                size: 34,
                color: accentColor,
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
              color: scheme.onSurface,
            ),
          ),
          if (!isMaintenance && (latestVersion.isNotEmpty || latestBuild > 0)) ...[
            const SizedBox(height: 10),
            Center(
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: [
                  if (currentVersion.isNotEmpty)
                    _VersionPill(
                      label: 'Current v$currentVersion ($currentBuild)',
                      bg: dark
                          ? PgTheme.darkSurfaceContainer
                          : scheme.surfaceContainer,
                      fg: scheme.onSurfaceVariant,
                    ),
                  _VersionPill(
                    label: latestVersion.isNotEmpty
                        ? 'Latest v$latestVersion ($latestBuild)'
                        : 'Latest Build $latestBuild',
                    bg: accentBg,
                    fg: accentColor,
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          Text(
            message,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.45,
            ),
          ),
          if (isMaintenance && etaDate != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: dark
                    ? PgTheme.darkSurfaceContainer
                    : scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.schedule_rounded, size: 16, color: accentColor),
                  const SizedBox(width: 8),
                  Text(
                    'Expected back: ${MaterialLocalizations.of(context).formatShortDate(etaDate!)} ${TimeOfDay.fromDateTime(etaDate!).format(context)}',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (!isMaintenance && releaseNotes.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: dark
                    ? PgTheme.darkSurfaceLow
                    : scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: scheme.outlineVariant.withValues(alpha: 0.45),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "WHAT'S NEW",
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.7,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final note in releaseNotes)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '•  ',
                            style: TextStyle(
                              color: scheme.primary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              note,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurface,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
          if (error != null) ...[
            const SizedBox(height: 12),
            Text(
              error!,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 22),
          if (!isMaintenance)
            FilledButton.icon(
              onPressed: onUpdate,
              style: FilledButton.styleFrom(
                minimumSize: const Size(double.infinity, 52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.open_in_new_rounded, size: 18),
              label: Text(
                storeLabel,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          if (isBlocking) ...[
            if (!isMaintenance) const SizedBox(height: 10),
            isMaintenance
                ? FilledButton.icon(
                    onPressed: onCheckAgain,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(double.infinity, 52),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text(
                      'Check Status',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  )
                : OutlinedButton.icon(
                    onPressed: onCheckAgain,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Check Again'),
                  ),
          ] else if (onDismiss != null) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: onDismiss,
              style: TextButton.styleFrom(minimumSize: const Size(48, 46)),
              child: Text(
                mode == 'remind'
                    ? (remindHours == 24
                          ? 'Remind Me Tomorrow'
                          : 'Remind Me in ${remindHours}h')
                    : 'Skip This Version',
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _VersionPill extends StatelessWidget {
  const _VersionPill({
    required this.label,
    required this.bg,
    required this.fg,
  });

  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
        color: fg,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

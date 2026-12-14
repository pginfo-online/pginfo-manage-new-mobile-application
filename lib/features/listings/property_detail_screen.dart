import 'package:mobile/shared/components/pg_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/di/providers.dart';
import '../../core/design_system/theme.dart';
import '../../core/network/api_client.dart';
import 'listings_models.dart';

final _detailProvider = FutureProvider.autoDispose.family<Json, String>(
  (ref, id) async =>
      await ref.watch(apiClientProvider).get('/listings/properties/$id')
          as Json,
);

class ListingDetailScreen extends ConsumerStatefulWidget {
  const ListingDetailScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<ListingDetailScreen> createState() =>
      _ListingDetailScreenState();
}

class _ListingDetailScreenState extends ConsumerState<ListingDetailScreen> {
  int _photoIndex = 0;

  Future<void> _contactOwner() async {
    if (ref.read(sessionProvider).value == null) {
      await context.push('/login?listing=${widget.id}');
      return;
    }
    String message;
    try {
      final response = await ref
          .read(apiClientProvider)
          .get('/listings/properties/${widget.id}/contact') as Json;
      if (!mounted) return;
      final phone = (response['phone'] as String? ?? '').replaceAll(
        RegExp(r'[ ()-]'),
        '',
      );
      if (RegExp(r'^\+?[0-9]{7,15}$').hasMatch(phone)) {
        if (await launchUrl(Uri(scheme: 'tel', path: phone))) return;
        message = 'Could not open the phone dialer';
      } else {
        message = 'Contact number unavailable for this listing';
      }
    } catch (_) {
      message = 'Could not fetch owner contact. Please try again.';
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(pgToast(ToastKind.info, content: Text(message)));
    }
  }

  Future<void> _interact({required bool enquiry}) async {
    if (ref.read(sessionProvider).value == null) {
      await context.push('/login?listing=${widget.id}');
      return;
    }
    String? message;
    if (enquiry) {
      var draft = '';
      message = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Enquire about this property'),
          content: TextField(
            maxLength: 500,
            maxLines: 3,
            onChanged: (s) => draft = s.trim(),
            decoration: const InputDecoration(
              labelText: 'Message for the owner',
              hintText: 'Hi, I am interested in a bed/room here...',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (draft.isNotEmpty) Navigator.pop(context, draft);
              },
              child: const Text('Send enquiry'),
            ),
          ],
        ),
      );
      if (message == null || !mounted) return;
    }

    Future<void> send() async {
      await ref.read(apiClientProvider).put(
        '/listings/account/${enquiry ? 'enquiries' : 'wishlist'}/${widget.id}',
        {'message': ?message},
      );
    }

    try {
      try {
        await send();
      } on ApiFailure catch (e) {
        if (e.status != 403 || !mounted) rethrow;
        if (await context.push<bool>('/listings/link') != true || !mounted) {
          return;
        }
        await send();
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          pgToast(ToastKind.success,
            content: Text(enquiry ? 'Enquiry sent to owner' : 'Saved to wishlist'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          pgToast(ToastKind.error,
            content: Text(e is ApiFailure ? e.message : 'Please try again'),
          ),
        );
      }
    }
  }

  void _openGallery(List<Json> photos, int initialIndex) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _FullPhotoGalleryScreen(
          photos: photos,
          initialIndex: initialIndex,
        ),
      ),
    );
  }

  void _showAllAmenities(List<String> amenities) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'All Property Amenities',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final a in amenities) Chip(label: Text(a)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final asyncDetail = ref.watch(_detailProvider(widget.id));

    return asyncDetail.when(
      loading: () => Scaffold(
        appBar: AppBar(title: const Text('Property details')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: const [
            PgShimmerBox(height: 240, radius: 16),
            SizedBox(height: 16),
            PgShimmerBox(width: 240, height: 26, radius: 8),
            SizedBox(height: 8),
            PgShimmerBox(width: 160, height: 16, radius: 6),
            SizedBox(height: 24),
            PgShimmerBox(height: 90, radius: 14),
            SizedBox(height: 16),
            PgShimmerBox(height: 140, radius: 14),
          ],
        ),
      ),
      error: (e, _) => Scaffold(
        appBar: AppBar(title: const Text('Property details')),
        body: Center(
          child: e is ApiFailure && e.status == 404
              ? const Text('This listing is unavailable')
              : TextButton(
                  onPressed: () => ref.invalidate(_detailProvider(widget.id)),
                  child: const Text('Could not load property · Retry'),
                ),
        ),
      ),
      data: (row) {
        final photos = (row['photos'] as List? ?? [])
            .whereType<Map>()
            .map((p) => p.cast<String, dynamic>())
            .where((p) => (p['url'] as String? ?? '').startsWith('https://'))
            .toList();
        final amenities =
            (row['amenities'] as List? ?? []).whereType<String>().toList();
        final roomConfigs =
            (row['roomConfigs'] as List? ?? []).whereType<Json>().toList();
        final price = (row['minRent'] as num?) ??
            (row['pricing']?['expectedPrice'] as num?) ??
            0;
        final deposit = (row['pricing']?['securityDeposit'] as num?) ?? 0;
        final bookingAmount = (row['pricing']?['bookingAmount'] as num?) ?? 0;
        final gender = formatGenderBadge(row['gender'] as String?);
        final foodIncluded = row['foodIncluded'] == true;
        final foodType = row['food'] as String? ?? 'none';
        final rules = row['pgDetails']?['rules'] as Json? ?? {};
        final coords = row['coordinates'] as Json?;

        return Scaffold(
          backgroundColor: dark ? PgTheme.darkCanvas : Colors.white,
          body: CustomScrollView(
            slivers: [
              // Top Hero Image Carousel matching ref-4.jpeg
              SliverAppBar(
                expandedHeight: 270,
                pinned: true,
                backgroundColor: dark ? PgTheme.darkHeader : PgTheme.brand,
                leading: IconButton(
                  icon: const CircleAvatar(
                    backgroundColor: Colors.black45,
                    child: Icon(Icons.arrow_back, color: Colors.white),
                  ),
                  onPressed: () => context.pop(),
                ),
                actions: [
                  IconButton(
                    tooltip: 'Save listing',
                    icon: const CircleAvatar(
                      backgroundColor: Colors.black45,
                      child: Icon(Icons.favorite_outline, color: Colors.white),
                    ),
                    onPressed: () => _interact(enquiry: false),
                  ),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (photos.isEmpty)
                        Container(
                          color: scheme.primaryContainer,
                          child: Icon(
                            Icons.apartment_outlined,
                            size: 72,
                            color: scheme.primary,
                          ),
                        )
                      else
                        PageView.builder(
                          itemCount: photos.length,
                          onPageChanged: (i) => setState(() => _photoIndex = i),
                          itemBuilder: (_, i) => GestureDetector(
                            onTap: () => _openGallery(photos, i),
                            child: Image.network(
                              photos[i]['url'] as String,
                              fit: BoxFit.cover,
                              cacheWidth: 1080,
                              errorBuilder: (_, _, _) => Container(
                                color: scheme.surfaceContainerHighest,
                                child: const Icon(Icons.broken_image, size: 48),
                              ),
                            ),
                          ),
                        ),
                      if (photos.isNotEmpty)
                        Positioned(
                          right: 14,
                          bottom: 26,
                          child: ElevatedButton.icon(
                            onPressed: () => _openGallery(photos, _photoIndex),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.black.withValues(
                                alpha: 0.72,
                              ),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              minimumSize: const Size(0, 32),
                            ),
                            icon: const Icon(
                              Icons.photo_library_outlined,
                              size: 15,
                            ),
                            label: Text('View all (${photos.length})'),
                          ),
                        ),
                      if (photos.length > 1)
                        Positioned(
                          bottom: 30,
                          left: 0,
                          right: 0,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              for (var i = 0; i < photos.length.clamp(0, 8); i++)
                                Container(
                                  width: i == _photoIndex ? 14 : 6,
                                  height: 6,
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 2.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: i == _photoIndex
                                        ? scheme.primary
                                        : Colors.white.withValues(alpha: 0.7),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Title + Gender Badge matching ref-4.jpeg
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  row['title'] as String? ?? 'Property',
                                  style: theme.textTheme.headlineSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  formatLocationLabel(row),
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (row['category'] == 'pg')
                            Column(
                              children: [
                                CircleAvatar(
                                  radius: 18,
                                  backgroundColor: scheme.surfaceContainerHigh,
                                  child: Icon(
                                    gender == 'BOYS'
                                        ? Icons.male
                                        : gender == 'GIRLS'
                                            ? Icons.female
                                            : Icons.transgender,
                                    color: scheme.onSurface,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  gender,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                      if (coords != null &&
                          coords['lat'] is num &&
                          coords['lng'] is num) ...[
                        const SizedBox(height: 10),
                        InkWell(
                          onTap: () async {
                            final uri = Uri.parse(
                              'https://www.google.com/maps/search/?api=1&query=${coords['lat']},${coords['lng']}',
                            );
                            try {
                              if (!await launchUrl(
                                    uri,
                                    mode: LaunchMode.externalApplication,
                                  ) &&
                                  context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  pgToast(ToastKind.error,
                                    content: Text('Could not open Google Maps'),
                                  ),
                                );
                              }
                            } catch (_) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  pgToast(ToastKind.error,
                                    content: Text('Could not open Google Maps'),
                                  ),
                                );
                              }
                            }
                          },
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.map_outlined,
                                size: 16,
                                color: scheme.primary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'View exact location on Google Maps',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: scheme.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (amenities.isNotEmpty) ...[
                        const Divider(height: 28),
                        Text(
                          'Property Amenities',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            for (final a in amenities.take(4))
                              _AmenityIconTile(label: a),
                            if (amenities.length > 4)
                              InkWell(
                                onTap: () => _showAllAmenities(amenities),
                                borderRadius: BorderRadius.circular(24),
                                child: CircleAvatar(
                                  radius: 24,
                                  backgroundColor: scheme.primaryContainer,
                                  child: Text(
                                    '${amenities.length - 4}+',
                                    style: TextStyle(
                                      color: scheme.primary,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                      if (roomConfigs.isNotEmpty) ...[
                        const Divider(height: 28),
                        Text(
                          'Room Types',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'This property has ${roomConfigs.length} sharing ${roomConfigs.length == 1 ? 'option' : 'options'}.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 12),
                        for (final rc in roomConfigs)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: scheme.surfaceContainerLow,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: scheme.outlineVariant,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.people_outline,
                                    size: 28,
                                    color: scheme.primary,
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          sharingTypeOptions[rc['shareType']] ??
                                              '${rc['shareType']} Sharing',
                                          style: theme.textTheme.titleSmall
                                              ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                        Text(
                                          '${rc['bathroomType'] ?? 'shared'} bath${rc['acIncluded'] == true ? ' · AC' : ''}',
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                                color: scheme.onSurfaceVariant,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        'starting from',
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                              color: scheme.onSurfaceVariant,
                                            ),
                                      ),
                                      Text(
                                        '${formatInr(rc['rent'] as num? ?? 0)}/month',
                                        style: theme.textTheme.titleSmall
                                            ?.copyWith(
                                              fontWeight: FontWeight.w800,
                                            ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                      if (row['category'] == 'pg') ...[
                        const Divider(height: 28),
                        Text(
                          'Food Options & Rules',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            Chip(
                              avatar: const Icon(Icons.restaurant, size: 16),
                              label: Text(
                                foodIncluded
                                    ? 'Food Included (${foodType.toUpperCase()})'
                                    : foodType == 'none'
                                        ? 'No Mess / Self'
                                        : 'Food Available ($foodType)',
                              ),
                            ),
                            Chip(
                              avatar: Icon(
                                rules['guestsAllowed'] == false
                                    ? Icons.person_off_outlined
                                    : Icons.group_outlined,
                                size: 16,
                              ),
                              label: Text(
                                rules['guestsAllowed'] == false
                                    ? 'No Guests'
                                    : 'Guests Allowed',
                              ),
                            ),
                            if (rules['smokingAllowed'] == false)
                              const Chip(label: Text('No Smoking')),
                            if (deposit > 0)
                              Chip(
                                label: Text('Deposit: ${formatInr(deposit)}'),
                              ),
                          ],
                        ),
                      ],
                      if ((row['description'] as String? ?? '').isNotEmpty) ...[
                        const Divider(height: 28),
                        Text(
                          'About this property',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          row['description'] as String,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            height: 1.45,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
          // Sticky bottom CTA bar matching ref-4.jpeg
          bottomNavigationBar: Material(
            color: dark ? PgTheme.darkCard : Colors.white,
            elevation: 10,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 14, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            bookingAmount > 0 ? 'TOKEN AMOUNT' : 'STARTS AT',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              bookingAmount > 0
                                  ? formatInr(bookingAmount)
                                  : price > 0
                                      ? '${formatInr(price)}/mo'
                                      : 'On Request',
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: () => _interact(enquiry: true),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                      ),
                      child: const Text('Enquire'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      onPressed: _contactOwner,
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                      ),
                      icon: const Icon(Icons.phone_outlined, size: 17),
                      label: const Text('Contact'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _AmenityIconTile extends StatelessWidget {
  const _AmenityIconTile({required this.label});

  final String label;

  IconData _iconFor(String name) {
    final l = name.toLowerCase();
    if (l.contains('wifi')) return Icons.wifi;
    if (l.contains('parking')) return Icons.local_parking;
    if (l.contains('tv')) return Icons.tv;
    if (l.contains('fridge') || l.contains('refrigerator')) {
      return Icons.kitchen_outlined;
    }
    if (l.contains('ac')) return Icons.ac_unit;
    if (l.contains('laundry')) return Icons.local_laundry_service_outlined;
    if (l.contains('lift')) return Icons.elevator_outlined;
    if (l.contains('gym')) return Icons.fitness_center;
    if (l.contains('hot water')) return Icons.hot_tub_outlined;
    if (l.contains('power')) return Icons.bolt;
    if (l.contains('cctv') || l.contains('security')) return Icons.security;
    return Icons.check_circle_outline;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: 64,
      child: Column(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: scheme.surfaceContainer,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Icon(_iconFor(label), color: scheme.primary, size: 22),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ],
      ),
    );
  }
}

class _FullPhotoGalleryScreen extends StatefulWidget {
  const _FullPhotoGalleryScreen({
    required this.photos,
    required this.initialIndex,
  });

  final List<Json> photos;
  final int initialIndex;

  @override
  State<_FullPhotoGalleryScreen> createState() =>
      _FullPhotoGalleryScreenState();
}

class _FullPhotoGalleryScreenState extends State<_FullPhotoGalleryScreen> {
  late final PageController _controller = PageController(
    initialPage: widget.initialIndex,
  );
  late int _index = widget.initialIndex;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final caption =
        (widget.photos[_index]['caption'] as String?)?.trim() ?? '';
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('${_index + 1} / ${widget.photos.length}'),
      ),
      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _controller,
              itemCount: widget.photos.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (_, i) => InteractiveViewer(
                child: Center(
                  child: Image.network(
                    widget.photos[i]['url'] as String,
                    cacheWidth: 1200,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              caption.isNotEmpty ? caption : 'Property Photo',
              style: const TextStyle(
                color: Color(0xffffd57e),
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

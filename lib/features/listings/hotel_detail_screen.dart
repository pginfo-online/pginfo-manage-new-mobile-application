import 'package:mobile/shared/components/pg_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/design_system/theme.dart';
import '../../core/network/api_client.dart';
import 'listings_models.dart';

class HotelDetailScreen extends ConsumerStatefulWidget {
  const HotelDetailScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<HotelDetailScreen> createState() => _HotelDetailScreenState();
}

class _HotelDetailScreenState extends ConsumerState<HotelDetailScreen> {
  late Future<Json> _future;

  @override
  void initState() {
    super.initState();
    _future = _fetch();
  }

  Future<Json> _fetch() async {
    final res = await ref
        .read(apiClientProvider)
        .get('/listings/dining/hotels/${widget.id}');
    return Map<String, dynamic>.from(res as Map);
  }

  Future<void> _openUrl(String url, String errorMessage) async {
    try {
      if (await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      )) {
        return;
      }
    } catch (_) {}
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        pgToast(ToastKind.error, content: Text(errorMessage)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return FutureBuilder<Json>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(
            appBar: AppBar(title: const Text('Hotel Details')),
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: const [
                PgShimmerBox(width: double.infinity, height: 210, radius: 18),
                SizedBox(height: 16),
                PgShimmerBox(width: 220, height: 24, radius: 8),
                SizedBox(height: 12),
                PgShimmerBox(width: double.infinity, height: 120, radius: 14),
              ],
            ),
          );
        }

        if (snapshot.hasError || !snapshot.hasData) {
          return Scaffold(
            appBar: AppBar(title: const Text('Hotel Details')),
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Unable to load hotel details.'),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => setState(() {
                      _future = _fetch();
                    }),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          );
        }

        final hotel = Map<String, dynamic>.from(
          snapshot.data!['hotel'] as Map? ?? const {},
        );
        final buffets = (snapshot.data!['buffets'] as List? ?? [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();

        final coverUrl = hotel['coverImage']?['url']?.toString();
        final logoUrl = hotel['logo']?['url']?.toString();
        final facilities = (hotel['facilities'] as List? ?? [])
            .whereType<String>()
            .toList();
        final cuisines = (hotel['cuisine'] as List? ?? [])
            .whereType<String>()
            .toList();
        final phone = hotel['contactPhone']?.toString() ?? '';
        final whatsapp = hotel['contactWhatsapp']?.toString() ?? '';
        final maps = hotel['googleMapsLink']?.toString() ?? '';
        final rating = hotel['avgRating'] as num? ?? 0;

        return Scaffold(
          backgroundColor: PgTheme.secondaryBg(context),
          body: CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 220,
                pinned: true,
                title: Text(
                  hotel['name']?.toString() ?? 'Hotel',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                flexibleSpace: FlexibleSpaceBar(
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (coverUrl != null && coverUrl.startsWith('https://'))
                        Image.network(
                          coverUrl,
                          cacheWidth: 960,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(
                            color: scheme.primaryContainer,
                          ),
                        )
                      else
                        Container(color: scheme.primaryContainer),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withValues(alpha: 0.4),
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.55),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.all(16),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        CircleAvatar(
                          radius: 30,
                          backgroundColor: scheme.primaryContainer,
                          backgroundImage:
                              logoUrl != null && logoUrl.startsWith('https://')
                              ? NetworkImage(logoUrl)
                              : null,
                          child: logoUrl == null
                              ? Icon(
                                  Icons.apartment_rounded,
                                  size: 30,
                                  color: scheme.primary,
                                )
                              : null,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                hotel['name']?.toString() ?? '',
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              if ((hotel['tagline']?.toString() ?? '')
                                  .isNotEmpty)
                                Text(
                                  hotel['tagline'].toString(),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (rating > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: PgTheme.availableBedBg(context),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.star_rounded,
                                  size: 16,
                                  color: PgTheme.availableBedFg(context),
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  rating.toStringAsFixed(1),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: PgTheme.availableBedFg(context),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (phone.isNotEmpty)
                          FilledButton.icon(
                            onPressed: () =>
                                _openUrl('tel:$phone', 'Unable to place call'),
                            icon: const Icon(Icons.call_outlined, size: 18),
                            label: const Text('Call'),
                          ),
                        if (whatsapp.isNotEmpty)
                          OutlinedButton.icon(
                            onPressed: () => _openUrl(
                              'https://wa.me/91$whatsapp',
                              'Unable to open WhatsApp',
                            ),
                            icon: const Icon(Icons.chat_outlined, size: 18),
                            label: const Text('WhatsApp'),
                          ),
                        if (maps.isNotEmpty)
                          OutlinedButton.icon(
                            onPressed: () =>
                                _openUrl(maps, 'Unable to open Google Maps'),
                            icon: const Icon(
                              Icons.directions_outlined,
                              size: 18,
                            ),
                            label: const Text('Directions'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if ((hotel['address']?.toString() ?? '')
                                .isNotEmpty) ...[
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.location_on_outlined,
                                    size: 18,
                                    color: scheme.primary,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      hotel['address'].toString(),
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                            ],
                            Row(
                              children: [
                                if ((hotel['seatingCapacity'] as num? ?? 0) > 0)
                                  Expanded(
                                    child: Text(
                                      'Seating: ${hotel['seatingCapacity']} guests',
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                  ),
                                if (hotel['parkingAvailable'] == true)
                                  Text(
                                    'Parking Available',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: PgTheme.availableBedFg(context),
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    if ((hotel['description']?.toString() ?? '').isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Text(
                        hotel['description'].toString(),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.45,
                        ),
                      ),
                    ],
                    if (cuisines.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Text(
                        'Cuisines',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final c in cuisines) Chip(label: Text(c)),
                        ],
                      ),
                    ],
                    if (facilities.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Text(
                        'Highlights & Facilities',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final f in facilities.take(12))
                            Chip(
                              label: Text(f),
                              visualDensity: VisualDensity.compact,
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 20),
                    Text(
                      'Upcoming Buffets Here',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (buffets.isEmpty)
                      const Card(
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: Text(
                            'No upcoming buffets scheduled at this hotel right now.',
                          ),
                        ),
                      )
                    else
                      for (final b in buffets)
                        Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ListTile(
                            onTap: () =>
                                context.push('/explore/buffets/${b['_id']}'),
                            leading: CircleAvatar(
                              backgroundColor: scheme.primaryContainer,
                              child: Icon(
                                Icons.restaurant_menu_rounded,
                                color: scheme.primary,
                              ),
                            ),
                            title: Text(
                              b['name']?.toString() ?? '',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              '${b['type']?.toString().toUpperCase()} · ${b['startTime']}–${b['endTime']}',
                            ),
                            trailing: Text(
                              '₹${b['pricePerPerson']}',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: scheme.primary,
                              ),
                            ),
                          ),
                        ),
                    const SizedBox(height: 24),
                  ]),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

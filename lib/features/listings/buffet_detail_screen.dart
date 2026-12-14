import 'package:mobile/shared/components/pg_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/design_system/theme.dart';
import '../../core/network/api_client.dart';
import 'listings_models.dart';

class BuffetDetailScreen extends ConsumerStatefulWidget {
  const BuffetDetailScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<BuffetDetailScreen> createState() => _BuffetDetailScreenState();
}

class _BuffetDetailScreenState extends ConsumerState<BuffetDetailScreen> {
  final _galleryController = PageController();
  int _galleryIndex = 0;
  String _menuFilter = 'all'; // all | veg | signature | spicy

  late Future<Json> _detailFuture;

  @override
  void initState() {
    super.initState();
    _detailFuture = _fetchDetail();
  }

  @override
  void dispose() {
    _galleryController.dispose();
    super.dispose();
  }

  Future<Json> _fetchDetail() async {
    final res = await ref
        .read(apiClientProvider)
        .get('/listings/dining/buffets/${widget.id}');
    return Map<String, dynamic>.from(res as Map);
  }

  Future<void> _openUrl(String rawUrl, String errorMsg) async {
    try {
      final uri = Uri.parse(rawUrl);
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {}
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        pgToast(ToastKind.error, content: Text(errorMsg)),
      );
    }
  }

  void _previewDishImage(String url, String title) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppBar(
                backgroundColor: Colors.black,
                foregroundColor: Colors.white,
                title: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                leading: IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(ctx).height * 0.65,
                ),
                child: InteractiveViewer(
                  child: Image.network(
                    url,
                    cacheWidth: 1080,
                    fit: BoxFit.contain,
                  ),
                ),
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

    return FutureBuilder<Json>(
      future: _detailFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(
            appBar: AppBar(title: const Text('Buffet Details')),
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: const [
                PgShimmerBox(width: double.infinity, height: 220, radius: 18),
                SizedBox(height: 16),
                PgShimmerBox(width: 240, height: 26, radius: 8),
                SizedBox(height: 10),
                PgShimmerBox(width: double.infinity, height: 90, radius: 14),
                SizedBox(height: 16),
                PgShimmerBox(width: double.infinity, height: 180, radius: 16),
              ],
            ),
          );
        }

        if (snapshot.hasError || !snapshot.hasData) {
          return Scaffold(
            appBar: AppBar(title: const Text('Buffet Details')),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.restaurant_menu_outlined,
                      size: 48,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: 12),
                    const Text('Buffet details could not be loaded.'),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => setState(() {
                        _detailFuture = _fetchDetail();
                      }),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final row = snapshot.data!;
        final hotel = row['hotel'] is Map
            ? Map<String, dynamic>.from(row['hotel'] as Map)
            : <String, dynamic>{};
        final images = (row['images'] as List? ?? [])
            .whereType<Map>()
            .map((e) => e['url']?.toString())
            .whereType<String>()
            .where((u) => u.startsWith('https://'))
            .toList();
        final hotelCover = hotel['coverImage']?['url']?.toString();
        if (images.isEmpty &&
            hotelCover != null &&
            hotelCover.startsWith('https://')) {
          images.add(hotelCover);
        }

        final price = (row['pricePerPerson'] as num?) ?? 0;
        final originalPrice = row['originalPrice'] as num?;
        final hasDiscount = originalPrice != null && originalPrice > price;
        final discountPct = hasDiscount
            ? (((originalPrice - price) / originalPrice) * 100).round()
            : 0;

        final maxCap = ((row['maxCapacity'] as num?) ?? 0).toInt();
        final reserved = ((row['reservedCount'] as num?) ?? 0).toInt();
        final remaining = (maxCap - reserved).clamp(0, maxCap);
        final fillRatio = maxCap > 0 ? (reserved / maxCap).clamp(0.0, 1.0) : 0.0;

        final date = DateTime.tryParse(row['date']?.toString() ?? '');
        final foodType = row['foodType']?.toString() ?? 'both';
        final mealType = row['type']?.toString() ?? 'lunch';
        final cuisines = (row['cuisine'] as List? ?? [])
            .whereType<String>()
            .toList();
        final sections = (row['sections'] as List? ?? [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();

        final phone = hotel['contactPhone']?.toString() ?? '';
        final mapsLink = hotel['googleMapsLink']?.toString() ?? '';
        final hotelId = hotel['_id']?.toString() ?? '';
        final hotelLogo = hotel['logo']?['url']?.toString();

        return Scaffold(
          backgroundColor: PgTheme.secondaryBg(context),
          bottomNavigationBar: SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              decoration: BoxDecoration(
                color: dark ? PgTheme.darkHeader : Colors.white,
                border: Border(
                  top: BorderSide(
                    color: scheme.outlineVariant.withValues(alpha: 0.6),
                  ),
                ),
              ),
              child: Row(
                children: [
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            '₹$price',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: scheme.primary,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '/ person',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      if (hasDiscount)
                        Text(
                          '₹$originalPrice · Save $discountPct%',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: PgTheme.availableBedFg(context),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                    ],
                  ),
                  const Spacer(),
                  if (mapsLink.isNotEmpty) ...[
                    OutlinedButton.icon(
                      onPressed: () => _openUrl(
                        mapsLink,
                        'Could not open directions',
                      ),
                      icon: const Icon(Icons.directions_outlined, size: 18),
                      label: const Text('Directions'),
                    ),
                    const SizedBox(width: 8),
                  ],
                  if (phone.isNotEmpty)
                    FilledButton.icon(
                      onPressed: () =>
                          _openUrl('tel:$phone', 'Unable to place call'),
                      icon: const Icon(Icons.call_outlined, size: 18),
                      label: const Text('Enquire'),
                    ),
                ],
              ),
            ),
          ),
          body: CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 250,
                pinned: true,
                title: Text(
                  row['name']?.toString() ?? 'Buffet',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                flexibleSpace: FlexibleSpaceBar(
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (images.isNotEmpty)
                        PageView.builder(
                          controller: _galleryController,
                          itemCount: images.length,
                          onPageChanged: (i) =>
                              setState(() => _galleryIndex = i),
                          itemBuilder: (_, i) => Image.network(
                            images[i],
                            cacheWidth: 960,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => _BuffetHeroFallback(),
                          ),
                        )
                      else
                        const _BuffetHeroFallback(),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withValues(alpha: 0.45),
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.6),
                            ],
                          ),
                        ),
                      ),
                      if (images.length > 1)
                        Positioned(
                          bottom: 14,
                          left: 0,
                          right: 0,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List.generate(
                              images.length,
                              (i) => Container(
                                width: _galleryIndex == i ? 18 : 7,
                                height: 7,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: _galleryIndex == i
                                      ? Colors.white
                                      : Colors.white54,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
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
                      children: [
                        _DietaryPill(foodType: foodType),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.primaryContainer,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            mealType.toUpperCase(),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: scheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                        const Spacer(),
                        if (hasDiscount)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: PgTheme.availableBedBg(context),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '$discountPct% OFF',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: PgTheme.availableBedFg(context),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      row['name']?.toString() ?? '',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      [
                        row['area']?.toString(),
                        row['city']?.toString(),
                      ].whereType<String>().where((s) => s.isNotEmpty).join(', '),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    if ((row['description']?.toString() ?? '').isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        row['description'].toString(),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          height: 1.45,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: _InfoTile(
                                    icon: Icons.calendar_today_outlined,
                                    label: 'Service Date',
                                    value: date != null
                                        ? MaterialLocalizations.of(
                                            context,
                                          ).formatMediumDate(date)
                                        : 'Today',
                                  ),
                                ),
                                Expanded(
                                  child: _InfoTile(
                                    icon: Icons.schedule_rounded,
                                    label: 'Timings',
                                    value:
                                        '${row['startTime']} – ${row['endTime']}',
                                  ),
                                ),
                              ],
                            ),
                            if (maxCap > 0) ...[
                              const Divider(height: 24),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Seat Availability',
                                    style: theme.textTheme.labelMedium
                                        ?.copyWith(
                                          color: scheme.onSurfaceVariant,
                                        ),
                                  ),
                                  Text(
                                    '$remaining of $maxCap seats left',
                                    style: theme.textTheme.labelMedium
                                        ?.copyWith(
                                          fontWeight: FontWeight.w700,
                                          color: remaining > 0
                                              ? PgTheme.availableBedFg(context)
                                              : scheme.error,
                                        ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: fillRatio,
                                  minHeight: 7,
                                  backgroundColor:
                                      scheme.surfaceContainerHighest,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    if (cuisines.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final c in cuisines)
                            Chip(
                              label: Text(c),
                              visualDensity: VisualDensity.compact,
                            ),
                        ],
                      ),
                    ],
                    if (hotelId.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Card(
                        child: ListTile(
                          onTap: () =>
                              context.push('/explore/hotels/$hotelId'),
                          contentPadding: const EdgeInsets.all(12),
                          leading: CircleAvatar(
                            radius: 24,
                            backgroundColor: scheme.primaryContainer,
                            backgroundImage:
                                hotelLogo != null &&
                                    hotelLogo.startsWith('https://')
                                ? NetworkImage(hotelLogo)
                                : null,
                            child: hotelLogo == null
                                ? Icon(
                                    Icons.apartment_rounded,
                                    color: scheme.primary,
                                  )
                                : null,
                          ),
                          title: Text(
                            hotel['name']?.toString() ?? 'Partner Hotel',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            hotel['address']?.toString() ??
                                [hotel['area'], hotel['city']]
                                    .whereType<String>()
                                    .join(', '),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                        ),
                      ),
                    ],
                    const SizedBox(height: 22),
                    Text(
                      'Buffet Menu',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (sections.isEmpty)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Row(
                            children: [
                              Icon(
                                Icons.menu_book_outlined,
                                color: scheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 12),
                              const Expanded(
                                child: Text(
                                  'The hotel has not published the full menu for this buffet yet.',
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    else ...[
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final opt in const {
                              'all': 'All Dishes',
                              'veg': 'Veg Only',
                              'signature': 'Chef Signature',
                              'spicy': 'Spicy',
                            }.entries)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: FilterChip(
                                  label: Text(opt.value),
                                  selected: _menuFilter == opt.key,
                                  onSelected: (_) =>
                                      setState(() => _menuFilter = opt.key),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      for (final sec in sections)
                        _MenuSectionView(
                          section: sec,
                          filter: _menuFilter,
                          onImageTap: _previewDishImage,
                        ),
                    ],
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

class _MenuSectionView extends StatelessWidget {
  const _MenuSectionView({
    required this.section,
    required this.filter,
    required this.onImageTap,
  });

  final Map<String, dynamic> section;
  final String filter;
  final void Function(String url, String title) onImageTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final rawItems = (section['items'] as List? ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .where((item) => item['isAvailable'] != false)
        .where((item) {
          if (filter == 'veg') return item['isVeg'] != false;
          if (filter == 'signature') return item['isSignature'] == true;
          if (filter == 'spicy') return item['isSpicy'] == true;
          return true;
        })
        .toList();

    if (rawItems.isEmpty) return const SizedBox.shrink();

    final icon = section['icon']?.toString() ?? '🍽️';
    final name = section['sectionName']?.toString() ?? 'Menu';

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(icon, style: const TextStyle(fontSize: 18)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      name,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Text(
                    '${rawItems.length} items',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const Divider(height: 20),
              for (var i = 0; i < rawItems.length; i++) ...[
                _DishRow(
                  item: rawItems[i],
                  dark: dark,
                  onImageTap: onImageTap,
                ),
                if (i < rawItems.length - 1) const Divider(height: 18),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DishRow extends StatelessWidget {
  const _DishRow({
    required this.item,
    required this.dark,
    required this.onImageTap,
  });

  final Map<String, dynamic> item;
  final bool dark;
  final void Function(String url, String title) onImageTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dishName = item['name']?.toString() ?? '';
    final desc = item['description']?.toString() ?? '';
    final isVeg = item['isVeg'] != false;
    final isSpicy = item['isSpicy'] == true;
    final isSignature = item['isSignature'] == true;
    final imageUrl = item['image'] is Map
        ? item['image']['url']?.toString()
        : null;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _VegDot(isVeg: isVeg),
                  if (isSignature) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: PgTheme.warningBg(context),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.auto_awesome,
                            size: 11,
                            color: PgTheme.goldAccent(context),
                          ),
                          const SizedBox(width: 3),
                          Text(
                            'Signature',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: PgTheme.goldAccent(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (isSpicy) ...[
                    const SizedBox(width: 6),
                    Icon(
                      Icons.local_fire_department_rounded,
                      size: 15,
                      color: scheme.error,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 6),
              Text(
                dishName,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (desc.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  desc,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.35,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (imageUrl != null && imageUrl.startsWith('https://')) ...[
          const SizedBox(width: 12),
          GestureDetector(
            onTap: () => onImageTap(imageUrl, dishName),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 80,
                height: 80,
                child: Image.network(
                  imageUrl,
                  cacheWidth: 240,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(
                    color: scheme.surfaceContainerHigh,
                    child: const Icon(Icons.restaurant, size: 24),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _VegDot extends StatelessWidget {
  const _VegDot({required this.isVeg});
  final bool isVeg;

  @override
  Widget build(BuildContext context) {
    final color = isVeg
        ? PgTheme.availableBedFg(context)
        : PgTheme.occupiedBedFg(context);
    return Container(
      width: 16,
      height: 16,
      decoration: BoxDecoration(
        border: Border.all(color: color, width: 1.5),
        borderRadius: BorderRadius.circular(4),
      ),
      alignment: Alignment.center,
      child: Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
    );
  }
}

class _DietaryPill extends StatelessWidget {
  const _DietaryPill({required this.foodType});
  final String foodType;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, label) = switch (foodType) {
      'veg' => (
        PgTheme.availableBedBg(context),
        PgTheme.availableBedFg(context),
        'PURE VEG',
      ),
      'non-veg' => (
        PgTheme.occupiedBedBg(context),
        PgTheme.occupiedBedFg(context),
        'NON-VEG',
      ),
      _ => (
        PgTheme.infoBg(context),
        PgTheme.infoFg(context),
        'VEG & NON-VEG',
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: fg,
        ),
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Row(
      children: [
        Icon(icon, size: 18, color: scheme.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BuffetHeroFallback extends StatelessWidget {
  const _BuffetHeroFallback();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [scheme.primary, scheme.primaryContainer],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: Icon(
          Icons.restaurant_menu_rounded,
          size: 56,
          color: scheme.onPrimary.withValues(alpha: 0.8),
        ),
      ),
    );
  }
}

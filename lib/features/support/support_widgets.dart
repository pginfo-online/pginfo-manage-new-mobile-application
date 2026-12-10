import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../shared/components/common.dart';
import '../listings/listings_models.dart';
import 'support_data.dart';

const supportPath = '/explore/support';
const supportPhone = '9545351234';
const supportEmail = 'support@pginfo.in';
final supportYouTube = Uri.https('www.youtube.com', '/@pginfo-v1p');

class SupportHeaderAction extends StatelessWidget {
  const SupportHeaderAction({super.key, this.foreground = Colors.white});
  final Color foreground;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 132),
    child: TextButton(
      style: TextButton.styleFrom(
        foregroundColor: foreground,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 6),
      ),
      onPressed: () => context.push(supportPath),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.support_agent_rounded, size: 19),
          SizedBox(width: 5),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'Support',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class SupportContactActions extends StatelessWidget {
  const SupportContactActions({
    super.key,
    this.name,
    this.includeEmail = false,
  });
  final String? name;
  final bool includeEmail;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final target = name ?? 'support';
    final whatsapp = Uri.https('wa.me', '/91$supportPhone', {
      'text': name == null
          ? 'Hello, I need help with PgInfo.'
          : 'Hi $name, I need help with PgInfo.',
    });
    return Wrap(
      alignment: WrapAlignment.end,
      spacing: 4,
      runSpacing: 4,
      children: [
        IconButton.filledTonal(
          tooltip: 'Call $target at $supportPhone',
          onPressed: () => openSupportLink(
            context,
            Uri(scheme: 'tel', path: '+91$supportPhone'),
          ),
          icon: const Icon(Icons.call_rounded),
        ),
        IconButton.filledTonal(
          tooltip: 'WhatsApp $target at $supportPhone',
          onPressed: () => openSupportLink(context, whatsapp),
          icon: Stack(
            alignment: Alignment.center,
            children: [
              const Icon(Icons.chat_bubble_rounded, size: 22),
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Icon(
                  Icons.call_rounded,
                  size: 12,
                  color: scheme.secondaryContainer,
                ),
              ),
            ],
          ),
        ),
        if (includeEmail)
          IconButton.filledTonal(
            tooltip: 'Email $supportEmail',
            onPressed: () => openSupportLink(
              context,
              Uri(scheme: 'mailto', path: supportEmail),
            ),
            icon: const Icon(Icons.mail_outline_rounded),
          ),
      ],
    );
  }
}

Future<void> openSupportLink(BuildContext context, Uri uri) async {
  try {
    if (!['https', 'mailto', 'tel'].contains(uri.scheme) ||
        !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      throw StateError('No app found for this link.');
    }
  } catch (_) {
    if (context.mounted) showError(context, 'Could not open this link.');
  }
}

class SupportFeedback extends StatelessWidget {
  const SupportFeedback(
    this.text, {
    super.key,
    this.retry,
    this.action,
    this.actionLabel,
  });
  final String text;
  final VoidCallback? retry;
  final VoidCallback? action;
  final String? actionLabel;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(text, style: Theme.of(context).textTheme.bodyMedium),
          if (retry != null || action != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: retry ?? action,
                child: Text(retry != null ? 'Try again' : actionLabel!),
              ),
            ),
        ],
      ),
    ),
  );
}

class SupportLoading extends StatelessWidget {
  const SupportLoading({super.key, this.count = 3, this.height = 70});
  final int count;
  final double height;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Loading support',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: List.generate(
        count,
        (index) => Padding(
          padding: EdgeInsets.only(bottom: index == count - 1 ? 0 : 10),
          child: PgShimmerBox(height: height, radius: 14),
        ),
      ),
    ),
  );
}

class SupportPager extends StatelessWidget {
  const SupportPager({
    super.key,
    required this.page,
    required this.hasMore,
    required this.changePage,
  });
  final int page;
  final bool hasMore;
  final ValueChanged<int> changePage;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    spacing: 8,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      IconButton(
        tooltip: 'Previous page',
        onPressed: page > 1 ? () => changePage(page - 1) : null,
        icon: const Icon(Icons.chevron_left_rounded),
      ),
      Text('Page $page'),
      IconButton(
        tooltip: 'Next page',
        onPressed: hasMore ? () => changePage(page + 1) : null,
        icon: const Icon(Icons.chevron_right_rounded),
      ),
    ],
  );
}

class SupportFaq extends StatelessWidget {
  const SupportFaq({super.key, required this.resource});
  final SupportResource resource;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    clipBehavior: Clip.antiAlias,
    child: ExpansionTile(
      key: PageStorageKey(resource.id),
      shape: const Border(),
      collapsedShape: const Border(),
      tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      title: Text(
        resource.title,
        style: Theme.of(context).textTheme.titleSmall,
      ),
      children: [Text(resource.body ?? '')],
    ),
  );
}

class SupportVideo extends StatelessWidget {
  const SupportVideo({super.key, required this.resource, this.compact = false});
  final SupportResource resource;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final image = resource.thumbnailUrl;
    final link = resource.videoUrl;
    return Semantics(
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: link == null ? null : () => openSupportLink(context, link),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 16 / 10,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(color: scheme.secondaryContainer),
                    if (image != null)
                      Image.network(
                        image,
                        fit: BoxFit.cover,
                        excludeFromSemantics: true,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      ),
                    if (image != null)
                      ColoredBox(color: scheme.scrim.withValues(alpha: 0.2)),
                    Center(
                      child: CircleAvatar(
                        radius: 20,
                        backgroundColor: scheme.primaryContainer,
                        foregroundColor: scheme.onPrimaryContainer,
                        child: const Icon(Icons.play_arrow_rounded),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              resource.title,
              maxLines: compact ? 2 : null,
              overflow: compact ? TextOverflow.ellipsis : null,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            if (!compact)
              if (resource.body case final description?)
                Text(
                  description,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:qr/qr.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/di/providers.dart';
import '../../../shared/components/common.dart';
import '../../../shared/models/models.dart';
import 'tenant_actions.dart';

Uri tenantJoinUrl(String propertyId, [String? roomId]) => Uri.https(
  'www.pginfo.in',
  '/join',
  {'propertyId': propertyId, 'roomId': ?roomId},
);

class TenantQrScreen extends ConsumerStatefulWidget {
  const TenantQrScreen({super.key, this.propertyId});
  final String? propertyId;
  @override
  ConsumerState<TenantQrScreen> createState() => _TenantQrState();
}

class _TenantQrState extends ConsumerState<TenantQrScreen> {
  late String? id = widget.propertyId;
  Room? room;

  bool generated = false, busy = false;
  Future<void> run(Future<void> Function() task) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await task();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Add Tenant via QR')),
    body: SafeArea(
      child: PgAsync(
        value: ref.watch(propertiesProvider),
        retry: () => ref.invalidate(propertiesProvider),
        data: (items) {
          final property = items.where((p) => p.id == id).firstOrNull;
          if (items.isEmpty) {
            return const Center(
              child: Text('Add a property before creating a QR code.'),
            );
          }
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                'Invite a tenant',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              const Text(
                'Tenants scan this code and submit their details. Review the request in People → Leads before assigning a bed.',
              ),
              const SizedBox(height: 20),
              DropdownButtonFormField<String>(
                key: ValueKey(property?.id),
                initialValue: property?.id,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Property'),
                items: [
                  for (final item in items)
                    DropdownMenuItem(
                      value: item.id,
                      child: Text(item.name, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: busy
                    ? null
                    : (v) => setState(() {
                        id = v;
                        room = null;
                        generated = false;
                      }),
              ),
              if (property != null) ...[
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.bed_outlined),
                  title: Text(
                    room == null ? 'Any room' : 'Room ${room!.roomNumber}',
                  ),
                  subtitle: const Text('Room selection is optional'),
                  trailing: const Icon(Icons.expand_more),
                  onTap: busy
                      ? null
                      : () async {
                          final result =
                              await showModalBottomSheet<({Room? room})>(
                                context: context,
                                useSafeArea: true,
                                isScrollControlled: true,
                                builder: (_) => _RoomPicker(property.id),
                              );
                          if (result != null && mounted) {
                            setState(() {
                              room = result.room;
                              generated = false;
                            });
                          }
                        },
                ),
                if (!generated)
                  FilledButton.icon(
                    onPressed: () => setState(() => generated = true),
                    icon: const Icon(Icons.qr_code),
                    label: const Text('Generate QR'),
                  )
                else
                  _poster(property),
              ],
            ],
          );
        },
      ),
    ),
  );
  Widget _poster(Property property) {
    final url = tenantJoinUrl(property.id, room?.id).toString();
    final title = [
      property.name,
      if (room != null) 'Room ${room!.roomNumber}',
    ].join(' · ');
    final message = 'Submit your joining details for $title on PgInfo: $url';
    Rect? origin() {
      final box = context.findRenderObject() as RenderBox?;
      return box == null ? null : box.localToGlobal(Offset.zero) & box.size;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PgCard(
          child: Column(
            children: [
              Text(
                title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 280),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Semantics(
                    label: 'Tenant joining QR for $title',
                    image: true,
                    child: CustomPaint(painter: _Code(url)),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Text('Scan to join · pginfo.in'),
            ],
          ),
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: busy
              ? null
              : () => run(() async {
                  await SharePlus.instance.share(
                    ShareParams(text: message, sharePositionOrigin: origin()),
                  );
                }),
          icon: const Icon(Icons.share_outlined),
          label: const Text('Share joining link'),
        ),
        Wrap(
          alignment: WrapAlignment.spaceEvenly,
          children: [
            TextButton.icon(
              onPressed: busy
                  ? null
                  : () => run(() async {
                      await Clipboard.setData(ClipboardData(text: url));
                      if (mounted) showSuccess(context, 'Joining link copied');
                    }),
              icon: const Icon(Icons.copy),
              label: const Text('Copy'),
            ),
            TextButton.icon(
              onPressed: busy
                  ? null
                  : () => run(() async {
                      if (!await launchUrl(
                        Uri.https('wa.me', '/', {'text': message}),
                        mode: LaunchMode.externalApplication,
                      )) {
                        throw Exception('Could not open WhatsApp');
                      }
                    }),
              icon: const Icon(Icons.chat_outlined),
              label: const Text('WhatsApp'),
            ),
          ],
        ),
        OutlinedButton.icon(
          onPressed: busy
              ? null
              : () => run(() async {
                  final pdf = pw.Document();
                  pdf.addPage(
                    pw.Page(
                      pageFormat: PdfPageFormat.a4,
                      build: (_) => pw.Center(
                        child: pw.Column(
                          mainAxisSize: pw.MainAxisSize.min,
                          children: [
                            pw.Text(
                              'PgInfo',
                              style: pw.TextStyle(
                                fontSize: 26,
                                color: PdfColors.purple800,
                              ),
                            ),
                            pw.SizedBox(height: 22),
                            pw.Text(
                              title,
                              textAlign: pw.TextAlign.center,
                              style: pw.TextStyle(
                                fontSize: 26,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                            pw.SizedBox(height: 38),
                            pw.BarcodeWidget(
                              data: url,
                              barcode: pw.Barcode.qrCode(),
                              width: 300,
                              height: 300,
                              drawText: false,
                            ),
                            pw.SizedBox(height: 38),
                            pw.Text(
                              'Scan to submit your joining details',
                              style: const pw.TextStyle(fontSize: 20),
                            ),
                            pw.Text('www.pginfo.in'),
                          ],
                        ),
                      ),
                    ),
                  );
                  final bytes = await pdf.save();
                  await Printing.layoutPdf(
                    name: 'PgInfo-join.pdf',
                    onLayout: (_) => bytes,
                  );
                }),
          icon: const Icon(Icons.print_outlined),
          label: const Text('Print or save QR poster as PDF'),
        ),
        if (busy) const LinearProgressIndicator(),
      ],
    );
  }
}

class _RoomPicker extends ConsumerStatefulWidget {
  const _RoomPicker(this.id);
  final String id;
  @override
  ConsumerState<_RoomPicker> createState() => _RoomPickerState();
}

class _RoomPickerState extends ConsumerState<_RoomPicker> {
  int page = 1;
  @override
  Widget build(BuildContext context) {
    final provider = allocationRoomsProvider((widget.id, '', page));
    return FractionallySizedBox(
      heightFactor: .78,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ListTile(
            title: const Text('Any room'),
            onTap: () => Navigator.pop(context, (room: null as Room?)),
          ),
          PgAsync(
            value: ref.watch(provider),
            retry: () => ref.invalidate(provider),
            data: (rooms) => Column(
              children: [
                AllocationPages(
                  page: page,
                  count: rooms.length,
                  onPage: (n) => setState(() => page = n),
                ),
                if (!rooms.any((r) => r.acceptsRent))
                  const Text('No eligible rooms on this page'),
                for (final item in rooms.where((r) => r.acceptsRent))
                  ListTile(
                    title: Text('Room ${item.roomNumber}'),
                    onTap: () => Navigator.pop(context, (room: item)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Code extends CustomPainter {
  _Code(this.url)
    : image = QrImage(
        QrCode.fromData(data: url, errorCorrectLevel: QrErrorCorrectLevel.M),
      );
  final String url;
  final QrImage image;
  @override
  void paint(Canvas canvas, Size size) {
    final n = image.moduleCount;
    final step = size.shortestSide / (n + 8);
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    final ink = Paint()
      ..color = Colors.black
      ..isAntiAlias = false;
    for (int y = 0; y < n; y++) {
      for (int x = 0; x < n; x++) {
        if (image.isDark(y, x)) {
          canvas.drawRect(
            Rect.fromLTWH((x + 4) * step, (y + 4) * step, step, step),
            ink,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_Code old) => url != old.url;
}

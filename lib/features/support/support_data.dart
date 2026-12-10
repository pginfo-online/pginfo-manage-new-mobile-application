import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../app/di/providers.dart';
import '../../core/network/api_client.dart';

typedef SupportJson = Map<String, dynamic>;

enum SupportResourceKind {
  faq('FAQ'),
  tutorial('TUTORIAL');

  const SupportResourceKind(this.value);
  final String value;
}

const supportStatuses = {
  'OPEN': 'Open',
  'IN_PROGRESS': 'In progress',
  'WAITING_FOR_CUSTOMER': 'Waiting for your response',
  'RESOLVED': 'Resolved',
  'CLOSED': 'Closed',
};

const supportPriorities = {
  'LOW': 'Low',
  'NORMAL': 'Normal',
  'HIGH': 'High',
  'URGENT': 'Urgent',
};

class SupportResource {
  SupportResource.fromJson(SupportJson json)
    : id = json['id'] as String,
      title = json['title'] as String,
      body = json['body'] as String?,
      videoUrl = Uri.tryParse(json['videoUrl'] as String? ?? ''),
      thumbnailUrl = json['thumbnailUrl'] as String?;

  final String id;
  final String title;
  final String? body;
  final Uri? videoUrl;
  final String? thumbnailUrl;
}

class SupportTicket {
  SupportTicket.fromJson(SupportJson json)
    : id = json['id'] as String,
      number = json['number'] as int,
      description = json['description'] as String,
      status = json['status'] as String,
      priority = json['priority'] as String,
      resolution = json['resolution'] as String?,
      updatedAt = DateTime.parse(json['updatedAt'] as String).toLocal(),
      attachments = _items(json['attachments']),
      events = _items(json['events']);

  final String id;
  final int number;
  final String description;
  final String status;
  final String priority;
  final String? resolution;
  final DateTime updatedAt;
  final List<SupportJson> attachments;
  final List<SupportJson> events;

  String get reference => 'PG-$number';
}

class SupportPage<T> {
  SupportPage.fromJson(dynamic value, T Function(SupportJson) convert)
    : items = _items((value as SupportJson)['data']).map(convert).toList(),
      hasMore = (value['meta'] as SupportJson)['hasMore'] as bool;

  final List<T> items;
  final bool hasMore;
}

List<SupportJson> _items(dynamic value) =>
    value is List ? value.cast<SupportJson>() : const [];

typedef ResourceRequest = ({
  SupportResourceKind kind,
  int page,
  int limit,
  String? search,
});
typedef TicketRequest = ({
  String? group,
  String search,
  String? status,
  String? priority,
  int page,
});

final supportApiProvider = Provider<SupportApi>(
  (ref) => SupportApi(ref.watch(apiClientProvider)),
);

final supportResourcesProvider = FutureProvider.autoDispose
    .family<SupportPage<SupportResource>, ResourceRequest>((ref, query) {
      final cancel = CancelToken();
      ref.onDispose(cancel.cancel);
      return ref.watch(supportApiProvider).resources(query, cancel);
    });

final supportTicketsProvider = FutureProvider.autoDispose
    .family<SupportPage<SupportTicket>, TicketRequest>((ref, query) {
      ref.watch(sessionProvider.select((value) => value.value?.scope));
      final cancel = CancelToken();
      ref.onDispose(cancel.cancel);
      return ref.watch(supportApiProvider).tickets(query, cancel);
    });

final supportTicketProvider = FutureProvider.autoDispose
    .family<SupportTicket, String>((ref, id) {
      ref.watch(sessionProvider.select((value) => value.value?.scope));
      final cancel = CancelToken();
      ref.onDispose(cancel.cancel);
      return ref.watch(supportApiProvider).ticket(id, cancel);
    });

final supportNotificationsProvider = FutureProvider.autoDispose
    .family<SupportPage<SupportJson>, int>((ref, page) {
      ref.watch(sessionProvider.select((value) => value.value?.scope));
      final cancel = CancelToken();
      ref.onDispose(cancel.cancel);
      return ref.watch(supportApiProvider).notifications(page, cancel);
    });

class SupportApi {
  const SupportApi(this._client);
  final ApiClient _client;

  Future<SupportPage<SupportResource>> resources(
    ResourceRequest request,
    CancelToken cancel,
  ) async => SupportPage.fromJson(
    await _client.get(
      '/support/resources',
      cancelToken: cancel,
      query: {
        'kind': request.kind.value,
        'page': request.page,
        'limit': request.limit,
        if (request.search case final search? when search.isNotEmpty)
          'search': search,
      },
    ),
    SupportResource.fromJson,
  );

  Future<SupportPage<SupportTicket>> tickets(
    TicketRequest request,
    CancelToken cancel,
  ) async => SupportPage.fromJson(
    await _client.get(
      '/support/tickets',
      cancelToken: cancel,
      query: {
        'group': ?request.group,
        if (request.search.isNotEmpty) 'search': request.search,
        'status': ?request.status,
        'priority': ?request.priority,
        'page': request.page,
      },
    ),
    SupportTicket.fromJson,
  );

  Future<SupportTicket> ticket(String id, CancelToken cancel) async =>
      SupportTicket.fromJson(
        await _client.get('/support/tickets/$id', cancelToken: cancel)
            as SupportJson,
      );

  Future<SupportTicket> report({
    required String requestKey,
    required String description,
    required bool urgent,
    required List<XFile> files,
  }) async {
    final fields = {
      'requestKey': requestKey,
      'description': description,
      'urgent': urgent,
    };
    if (files.isEmpty) {
      return SupportTicket.fromJson(
        await _client.post('/support/tickets', fields) as SupportJson,
      );
    }
    final form = FormData.fromMap(fields);
    for (final file in files) {
      final data = await file.readAsBytes();
      final mime = _imageMime(data);
      form.files.add(
        MapEntry(
          'images',
          MultipartFile.fromBytes(
            data,
            filename: file.name,
            contentType: DioMediaType.parse(mime),
          ),
        ),
      );
    }
    return SupportTicket.fromJson(
      await _client.postMultipart('/support/tickets', form) as SupportJson,
    );
  }

  Future<void> book({
    required String requestKey,
    required String name,
    required String contact,
    required int capacity,
    required DateTime instant,
  }) async {
    await _client.post('/support/demos', {
      'requestKey': requestKey,
      'fullName': name,
      'contact': contact,
      'capacity': capacity,
      'scheduledAt': instant.toUtc().toIso8601String(),
    });
  }

  Future<Uri> attachment(String ticketId, String attachmentId) async {
    final json = await _client.get(
      '/support/tickets/$ticketId/attachments/$attachmentId',
    ) as SupportJson;
    return Uri.parse(json['url'] as String);
  }

  Future<SupportPage<SupportJson>> notifications(
    int page,
    CancelToken cancel,
  ) async => SupportPage.fromJson(
    await _client.get(
      '/support/notifications',
      cancelToken: cancel,
      query: {'page': page},
    ),
    (json) => json,
  );

  Future<void> markRead(String id) async {
    await _client.patch('/support/notifications/$id/read', {});
  }
}

const supportImageBytes = 5 * 1024 * 1024;

String _imageMime(List<int> bytes) {
  if (bytes.length > supportImageBytes) {
    throw const ApiFailure('Each image must be 5 MB or smaller.', null);
  }
  bool begins(List<int> marker, [int offset = 0]) {
    if (bytes.length < offset + marker.length) return false;
    for (var i = 0; i < marker.length; i++) {
      if (bytes[offset + i] != marker[i]) return false;
    }
    return true;
  }

  if (begins([255, 216, 255])) return 'image/jpeg';
  if (begins([137, 80, 78, 71, 13, 10, 26, 10])) return 'image/png';
  if (begins([82, 73, 70, 70]) && begins([87, 69, 66, 80], 8)) {
    return 'image/webp';
  }
  throw const ApiFailure('Choose JPEG, PNG or WebP images.', null);
}

const _istOffset = Duration(hours: 5, minutes: 30);

DateTime supportIstNow() => DateTime.now().toUtc().add(_istOffset);

DateTime supportDemoInstant(
  int year,
  int month,
  int day,
  int hour,
  int minute,
) => DateTime.utc(year, month, day, hour, minute).subtract(_istOffset);

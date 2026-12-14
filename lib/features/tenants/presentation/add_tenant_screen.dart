import 'dart:async';

import '../../money/money_data.dart';
import 'tenant_skeleton.dart';
import 'tenant_qr.dart';
import 'tenant_actions.dart' show AllocationPages, allocationRoomsProvider;

import 'package:uuid/uuid.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../../app/di/providers.dart';
import '../../../core/design_system/theme.dart';
import '../../../shared/components/common.dart';
import '../../../shared/models/models.dart';

class AddTenantScreen extends ConsumerStatefulWidget {
  const AddTenantScreen({
    super.key,
    this.initialRoomId,
    this.initialBedId,
    this.lead,
  });
  final Map<String, dynamic>? lead;
  final String? initialRoomId, initialBedId;
  @override
  ConsumerState<AddTenantScreen> createState() => _AddTenantState();
}

class _OpeningEntry {
  _OpeningEntry({
    required this.amount,
    required this.dueDate,
    this.collectedAmount = 0,
    this.dueEndDate,
    this.description = '',
    this.type = 'OTHER',
    this.collectionMode = 'OTHER',
    this.attachments = const [],
  });
  final int amount, collectedAmount;
  final DateTime dueDate;
  final DateTime? dueEndDate;
  final String description;
  final String type, collectionMode;
  final List<XFile> attachments;
}

class _AddTenantState extends ConsumerState<AddTenantScreen>
    with SingleTickerProviderStateMixin {
  late final tabs = TabController(length: 3, vsync: this);
  final forms = List.generate(3, (_) => GlobalKey<FormState>());
  final checked = List.filled(3, false);
  String? saveError;
  String? suggestedRent;
  static const frequencies = {
    '1': 'Monthly',
    '3': 'Quarterly',
    '6': 'Half-yearly',
    '10': 'Every 10 months',
    '11': 'Every 11 months',
    '12': 'Yearly',
  };
  String frequency = '1';
  bool includeOpeningRent = true;

  void showSection(int index) => tabs.animateTo(
    index,
    duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : null,
  );

  void _onTabChanged() {
    if (tabs.previousIndex != tabs.index && tabs.indexIsChanging) {
      FocusScope.of(context).unfocus();
    }
    setState(() {});
  }

  bool _validate(int index) {
    checked[index] = true;
    final invalid = forms[index].currentState!.validateGranularly();
    if (invalid.isEmpty) return true;
    showSection(index);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final field = invalid.first;
      if (mounted && field.mounted && tabs.index == index) {
        Scrollable.ensureVisible(field.context, alignment: .15);
      }
    });
    setState(() {});
    return false;
  }

  String? _optionalPhone(String? value) {
    final number = value?.trim() ?? '';
    return number.isEmpty ? null : mobileValidator(number);
  }

  final first = TextEditingController(),
      last = TextEditingController(),
      phone = TextEditingController(),
      alternate = TextEditingController(),
      parentName = TextEditingController(),
      parentPhone = TextEditingController();
  final onboardingKey = const Uuid().v4();
  final rent = TextEditingController(),
      deposit = TextEditingController(text: '0'),
      dueDay = TextEditingController(text: '1');
  final lockMonths = TextEditingController(text: '0'),
      noticeDays = TextEditingController(text: '0'),
      agreementMonths = TextEditingController(text: '12'),
      remarks = TextEditingController();
  final entries = <_OpeningEntry>[];
  String? roomId, bedId, propertyId, allocationLabel;
  String stayType = 'LONG_TERM', tenantType = 'OTHER';
  bool whatsapp = true, busy = false;
  DateTime moveIn = DateUtils.dateOnly(DateTime.now());
  DateTime? moveOut;
  @override
  void initState() {
    super.initState();
    tabs.addListener(_onTabChanged);
    propertyId = ref.read(selectedPropertyProvider);
    if (widget.lead case final lead?) {
      final parts = (lead['name'] as String).trim().split(RegExp(r'\s+'));
      first.text = parts.first;
      last.text = parts.skip(1).join(' ');
      phone.text = lead['mobile'] as String;
      propertyId = lead['propertyId'] as String;
    }
    roomId = widget.initialRoomId;
    bedId = widget.initialBedId;
    if (roomId != null) unawaited(loadInitialRoom(roomId!));
  }

  bool resolvingRoom = false;
  Future<void> loadInitialRoom(String id) async {
    resolvingRoom = true;
    try {
      final room = await ref.read(roomProvider(id).future);
      if (!mounted || roomId != id) return;
      final bed = room.beds.where((item) => item.id == bedId).firstOrNull;
      setState(() {
        propertyId = room.property?.id ?? propertyId;
        if (!room.canAssignTenant ||
            (bedId != null && (bed == null || !room.canAssignBed(bed)))) {
          _setAllocation(null, null);
        } else {
          _setAllocation(room, bed);
        }
      });
      if (roomId == null) {
        showError(
          context,
          'This allocation is unavailable. Select another room.',
        );
      }
    } catch (error) {
      if (!mounted || roomId != id) return;
      setState(() => _setAllocation(null, null));
      showError(context, error);
    } finally {
      if (mounted) setState(() => resolvingRoom = false);
    }
  }

  @override
  void dispose() {
    tabs.removeListener(_onTabChanged);
    tabs.dispose();
    for (final c in [
      first,
      last,
      phone,
      alternate,
      parentName,
      parentPhone,
      rent,
      deposit,
      dueDay,
      lockMonths,
      noticeDays,
      agreementMonths,
      remarks,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String date(DateTime? value) =>
      value == null ? 'Select date' : DateFormat.yMMMd().format(value);
  String iso(DateTime value) => value.toIso8601String().substring(0, 10);

  Future<DateTime?> pickDate(
    DateTime? initial, {
    BuildContext? dialogContext,
    DateTime? firstDate,
    DateTime? last,
  }) {
    final earliest = firstDate ?? DateTime(2020);
    final latest = last ?? DateTime(2100);
    final value = DateUtils.dateOnly(initial ?? DateTime.now());
    return showDatePicker(
      context: dialogContext ?? context,
      initialDate: value.isBefore(earliest)
          ? earliest
          : value.isAfter(latest)
          ? latest
          : value,
      firstDate: earliest,
      lastDate: latest,
    );
  }

  void _setAllocation(Room? room, Bed? bed) {
    final nextRent = room == null
        ? null
        : (room.rentAmount / 100).toStringAsFixed(2);
    if (rent.text.isEmpty || rent.text == suggestedRent) {
      rent.text = nextRent ?? '';
    }
    suggestedRent = nextRent;
    roomId = room?.id;
    bedId = bed?.id;
    allocationLabel = room == null
        ? null
        : 'Room ${room.roomNumber}${bed == null ? '' : ' · Bed ${bed.bedNumber}'}';
  }

  Future<void> selectRoom() async {
    final property = propertyId;
    if (property == null) {
      showError(context, 'Select a property first');
      return;
    }
    var search = '';
    var page = 1;
    Timer? debounce;
    FocusScope.of(context).unfocus();
    final allocation = await showModalBottomSheet<(Room, Bed?)>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
          ),
          child: SafeArea(
            child: FractionallySizedBox(
              heightFactor: .75,
              child: Column(
                children: [
                  const ListTile(title: Text('Select a room and bed')),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: SearchField(
                      hint: 'Search by room number',
                      onChanged: (value) {
                        debounce?.cancel();
                        debounce = Timer(const Duration(milliseconds: 300), () {
                          if (sheetContext.mounted) {
                            setSheet(() {
                              search = value.trim();
                              page = 1;
                            });
                          }
                        });
                      },
                    ),
                  ),
                  Expanded(
                    child: Consumer(
                      builder: (context, sheetRef, _) => PgAsync(
                        value: sheetRef.watch(
                          allocationRoomsProvider((property, search, page)),
                        ),
                        placeholder: const TenantSkeleton(
                          TenantPlaceholder.fields,
                        ),
                        retry: () => sheetRef.invalidate(
                          allocationRoomsProvider((property, search, page)),
                        ),
                        data: (rooms) {
                          return ListView(
                            keyboardDismissBehavior:
                                ScrollViewKeyboardDismissBehavior.onDrag,
                            children: [
                              AllocationPages(
                                page: page,
                                count: rooms.length,
                                onPage: (value) => setSheet(() => page = value),
                              ),
                              if (rooms.isEmpty)
                                const Center(
                                  child: Text('No rooms match your search.'),
                                ),
                              for (final room in rooms)
                                ExpansionTile(
                                  title: Text('Room ${room.roomNumber}'),
                                  subtitle: Text(
                                    '${room.beds.where(room.canAssignBed).length} available beds',
                                  ),
                                  children: [
                                    for (final bed in room.beds)
                                      _bedTile(sheetContext, room, bed),
                                    if (room.beds.isEmpty && room.acceptsRent)
                                      ListTile(
                                        title: const Text(
                                          'Select room without a bed',
                                        ),
                                        onTap: () => Navigator.pop(
                                          sheetContext,
                                          (room, null),
                                        ),
                                      ),
                                  ],
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    debounce?.cancel();
    if (allocation != null && mounted && propertyId == property) {
      setState(() => _setAllocation(allocation.$1, allocation.$2));
    }
  }

  Widget _bedTile(BuildContext sheetContext, Room room, Bed bed) {
    final vacant = room.canAssignBed(bed);
    final occupied = bed.status == 'OCCUPIED';
    return ListTile(
      enabled: vacant,
      leading: Icon(
        Icons.bed_outlined,
        color: vacant
            ? PgTheme.availableBedFg(context)
            : occupied
            ? PgTheme.occupiedBedFg(context)
            : Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      title: Text('Bed ${bed.bedNumber}'),
      subtitle: Text(
        vacant
            ? 'Vacant'
            : bed.status == 'AVAILABLE'
            ? 'Unavailable'
            : bed.status.toLowerCase().replaceAll('_', ' '),
      ),
      onTap: vacant ? () => Navigator.pop(sheetContext, (room, bed)) : null,
    );
  }

  Future<void> editOpening({
    _OpeningEntry? existing,
    bool collection = false,
  }) async {
    final amount = TextEditingController(
      text: existing == null
          ? ''
          : ((collection ? existing.collectedAmount : existing.amount) / 100)
                .toStringAsFixed(2),
    );
    final description = TextEditingController(
      text: existing?.description ?? '',
    );
    var type = existing?.type ?? 'OTHER';
    var mode = existing?.collectionMode ?? 'OTHER';
    var due = existing?.dueDate ?? DateUtils.dateOnly(DateTime.now());
    DateTime? end = existing?.dueEndDate;
    var attachments = <XFile>[...?existing?.attachments];
    Future<void>? sheetClosed;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        sheetClosed = ModalRoute.of(sheetContext)?.completed;
        return StatefulBuilder(
          builder: (sheetContext, setSheet) => Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              8,
              20,
              MediaQuery.viewInsetsOf(sheetContext).bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    existing == null
                        ? (collection ? 'Add collection' : 'Add due')
                        : (collection ? 'Edit collection' : 'Edit due'),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  if (collection)
                    _dropdown('Collection mode', mode, const {
                      'CASH': 'Cash',
                      'UPI': 'UPI',
                      'BANK_TRANSFER': 'Bank transfer',
                      'CHEQUE': 'Cheque',
                      'OTHER': 'Other',
                    }, (value) => setSheet(() => mode = value))
                  else
                    _dropdown('Due type', type, const {
                      'RENT': 'Rent',
                      'ELECTRICITY': 'Electricity',
                      'WATER': 'Water',
                      'MAINTENANCE': 'Maintenance',
                      'LATE_FEE': 'Late fee',
                      'OTHER': 'Other',
                    }, (value) => setSheet(() => type = value)),
                  PgField(
                    collection ? 'Collection Amount (₹)' : 'Due Amount (₹)',
                    controller: amount,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                  ListTile(
                    title: Text(collection ? 'Collection Date' : 'Due Date'),
                    subtitle: Text(date(due)),
                    onTap: () async {
                      final next = await pickDate(
                        due,
                        dialogContext: sheetContext,
                        last: end,
                      );
                      if (next != null && sheetContext.mounted) {
                        setSheet(() => due = next);
                      }
                    },
                  ),
                  if (!collection)
                    ListTile(
                      title: const Text('Due End Date'),
                      subtitle: Text(date(end)),
                      onTap: () async {
                        final next = await pickDate(
                          end,
                          dialogContext: sheetContext,
                          firstDate: due,
                        );
                        if (next != null && sheetContext.mounted) {
                          setSheet(() => end = next);
                        }
                      },
                    ),
                  if (!collection)
                    OutlinedButton.icon(
                      onPressed: () async {
                        final files = await ImagePicker().pickMultiImage(
                          imageQuality: 85,
                          maxWidth: 2400,
                        );
                        if (files.isNotEmpty && sheetContext.mounted) {
                          setSheet(() => attachments = files.take(5).toList());
                        }
                      },
                      icon: const Icon(Icons.attach_file),
                      label: Text(
                        attachments.isEmpty
                            ? 'Upload Attachments'
                            : '${attachments.length} attachment(s) selected',
                      ),
                    ),
                  PgField('Description', controller: description, maxLines: 2),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () {
                        final value = tryParseRupees(amount.text);
                        if (value == null || value <= 0) {
                          showError(sheetContext, 'Enter a positive amount');
                          return;
                        }
                        if (!collection && end != null && end!.isBefore(due)) {
                          showError(
                            sheetContext,
                            'Due end date must be on or after the due date',
                          );
                          return;
                        }
                        final next = _OpeningEntry(
                          type: type,
                          collectionMode: mode,
                          amount: collection ? 0 : value,
                          collectedAmount: collection ? value : 0,
                          dueDate: due,
                          dueEndDate: end,
                          attachments: attachments,
                          description: description.text.trim(),
                        );
                        setState(() {
                          if (existing != null) {
                            entries[entries.indexOf(existing)] = next;
                          } else {
                            entries.add(next);
                          }
                        });
                        Navigator.pop(sheetContext);
                      },
                      child: const Text('Save'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    await sheetClosed;
    amount.dispose();
    description.dispose();
  }

  Future<void> save() async {
    if (busy || resolvingRoom) return;
    for (var index = 0; index < forms.length; index++) {
      if (!_validate(index)) return;
    }
    FocusScope.of(context).unfocus();
    if (widget.lead != null && phone.text.trim() != widget.lead!['mobile']) {
      showError(
        context,
        'Use the mobile number on the lead. Edit the lead first if it has changed.',
      );
      return;
    }
    final property = propertyId!;
    final day = int.parse(dueDay.text.trim());
    final lock = int.parse(lockMonths.text.trim());
    final notice = int.parse(noticeDays.text.trim());
    final agreement = int.parse(agreementMonths.text.trim());
    setState(() {
      busy = true;
      saveError = null;
    });
    try {
      final repository = ref.read(operationsViewModelProvider);
      final balances = await Future.wait(
        entries.map(
          (e) async => {
            'type': e.type,
            'amount': e.amount,
            'collectedAmount': e.collectedAmount,
            if (e.collectedAmount > 0) 'collectionDate': iso(e.dueDate),
            'dueDate': iso(e.dueDate),
            if (e.dueEndDate != null) 'dueEndDate': iso(e.dueEndDate!),
            'description': e.description,
            'collectionMode': e.collectionMode,
            'attachmentUrls': await Future.wait(
              e.attachments.map(
                (file) => repository.upload(
                  filePath: file.path,
                  filename: file.name,
                  purpose: 'tenant-document',
                ),
              ),
            ),
          },
        ),
      );
      DateTime? lockEnd;
      if (lock > 0) {
        final lastDay = DateTime(moveIn.year, moveIn.month + lock + 1, 0).day;
        lockEnd = DateTime(
          moveIn.year,
          moveIn.month + lock,
          moveIn.day.clamp(1, lastDay),
        );
      }
      await repository.createResident({
        'propertyId': property,
        'onboardingKey': onboardingKey,
        if (widget.lead case final lead?) ...{
          'leadId': lead['id'],
          'email': ?lead['email'],
        },
        if (parentName.text.trim().isNotEmpty)
          'parentName': parentName.text.trim(),
        if (parentPhone.text.trim().isNotEmpty)
          'parentPhone': parentPhone.text.trim(),
        'firstName': first.text.trim(),
        'lastName': last.text.trim(),
        'mobile': phone.text.trim(),
        if (alternate.text.trim().isNotEmpty)
          'alternatePhone': alternate.text.trim(),
        'sendWhatsappReminder': whatsapp,
        if (roomId != null) 'roomId': roomId,
        if (bedId != null) 'bedId': bedId,
        'stayType': stayType,
        'tenantType': tenantType,
        'profession': tenantType == 'STUDENT'
            ? 'STUDENT'
            : tenantType == 'PROFESSIONAL'
            ? 'WORKING_PROFESSIONAL'
            : 'OTHER',
        'joiningDate': iso(moveIn),
        'moveInDate': iso(moveIn),
        if (moveOut != null) 'expectedVacatingDate': iso(moveOut!),
        if (lockEnd != null) 'lockInEndDate': iso(lockEnd),
        'noticePeriodDays': notice,
        'agreementPeriodMonths': agreement,
        'monthlyRent': parseRupees(rent.text),
        'rentalFrequencyMonths': int.parse(frequency),
        'initialRent': includeOpeningRent ? 'CREATE' : 'SKIP',
        'securityDeposit': parseRupees(deposit.text),
        'rentDueDay': day,
        'notes': remarks.text.trim(),
        'openingBalances': balances,
      });
      if (!mounted) return;
      ref.invalidate(roomProvider);
      ref.invalidate(residentsProvider);
      ref.invalidate(roomsProvider);
      refreshMoney(ref);
      if (widget.lead != null) {
        ref.invalidate(leadStatsProvider);
        ref.invalidate(pagedListProvider);
      }
      showSuccess(
        context,
        widget.lead == null ? 'Tenant added' : 'Lead converted to tenant',
      );
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/people');
      }
    } catch (error) {
      if (mounted) {
        setState(() => saveError = error.toString());
        showError(context, error);
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final properties = ref.watch(propertiesProvider);
    final colors = Theme.of(context).colorScheme;
    final index = tabs.index;
    final sections = [
      _tenantDetails(properties),
      _stayDetails(),
      _paymentDetails(),
    ];

    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: PgTheme.subtleHeaderBg(context),
          foregroundColor: colors.onSurface,
          title: const Text('Add Tenant'),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(64),
            child: ColoredBox(
              color: colors.surface,
              child: IgnorePointer(
                ignoring: busy,
                child: TabBar(
                  controller: tabs,
                  labelColor: colors.primary,
                  unselectedLabelColor: colors.onSurfaceVariant,
                  indicatorSize: TabBarIndicatorSize.tab,
                  indicatorWeight: 3,
                  tabs: const [
                    Tab(
                      height: 64,
                      child: Text(
                        'Tenant\nDetails',
                        textAlign: TextAlign.center,
                      ),
                    ),
                    Tab(
                      height: 64,
                      child: Text('Stay\nDetails', textAlign: TextAlign.center),
                    ),
                    Tab(
                      height: 64,
                      child: Text(
                        'Payment\nDetails',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        body: AbsorbPointer(
          absorbing: busy,
          child: IndexedStack(
            sizing: StackFit.expand,
            index: index,
            children: [
              for (var i = 0; i < sections.length; i++)
                ExcludeFocus(
                  excluding: i != index || busy,
                  child: TickerMode(
                    enabled: i == index,
                    child: SingleChildScrollView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 640),
                          child: Form(
                            key: forms[i],
                            autovalidateMode: checked[i]
                                ? AutovalidateMode.always
                                : AutovalidateMode.disabled,
                            child: sections[i],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surface,
            border: Border(top: BorderSide(color: colors.outlineVariant)),
          ),
          child: SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Align(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 52),
                      shape: const StadiumBorder(),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                    ),
                    iconAlignment: IconAlignment.end,
                    onPressed: busy || resolvingRoom
                        ? null
                        : () {
                            if (index == 2) {
                              save();
                            } else if (_validate(index)) {
                              showSection(index + 1);
                            }
                          },
                    icon: busy
                        ? const SizedBox.square(
                            dimension: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.arrow_forward_rounded, size: 20),
                    label: Text(
                      busy
                          ? 'Saving…'
                          : index == 2
                          ? 'Add Tenant'
                          : 'Continue',
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tenantDetails(AsyncValue<List<Property>> properties) {
    final options = properties.value ?? const <Property>[];
    final selected = options.any((p) => p.id == propertyId) ? propertyId : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        if (widget.lead == null)
          OutlinedButton.icon(
            onPressed: busy
                ? null
                : () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => TenantQrScreen(propertyId: propertyId),
                      ),
                    );
                    if (mounted) {
                      ref.invalidate(leadStatsProvider);
                      ref.invalidate(pagedListProvider);
                    }
                  },
            icon: const Icon(Icons.qr_code_2),
            label: const Text('Add Tenant via QR'),
          )
        else
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.person_add_alt),
            title: const Text('Convert lead to tenant'),
            subtitle: Text(
              'Property and mobile must match the lead.${widget.lead!["email"] == null ? "" : "\n${widget.lead!["email"]}"}',
            ),
          ),
        _group('Contact information', Icons.person_outline_rounded, [
          AutofillGroup(
            child: Column(
              children: [
                PgField(
                  'First name',
                  controller: first,
                  icon: Icons.person_outline_rounded,
                  autofillHints: const [AutofillHints.givenName],
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  validator: (value) =>
                      requiredText(value) == null ? null : 'Enter a first name',
                ),
                PgField(
                  'Last name (optional)',
                  controller: last,
                  autofillHints: const [AutofillHints.familyName],
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                ),
                PgField(
                  'Mobile number',
                  controller: phone,
                  icon: Icons.phone_outlined,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.telephoneNumberNational],
                  validator: (value) => mobileValidator(value?.trim()),
                ),
                PgField(
                  'Alternate phone (optional)',
                  controller: alternate,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.done,
                  validator: _optionalPhone,
                ),
              ],
            ),
          ),
          SwitchListTile(
            value: whatsapp,
            onChanged: (value) => setState(() => whatsapp = value),
            title: const Text('WhatsApp rent reminders'),
            contentPadding: EdgeInsets.zero,
          ),
        ]),
        _group('Property and room', Icons.apartment_rounded, [
          DropdownButtonFormField<String>(
            key: ValueKey(selected),
            initialValue: selected,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Property',
              floatingLabelBehavior: FloatingLabelBehavior.always,
            ),
            hint: Text(
              properties.isLoading ? 'Loading properties…' : 'Select property',
            ),
            validator: (_) {
              if (properties.isLoading) return 'Wait for properties to load';
              if (properties.hasError) return 'Reload properties to continue';
              return selected == null ? 'Select a property' : null;
            },
            items: [
              for (final property in options)
                DropdownMenuItem(
                  value: property.id,
                  child: Text(property.name, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: widget.lead != null || resolvingRoom || options.isEmpty
                ? null
                : (id) {
                    if (id != propertyId) {
                      setState(() {
                        propertyId = id;
                        _setAllocation(null, null);
                      });
                    }
                  },
          ),
          if (properties.hasError)
            TextButton(
              onPressed: () => ref.invalidate(propertiesProvider),
              child: const Text('Retry loading properties'),
            ),
          if (properties.hasValue && options.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text('Add a property before creating a tenant.'),
            ),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Room / Bed'),
            subtitle: Text(
              resolvingRoom
                  ? 'Checking availability…'
                  : allocationLabel ?? 'Optional',
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (allocationLabel != null)
                  IconButton(
                    tooltip: 'Clear allocation',
                    onPressed: () => setState(() => _setAllocation(null, null)),
                    icon: const Icon(Icons.close, size: 20),
                  ),
                const Icon(Icons.keyboard_arrow_down_rounded),
              ],
            ),
            enabled: selected != null && !resolvingRoom,
            onTap: selectRoom,
          ),
        ]),
        _group('Additional details', Icons.badge_outlined, [
          _dropdown('Tenant type', tenantType, const {
            'STUDENT': 'Student',
            'PROFESSIONAL': 'Professional',
            'BACHELOR': 'Bachelor',
            'FAMILY': 'Family',
            'COUPLE': 'Couple',
            'STAFF': 'Staff',
            'OTHER': 'Other',
          }, (value) => setState(() => tenantType = value)),
          PgField(
            'Parent name (optional)',
            controller: parentName,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
          ),
          PgField(
            'Parent phone (optional)',
            controller: parentPhone,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.done,
            validator: _optionalPhone,
          ),
        ]),
      ],
    );
  }

  Widget _stayDetails() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 16,
    children: [
      _group('Stay dates', Icons.calendar_month_outlined, [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'LONG_TERM', label: Text('Long term')),
              ButtonSegment(value: 'SHORT_TERM', label: Text('Short term')),
            ],
            selected: {stayType},
            direction: MediaQuery.textScalerOf(context).scale(14) > 20
                ? Axis.vertical
                : Axis.horizontal,
            showSelectedIcon: false,
            onSelectionChanged: (value) =>
                setState(() => stayType = value.single),
          ),
        ),
        const SizedBox(height: 8),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Move-in date'),
          subtitle: Text(date(moveIn)),
          trailing: const Icon(Icons.calendar_today_outlined),
          onTap: () async {
            final next = await pickDate(moveIn, last: moveOut);
            if (next != null && mounted) setState(() => moveIn = next);
          },
        ),
        const Divider(height: 1),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Expected move-out'),
          subtitle: Text(moveOut == null ? 'Optional' : date(moveOut)),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (moveOut != null)
                IconButton(
                  tooltip: 'Clear move-out date',
                  onPressed: () => setState(() => moveOut = null),
                  icon: const Icon(Icons.close, size: 20),
                ),
              const Icon(Icons.calendar_today_outlined),
            ],
          ),
          onTap: () async {
            final next = await pickDate(moveOut, firstDate: moveIn);
            if (next != null && mounted) setState(() => moveOut = next);
          },
        ),
      ]),
      _group('Agreement terms', Icons.description_outlined, [
        _periodField('Lock-in period (months)', lockMonths, 0, 120),
        _periodField('Notice period (days)', noticeDays, 0, 365),
        _periodField('Agreement period (months)', agreementMonths, 1, 120),
        PgField(
          'Remarks (optional)',
          controller: remarks,
          maxLines: 3,
          textCapitalization: TextCapitalization.sentences,
        ),
      ]),
    ],
  );

  Widget _paymentDetails() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 16,
    children: [
      _group('Rent and deposit', Icons.payments_outlined, [
        PgField(
          'Monthly rent',
          controller: rent,
          prefixText: '₹ ',
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.next,
          validator: (value) {
            final amount = tryParseRupees(value ?? '');
            if (amount == null || amount <= 0) {
              return 'Enter a positive rent amount';
            }
            return amount * int.parse(frequency) > 2147483647
                ? 'Rent for one billing period is too large'
                : null;
          },
        ),
        PgField(
          'Security deposit',
          controller: deposit,
          prefixText: '₹ ',
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.next,
          validator: (value) => tryParseRupees(value ?? '') == null
              ? 'Enter a valid deposit or 0'
              : null,
        ),
        _dropdown(
          'Rental frequency',
          frequency,
          frequencies,
          (value) => setState(() => frequency = value),
        ),
        _periodField('Rent due day (1–28)', dueDay, 1, 28),
      ]),
      _group('Opening balance', Icons.receipt_long_outlined, [
        const Text('Add existing dues and collections for this tenant.'),
        const SizedBox(height: 12),
        ListenableBuilder(
          listenable: Listenable.merge([rent, deposit, dueDay]),
          builder: (context, _) {
            final rentAmount =
                (tryParseRupees(rent.text) ?? 0) * int.parse(frequency);
            final depositAmount = tryParseRupees(deposit.text) ?? 0;
            final billingDay = (int.tryParse(dueDay.text) ?? 1).clamp(1, 28);
            final firstRentDue = DateTime(
              moveIn.year,
              moveIn.month,
              billingDay > moveIn.day ? billingDay : moveIn.day,
            );
            return Column(
              children: [
                if (rentAmount > 0)
                  _automaticDue(
                    'Opening rent',
                    rentAmount,
                    firstRentDue,
                    includeOpeningRent
                        ? () => setState(() => includeOpeningRent = false)
                        : null,
                    restore: includeOpeningRent
                        ? null
                        : () => setState(() => includeOpeningRent = true),
                  ),
                if (depositAmount > 0)
                  _automaticDue(
                    'Security deposit',
                    depositAmount,
                    moveIn,
                    () => deposit.text = '0',
                  ),
              ],
            );
          },
        ),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: entries.length >= 20 ? null : () => editOpening(),
              icon: const Icon(Icons.add),
              label: const Text('Add due'),
            ),
            OutlinedButton.icon(
              onPressed: entries.length >= 20
                  ? null
                  : () => editOpening(collection: true),
              icon: const Icon(Icons.add),
              label: const Text('Add collection'),
            ),
          ],
        ),
        if (entries.isNotEmpty) const SizedBox(height: 8),
        for (final entry in entries)
          ListTile(
            key: ObjectKey(entry),
            contentPadding: EdgeInsets.zero,
            title: Text(
              entry.amount > 0
                  ? 'Due · ${rupees(entry.amount)}'
                  : 'Collection · ${rupees(entry.collectedAmount)}',
            ),
            subtitle: Text(
              '${date(entry.dueDate)}${entry.description.isEmpty ? '' : ' · ${entry.description}'}',
            ),
            trailing: PopupMenuButton<String>(
              tooltip: 'Payment entry actions',
              onSelected: (action) {
                if (action == 'edit') {
                  editOpening(existing: entry, collection: entry.amount == 0);
                } else {
                  setState(() => entries.remove(entry));
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'delete', child: Text('Remove')),
              ],
            ),
            onTap: () =>
                editOpening(existing: entry, collection: entry.amount == 0),
          ),
      ]),
      if (saveError != null)
        Semantics(
          liveRegion: true,
          child: Text(
            saveError!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
    ],
  );

  Widget _periodField(
    String label,
    TextEditingController controller,
    int min,
    int max,
  ) => PgField(
    label,
    controller: controller,
    keyboardType: TextInputType.number,
    textInputAction: TextInputAction.next,
    validator: (value) {
      final number = int.tryParse(value?.trim() ?? '');
      return number == null || number < min || number > max
          ? 'Enter a number from $min to $max'
          : null;
    },
  );

  Widget _group(String title, IconData icon, List<Widget> children) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Icon(
                      icon,
                      size: 20,
                      color: colors.onPrimaryContainer,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _automaticDue(
    String label,
    int amount,
    DateTime dueAt,
    VoidCallback? remove, {
    VoidCallback? restore,
  }) => Card(
    child: ListTile(
      title: Text(label),
      subtitle: Text(
        restore == null
            ? '${rupees(amount)} · Due ${date(dueAt)}'
            : 'Skipped at check-in',
      ),
      onTap: restore,
      trailing: restore != null
          ? TextButton(onPressed: restore, child: const Text('Restore'))
          : PopupMenuButton<String>(
              tooltip: '$label actions',
              onSelected: (action) {
                remove?.call();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'delete', child: Text('Remove')),
              ],
            ),
    ),
  );

  Widget _dropdown(
    String title,
    String value,
    Map<String, String> options,
    ValueChanged<String> onChanged,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: title,
        floatingLabelBehavior: FloatingLabelBehavior.always,
      ),
      items: [
        for (final option in options.entries)
          DropdownMenuItem(value: option.key, child: Text(option.value)),
      ],
      onChanged: (v) {
        if (v != null) onChanged(v);
      },
    ),
  );
}

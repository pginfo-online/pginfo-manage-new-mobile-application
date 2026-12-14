import 'package:mobile/shared/components/pg_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import '../../core/design_system/theme.dart';
import '../../core/network/api_client.dart';
import 'listings_models.dart';

class CreateMenu extends StatelessWidget {
  const CreateMenu({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Create property')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.all(16),
              leading: CircleAvatar(
                backgroundColor: scheme.primaryContainer,
                child: Icon(Icons.campaign_outlined, color: scheme.primary),
              ),
              title: const Text(
                'Publish a listing',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text(
                'Advertise a PG, co-living, flat or commercial property with photos & pricing',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/listings/new'),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.all(16),
              leading: CircleAvatar(
                backgroundColor: scheme.secondaryContainer,
                child: Icon(Icons.apartment, color: scheme.secondary),
              ),
              title: const Text(
                'Set up a managed property',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text(
                'Manage rooms, beds, tenant KYC and automated rent collection',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/properties/new'),
            ),
          ),
        ],
      ),
    );
  }
}

class _UploadedPhoto {
  _UploadedPhoto({
    required this.url,
    required this.publicId,
    required this.isMain,
  });

  final String url;
  final String publicId;
  final String caption = 'Exterior';
  bool isMain;
}

class _RoomConfigDraft {
  _RoomConfigDraft()
      : rentCtrl = TextEditingController(text: '7500'),
        depositCtrl = TextEditingController(text: '7500'),
        totalBedsCtrl = TextEditingController(text: '4'),
        availableBedsCtrl = TextEditingController(text: '2');

  String shareType = 'double';
  String bathroomType = 'attached';
  bool acIncluded = false;
  final TextEditingController rentCtrl;
  final TextEditingController depositCtrl;
  final TextEditingController totalBedsCtrl;
  final TextEditingController availableBedsCtrl;

  void dispose() {
    rentCtrl.dispose();
    depositCtrl.dispose();
    totalBedsCtrl.dispose();
    availableBedsCtrl.dispose();
  }
}

class ListingCreateScreen extends ConsumerStatefulWidget {
  const ListingCreateScreen({super.key});

  @override
  ConsumerState<ListingCreateScreen> createState() =>
      _ListingCreateScreenState();
}

class _ListingCreateScreenState extends ConsumerState<ListingCreateScreen> {
  final _form = GlobalKey<FormState>();
  final _scrollCtrl = ScrollController();
  final _basicSectionKey = GlobalKey();
  final _locationSectionKey = GlobalKey();
  final _specsSectionKey = GlobalKey();
  final _picker = ImagePicker();
  final _photos = <_UploadedPhoto>[];
  final _roomConfigs = <_RoomConfigDraft>[_RoomConfigDraft()];
  final _selectedAmenities = <String>{'WiFi', 'Power Backup', 'RO Water'};

  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _landmarkCtrl = TextEditingController();
  final _pincodeCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _depositCtrl = TextEditingController();
  final _bookingCtrl = TextEditingController();
  final _sizeCtrl = TextEditingController();
  final _bathroomsCtrl = TextEditingController(text: '1');
  final _noticePeriodCtrl = TextEditingController(text: '30');
  final _phoneCtrl = TextEditingController();
  final _whatsappCtrl = TextEditingController();

  String _requestId = const Uuid().v4();
  bool _prefilledPhone = false;
  bool _submittedAttempted = false;

  Json? _city;
  Json? _area;
  double? _lat;
  double? _lng;
  String _category = 'pg';
  String _purpose = 'rent';
  String _pgSubtype = 'PG';
  String _gender = 'any';
  String _listedBy = 'owner';
  String _bhk = '1BHK';
  String _furnishing = 'semi_furnished';
  String _commercialSubtype = 'office_space';
  String _fitoutStatus = 'bare_shell';
  bool _foodIncluded = false;
  String _foodType = 'veg';
  bool _guestsAllowed = true;
  bool _smokingAllowed = false;
  bool _petsAllowed = false;
  bool _consent = true;
  bool _uploadingPhotos = false;
  bool _locatingGps = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _scrollCtrl.dispose();
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _addressCtrl.dispose();
    _landmarkCtrl.dispose();
    _pincodeCtrl.dispose();
    _priceCtrl.dispose();
    _depositCtrl.dispose();
    _bookingCtrl.dispose();
    _sizeCtrl.dispose();
    _bathroomsCtrl.dispose();
    _noticePeriodCtrl.dispose();
    _phoneCtrl.dispose();
    _whatsappCtrl.dispose();
    for (final rc in _roomConfigs) {
      rc.dispose();
    }
    super.dispose();
  }

  Future<void> _showPhotoSourceSheet() async {
    if (_uploadingPhotos || _busy) return;
    if (_photos.length >= 20) {
      ScaffoldMessenger.of(context).showSnackBar(
        pgToast(ToastKind.warning, content: Text('Maximum 20 photos allowed per listing')),
      );
      return;
    }
    final source = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from Gallery'),
              subtitle: const Text('Select one or more photos'),
              onTap: () => Navigator.pop(context, 'gallery'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a Photo'),
              subtitle: const Text('Capture using camera'),
              onTap: () => Navigator.pop(context, 'camera'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!mounted || source == null) return;
    await _pickAndUploadPhotos(fromCamera: source == 'camera');
  }

  Future<void> _pickAndUploadPhotos({required bool fromCamera}) async {
    if (_uploadingPhotos || _busy) return;
    List<XFile> picked;
    try {
      if (fromCamera) {
        final one = await _picker.pickImage(
          source: ImageSource.camera,
          imageQuality: 85,
          maxWidth: 1600,
        );
        picked = one == null ? [] : [one];
      } else {
        picked = await _picker.pickMultiImage(
          imageQuality: 85,
          maxWidth: 1600,
        );
      }
    } on PlatformException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          pgToast(ToastKind.error,
            content: Text(
              e.message ?? 'Could not access photos. Check app permissions.',
            ),
          ),
        );
      }
      return;
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          pgToast(ToastKind.error, content: Text('Could not select photos. Try again.')),
        );
      }
      return;
    }

    if (picked.isEmpty || !mounted) return;
    if (_photos.length + picked.length > 20) {
      ScaffoldMessenger.of(context).showSnackBar(
        pgToast(ToastKind.warning, content: Text('Maximum 20 photos allowed per listing')),
      );
      return;
    }

    setState(() => _uploadingPhotos = true);
    var failed = 0;
    String? lastError;
    try {
      for (final xfile in picked) {
        try {
          final uploaded = await ref.read(apiClientProvider).uploadFile(
            '/listings/media/photo',
            filePath: xfile.path,
            filename: xfile.name,
            field: 'file',
          ) as Json;
          final url = uploaded['url'] as String?;
          if (url == null || !url.startsWith('https://')) {
            failed++;
            continue;
          }
          if (!mounted) return;
          setState(() {
            _photos.add(
              _UploadedPhoto(
                url: url,
                publicId: uploaded['publicId'] as String? ?? '',
                isMain: _photos.isEmpty,
              ),
            );
          });
        } catch (e) {
          failed++;
          if (e is ApiFailure) lastError = e.message;
        }
      }
    } finally {
      if (mounted) {
        setState(() => _uploadingPhotos = false);
        if (failed > 0) {
          ScaffoldMessenger.of(context).showSnackBar(
            pgToast(ToastKind.error,
              content: Text(
                lastError ??
                    '$failed photo${failed == 1 ? '' : 's'} failed to upload. Please retry.',
              ),
            ),
          );
        }
      }
    }
  }

  void _removePhotoAt(int index) {
    setState(() {
      _photos.removeAt(index);
      if (_photos.isNotEmpty && !_photos.any((p) => p.isMain)) {
        _photos.first.isMain = true;
      }
    });
  }

  Future<void> _detectGps() async {
    if (_locatingGps) return;
    setState(() => _locatingGps = true);
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            pgToast(ToastKind.warning,
              content: Text('Please turn on GPS / Location Services first'),
            ),
          );
        }
        return;
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            pgToast(ToastKind.error, content: Text('Location permission denied')),
          );
        }
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 8),
        ),
      );
      if (!mounted) return;
      setState(() {
        _lat = pos.latitude;
        _lng = pos.longitude;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        pgToast(ToastKind.success,
          content: Text(
            'Pinned GPS: ${pos.latitude.toStringAsFixed(4)}, ${pos.longitude.toStringAsFixed(4)}',
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          pgToast(ToastKind.error,
            content: Text('Could not fetch GPS. Address will be geocoded.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _locatingGps = false);
    }
  }

  Future<void> _addCustomArea(String cityId) async {
    final areaCtrl = TextEditingController();
    final createdName = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add locality / area'),
        content: TextField(
          controller: areaCtrl,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Locality name',
            hintText: 'e.g. Kharadi, Viman Nagar',
          ),
          onSubmitted: (v) {
            if (v.trim().length >= 2) Navigator.pop(context, v.trim());
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final v = areaCtrl.text.trim();
              if (v.length >= 2) Navigator.pop(context, v);
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
    Future<void>.delayed(const Duration(milliseconds: 300), areaCtrl.dispose);
    if (createdName == null || !mounted) return;
    try {
      final res = await ref.read(apiClientProvider).post(
        '/listings/areas/find-or-create',
        {'cityId': cityId, 'name': createdName},
      ) as Json;
      ref.invalidate(cityAreasProvider(cityId));
      if (mounted) setState(() => _area = res);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          pgToast(ToastKind.error, content: Text(e is ApiFailure ? e.message : 'Failed')),
        );
      }
    }
  }

  void _scrollToSection(GlobalKey key) {
    final ctx = key.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _submit() async {
    if (_busy || _uploadingPhotos) return;
    setState(() {
      _submittedAttempted = true;
      _error = null;
    });

    final formValid = _form.currentState?.validate() ?? false;
    if (!formValid) {
      final titleBad = _titleCtrl.text.trim().length < 3;
      final addressBad = _addressCtrl.text.trim().length < 5;
      if (titleBad) {
        _scrollToSection(_basicSectionKey);
      } else if (addressBad || _city == null || _area == null) {
        _scrollToSection(_locationSectionKey);
      } else {
        _scrollToSection(_specsSectionKey);
      }
      setState(
        () => _error = 'Please fix the highlighted fields above before publishing',
      );
      return;
    }
    if (_city == null || _area == null) {
      setState(() => _error = 'Please select both city and locality');
      _scrollToSection(_locationSectionKey);
      return;
    }
    if (!_consent) {
      setState(() => _error = 'Please confirm listing publication consent');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      num expectedPrice;
      final builtRoomConfigs = <Map<String, dynamic>>[];

      if (_category == 'pg') {
        for (final rc in _roomConfigs) {
          final rent = num.tryParse(rc.rentCtrl.text.trim());
          final deposit = num.tryParse(rc.depositCtrl.text.trim());
          final totalBeds = int.tryParse(rc.totalBedsCtrl.text.trim()) ?? 1;
          final availableBeds =
              int.tryParse(rc.availableBedsCtrl.text.trim()) ?? 0;
          if (rent == null || rent <= 0) {
            setState(() {
              _busy = false;
              _error = 'Enter a valid monthly rent for all room options';
            });
            return;
          }
          builtRoomConfigs.add({
            'shareType': rc.shareType,
            'rent': rent,
            if (deposit != null && deposit >= 0) 'depositAmount': deposit,
            'totalBeds': totalBeds < availableBeds ? availableBeds : totalBeds,
            'availableBeds': availableBeds,
            'bathroomType': rc.bathroomType,
            'acIncluded': rc.acIncluded,
          });
        }
        if (builtRoomConfigs.isEmpty) {
          setState(() {
            _busy = false;
            _error = 'Add at least one valid room sharing option';
          });
          return;
        }
        expectedPrice = builtRoomConfigs
            .map((r) => r['rent'] as num)
            .reduce((a, b) => a < b ? a : b);
      } else {
        expectedPrice = num.parse(_priceCtrl.text.trim());
      }

      // Ensure exactly one photo is main if photos exist
      if (_photos.isNotEmpty && !_photos.any((p) => p.isMain)) {
        _photos.first.isMain = true;
      }

      final depositVal = num.tryParse(_depositCtrl.text.trim());
      final bookingVal = num.tryParse(_bookingCtrl.text.trim());
      final pincode = _pincodeCtrl.text.trim();
      final landmark = _landmarkCtrl.text.trim();
      final whatsapp = _whatsappCtrl.text.trim();

      final payload = <String, dynamic>{
        'requestId': _requestId,
        'category': _category,
        'purpose': _category == 'pg' ? 'rent' : _purpose,
        'title': _titleCtrl.text.trim(),
        'description': _descCtrl.text.trim(),
        'cityId': _city!['id'],
        'areaId': _area!['id'],
        'address': _addressCtrl.text.trim(),
        if (landmark.isNotEmpty) 'landmark': landmark,
        if (pincode.isNotEmpty) 'pincode': pincode,
        if (_lat != null && _lng != null) ...{
          'latitude': _lat,
          'longitude': _lng,
        },
        'contactPhone': _phoneCtrl.text.trim(),
        if (whatsapp.isNotEmpty) 'contactWhatsapp': whatsapp,
        'listedBy': _listedBy,
        'expectedPrice': expectedPrice,
        if (depositVal != null && depositVal >= 0) 'securityDeposit': depositVal,
        if (bookingVal != null && bookingVal >= 0) 'bookingAmount': bookingVal,
        'amenities': _selectedAmenities.toList(),
        'photos': [
          for (var i = 0; i < _photos.length; i++)
            {
              'url': _photos[i].url,
              'publicId': _photos[i].publicId,
              'caption': _photos[i].caption,
              'isMain': _photos[i].isMain,
              'order': i,
            },
        ],
        'consentToPublish': _consent,
        if (_category == 'pg') ...{
          'propertySubtype': _pgSubtype,
          'gender': _gender,
          'foodIncluded': _foodIncluded,
          'food': _foodIncluded ? _foodType : 'none',
          'noticePeriod': int.tryParse(_noticePeriodCtrl.text.trim()) ?? 30,
          'rules': {
            'guestsAllowed': _guestsAllowed,
            'smokingAllowed': _smokingAllowed,
            'petsAllowed': _petsAllowed,
          },
          'roomConfigs': builtRoomConfigs,
        },
        if (_category != 'pg')
          'carpetAreaSqFt': num.parse(_sizeCtrl.text.trim()),
        if (_category == 'residential_rental') ...{
          'bhk': _bhk,
          'furnishingStatus': _furnishing,
          'bathrooms': int.parse(_bathroomsCtrl.text.trim()),
        },
        if (_category == 'commercial') ...{
          'commercialSubtype': _commercialSubtype,
          'fitoutStatus': _fitoutStatus,
        },
      };

      Future<void> send() async {
        await ref
            .read(apiClientProvider)
            .post('/listings/account/submissions', payload);
      }

      try {
        await send();
      } on ApiFailure catch (e) {
        if (e.status == 409) {
          // Regenerate idempotency key in case payload changed after a prior run
          _requestId = const Uuid().v4();
          payload['requestId'] = _requestId;
          await send();
        } else if (e.status == 403 && mounted) {
          final linked = await context.push<bool>('/listings/link');
          if (!mounted) return;
          if (linked != true) {
            setState(() {
              _error =
                  'Please verify your mobile number to publish a listing';
            });
            return;
          }
          await send();
        } else {
          rethrow;
        }
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          pgToast(ToastKind.success,
            content: Text('Listing submitted for moderation review!'),
          ),
        );
        if (context.canPop()) {
          context.pushReplacement('/listings/my');
        } else {
          context.go('/listings/my');
        }
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => _error =
              e is ApiFailure ? e.message : 'Could not publish listing',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    required String fieldKey,
    int limit = 200,
    bool numeric = false,
    bool integerOnly = false,
    bool requiredField = true,
    int lines = 1,
    String? hint,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      key: ValueKey(fieldKey),
      controller: controller,
      enabled: !_busy,
      maxLength: limit,
      maxLines: lines,
      keyboardType: numeric
          ? TextInputType.number
          : (lines > 1 ? TextInputType.multiline : TextInputType.text),
      inputFormatters: integerOnly
          ? [FilteringTextInputFormatter.digitsOnly]
          : null,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        counterText: '',
      ),
      validator: (s) {
        final v = s?.trim() ?? '';
        if (v.isEmpty && !requiredField) return null;
        if (v.isEmpty) return 'Required';
        if (fieldKey == 'title' && v.length < 3) {
          return 'Enter at least 3 characters';
        }
        if (fieldKey == 'address' && v.length < 5) {
          return 'Enter full street address';
        }
        if ((fieldKey == 'phone' || fieldKey == 'whatsapp') &&
            !RegExp(r'^[6-9]\d{9}$').hasMatch(v)) {
          return 'Enter valid 10-digit Indian mobile';
        }
        if (fieldKey == 'pincode' && !RegExp(r'^\d{6}$').hasMatch(v)) {
          return 'Enter valid 6-digit pincode';
        }
        if (fieldKey == 'bathrooms') {
          final b = int.tryParse(v);
          if (b == null || b < 1 || b > 100) return 'Enter 1 to 100 bathrooms';
        }
        if (fieldKey == 'noticePeriod') {
          final days = int.tryParse(v);
          if (days == null || days < 0 || days > 365) {
            return 'Enter 0 to 365 days';
          }
        }
        if (fieldKey == 'size') {
          final area = num.tryParse(v);
          if (area == null || area < 10) return 'Enter at least 10 sq ft';
        }
        if (numeric &&
            fieldKey != 'phone' &&
            fieldKey != 'whatsapp' &&
            fieldKey != 'pincode' &&
            fieldKey != 'deposit' &&
            fieldKey != 'bookingAmount' &&
            fieldKey != 'noticePeriod' &&
            ((num.tryParse(v) ?? 0) <= 0)) {
          return 'Enter a positive number';
        }
        if ((fieldKey == 'deposit' || fieldKey == 'bookingAmount') &&
            ((num.tryParse(v) ?? -1) < 0)) {
          return 'Enter 0 or more';
        }
        return null;
      },
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;

    // Prefill contact phone once when account status resolves
    ref.listen(listingsAccountStatusProvider, (_, next) {
      final linkStatus = next.value;
      if (!_prefilledPhone && linkStatus != null && _phoneCtrl.text.isEmpty) {
        final phone =
            (linkStatus['phone'] as String?) ??
            (linkStatus['centralMobile'] as String?);
        if (phone != null && RegExp(r'^[6-9]\d{9}$').hasMatch(phone)) {
          _prefilledPhone = true;
          _phoneCtrl.text = phone;
        }
      }
    });
    final linkStatus = ref.watch(listingsAccountStatusProvider).value;
    if (!_prefilledPhone && linkStatus != null && _phoneCtrl.text.isEmpty) {
      final phone =
          (linkStatus['phone'] as String?) ??
          (linkStatus['centralMobile'] as String?);
      if (phone != null && RegExp(r'^[6-9]\d{9}$').hasMatch(phone)) {
        _prefilledPhone = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _phoneCtrl.text.isEmpty) {
            _phoneCtrl.text = phone;
          }
        });
      }
    }

    final cityMissing = _submittedAttempted && _city == null;
    final areaMissing =
        _submittedAttempted && _city != null && _area == null;

    final canPop =
        GoRouter.maybeOf(context)?.canPop() ?? Navigator.of(context).canPop();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Publish a Listing'),
        leading: canPop
            ? null
            : IconButton(
                tooltip: 'Back to Explore',
                icon: const Icon(Icons.arrow_back),
                onPressed: () => GoRouter.maybeOf(context)?.go('/explore'),
              ),
      ),
      body: Form(
        key: _form,
        child: SingleChildScrollView(
          controller: _scrollCtrl,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
            _SectionCard(
              title: '1. Property Category & Type',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SegmentedButton<String>(
                    showSelectedIcon: false,
                    style: const ButtonStyle(
                      visualDensity: VisualDensity.compact,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: WidgetStatePropertyAll(
                        EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                      ),
                    ),
                    segments: const [
                      ButtonSegment(
                        value: 'pg',
                        label: Text('PG', maxLines: 1, softWrap: false),
                      ),
                      ButtonSegment(
                        value: 'residential_rental',
                        label: Text('Flat', maxLines: 1, softWrap: false),
                      ),
                      ButtonSegment(
                        value: 'commercial',
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('Commercial', maxLines: 1, softWrap: false),
                        ),
                      ),
                    ],
                    selected: {_category},
                    onSelectionChanged: _busy
                        ? null
                        : (set) => setState(() {
                              _category = set.first;
                              if (_category == 'pg') _purpose = 'rent';
                            }),
                  ),
                  if (_category != 'pg') ...[
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _purpose,
                      decoration: const InputDecoration(labelText: 'Purpose'),
                      items: const [
                        DropdownMenuItem(value: 'rent', child: Text('Rent')),
                        DropdownMenuItem(value: 'sale', child: Text('Sale')),
                      ],
                      onChanged: _busy
                          ? null
                          : (v) => setState(() => _purpose = v!),
                    ),
                  ],
                  if (_category == 'pg') ...[
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _pgSubtype,
                      decoration: const InputDecoration(
                        labelText: 'PG Subtype',
                      ),
                      items: [
                        for (final s in pgSubtypeOptions)
                          DropdownMenuItem(value: s, child: Text(s)),
                      ],
                      onChanged: _busy
                          ? null
                          : (v) => setState(() => _pgSubtype = v!),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _gender,
                      decoration: const InputDecoration(
                        labelText: 'Allowed Gender',
                      ),
                      items: [
                        for (final e in genderOptions.entries)
                          DropdownMenuItem(value: e.key, child: Text(e.value)),
                      ],
                      onChanged: _busy
                          ? null
                          : (v) => setState(() => _gender = v!),
                    ),
                  ],
                ],
              ),
            ),
            _SectionCard(
              key: _basicSectionKey,
              title: '2. Basic Details & Photos',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _field(
                    _titleCtrl,
                    'Property Title',
                    fieldKey: 'title',
                    hint: 'e.g. Comfort Living PG',
                  ),
                  _field(
                    _descCtrl,
                    'Promotional Description',
                    fieldKey: 'description',
                    limit: 5000,
                    lines: 3,
                    requiredField: false,
                    hint:
                        'Highlight proximity to IT parks, food quality, WiFi & safety...',
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Property Photos (${_photos.length}/20)',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      FilledButton.tonalIcon(
                        onPressed:
                            _uploadingPhotos || _busy ? null : _showPhotoSourceSheet,
                        icon: _uploadingPhotos
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.add_a_photo_outlined, size: 18),
                        label: Text(
                          _uploadingPhotos ? 'Uploading...' : 'Add Photos',
                        ),
                      ),
                    ],
                  ),
                  if (_photos.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 128,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _photos.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 10),
                        itemBuilder: (_, i) {
                          final photo = _photos[i];
                          return Stack(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.network(
                                  photo.url,
                                  width: 132,
                                  height: 124,
                                  cacheWidth: 320,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => Container(
                                    width: 132,
                                    height: 124,
                                    color: scheme.surfaceContainerHigh,
                                    child: Icon(
                                      Icons.broken_image_outlined,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 4,
                                right: 4,
                                child: InkWell(
                                  onTap: () => _removePhotoAt(i),
                                  child: const CircleAvatar(
                                    radius: 13,
                                    backgroundColor: Colors.black54,
                                    child: Icon(
                                      Icons.close,
                                      size: 15,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                bottom: 4,
                                left: 4,
                                child: InkWell(
                                  onTap: () => setState(() {
                                    for (final p in _photos) {
                                      p.isMain = false;
                                    }
                                    photo.isMain = true;
                                  }),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: photo.isMain
                                          ? (dark
                                              ? PgTheme.darkTealAccent
                                              : scheme.primary)
                                          : Colors.black54,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      photo.isMain ? 'Cover' : 'Set Cover',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),
            _SectionCard(
              key: _locationSectionKey,
              title: '3. Location & Address',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OutlinedButton.icon(
                    style: cityMissing
                        ? OutlinedButton.styleFrom(
                            side: BorderSide(color: scheme.error, width: 1.5),
                            foregroundColor: scheme.error,
                          )
                        : null,
                    onPressed: _busy
                        ? null
                        : () async {
                            final selected = await context.push<Json>(
                              '/explore/city?includeEmpty=true&allowAll=false',
                            );
                            if (mounted &&
                                selected != null &&
                                selected.isNotEmpty) {
                              setState(() {
                                _city = selected;
                                _area = null;
                                if (_error ==
                                    'Please select both city and locality') {
                                  _error = null;
                                }
                              });
                            }
                          },
                    icon: const Icon(Icons.location_city_outlined),
                    label: Text(_city?['name'] as String? ?? 'Select City *'),
                  ),
                  if (cityMissing)
                    Padding(
                      padding: const EdgeInsets.only(top: 6, left: 4),
                      child: Text(
                        'City is required',
                        style: TextStyle(color: scheme.error, fontSize: 12),
                      ),
                    ),
                  if (_city case {'id': final String cityId}) ...[
                    const SizedBox(height: 10),
                    ref.watch(cityAreasProvider(cityId)).when(
                          loading: () => const LinearProgressIndicator(),
                          error: (_, _) => TextButton(
                            onPressed: () =>
                                ref.invalidate(cityAreasProvider(cityId)),
                            child: const Text('Retry localities'),
                          ),
                          data: (rows) {
                            final mergedRows = [
                              ...rows,
                              if (_area != null &&
                                  !rows.any((r) => r['id'] == _area!['id']))
                                _area!,
                            ];
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                DropdownButtonFormField<String>(
                                  key: ValueKey(
                                    'area-$cityId-${mergedRows.length}',
                                  ),
                                  initialValue: mergedRows.any(
                                    (r) => r['id'] == _area?['id'],
                                  )
                                      ? (_area?['id'] as String?)
                                      : null,
                                  decoration: InputDecoration(
                                    labelText: 'Locality / Area *',
                                    errorText: areaMissing
                                        ? 'Locality is required'
                                        : null,
                                  ),
                                  items: [
                                    for (final r in mergedRows)
                                      DropdownMenuItem(
                                        value: r['id'] as String,
                                        child: Text(r['name'] as String),
                                      ),
                                  ],
                                  onChanged: _busy
                                      ? null
                                      : (v) => setState(
                                          () => _area = mergedRows.firstWhere(
                                            (r) => r['id'] == v,
                                          ),
                                        ),
                                ),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton.icon(
                                    onPressed: () => _addCustomArea(cityId),
                                    icon: const Icon(Icons.add, size: 16),
                                    label: const Text('Add locality if missing'),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                  ],
                  const SizedBox(height: 8),
                  _field(
                    _addressCtrl,
                    'Full Street Address',
                    fieldKey: 'address',
                    limit: 500,
                  ),
                  _field(
                    _landmarkCtrl,
                    'Nearby Landmark',
                    fieldKey: 'landmark',
                    requiredField: false,
                    hint: 'e.g. Opposite Metro Pillar 42',
                  ),
                  _field(
                    _pincodeCtrl,
                    'Pincode',
                    fieldKey: 'pincode',
                    numeric: true,
                    integerOnly: true,
                    limit: 6,
                    requiredField: false,
                  ),
                  OutlinedButton.icon(
                    onPressed: _locatingGps || _busy ? null : _detectGps,
                    icon: Icon(
                      _lat != null ? Icons.check_circle : Icons.my_location,
                    ),
                    label: Text(
                      _lat != null
                          ? 'GPS Pinned (${_lat!.toStringAsFixed(4)}, ${_lng!.toStringAsFixed(4)})'
                          : 'Pin Exact GPS Coordinates',
                    ),
                  ),
                ],
              ),
            ),
            _SectionCard(
              key: _specsSectionKey,
              title: _category == 'pg'
                  ? '4. Room Sharing & Pricing'
                  : '4. Specifications & Pricing',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_category == 'pg') ...[
                    for (var i = 0; i < _roomConfigs.length; i++)
                      _RoomConfigCard(
                        key: ValueKey(_roomConfigs[i]),
                        index: i,
                        draft: _roomConfigs[i],
                        busy: _busy,
                        canDelete: _roomConfigs.length > 1,
                        onDelete: () {
                          final removed = _roomConfigs.removeAt(i);
                          removed.dispose();
                          setState(() {});
                        },
                        onChanged: () => setState(() {}),
                      ),
                    OutlinedButton.icon(
                      onPressed: _busy
                          ? null
                          : () => setState(
                              () => _roomConfigs.add(_RoomConfigDraft()),
                            ),
                      icon: const Icon(Icons.add),
                      label: const Text('Add Another Sharing Type'),
                    ),
                    const SizedBox(height: 12),
                  ] else ...[
                    _field(
                      _priceCtrl,
                      _purpose == 'sale'
                          ? 'Asking Price (₹)'
                          : 'Monthly Rent (₹)',
                      fieldKey: 'price',
                      numeric: true,
                      integerOnly: true,
                    ),
                    if (_purpose == 'rent')
                      _field(
                        _depositCtrl,
                        'Security Deposit (₹)',
                        fieldKey: 'deposit',
                        numeric: true,
                        integerOnly: true,
                        requiredField: false,
                      ),
                    _field(
                      _sizeCtrl,
                      'Carpet Area (sq ft)',
                      fieldKey: 'size',
                      numeric: true,
                    ),
                    if (_category == 'residential_rental') ...[
                      DropdownButtonFormField<String>(
                        initialValue: _bhk,
                        decoration: const InputDecoration(labelText: 'BHK'),
                        items: [
                          for (final b in const [
                            '1RK',
                            '1BHK',
                            '2BHK',
                            '2.5BHK',
                            '3BHK',
                            '4BHK',
                            '5BHK+',
                          ])
                            DropdownMenuItem(value: b, child: Text(b)),
                        ],
                        onChanged: _busy
                            ? null
                            : (v) => setState(() => _bhk = v!),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: _furnishing,
                        decoration: const InputDecoration(
                          labelText: 'Furnishing',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'unfurnished',
                            child: Text('Unfurnished'),
                          ),
                          DropdownMenuItem(
                            value: 'semi_furnished',
                            child: Text('Semi Furnished'),
                          ),
                          DropdownMenuItem(
                            value: 'fully_furnished',
                            child: Text('Fully Furnished'),
                          ),
                        ],
                        onChanged: _busy
                            ? null
                            : (v) => setState(() => _furnishing = v!),
                      ),
                      const SizedBox(height: 12),
                      _field(
                        _bathroomsCtrl,
                        'Bathrooms',
                        fieldKey: 'bathrooms',
                        numeric: true,
                        integerOnly: true,
                      ),
                    ],
                    if (_category == 'commercial') ...[
                      DropdownButtonFormField<String>(
                        initialValue: _commercialSubtype,
                        decoration: const InputDecoration(
                          labelText: 'Commercial Subtype',
                        ),
                        items: [
                          for (final s in const [
                            'office_space',
                            'retail_shop',
                            'showroom',
                            'warehouse_godown',
                            'co_working',
                          ])
                            DropdownMenuItem(
                              value: s,
                              child: Text(s.replaceAll('_', ' ')),
                            ),
                        ],
                        onChanged: _busy
                            ? null
                            : (v) => setState(() => _commercialSubtype = v!),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: _fitoutStatus,
                        decoration: const InputDecoration(
                          labelText: 'Fitout Status',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'bare_shell',
                            child: Text('Bare Shell'),
                          ),
                          DropdownMenuItem(
                            value: 'warm_shell',
                            child: Text('Warm Shell'),
                          ),
                          DropdownMenuItem(
                            value: 'fully_furnished_plug_and_play',
                            child: Text('Plug & Play'),
                          ),
                        ],
                        onChanged: _busy
                            ? null
                            : (v) => setState(() => _fitoutStatus = v!),
                      ),
                      const SizedBox(height: 12),
                    ],
                  ],
                  _field(
                    _bookingCtrl,
                    'Booking / Token Amount (₹)',
                    fieldKey: 'bookingAmount',
                    numeric: true,
                    integerOnly: true,
                    requiredField: false,
                  ),
                ],
              ),
            ),
            _SectionCard(
              title: '5. Amenities, Food & Rules',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final amenity in commonAmenities)
                        FilterChip(
                          label: Text(amenity),
                          selected: _selectedAmenities.contains(amenity),
                          onSelected: _busy
                              ? null
                              : (sel) => setState(() {
                                  if (sel) {
                                    _selectedAmenities.add(amenity);
                                  } else {
                                    _selectedAmenities.remove(amenity);
                                  }
                                }),
                        ),
                    ],
                  ),
                  if (_category == 'pg') ...[
                    const SizedBox(height: 14),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Food / Mess Included'),
                      value: _foodIncluded,
                      onChanged: _busy
                          ? null
                          : (v) => setState(() => _foodIncluded = v),
                    ),
                    if (_foodIncluded)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: DropdownButtonFormField<String>(
                          initialValue: _foodType,
                          decoration: const InputDecoration(
                            labelText: 'Food Type',
                          ),
                          items: const [
                            DropdownMenuItem(value: 'veg', child: Text('Veg')),
                            DropdownMenuItem(
                              value: 'nonveg',
                              child: Text('Non-Veg'),
                            ),
                            DropdownMenuItem(
                              value: 'both',
                              child: Text('Veg & Non-Veg'),
                            ),
                          ],
                          onChanged: _busy
                              ? null
                              : (v) => setState(() => _foodType = v!),
                        ),
                      ),
                    _field(
                      _noticePeriodCtrl,
                      'Notice Period (days)',
                      fieldKey: 'noticePeriod',
                      numeric: true,
                      integerOnly: true,
                      requiredField: false,
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Guests Allowed'),
                      value: _guestsAllowed,
                      onChanged: _busy
                          ? null
                          : (v) => setState(() => _guestsAllowed = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Smoking Allowed'),
                      value: _smokingAllowed,
                      onChanged: _busy
                          ? null
                          : (v) => setState(() => _smokingAllowed = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Pets Allowed'),
                      value: _petsAllowed,
                      onChanged: _busy
                          ? null
                          : (v) => setState(() => _petsAllowed = v),
                    ),
                  ],
                ],
              ),
            ),
            _SectionCard(
              title: '6. Contact & Publish',
              child: Column(
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: _listedBy,
                    decoration: const InputDecoration(labelText: 'Listed By'),
                    items: const [
                      DropdownMenuItem(value: 'owner', child: Text('Owner')),
                      DropdownMenuItem(
                        value: 'property_manager',
                        child: Text('Property Manager'),
                      ),
                      DropdownMenuItem(
                        value: 'agent',
                        child: Text('Broker / Agent'),
                      ),
                    ],
                    onChanged: _busy
                        ? null
                        : (v) => setState(() => _listedBy = v!),
                  ),
                  const SizedBox(height: 12),
                  _field(
                    _phoneCtrl,
                    'Contact Phone',
                    fieldKey: 'phone',
                    numeric: true,
                    integerOnly: true,
                    limit: 10,
                  ),
                  _field(
                    _whatsappCtrl,
                    'WhatsApp Number (Optional)',
                    fieldKey: 'whatsapp',
                    numeric: true,
                    integerOnly: true,
                    limit: 10,
                    requiredField: false,
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _consent,
                    onChanged: _busy
                        ? null
                        : (v) => setState(() => _consent = v ?? false),
                    title: const Text(
                      'I confirm these property details and photos are accurate and agree to publish this listing on PGInfo.',
                      style: TextStyle(fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.errorContainer.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: dark ? scheme.onErrorContainer : scheme.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            FilledButton.icon(
              onPressed: _busy || _uploadingPhotos ? null : _submit,
              icon: _busy
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: scheme.onPrimary,
                      ),
                    )
                  : const Icon(Icons.publish_rounded),
              label: Text(_busy ? 'Publishing...' : 'Publish Listing'),
            ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoomConfigCard extends StatelessWidget {
  const _RoomConfigCard({
    super.key,
    required this.index,
    required this.draft,
    required this.busy,
    required this.canDelete,
    required this.onDelete,
    required this.onChanged,
  });

  final int index;
  final _RoomConfigDraft draft;
  final bool busy;
  final bool canDelete;
  final VoidCallback onDelete;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Room Option ${index + 1}',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              if (canDelete)
                IconButton(
                  tooltip: 'Remove room option',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: busy ? null : onDelete,
                ),
            ],
          ),
          DropdownButtonFormField<String>(
            initialValue: draft.shareType,
            decoration: const InputDecoration(labelText: 'Sharing Type'),
            items: [
              for (final e in sharingTypeOptions.entries)
                DropdownMenuItem(value: e.key, child: Text(e.value)),
            ],
            onChanged: busy
                ? null
                : (v) {
                    draft.shareType = v!;
                    onChanged();
                  },
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: draft.rentCtrl,
                  enabled: !busy,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Monthly Rent (₹)',
                  ),
                  validator: (v) {
                    final n = num.tryParse(v?.trim() ?? '');
                    return (n == null || n <= 0) ? 'Enter valid rent' : null;
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextFormField(
                  controller: draft.depositCtrl,
                  enabled: !busy,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(labelText: 'Deposit (₹)'),
                  validator: (v) {
                    final raw = v?.trim() ?? '';
                    if (raw.isEmpty) return null;
                    final n = num.tryParse(raw);
                    return (n == null || n < 0) ? 'Invalid deposit' : null;
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: draft.totalBedsCtrl,
                  enabled: !busy,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(labelText: 'Total Beds'),
                  validator: (v) {
                    final n = int.tryParse(v?.trim() ?? '');
                    if (n == null || n < 1) return 'Min 1';
                    if (n > 500) return 'Max 500';
                    return null;
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextFormField(
                  controller: draft.availableBedsCtrl,
                  enabled: !busy,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(labelText: 'Vacant Beds'),
                  validator: (v) {
                    final avail = int.tryParse(v?.trim() ?? '');
                    final total =
                        int.tryParse(draft.totalBedsCtrl.text.trim()) ?? 0;
                    if (avail == null || avail < 0) return 'Invalid';
                    if (avail > 500) return 'Max 500';
                    if (total > 0 && avail > total) return 'Max $total';
                    return null;
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: draft.bathroomType,
            decoration: const InputDecoration(labelText: 'Bathroom'),
            items: const [
              DropdownMenuItem(value: 'attached', child: Text('Attached')),
              DropdownMenuItem(value: 'shared', child: Text('Shared')),
            ],
            onChanged: busy
                ? null
                : (v) {
                    draft.bathroomType = v!;
                    onChanged();
                  },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('AC Included'),
            value: draft.acIncluded,
            onChanged: busy
                ? null
                : (v) {
                    draft.acIncluded = v;
                    onChanged();
                  },
          ),
        ],
      ),
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 14),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    ),
  );
}

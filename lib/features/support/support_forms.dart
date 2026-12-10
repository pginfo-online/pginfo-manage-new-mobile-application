import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../core/network/api_client.dart';
import 'support_data.dart';

Future<int?> showIssueForm(BuildContext context) => showModalBottomSheet<int>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  isDismissible: false,
  enableDrag: false,
  builder: (_) => const _IssueForm(),
);

Future<bool?> showDemoForm(BuildContext context) => showModalBottomSheet<bool>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  isDismissible: false,
  enableDrag: false,
  builder: (_) => const _DemoForm(),
);

class _SupportSheet extends StatelessWidget {
  const _SupportSheet({
    required this.title,
    required this.submitLabel,
    required this.formKey,
    required this.onSubmit,
    required this.saving,
    required this.error,
    required this.children,
  });
  final String title;
  final String submitLabel;
  final GlobalKey<FormState> formKey;
  final VoidCallback onSubmit;
  final bool saving;
  final String? error;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    return PopScope(
      canPop: !saving,
      child: Padding(
        padding: EdgeInsets.only(bottom: inset),
        child: SafeArea(
          top: false,
          child: Align(
            alignment: Alignment.bottomCenter,
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
                child: Form(
                  key: formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Close form',
                            onPressed: saving
                                ? null
                                : () => Navigator.of(context).pop(),
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      const Divider(),
                      const SizedBox(height: 12),
                      ...children,
                      if (error case final message?) ...[
                        const SizedBox(height: 12),
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            message,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 22),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 52),
                        ),
                        onPressed: saving ? null : onSubmit,
                        child: saving
                            ? const SizedBox.square(
                                dimension: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  semanticsLabel: 'Submitting',
                                ),
                              )
                            : Text(submitLabel),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _IssueForm extends ConsumerStatefulWidget {
  const _IssueForm();

  @override
  ConsumerState<_IssueForm> createState() => _IssueFormState();
}

class _IssueFormState extends ConsumerState<_IssueForm> {
  final _formKey = GlobalKey<FormState>();
  final _description = TextEditingController();
  final _images = <XFile>[];
  String? _requestKey;
  String? _error;
  bool _urgent = false;
  bool _saving = false;
  bool _picking = false;

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickImages() async {
    setState(() {
      _error = null;
      _picking = true;
    });
    try {
      final remaining = 3 - _images.length;
      final picker = ImagePicker();
      final files = remaining == 1
          ? [
              await picker.pickImage(
                source: ImageSource.gallery,
                imageQuality: 88,
                maxWidth: 2048,
              ),
            ].whereType<XFile>().toList()
          : await picker.pickMultiImage(
              limit: remaining,
              imageQuality: 88,
              maxWidth: 2048,
            );
      final selected = <XFile>[];
      var rejected = false;
      for (final file in files.take(remaining)) {
        if (await file.length() > supportImageBytes) {
          rejected = true;
        } else if (!_images.any((image) => image.path == file.path) &&
            !selected.any((image) => image.path == file.path)) {
          selected.add(file);
        }
      }
      if (!mounted) return;
      setState(() {
        _images.addAll(selected);
        if (selected.isNotEmpty) _requestKey = null;
        if (rejected) _error = 'Each image must be 5 MB or smaller.';
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not select images. Check your photo permissions and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _submit() async {
    if (_saving || _picking || !_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final ticket = await ref
          .read(supportApiProvider)
          .report(
            requestKey: _requestKey ??= const Uuid().v4(),
            description: _description.text.trim(),
            urgent: _urgent,
            files: _images,
          );
      if (mounted) Navigator.of(context).pop(ticket.number);
    } catch (error) {
      if (mounted) setState(() => _error = _submissionError(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => _SupportSheet(
    title: 'Report an Issue',
    submitLabel: 'Submit ticket',
    formKey: _formKey,
    onSubmit: _submit,
    saving: _saving,
    error: _error,
    children: [
      TextFormField(
        controller: _description,
        enabled: !_saving,
        minLines: 4,
        maxLines: 6,
        maxLength: 4000,
        decoration: const InputDecoration(
          labelText: 'Describe the Issue',
          alignLabelWithHint: true,
          border: OutlineInputBorder(),
        ),
        validator: (value) => (value ?? '').trim().length < 10
            ? 'Enter at least 10 characters.'
            : null,
        onChanged: (_) => _requestKey = null,
      ),
      const SizedBox(height: 8),
      Text('Upload Images', style: Theme.of(context).textTheme.titleSmall),
      const SizedBox(height: 4),
      const Text('Optional · Up to 3 JPEG, PNG or WebP images, 5 MB each'),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final file in _images)
            InputChip(
              label: Text(file.name, overflow: TextOverflow.ellipsis),
              deleteButtonTooltipMessage: 'Remove ${file.name}',
              onDeleted: _saving || _picking
                  ? null
                  : () => setState(() {
                      _images.remove(file);
                      _requestKey = null;
                    }),
            ),
          if (_images.length < 3)
            OutlinedButton.icon(
              onPressed: _saving || _picking ? null : _pickImages,
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: Text(_picking ? 'Choosing images…' : 'Add images'),
            ),
        ],
      ),
      const SizedBox(height: 8),
      SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        title: const Text('Is This Urgent?'),
        subtitle: const Text('Mark issues that need immediate attention.'),
        value: _urgent,
        onChanged: _saving
            ? null
            : (value) => setState(() {
                _urgent = value;
                _requestKey = null;
              }),
      ),
    ],
  );
}

class _DemoForm extends ConsumerStatefulWidget {
  const _DemoForm();

  @override
  ConsumerState<_DemoForm> createState() => _DemoFormState();
}

class _DemoFormState extends ConsumerState<_DemoForm> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _contact = TextEditingController();
  final _capacity = TextEditingController();
  final _dateText = TextEditingController();
  final _timeText = TextEditingController();
  DateTime? _date;
  TimeOfDay? _time;
  String? _requestKey;
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    for (final controller in [
      _name,
      _contact,
      _capacity,
      _dateText,
      _timeText,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = supportIstNow();
    final today = DateTime(now.year, now.month, now.day);
    final selected = await showDatePicker(
      context: context,
      initialDate: _date ?? today,
      currentDate: today,
      firstDate: today,
      lastDate: DateTime(today.year, today.month, today.day + 90),
    );
    if (!mounted || selected == null) return;
    _date = selected;
    _dateText.text = DateFormat.yMMMd().format(selected);
    _requestKey = null;
  }

  Future<void> _pickTime() async {
    final selected = await showTimePicker(
      context: context,
      initialTime: _time ?? const TimeOfDay(hour: 10, minute: 0),
    );
    if (!mounted || selected == null) return;
    _time = selected;
    _timeText.text = '${selected.format(context)} IST';
    _requestKey = null;
  }

  Future<void> _submit() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    final date = _date!;
    final time = _time!;
    final instant = supportDemoInstant(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    final now = DateTime.now();
    if (!instant.isAfter(now) ||
        instant.isAfter(now.add(const Duration(days: 90)))) {
      setState(() => _error = 'Choose a future date and time within 90 days.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(supportApiProvider)
          .book(
            requestKey: _requestKey ??= const Uuid().v4(),
            name: _name.text.trim(),
            contact: _contact.text.trim(),
            capacity: int.parse(_capacity.text),
            instant: instant,
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) setState(() => _error = _submissionError(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => _SupportSheet(
    title: 'Join Free Demo Session',
    submitLabel: 'Join Free Demo',
    formKey: _formKey,
    onSubmit: _submit,
    saving: _saving,
    error: _error,
    children: [
      TextFormField(
        controller: _name,
        enabled: !_saving,
        maxLength: 120,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.next,
        autofillHints: const [AutofillHints.name],
        decoration: const InputDecoration(
          labelText: 'Full Name',
          counterText: '',
          border: OutlineInputBorder(),
        ),
        onChanged: (_) => _requestKey = null,
        validator: (value) =>
            (value ?? '').trim().length < 2 ? 'Enter your full name.' : null,
      ),
      const SizedBox(height: 12),
      TextFormField(
        controller: _contact,
        enabled: !_saving,
        maxLength: 24,
        keyboardType: TextInputType.phone,
        textInputAction: TextInputAction.next,
        autofillHints: const [AutofillHints.telephoneNumber],
        decoration: const InputDecoration(
          labelText: 'Contact Number',
          counterText: '',
          border: OutlineInputBorder(),
        ),
        onChanged: (_) => _requestKey = null,
        validator: (value) =>
            RegExp(
              r'^\+?[0-9]{10,15}$',
            ).hasMatch((value ?? '').trim().replaceAll(RegExp(r'[ ()-]'), ''))
            ? null
            : 'Enter a valid contact number.',
      ),
      const SizedBox(height: 12),
      TextFormField(
        controller: _capacity,
        enabled: !_saving,
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.next,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(6),
        ],
        decoration: const InputDecoration(
          labelText: 'Number of Rooms/Beds',
          border: OutlineInputBorder(),
        ),
        onChanged: (_) => _requestKey = null,
        validator: (value) {
          final count = int.tryParse(value ?? '');
          return count == null || count < 1 || count > 100000
              ? 'Enter a number between 1 and 100,000.'
              : null;
        },
      ),
      const SizedBox(height: 12),
      TextFormField(
        controller: _dateText,
        enabled: !_saving,
        readOnly: true,
        onTap: _pickDate,
        decoration: const InputDecoration(
          labelText: 'Date',
          suffixIcon: Icon(Icons.calendar_today_outlined),
          border: OutlineInputBorder(),
        ),
        validator: (_) => _date == null ? 'Select a date.' : null,
      ),
      const SizedBox(height: 12),
      TextFormField(
        controller: _timeText,
        enabled: !_saving,
        readOnly: true,
        onTap: _pickTime,
        decoration: const InputDecoration(
          labelText: 'Time (IST)',
          suffixIcon: Icon(Icons.schedule_rounded),
          border: OutlineInputBorder(),
        ),
        validator: (_) => _time == null ? 'Select a time.' : null,
      ),
    ],
  );
}

String _submissionError(Object error) =>
    error is ApiFailure ? error.message : 'Could not submit. Please try again.';

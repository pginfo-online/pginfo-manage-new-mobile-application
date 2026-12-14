import 'package:mobile/shared/components/pg_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design_system/theme.dart';

class PgLogo extends StatelessWidget {
  const PgLogo({super.key, this.size = 38});
  final double size;

  @override
  Widget build(BuildContext context) => ClipOval(
    child: Image.asset(
      'assets/images/pginfo-logo.png',
      width: size,
      height: size,
      semanticLabel: 'PgInfo',
      cacheWidth: (size * 3).round(),
    ),
  );
}

class PgHeader extends StatelessWidget implements PreferredSizeWidget {
  const PgHeader({
    super.key,
    required this.title,
    this.actions = const [],
    this.showLogo = false,
  });
  final String title;
  final List<Widget> actions;
  final bool showLogo;

  @override
  Size get preferredSize => const Size.fromHeight(52);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      toolbarHeight: preferredSize.height,
      centerTitle: false,
      foregroundColor: Colors.white,
      scrolledUnderElevation: 0,
      flexibleSpace: DecoratedBox(
        decoration: BoxDecoration(gradient: PgTheme.headerGradient(context)),
      ),
      title: showLogo
          ? Row(
              children: [
                const PgLogo(size: 30),
                const SizedBox(width: 10),
                Flexible(child: Text(title, overflow: TextOverflow.ellipsis)),
              ],
            )
          : Text(title),
      actions: actions,
    );
  }
}

class PgPanelSwitchButton extends StatelessWidget {
  const PgPanelSwitchButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    return FilledButton.tonal(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: dark
            ? scheme.primaryContainer
            : Colors.white.withValues(alpha: 0.18),
        foregroundColor: dark ? scheme.onPrimaryContainer : Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        minimumSize: const Size(48, 40),
        tapTargetSize: MaterialTapTargetSize.padded,
        shape: const StadiumBorder(),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
    );
  }
}

class PgSkeleton extends StatelessWidget {
  const PgSkeleton({super.key, required this.height, this.width});
  final double height;
  final double? width;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: PgTheme.skeletonBase(context),
        borderRadius: BorderRadius.circular(10),
      ),
    ),
  );
}

class PgCard extends StatelessWidget {
  const PgCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
  });
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => Card(
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Padding(padding: padding, child: child),
    ),
  );
}

class PgAsync<T> extends StatelessWidget {
  const PgAsync({
    super.key,
    required this.value,
    required this.data,
    this.empty = 'Nothing here yet',
    this.retry,
    this.placeholder,
  });
  final AsyncValue<T> value;
  final Widget Function(T) data;
  final String empty;
  final VoidCallback? retry;
  final Widget? placeholder;
  @override
  Widget build(BuildContext context) => value.when(
    data: data,
    loading: () =>
        placeholder ??
        const Center(
          child: Padding(
            padding: EdgeInsets.all(32),
            child: CircularProgressIndicator(),
          ),
        ),
    error: (e, _) => Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off_outlined, size: 40),
            const SizedBox(height: 12),
            Text(e.toString(), textAlign: TextAlign.center),
            if (retry != null)
              TextButton(onPressed: retry, child: const Text('Try again')),
          ],
        ),
      ),
    ),
  );
}

class PgAddButton extends StatelessWidget {
  const PgAddButton({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return FloatingActionButton(
      heroTag: null,
      tooltip: label,
      backgroundColor: colors.primary,
      foregroundColor: colors.onPrimary,
      onPressed: onPressed,
      child: const Icon(Icons.add),
    );
  }
}

class SearchField extends StatefulWidget {
  const SearchField({
    super.key,
    this.hint = 'Search',
    this.onChanged,
    this.trailing,
    this.autofocus = false,
    this.maxLength,
  });
  final String hint;
  final ValueChanged<String>? onChanged;
  final Widget? trailing;
  final bool autofocus;
  final int? maxLength;

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField>
    with AutomaticKeepAliveClientMixin {
  final _text = TextEditingController();

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return TextField(
      controller: _text,
      autofocus: widget.autofocus,
      inputFormatters: [
        if (widget.maxLength case final limit?)
          LengthLimitingTextInputFormatter(limit),
      ],
      textInputAction: TextInputAction.search,
      onTapOutside: (_) => FocusScope.of(context).unfocus(),
      onChanged: widget.onChanged,
      decoration: InputDecoration(
        hintText: widget.hint,
        prefixIcon: const Icon(Icons.search),
        suffixIcon: ValueListenableBuilder<TextEditingValue>(
          valueListenable: _text,
          builder: (context, value, trailing) {
            if (value.text.isEmpty) return trailing ?? const SizedBox.shrink();
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Clear search',
                  onPressed: () {
                    _text.clear();
                    widget.onChanged?.call('');
                  },
                  icon: const Icon(Icons.close, size: 18),
                ),
                ?trailing,
              ],
            );
          },
          child: widget.trailing,
        ),
        suffixIconConstraints: const BoxConstraints(minHeight: 48),
      ),
    );
  }
}

class MetricCard extends StatelessWidget {
  const MetricCard({
    super.key,
    required this.label,
    required this.value,
    this.icon = Icons.trending_up,
    this.onTap,
  });
  final String label, value;
  final IconData icon;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => PgCard(
    onTap: onTap,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: Theme.of(context).colorScheme.primary),
        const SizedBox(height: 10),
        Text(
          value,
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    ),
  );
}

class PgField extends StatelessWidget {
  const PgField(
    this.label, {
    super.key,
    this.controller,
    this.keyboardType,
    this.validator,
    this.maxLines = 1,
    this.autofillHints,
    this.textCapitalization = TextCapitalization.none,
    this.textInputAction,
    this.icon,
    this.prefixText,
    this.helperText,
  });

  final String label;
  final TextEditingController? controller;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;
  final int maxLines;
  final Iterable<String>? autofillHints;
  final TextCapitalization textCapitalization;
  final TextInputAction? textInputAction;
  final IconData? icon;
  final String? prefixText;
  final String? helperText;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      autofillHints: autofillHints,
      textCapitalization: textCapitalization,
      textInputAction: textInputAction,
      maxLines: maxLines,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        prefixIcon: icon == null ? null : Icon(icon, size: 20),
        prefixText: prefixText,
        helperText: helperText,
      ),
    ),
  );
}

String? requiredText(String? value) =>
    value == null || value.trim().isEmpty ? 'Required' : null;
String? mobileValidator(String? value) =>
    RegExp(r'^[6-9][0-9]{9}$').hasMatch(value ?? '')
    ? null
    : 'Enter a valid 10-digit mobile number';
void showError(BuildContext context, Object error) => ScaffoldMessenger.of(
  context,
).showSnackBar(pgToast(ToastKind.error, content: Text(error.toString())));

void showSuccess(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
      .showSnackBar(pgToast(ToastKind.success, content: Text(message)));
}

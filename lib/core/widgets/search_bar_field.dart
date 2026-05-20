import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Full-width search input with rounded 24dp corners, a leading search icon
/// and a trailing microphone (tap to start voice input). When text is
/// present a "clear" affordance replaces the mic.
///
/// The widget is intentionally stateless about its text — wire a [controller]
/// from the parent so the search state can live in a provider.
class SearchBarField extends StatefulWidget {
  const SearchBarField({
    super.key,
    required this.controller,
    this.hintText = 'Search the fair…',
    this.onChanged,
    this.onSubmit,
    this.onMicTap,
    this.onClear,
    this.autofocus = false,
    this.enabled = true,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmit;
  final VoidCallback? onMicTap;
  final VoidCallback? onClear;
  final bool autofocus;
  final bool enabled;

  @override
  State<SearchBarField> createState() => _SearchBarFieldState();
}

class _SearchBarFieldState extends State<SearchBarField> {
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode();
    widget.controller.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTextChanged);
    _focusNode.dispose();
    super.dispose();
  }

  void _onTextChanged() {
    if (mounted) setState(() {});
  }

  void _clear() {
    widget.controller.clear();
    widget.onChanged?.call('');
    widget.onClear?.call();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hasText = widget.controller.text.isNotEmpty;

    return Semantics(
      label: 'Search',
      textField: true,
      enabled: widget.enabled,
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Row(
          children: [
            const SizedBox(width: 14),
            Icon(
              Symbols.search_rounded,
              size: 22,
              color: scheme.onSurfaceVariant,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: widget.controller,
                focusNode: _focusNode,
                autofocus: widget.autofocus,
                enabled: widget.enabled,
                style: theme.textTheme.bodyLarge,
                textInputAction: TextInputAction.search,
                onChanged: widget.onChanged,
                onSubmitted: widget.onSubmit,
                decoration: InputDecoration.collapsed(
                  hintText: widget.hintText,
                  hintStyle: theme.textTheme.bodyLarge?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                inputFormatters: [
                  // Stop pathological multi-line paste from breaking layout.
                  FilteringTextInputFormatter.deny(RegExp(r'[\n\r]')),
                ],
              ),
            ),
            if (hasText)
              _IconButton(
                icon: Symbols.close_rounded,
                tooltip: 'Clear search',
                semanticLabel: 'Clear search',
                onTap: _clear,
                color: scheme.onSurfaceVariant,
              )
            else if (widget.onMicTap != null)
              _IconButton(
                icon: Symbols.mic_rounded,
                tooltip: 'Search by voice',
                semanticLabel: 'Search by voice',
                onTap: widget.onMicTap!,
                color: scheme.primary,
              ),
            const SizedBox(width: 6),
          ],
        ),
      ),
    );
  }
}

class _IconButton extends StatelessWidget {
  const _IconButton({
    required this.icon,
    required this.onTap,
    required this.semanticLabel,
    this.tooltip,
    this.color,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String semanticLabel;
  final String? tooltip;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final button = Semantics(
      button: true,
      label: semanticLabel,
      child: SizedBox(
        height: 48,
        width: 48,
        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: Icon(icon, size: 22, color: color),
          ),
        ),
      ),
    );
    return tooltip != null ? Tooltip(message: tooltip!, child: button) : button;
  }
}

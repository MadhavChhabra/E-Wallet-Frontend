import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_ewallet/utils/theme.dart';

enum AppButtonKind { primary, secondary, danger }

/// The app's button. Pass [loading] while the action runs: the label stays put
/// and a slim bar fills in below it, so the button never changes size.
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.kind = AppButtonKind.primary,
    this.icon,
    this.loading = false,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonKind kind;
  final IconData? icon;
  final bool loading;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final child = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (loading) ...[
          SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: kind == AppButtonKind.secondary ? c.brandText : c.onBrand,
            ),
          ),
          const SizedBox(width: Space.md),
        ] else if (icon != null) ...[
          Icon(icon, size: 20),
          const SizedBox(width: Space.sm),
        ],
        Flexible(
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ],
    );

    // A busy button keeps its colour and ignores taps, rather than greying out.
    final VoidCallback? action = loading ? () {} : onPressed;

    final Widget button = switch (kind) {
      AppButtonKind.primary => FilledButton(onPressed: action, child: child),
      AppButtonKind.secondary =>
        OutlinedButton(onPressed: action, child: child),
      AppButtonKind.danger => FilledButton(
          onPressed: action,
          style: FilledButton.styleFrom(
            backgroundColor: c.dangerSoft,
            foregroundColor: c.danger,
          ),
          child: child,
        ),
    };

    return Semantics(
      liveRegion: loading,
      child: IgnorePointer(
        ignoring: loading,
        child:
            expand ? SizedBox(width: double.infinity, child: button) : button,
      ),
    );
  }
}

/// Checks a form and, if something is wrong, scrolls to the first problem so a
/// refused button never looks like it did nothing.
bool validateForm(GlobalKey<FormState> form) {
  final invalid = form.currentState!.validateGranularly();
  if (invalid.isEmpty) return true;
  double top(FormFieldState<Object?> field) =>
      (field.context.findRenderObject()! as RenderBox)
          .localToGlobal(Offset.zero)
          .dy;
  _reveal(invalid.reduce((a, b) => top(a) <= top(b) ? a : b).context);
  return false;
}

void _reveal(BuildContext context) => Scrollable.ensureVisible(
      context,
      alignment: 0.25,
      duration: Motion.of(context, Motion.base),
      curve: Motion.curve,
    );

/// Text field with its label above, so the label never disappears while typing.
class AppField extends StatefulWidget {
  const AppField({
    super.key,
    required this.label,
    this.controller,
    this.hint,
    this.helper,
    this.errorText,
    this.validator,
    this.onChanged,
    this.onSubmitted,
    this.keyboardType,
    this.textInputAction = TextInputAction.next,
    this.textCapitalization = TextCapitalization.none,
    this.autofillHints,
    this.inputFormatters,
    this.obscure = false,
    this.autofocus = false,
    this.enabled = true,
    this.maxLength,
    this.focusNode,
    this.prefixIcon,
    this.suffix,
  });

  final String label;
  final TextEditingController? controller;
  final String? hint;
  final String? helper;

  /// Error from outside the form, such as one the server returned.
  final String? errorText;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextInputType? keyboardType;
  final TextInputAction textInputAction;
  final TextCapitalization textCapitalization;
  final Iterable<String>? autofillHints;
  final List<TextInputFormatter>? inputFormatters;

  /// Hides the text and adds a show/hide button.
  final bool obscure;
  final bool autofocus;
  final bool enabled;
  final int? maxLength;
  final FocusNode? focusNode;
  final IconData? prefixIcon;
  final Widget? suffix;

  @override
  State<AppField> createState() => _AppFieldState();
}

class _AppFieldState extends State<AppField> {
  late bool _hidden = widget.obscure;

  @override
  void didUpdateWidget(AppField old) {
    super.didUpdateWidget(old);
    if (widget.errorText != null && old.errorText == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _reveal(context);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Read out as the box's own name instead.
        ExcludeSemantics(
          child: Text(
            widget.label,
            style: context.type.caption.copyWith(
              color: context.colors.ink,
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Semantics(
          label: widget.label,
          child: TextFormField(
            controller: widget.controller,
            focusNode: widget.focusNode,
            validator: widget.validator,
            onChanged: widget.onChanged,
            onFieldSubmitted: widget.onSubmitted,
            keyboardType: widget.keyboardType,
            textInputAction: widget.textInputAction,
            textCapitalization: widget.textCapitalization,
            autofillHints: widget.enabled ? widget.autofillHints : null,
            inputFormatters: [
              ...?widget.inputFormatters,
              if (widget.maxLength != null)
                LengthLimitingTextInputFormatter(widget.maxLength),
            ],
            obscureText: _hidden,
            autocorrect: !widget.obscure,
            enableSuggestions: !widget.obscure,
            autofocus: widget.autofocus,
            enabled: widget.enabled,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            style: context.type.label,
            decoration: InputDecoration(
              hintText: widget.hint,
              helperText: widget.helper,
              errorText: widget.errorText,
              prefixIcon:
                  widget.prefixIcon == null ? null : Icon(widget.prefixIcon),
              suffixIcon: _suffix(),
            ),
          ),
        ),
      ],
    );
  }

  /// Left out of the focus order, so "Next" goes to the next field.
  Widget? _suffix() {
    final suffix = widget.obscure
        ? IconButton(
            tooltip: '${_hidden ? 'Show' : 'Hide'} ${widget.label}',
            icon: Icon(
              _hidden
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
            ),
            onPressed: () => setState(() => _hidden = !_hidden),
          )
        : widget.suffix;
    if (suffix == null) return null;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      descendantsAreTraversable: false,
      child: suffix,
    );
  }
}

/// Rounded square holding an icon: the leading element of rows and actions.
class IconTile extends StatelessWidget {
  const IconTile(
    this.icon, {
    super.key,
    this.size = 44,
    this.background,
    this.foreground,
  });

  final IconData icon;
  final double size;
  final Color? background;
  final Color? foreground;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background ?? c.brandSoft,
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Icon(icon, size: size * 0.5, color: foreground ?? c.brandText),
    );
  }
}

/// Small tinted button for filling something in, such as a round amount. Its
/// label shrinks to fit, so several can share a row.
class SoftButton extends StatelessWidget {
  const SoftButton(this.label, {super.key, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: Material(
          color: context.colors.brandSoft,
          borderRadius: BorderRadius.circular(12),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            canRequestFocus: false,
            onTap: onTap,
            child: Container(
              height: 44,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: Space.xs),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  style: context.type.labelStrong.copyWith(
                    fontSize: 14,
                    color: context.colors.brandText,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

/// A tappable row: leading tile, title, supporting line, trailing widget.
/// Used for menus, accounts and pickers so every list reads the same way.
class AppRow extends StatelessWidget {
  const AppRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.selected = false,
    this.danger = false,
    this.titleLines = 2,
    this.padding = const EdgeInsets.symmetric(
      horizontal: Space.lg,
      vertical: Space.md,
    ),
  });

  final String title;
  final int titleLines;
  final String? subtitle;
  final Widget? leading;

  /// Defaults to a chevron when the row is tappable.
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool selected;
  final bool danger;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.type;
    final Widget? end = trailing ??
        (onTap == null
            ? null
            : Icon(Icons.chevron_right_rounded, color: c.inkMuted));

    return Semantics(
      selected: selected,
      button: onTap != null,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: padding,
              child: Row(
                children: [
                  if (leading != null) ...[
                    leading!,
                    const SizedBox(width: Space.md),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          title,
                          maxLines: titleLines,
                          overflow: TextOverflow.ellipsis,
                          style: danger
                              ? t.label.copyWith(color: c.danger)
                              : t.label,
                        ),
                        if (subtitle != null)
                          Text(
                            subtitle!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: t.caption,
                          ),
                      ],
                    ),
                  ),
                  if (end != null) ...[
                    const SizedBox(width: Space.md),
                    end,
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

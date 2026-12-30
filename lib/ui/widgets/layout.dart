import 'package:flutter/material.dart';
import 'package:flutter_ewallet/utils/theme.dart';

/// Centres page content and stops it stretching on tablets.
class ContentWidth extends StatelessWidget {
  const ContentWidth({super.key, required this.child, this.hugHeight = false});

  final Widget child;

  /// For bars: takes the height of [child] instead of all there is.
  final bool hugHeight;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        heightFactor: hugHeight ? 1 : null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: Space.maxContentWidth),
          child: child,
        ),
      );
}

/// Flat surface that groups related rows. Never nest one inside another.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(Space.lg),
    this.color,
  });

  /// A card whose children are full-width rows split by hairlines.
  AppCard.rows({super.key, required List<Widget> children, this.color})
      : padding = EdgeInsets.zero,
        child = Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const Divider(indent: Space.lg, endIndent: Space.lg),
              children[i],
            ],
          ],
        );

  final Widget child;
  final EdgeInsets padding;
  final Color? color;

  @override
  Widget build(BuildContext context) => Material(
        color: color ?? context.colors.surface,
        borderRadius: BorderRadius.circular(Corner.card),
        clipBehavior: Clip.antiAlias,
        child: Padding(padding: padding, child: child),
      );
}

/// Heading above a group, with an optional action on the right.
class SectionHeader extends StatelessWidget {
  const SectionHeader(
    this.title, {
    super.key,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(title, style: context.type.heading),
            ),
          ),
          if (onAction != null)
            TextButton(
                onPressed: onAction, child: Text(actionLabel ?? 'See all')),
        ],
      ),
    );
  }
}

/// Page with scrolling content and the main action pinned to the bottom, so
/// the button is always on screen, even with the keyboard open.
class FormPage extends StatelessWidget {
  const FormPage({
    super.key,
    required this.children,
    this.title,
    this.action,
    this.appBarActions,
    this.showBack = true,
    this.formKey,
  });

  final String? title;
  final List<Widget> children;

  /// Pinned under the content; usually an AppButton.
  final Widget? action;
  final List<Widget>? appBarActions;
  final bool showBack;
  final GlobalKey<FormState>? formKey;

  @override
  Widget build(BuildContext context) {
    // Its own group, or "Next" on the keyboard would jump to the button below
    // whenever that overlaps a field that has scrolled under it.
    final scroll = FocusTraversalGroup(
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(
            Space.gutter, Space.sm, Space.gutter, Space.xxl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: showBack,
        title: title == null ? null : Text(title!),
        actions: appBarActions,
      ),
      body: SafeArea(
        top: false,
        child: ContentWidth(
          child: Column(
            children: [
              Expanded(
                child: formKey == null
                    ? scroll
                    : Form(
                        key: formKey,
                        child: AutofillGroup(child: scroll),
                      ),
              ),
              if (action != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      Space.gutter, Space.md, Space.gutter, Space.lg),
                  child: action,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Title block at the top of a page that has no app-bar title.
class PageIntro extends StatelessWidget {
  const PageIntro({super.key, required this.title, this.message});

  final String title;
  final String? message;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: Space.xxl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(title, style: context.type.title),
            ),
            if (message != null) ...[
              const SizedBox(height: Space.sm),
              Text(
                message!,
                style:
                    context.type.body.copyWith(color: context.colors.inkMuted),
              ),
            ],
          ],
        ),
      );
}

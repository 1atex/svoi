part of 'main.dart';

class SheetTitle extends StatelessWidget {
  const SheetTitle(
    this.title,
    this.icon, {
    super.key,
    this.subtitle,
    this.destructive = false,
  });
  final String title;
  final IconData icon;
  final String? subtitle;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final p = appColors(context);
    final expressive = isExpressive(context);
    final tone = destructive ? p.error : p.accent;
    return Row(
      children: [
        if (expressive)
          ExpressiveEmblem(
            color: destructive ? p.errorSurface : p.selected,
            size: 44,
            child: SvoiIcon(icon, size: 22, color: tone),
          )
        else
          SurfaceIcon(icon, size: 21),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Tooltip(
                message: title,
                excludeFromSemantics: true,
                child: Text(
                  title,
                  maxLines: subtitle == null ? 3 : 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).dialogTheme.titleTextStyle,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 3),
                Text(
                  subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: p.muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    letterSpacing: 0,
                    height: 1.35,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _WindowHeader extends StatelessWidget {
  const _WindowHeader(this.title, {this.close = true});
  final Widget title;
  final bool close;
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: title),
        if (close) ...[
          const SizedBox(width: 12),
          _WindowClose(onPressed: () => Navigator.maybePop(context)),
        ],
      ],
    );
  }
}

class _WindowClose extends StatelessWidget {
  const _WindowClose({required this.onPressed, this.tooltip = 'Закрыть'});
  final VoidCallback onPressed;
  final String tooltip;
  @override
  Widget build(BuildContext context) {
    final p = appColors(context);
    final expressive = isExpressive(context);
    return IconButton(
      tooltip: tooltip,
      style: expressive
          ? IconButton.styleFrom(
              backgroundColor: p.raised,
              foregroundColor: p.muted,
              visualDensity: VisualDensity.standard,
              minimumSize: const Size.square(36),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            )
          : null,
      onPressed: onPressed,
      icon: const SvoiIcon(LucideIcons.x, size: 18),
    );
  }
}

class _SvoiDialog extends StatelessWidget {
  const _SvoiDialog({
    required this.content,
    required this.actions,
    required this.title,
    this.scrollable = false,
    this.insetPadding,
    this.showClose = false,
  });
  final Widget title;
  final Widget content;
  final List<Widget> actions;
  final bool scrollable, showClose;
  final EdgeInsets? insetPadding;

  @override
  Widget build(BuildContext context) {
    final expressive = isExpressive(context);
    if (!expressive) {
      return AlertDialog(
        title: title,
        content: content,
        actions: actions,
        scrollable: scrollable,
        insetPadding: insetPadding,
      );
    }
    final theme = Theme.of(context);
    final p = appColors(context);
    final small = MediaQuery.sizeOf(context).width < 560;
    final inset = small ? 16.0 : 22.0;
    const density = VisualDensity.standard;
    return Theme(
      data: theme.copyWith(
        filledButtonTheme: FilledButtonThemeData(
          style: theme.filledButtonTheme.style?.copyWith(
            minimumSize: const WidgetStatePropertyAll(Size(88, 42)),
            visualDensity: density,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: p.accent,
            minimumSize: const Size(0, 40),
            textStyle: const TextStyle(
              fontFamily: 'Segoe UI',
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            visualDensity: density,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ),
      ),
      child: AlertDialog(
        clipBehavior: Clip.antiAlias,
        insetPadding: insetPadding ?? EdgeInsets.all(small ? 12 : 20),
        constraints: const BoxConstraints(minWidth: 280, maxWidth: 840),
        titlePadding: EdgeInsets.fromLTRB(inset, 18, inset, 0),
        title: _WindowHeader(title, close: showClose),
        contentPadding: EdgeInsets.fromLTRB(inset, 16, inset, 18),
        content: content,
        actionsPadding: EdgeInsets.fromLTRB(inset, 0, inset, 18),
        actionsOverflowButtonSpacing: 6,
        actions: actions,
        scrollable: scrollable,
      ),
    );
  }
}

class _WindowTabs extends StatelessWidget {
  const _WindowTabs(this.items, {this.scrollable = false});
  final List<(IconData, String)> items;
  final bool scrollable;
  @override
  Widget build(BuildContext context) {
    final expressive = isExpressive(context);
    final p = appColors(context);
    final compact =
        MediaQuery.sizeOf(context).width < (items.length > 3 ? 770 : 620) ||
        MediaQuery.textScalerOf(context).scale(14) > 18;
    final scroll = scrollable || compact;
    final bar = TabBar(
      isScrollable: scroll,
      tabAlignment: scroll ? TabAlignment.start : TabAlignment.fill,
      labelPadding: EdgeInsets.symmetric(horizontal: compact ? 12 : 16),
      labelColor: p.accent,
      unselectedLabelColor: p.muted,
      indicator: expressive
          ? BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              color: p.selected,
            )
          : null,
      tabs: [
        for (final (icon, label) in items)
          Tab(
            height: expressive ? 38 : 46,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (expressive && !compact) ...[
                  SvoiIcon(icon, size: 16),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
    if (!expressive) return bar;
    return Material(
      color: p.canvas,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: const EdgeInsets.all(4), child: bar),
    );
  }
}

class _WindowNote extends StatelessWidget {
  const _WindowNote(
    this.message, {
    this.icon = LucideIcons.info,
    this.warning = false,
  });
  final String message;
  final IconData icon;
  final bool warning;
  @override
  Widget build(BuildContext context) {
    final p = appColors(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: warning ? p.tonalSurface : p.canvas,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: SvoiIcon(
              icon,
              size: 16,
              color: warning ? p.accent : p.muted,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 13,
                height: 1.45,
                color: warning ? p.ink : p.muted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> showDesktopSheet(
  BuildContext context,
  String title,
  Widget child, {
  double width = 780,
  IconData? icon,
}) => showDialog<void>(
  context: context,
  builder: (dialog) => Dialog(
    clipBehavior: Clip.antiAlias,
    insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
    backgroundColor: appColors(dialog).canvas,
    child: SizedBox(
      width: width,
      height: MediaQuery.sizeOf(dialog).height * .87,
      child: Column(
        children: [
          ColoredBox(
            color: appColors(dialog).surface,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              child: _WindowHeader(
                SheetTitle(
                  title,
                  icon ??
                      switch (child) {
                        ProfilePage _ => LucideIcons.users,
                        ScenarioManager _ => LucideIcons.layers,
                        RoutingPage _ => LucideIcons.network,
                        DnsTools _ => Icons.dns_outlined,
                        SiteCheckPanel _ => LucideIcons.globe,
                        _ => LucideIcons.slidersHorizontal,
                      },
                ),
              ),
            ),
          ),
          const Divider(),
          Expanded(child: child),
        ],
      ),
    ),
  ),
);

double _windowInset(BuildContext context) =>
    MediaQuery.sizeOf(context).width < 580 ? 14 : 22;

class _WindowActions extends StatelessWidget {
  const _WindowActions({required this.actions, this.leading});
  final List<Widget> actions;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: appColors(context).edge)),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: _windowInset(context),
          vertical: 12,
        ),
        child: Theme(
          data: theme.copyWith(
            visualDensity: VisualDensity.standard,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: OverflowBar(
            alignment: leading == null
                ? MainAxisAlignment.end
                : MainAxisAlignment.spaceBetween,
            spacing: 8,
            overflowSpacing: 6,
            overflowAlignment: OverflowBarAlignment.end,
            children: [
              ?leading,
              Wrap(
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: actions,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WindowTextPanel extends StatelessWidget {
  const _WindowTextPanel(this.text, {this.label, this.monospace = true});
  final String text;
  final String? label;
  final bool monospace;
  @override
  Widget build(BuildContext context) {
    final p = appColors(context);
    return Material(
      color: p.canvas,
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.circular(isExpressive(context) ? 18 : 12),
      child: SingleChildScrollView(
        primary: false,
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 6,
          children: [
            if (label != null)
              Text(label!, style: TextStyle(color: p.muted, fontSize: 12)),
            SelectableText(
              text,
              style: TextStyle(
                color: p.ink,
                fontFamily: monospace ? 'Consolas' : 'Segoe UI',
                fontSize: monospace ? 13 : 14,
                height: 1.55,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

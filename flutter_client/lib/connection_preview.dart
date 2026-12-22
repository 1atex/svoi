part of 'main.dart';

class ConnectionSearch extends StatelessWidget {
  const ConnectionSearch({
    super.key,
    required this.controller,
    this.focusNode,
    required this.onChanged,
    required this.onClear,
  });
  final FocusNode? focusNode;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) => ShadTheme(
    data: _buttonTheme(context),
    child: Semantics(
      label: 'Поиск серверов',
      child: LayoutBuilder(
        builder: (context, bounds) => CallbackShortcuts(
          bindings: {
            if (controller.text.isNotEmpty)
              const SingleActivator(LogicalKeyboardKey.escape): onClear,
          },
          child: ShadInput(
            focusNode: focusNode,
            key: const ValueKey('desktop-server-search'),
            controller: controller,
            onChanged: onChanged,
            placeholder: Text(
              bounds.maxWidth <
                      MediaQuery.textScalerOf(context)
                          .scale(isExpressive(context) ? 381 : 315)
                  ? 'Найти сервер'
                  : 'Найти сервер, страну или протокол',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            padding: EdgeInsets.symmetric(
              horizontal: 12,
              vertical: MediaQuery.textScalerOf(context).scale(14) > 18
                  ? 8
                  : 12,
            ),
            leading: const SizedBox(
              width: 24,
              height: 20,
              child: Center(child: SvoiIcon(LucideIcons.search, size: 17)),
            ),
            trailing: controller.text.isEmpty
                ? (isExpressive(context) &&
                          focusNode != null &&
                          bounds.maxWidth >=
                              MediaQuery.textScalerOf(context).scale(245)
                      ? const _SearchShortcut(inset: 0)
                      : null)
                : SizedBox(
                    width: 28,
                    height: 24,
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      tooltip: 'Очистить поиск',
                      onPressed: onClear,
                      icon: const SvoiIcon(LucideIcons.x, size: 16),
                    ),
                  ),
          ),
        ),
      ),
    ),
  );
}

class ConnectionPreviewPane extends StatefulWidget {
  const ConnectionPreviewPane({
    super.key,
    required this.c,
    required this.view,
    required this.selection,
    required this.surface,
    required this.tone,
    required this.toggle,
    required this.action,
    required this.pending,
    required this.controls,
    required this.activeName,
    required this.server,
  });
  final SvoiController c;
  final ConnectionView view;
  final Color surface, tone;
  final Widget selection, controls;
  final VoidCallback? toggle;
  final String action, activeName;
  final bool pending;
  final ServerEntry? server;

  @override
  State<ConnectionPreviewPane> createState() => _ConnectionPreviewPaneState();
}

class _ConnectionPreviewPaneState extends State<ConnectionPreviewPane> {
  static const _expandedKey = ValueKey('connection-dial-compact');
  bool expanded = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    expanded =
        PageStorage.maybeOf(context)
                ?.readState(context, identifier: _expandedKey)
            as bool? ??
        expanded;
  }

  final _scroll = ScrollController();
  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ConnectionPreviewPane(
      :c,
      :view,
      :selection,
      :surface,
      :tone,
      :controls,
      :toggle,
      :action,
      :pending,
      :activeName,
      :server,
    ) = widget;
    final p = appColors(context);
    final expressive = isExpressive(context);
    final checking = view.phase == 'checking';
    final showPhaseInDial =
        expressive &&
        !p.halloween &&
        const {'starting', 'switching', 'stopping'}.contains(view.phase);
    final showCheck =
        expressive &&
        view.running &&
        !view.switching &&
        (checking ||
            (view.error.isNotEmpty &&
                view.failure == UserFailure.internetUnconfirmed));
    Widget block(
      Widget child, {
      bool first = false,
      bool summary = false,
      bool last = false,
      double vertical = 0,
    }) {
      if (!expressive) return child;
      return Material(
        key: first
            ? const ValueKey('vpn-dial-panel')
            : summary
            ? const ValueKey('vpn-server-panel')
            : null,
        animationDuration: connectionMotion(context),
        color: (first || summary) ? surface : p.surface,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(
            first
                ? 34
                : summary
                ? 0
                : 6,
          ),
          bottom: Radius.circular(
            first
                ? 0
                : last
                ? 26
                : 6,
          ),
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 14, vertical: vertical),
          child: child,
        ),
      );
    }

    final separator = expressive
        ? const SizedBox(height: 3)
        : const Divider(height: 1);
    final power = block(
      RepaintBoundary(
        child: AnimatedPadding(
          duration: connectionMotion(context),
          curve: Curves.easeOutCubic,
          padding: EdgeInsets.symmetric(
            vertical: expressive ? (expanded ? 4 : 14) : 20,
          ),
          child: Center(
            child: AnimatedContainer(
              duration: connectionMotion(context),
              curve: Curves.easeOutCubic,
              height: expanded && expressive ? 146 : 188,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: ConnectionArrival(
                  tone: tone,
                  running: view.running,
                  busy: view.switching,
                  session: DateTime.tryParse(
                    c.connection.value['startedAt']?.toString() ?? '',
                  ),
                  foreground: c.visible,
                  child: ConnectionDial(
                    activeTone: tone,
                    busyLabel: showPhaseInDial ? view.title : null,
                    running: view.running,
                    verified: view.verified,
                    busy: view.switching,
                    onPressed: toggle,
                    hint: view.switching ? view.title : action,
                    startedAt: DateTime.tryParse(
                      c.connection.value['startedAt']?.toString() ?? '',
                    ),
                    foreground: c.visible,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      first: true,
    );
    final content = SingleChildScrollView(
      controller: _scroll,
      key: const PageStorageKey('connection-preview-pane'),
      padding: expressive
          ? const EdgeInsets.only(bottom: 12)
          : const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!expressive) power,
          SizedBox(height: expressive ? 0 : 8),
          block(
            Padding(
              padding: EdgeInsets.fromLTRB(
                expressive ? 5 : 0,
                expressive ? 0 : 12,
                0,
                expressive ? 20 : 16,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AnimatedSwitcher(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 300),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, .18),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    ),
                    child: KeyedSubtree(
                      key: ValueKey(
                        '${server?.id}-${server?.protocol}-$pending',
                      ),
                      child: selection,
                    ),
                  ),
                  if (pending) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Сейчас: $activeName',
                      style: TextStyle(fontSize: 12, color: p.muted),
                    ),
                    const SizedBox(height: 10),
                    controls,
                  ],
                ],
              ),
            ),
            summary: true,
          ),
          separator,
          if (!expressive) const SizedBox(height: 8),
          AnimatedSize(
            duration: connectionMotion(context),
            alignment: Alignment.topCenter,
            child: showCheck
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        const SizedBox(width: 14),
                        SvoiIcon(
                          checking
                              ? LucideIcons.globe
                              : LucideIcons.circleAlert,
                          size: 16,
                          color: checking ? p.muted : p.accent,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            checking
                                ? 'Проверяем интернет…'
                                : UserFailure.internetUnconfirmed.title,
                            style: TextStyle(fontSize: 12, color: p.ink),
                          ),
                        ),
                        TextButton(
                          key: const ValueKey('vpn-retry-check'),
                          onPressed: checking || c.busy.value ? null : c.check,
                          child: const Text('Проверить'),
                        ),
                      ],
                    ),
                  )
                : view.needsStatus && !showPhaseInDial
                ? Padding(
                    padding: const EdgeInsets.only(top: 12, bottom: 8),
                    child: Column(
                      children: [
                        Text(
                          view.title,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          view.detail,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            color: p.muted,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          block(PublicIPLine(c: c), vertical: 10),
          if (!expressive) const SizedBox(height: 8),
          separator,
          block(
            Theme(
              data: Theme.of(context)
                  .copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                initiallyExpanded: expanded,
                onExpansionChanged: (value) {
                  PageStorage.maybeOf(context)
                      ?.writeState(context, value, identifier: _expandedKey);
                  setState(() => expanded = value);
                  if (!value && _scroll.hasClients) {
                    if (MediaQuery.disableAnimationsOf(context)) {
                      _scroll.jumpTo(0);
                    } else {
                      _scroll.animateTo(
                        0,
                        duration: connectionMotion(context),
                        curve: Curves.easeOutCubic,
                      );
                    }
                  }
                },
                key: const PageStorageKey('connection-parameters'),
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(top: 8, bottom: 16),
                iconColor: p.accent,
                collapsedIconColor: p.muted,
                title: Text(
                  'Параметры подключения',
                  style: TextStyle(
                    fontSize: expressive ? 15 : 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '${coreLabel(c.connection.value['core'] as String?)} · ${modeLabel(c.mode.value, Map<String, dynamic>.from(c.preferences.value['routing'] ?? {}))}',
                    style: TextStyle(fontSize: 12, color: p.muted),
                  ),
                ),
                children: [
                  if (!expressive) ...[
                    Align(
                      alignment: Alignment.centerRight,
                      child: ScenarioLauncher(c: c),
                    ),
                    const SizedBox(height: 12),
                  ],
                  ModePicker(c: c, concise: true),
                ],
              ),
            ),
            last: true,
          ),
          if (!expressive) const Divider(height: 1),
          const SizedBox(height: 12),
          if (expressive) ...[
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 4,
              runSpacing: 4,
              children: [
                ScenarioLauncher(c: c),
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: p.muted),
                  onPressed: () => showDiagnostics(context, c),
                  icon: const SvoiIcon(LucideIcons.activity, size: 16),
                  label: const Text('Диагностика'),
                ),
              ],
            ),
          ] else ...[
            if (view.running)
              ShadButton.ghost(
                expands: true,
                enabled: !c.busy.value && !c.checking.value,
                onPressed: c.busy.value || c.checking.value ? null : c.check,
                leading: const SvoiIcon(LucideIcons.refreshCw, size: 16),
                child: Text(
                  c.checking.value
                      ? 'Проверяем интернет…'
                      : 'Проверить интернет',
                  style: const TextStyle(fontSize: 13),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ShadButton.ghost(
              expands: true,
              onPressed: () => showDiagnostics(context, c),
              leading: const SvoiIcon(LucideIcons.activity, size: 16),
              child: const Text(
                'Подробнее о соединении',
                style: TextStyle(fontSize: 13),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ],
      ),
    );
    return ShadTheme(
      data: _buttonTheme(context),
      child: !expressive
          ? content
          : Padding(
              padding: const EdgeInsets.fromLTRB(2, 16, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  power,
                  Expanded(child: content),
                ],
              ),
            ),
    );
  }
}

class _SearchShortcut extends StatelessWidget {
  const _SearchShortcut({this.inset = 14});
  final double inset;
  @override
  Widget build(BuildContext context) {
    final p = appColors(context);
    return Padding(
      padding: EdgeInsets.only(right: inset),
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1.5),
          decoration: BoxDecoration(
            border: Border.all(color: p.edge),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            Platform.isMacOS ? '⌘ F' : 'Ctrl F',
            style: TextStyle(
              color: p.muted,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

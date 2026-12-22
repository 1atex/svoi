part of 'main.dart';

Map<String, dynamic> subscriptionMetadata(Map<String, dynamic> source) =>
    Map<String, dynamic>.from(source['metadata'] as Map? ?? const {});

String subscriptionDisplayName(Map<String, dynamic> source) {
  final name = source['name']?.toString() ?? 'Подписка';
  final title = subscriptionMetadata(source)['title']?.toString() ?? '';
  return title.isNotEmpty && name == source['host'] ? title : name;
}

String subscriptionBytes(num bytes) {
  const units = ['Б', 'КиБ', 'МиБ', 'ГиБ', 'ТиБ', 'ПиБ'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  return '${value.toStringAsFixed(unit == 0 ? 0 : 1)} ${units[unit]}';
}

String subscriptionTraffic(Map<String, dynamic> m, {bool compact = false}) {
  final up = m['upload'] as num?, down = m['download'] as num?;
  final total = m['total'] as num?;
  if (up == null && down == null && total == null) return '';
  final used = up == null && down == null
      ? 'Расход не указан'
      : '${compact ? '' : 'Использовано '}${subscriptionBytes((up ?? 0) + (down ?? 0))}';
  if (total != null && total > 0) {
    return up == null && down == null
        ? 'Лимит ${subscriptionBytes(total)}'
        : '$used из ${subscriptionBytes(total)}';
  }
  return '$used · ${total == null ? 'лимит не указан' : 'без лимита'}';
}

String subscriptionExpiry(Map<String, dynamic> m, {DateTime? now}) {
  final seconds = m['expire'] as num?;
  if (seconds == null) return '';
  if (seconds == 0) return 'Без даты окончания';
  final end = DateTime.fromMillisecondsSinceEpoch(seconds.toInt() * 1000);
  final stamp =
      '${end.day.toString().padLeft(2, '0')}.${end.month.toString().padLeft(2, '0')}.${end.year}';
  return end.isAfter(now ?? DateTime.now()) ? 'До $stamp' : 'Истекла $stamp';
}

Uri? subscriptionLink(String value) {
  if (value.length > 2048 || RegExp(r'[\s\\]').hasMatch(value)) return null;
  final uri = Uri.tryParse(value);
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty) {
    return null;
  }
  return uri;
}

class SubscriptionLink extends StatelessWidget {
  const SubscriptionLink({super.key, required this.label, required this.url});
  final String label, url;
  @override
  Widget build(BuildContext context) {
    final uri = subscriptionLink(url);
    if (uri == null) return const SizedBox.shrink();
    return Tooltip(
      message: uri.toString(),
      child: TextButton.icon(
        style: isExpressive(context)
            ? TextButton.styleFrom(
                visualDensity: VisualDensity.standard,
                minimumSize: const Size(0, 34),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                foregroundColor: appColors(context).ink,
                backgroundColor: appColors(context).raised,
                iconColor: appColors(context).accent,
              )
            : null,
        onPressed: () async {
          try {
            await windowChannel.invokeMethod<void>(
              'openExternal',
              uri.toString(),
            );
          } catch (_) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Не удалось открыть ссылку в браузере.'),
                ),
              );
            }
          }
        },
        icon: const SvoiIcon(LucideIcons.arrowUpRight, size: 14),
        label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
    );
  }
}

String subscriptionUpdated(Map<String, dynamic> source) {
  final fetched = DateTime.tryParse(
    source['report']?['fetchedAt']?.toString() ?? '',
  )?.toLocal();
  if (fetched == null) return '';
  String two(int n) => n.toString().padLeft(2, '0');
  return 'Обновлено ${two(fetched.day)}.${two(fetched.month)} · ${two(fetched.hour)}:${two(fetched.minute)}';
}

class SubscriptionHeader extends StatelessWidget {
  const SubscriptionHeader({
    super.key,
    required this.name,
    required this.source,
    required this.count,
    required this.collapsed,
    required this.onToggle,
    this.onRefresh,
    this.onProbe,
    this.onDetails,
    this.refreshing = false,
    this.refreshError,
    this.onCancelRefresh,
    this.availabilityNote,
    this.reorderHandle,
    this.motion,
    this.onInspect,
  });
  final String name;
  final Map<String, dynamic>? source;
  final int count;
  final bool collapsed;
  final VoidCallback onToggle;
  final VoidCallback? onRefresh, onProbe, onDetails;
  final bool refreshing;
  final String? refreshError;
  final VoidCallback? onCancelRefresh;
  final String? availabilityNote;
  final Widget? reorderHandle;
  final ValueListenable<({Set<String> ids, bool added})?>? motion;
  final VoidCallback? onInspect;

  @override
  Widget build(BuildContext context) {
    final p = appColors(context);
    final expressive = isExpressive(context);
    final tight =
        MediaQuery.sizeOf(context).height < 650 &&
        MediaQuery.textScalerOf(context).scale(14) > 18;
    final updated = source == null ? '' : subscriptionUpdated(source!);
    final m = source == null
        ? <String, dynamic>{}
        : subscriptionMetadata(source!);
    final caption = [
      if (refreshing) 'Обновляем… Сохранённые серверы доступны',
      updated,
      if (m['updateHours'] != null)
        'Интервал провайдера: ${m['updateHours']} ч',
    ].where((s) => s.isNotEmpty).join(' · ');
    final inline =
        expressive && MediaQuery.textScalerOf(context).scale(14) <= 18;
    final announcement = m['announcement']?.toString().trim() ?? '';
    final counter = Tooltip(
      message: 'Серверов в списке: $count',
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: expressive ? 0 : 8,
          vertical: 3,
        ),
        margin: EdgeInsets.symmetric(horizontal: expressive ? 2 : 4),
        decoration: expressive
            ? null
            : BoxDecoration(
                color: p.ink.withValues(alpha: .05),
                borderRadius: BorderRadius.circular(8),
              ),
        child: Text(
          expressive ? '·  $count' : '$count',
          style: TextStyle(
            fontSize: expressive ? 13 : 12,
            color: p.muted,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
    final arrow = AnimatedRotation(
      turns: collapsed ? -.25 : 0,
      duration: connectionMotion(context),
      curve: Curves.easeOutCubic,
      child: SvoiIcon(
        LucideIcons.chevronDown,
        size: expressive ? 17 : 15,
        color: p.muted,
      ),
    );
    final title = InkWell(
      onTap: onToggle,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            ?reorderHandle,
            arrow,
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Tooltip(
                          message: inline && caption.isNotEmpty
                              ? '$name\n$caption'
                              : name,
                          excludeFromSemantics: true,
                          child: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      if (!tight) ...[const SizedBox(width: 4), counter],
                      if (expressive && announcement.isNotEmpty)
                        IconButton(
                          tooltip: 'Сообщение провайдера: $announcement',
                          onPressed: onDetails,
                          icon: SvoiIcon(
                            LucideIcons.messageSquare,
                            size: 15,
                            color: p.muted,
                          ),
                        ),
                    ],
                  ),
                  if (!inline &&
                      caption.isNotEmpty &&
                      ((!tight && !(collapsed && expressive)) || refreshing))
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Tooltip(
                        message: caption,
                        child: Text(
                          caption,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: appColors(context).muted,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    final buttons = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (tight) counter,
        if (source?['remote'] == true)
          SubscriptionRefreshButton(
            key: ValueKey(source?['id']),
            name: name,
            busy: refreshing,
            failed: refreshError != null,
            onRefresh: onRefresh,
            onCancel: onCancelRefresh,
          ),
        if (source != null)
          IconButton(
            tooltip: 'Проверить задержку подписки',
            onPressed: onProbe,
            icon: const SvoiIcon(LucideIcons.activity, size: 16),
          ),
        if (onInspect != null)
          IconButton(
            tooltip: 'Инфраструктура',
            onPressed: onInspect,
            icon: SvoiIcon(
              LucideIcons.network,
              size: 16,
              color: expressive ? p.muted : p.accent,
            ),
          ),
        if (source != null)
          IconButton(
            tooltip: 'Настройки подписки',
            onPressed: onDetails,
            icon: const SvoiIcon(LucideIcons.ellipsis, size: 18),
          ),
      ],
    );
    return SubscriptionMotion(
      key: ValueKey(source?['id']),
      motion: motion,
      sourceId: source?['id']?.toString(),
      refreshing: refreshing,
      collapsed: collapsed,
      child: Theme(
        data: Theme.of(context).copyWith(
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          iconButtonTheme: IconButtonThemeData(
            style: IconButton.styleFrom(
              minimumSize: const Size(32, 32),
              padding: const EdgeInsets.all(6),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              foregroundColor: appColors(context).muted,
            ),
          ),
          textButtonTheme: TextButtonThemeData(
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 32),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        ),
        child: Padding(
          padding: EdgeInsets.only(
            top: 4,
            bottom: isExpressive(context) && !collapsed ? 2 : 4,
          ),
          child: Material(
            animationDuration: connectionMotion(context),
            color: source == null
                ? Colors.transparent
                : isExpressive(context)
                ? p.surface
                : p.brightness == Brightness.light
                ? p.surface
                : Color.lerp(p.canvas, p.surface, .48),
            shape: RoundedRectangleBorder(
              borderRadius: isExpressive(context)
                  ? BorderRadius.vertical(
                      top: const Radius.circular(18),
                      bottom: Radius.circular(collapsed ? 18 : 5),
                    )
                  : BorderRadius.circular(12),
              side: source == null || isExpressive(context)
                  ? BorderSide.none
                  : BorderSide(color: Color.lerp(p.canvas, p.edge, .68)!),
            ),
            child: Padding(
              padding: source == null
                  ? EdgeInsets.zero
                  : EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: tight
                          ? 5
                          : expressive
                          ? 8
                          : 10,
                    ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LayoutBuilder(
                    builder: (context, bounds) =>
                        bounds.maxWidth < (onInspect == null ? 400 : 480) ||
                            (MediaQuery.textScalerOf(context).scale(14) > 19 &&
                                bounds.maxWidth < 590)
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              title,
                              Align(
                                alignment: Alignment.centerRight,
                                child: buttons,
                              ),
                            ],
                          )
                        : Row(
                            children: [
                              Expanded(child: title),
                              if (inline &&
                                  (refreshing || updated.isNotEmpty) &&
                                  !collapsed &&
                                  bounds.maxWidth >=
                                      MediaQuery.textScalerOf(context)
                                          .scale(540))
                                ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxWidth: bounds.maxWidth * .36,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.only(right: 10),
                                    child: Tooltip(
                                      message: caption,
                                      child: Text(
                                        refreshing
                                            ? 'Обновляем… Сохранённые серверы доступны'
                                            : updated,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: p.muted,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              buttons,
                            ],
                          ),
                  ),
                  if (source != null)
                    SubscriptionSummary(source: source!, onDetails: onDetails),
                  if (availabilityNote != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6, left: 4),
                      child: Text(
                        availabilityNote!,
                        style: TextStyle(
                          color: appColors(context).muted,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  if (refreshError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6, left: 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              refreshError!.split('. ').first,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color:
                                    refreshError!.startsWith(
                                      'Обновление остановлено',
                                    )
                                    ? appColors(context).muted
                                    : appColors(context).error,
                                fontSize: 12,
                                height: 1.4,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Что делать с обновлением подписки',
                            onPressed: () => showDialog<void>(
                              context: context,
                              builder: (dialog) => _SvoiDialog(
                                scrollable: true,
                                title: const SheetTitle(
                                  'Обновление подписки',
                                  LucideIcons.refreshCw,
                                ),
                                content: Text(refreshError!),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(dialog),
                                    child: const Text('Понятно'),
                                  ),
                                ],
                              ),
                            ),
                            icon: const SvoiIcon(LucideIcons.info, size: 16),
                          ),
                          TextButton(
                            onPressed: onRefresh,
                            child: const Text('Повторить'),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _QuotaProgress extends StatelessWidget {
  const _QuotaProgress({
    required this.used,
    required this.total,
    this.compact = false,
  });
  final num used, total;
  final bool compact;
  @override
  Widget build(BuildContext context) {
    final p = appColors(context), expressive = isExpressive(context);
    final usage = (used / total).clamp(0.0, 1.0);
    final tone = usage >= 1
        ? p.error
        : !expressive || usage >= .9
        ? p.accent
        : compact
        ? p.muted
        : p.secondaryAccent;
    Widget bar(double value) => LinearProgressIndicator(
      value: value,
      minHeight: compact ? 3 : (expressive ? 8 : 5),
      backgroundColor: p.edge,
      borderRadius: BorderRadius.circular(compact ? 3 : 6),
      color: tone,
    );
    if (!expressive || MediaQuery.disableAnimationsOf(context)) {
      return bar(usage);
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: usage, end: usage),
      duration: connectionMotion(context),
      curve: Curves.easeOutCubic,
      builder: (_, value, _) => bar(value),
    );
  }
}

class SubscriptionTrafficBar extends StatelessWidget {
  const SubscriptionTrafficBar({super.key, required this.metadata});
  final Map<String, dynamic> metadata;
  @override
  Widget build(BuildContext context) {
    final m = metadata;
    final total = m['total'] as num?;
    final hasUsage = m['upload'] != null || m['download'] != null;
    final used = (m['upload'] as num? ?? 0) + (m['download'] as num? ?? 0);
    final text =
        '${hasUsage ? subscriptionBytes(used) : 'Расход не указан'} / ${total == null
            ? '?'
            : total == 0
            ? '∞'
            : subscriptionBytes(total)}';
    final exhausted = total != null && total > 0 && hasUsage && used >= total;
    final full =
        '${subscriptionTraffic(m)}${exhausted ? ' · Лимит исчерпан' : ''}';
    return Tooltip(
      message: full,
      child: Semantics(
        label: 'Трафик подписки',
        value: full,
        child: ExcludeSemantics(
          child: LayoutBuilder(
            builder: (context, bounds) {
              final p = appColors(context);
              final expressive = isExpressive(context);
              final usage = Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  color: p.muted,
                  fontWeight: FontWeight.w400,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              );
              if (!hasUsage || total == null || total <= 0) return usage;
              final meter = _QuotaProgress(
                used: used,
                total: total,
                compact: true,
              );
              final percent = Text(
                '${(100 * used / total).clamp(0, 100).toStringAsFixed(0)}%',
                style: TextStyle(
                  fontSize: 12,
                  color: !expressive
                      ? p.muted
                      : exhausted
                      ? p.error
                      : used >= total * .9
                      ? p.accent
                      : p.muted,
                  fontWeight: expressive ? FontWeight.w500 : null,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              );
              if (bounds.maxWidth <
                  MediaQuery.textScalerOf(context).scale(270)) {
                return Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: usage),
                        percent,
                      ],
                    ),
                    const SizedBox(height: 6),
                    meter,
                  ],
                );
              }
              return Row(
                children: [
                  usage,
                  const SizedBox(width: 12),
                  Expanded(child: meter),
                  const SizedBox(width: 10),
                  percent,
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class SubscriptionSummary extends StatelessWidget {
  const SubscriptionSummary({super.key, required this.source, this.onDetails});
  final Map<String, dynamic> source;
  final VoidCallback? onDetails;
  @override
  Widget build(BuildContext context) {
    final m = subscriptionMetadata(source);
    final expiry = subscriptionExpiry(m);
    final hasTraffic = subscriptionTraffic(m).isNotEmpty;
    final announcement = isExpressive(context)
        ? ''
        : m['announcement']?.toString() ?? '';
    if (!hasTraffic &&
        expiry.isEmpty &&
        announcement.isEmpty &&
        m['routingStatus'] == null) {
      return const SizedBox.shrink();
    }
    final date = Text(
      expiry,
      style: TextStyle(
        fontSize: 12,
        color: expiry.startsWith('Истекла')
            ? Theme.of(context).colorScheme.error
            : appColors(context).muted,
      ),
    );
    return Padding(
      padding: EdgeInsets.only(top: isExpressive(context) ? 0 : 5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hasTraffic || expiry.isNotEmpty || m['routingStatus'] != null)
            Row(
              children: [
                if (m['routingStatus'] != null)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: IconButton(
                      tooltip: 'Маршрутизация Happ не применена. Открыть сведения о подписке',
                      onPressed: onDetails,
                      style: IconButton.styleFrom(
                        minimumSize: const Size(32, 32),
                        padding: EdgeInsets.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: SvoiIcon(
                        LucideIcons.info,
                        size: 16,
                        color: appColors(context).accent,
                      ),
                    ),
                  ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, bounds) {
                      final bar = SubscriptionTrafficBar(metadata: m);
                      if (!hasTraffic) return date;
                      if (expiry.isEmpty) return bar;
                      return bounds.maxWidth < 470 ||
                              bounds.maxWidth <
                                  MediaQuery.textScalerOf(context).scale(430)
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [bar, const SizedBox(height: 6), date],
                            )
                          : Row(
                              children: [
                                Expanded(child: bar),
                                const SizedBox(width: 12),
                                date,
                              ],
                            );
                    },
                  ),
                ),
              ],
            ),
          if (announcement.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Tooltip(
                message: 'Сообщение провайдера: $announcement',
                child: InkWell(
                  onTap: onDetails,
                  borderRadius: BorderRadius.circular(7),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        SvoiIcon(
                          LucideIcons.messageSquare,
                          size: 14,
                          color: appColors(context).muted,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            announcement,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: appColors(context).muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class SubscriptionDetails extends StatelessWidget {
  const SubscriptionDetails({super.key, required this.source});
  final Map<String, dynamic> source;
  @override
  Widget build(BuildContext context) {
    final m = subscriptionMetadata(source);
    if (m.isEmpty) return const SizedBox.shrink();
    final p = appColors(context), expressive = isExpressive(context);
    final traffic = subscriptionTraffic(m, compact: true),
        expiry = subscriptionExpiry(m);
    final total = m['total'] as num?;
    final hasUsage = m['upload'] != null || m['download'] != null;
    final used = (m['upload'] as num? ?? 0) + (m['download'] as num? ?? 0);
    final hints = Map<String, dynamic>.from(m['hints'] as Map? ?? const {});
    final title = m['title']?.toString().trim() ?? '';
    final hasTitle =
        title.isNotEmpty && title != subscriptionDisplayName(source);
    final hours = m['updateHours'];
    final links = <Widget>[
      for (final (label, key) in [
        ('Поддержка', 'supportUrl'),
        ('Личный кабинет', 'webUrl'),
        (m['infoButtonText']?.toString() ?? 'Подробнее', 'infoUrl'),
        ('Продлить', 'renewUrl'),
      ])
        if (m[key] is String && subscriptionLink(m[key]) != null)
          SubscriptionLink(label: label, url: m[key]),
    ];
    final stats = <Widget>[
      if (traffic.isNotEmpty)
        _SubscriptionStat(
          icon: LucideIcons.gauge,
          label: 'Трафик',
          primary: true,
          value: traffic,
          footer: total != null && total > 0 && hasUsage
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _QuotaProgress(used: used, total: total),
                    const SizedBox(height: 6),
                    Text(
                      used >= total
                          ? 'Лимит трафика исчерпан'
                          : 'Осталось ${subscriptionBytes(total - used)}',
                      style: TextStyle(
                        fontSize: 12,
                        color: used >= total ? p.error : p.muted,
                      ),
                    ),
                  ],
                )
              : null,
        ),
      if (expiry.isNotEmpty)
        _SubscriptionStat(
          icon: LucideIcons.calendarDays,
          label: 'Срок действия',
          value: expiry,
          error: expiry.startsWith('Истекла'),
        ),
      if (hours != null)
        _SubscriptionStat(
          icon: LucideIcons.refreshCw,
          label: 'Обновление',
          value: hours == 1 ? 'Каждый час' : 'Раз в $hours ч',
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (stats.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: LayoutBuilder(
              builder: (context, box) {
                final stack =
                    box.maxWidth <
                    stats.length *
                        205 *
                        MediaQuery.textScalerOf(context).scale(14) /
                        14;
                if (stack) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 4,
                    children: stats,
                  );
                }
                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 6,
                    children: [for (final stat in stats) Expanded(child: stat)],
                  ),
                );
              },
            ),
          ),
        if (hasTitle ||
            m['announcement'] != null ||
            m['infoText'] != null ||
            links.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _LibraryPanel(
              child: Padding(
                padding: EdgeInsets.all(expressive ? 16 : 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 10,
                  children: [
                    if (hasTitle ||
                        m['announcement'] != null ||
                        m['infoText'] != null)
                      Row(
                        children: [
                          SvoiIcon(
                            LucideIcons.messageSquare,
                            size: 16,
                            color: p.accent,
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              hasTitle ? title : 'Сообщение провайдера',
                              style: TextStyle(
                                color: p.muted,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    for (final key in ['announcement', 'infoText'])
                      if (m[key] != null)
                        SelectableText(
                          m[key].toString(),
                          style: TextStyle(
                            color: p.ink,
                            fontSize: 14,
                            height: 1.45,
                          ),
                        ),
                    if (links.isNotEmpty)
                      Wrap(spacing: 8, runSpacing: 6, children: links),
                  ],
                ),
              ),
            ),
          ),
        if (m['routingStatus'] != null) ...[
          const Text(
            'Маршрутизация Happ не применена',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            'Этот заголовок — отдельный профиль Happ. Правила внутри полных конфигураций Xray сохраняются. Конвертация профиля Happ пока не поддерживается.',
            style: TextStyle(fontSize: 12, color: p.muted),
          ),
          if (m['routing'] != null)
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text(
                'Посмотреть профиль Happ',
                style: TextStyle(fontSize: 13),
              ),
              children: [
                SelectableText(
                  const JsonEncoder.withIndent('  ').convert(m['routing']),
                  style: const TextStyle(fontSize: 12, fontFamily: 'Consolas'),
                ),
              ],
            ),
          const SizedBox(height: 12),
        ],
        if (hints.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _LibraryPanel(
              child: ExpansionTile(
                dense: true,
                tilePadding: const EdgeInsets.symmetric(horizontal: 16),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                shape: const Border(),
                collapsedShape: const Border(),
                leading: SvoiIcon(
                  LucideIcons.slidersHorizontal,
                  size: 16,
                  color: p.muted,
                ),
                title: const Text(
                  'Параметры провайдера',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                ),
                expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Адрес проверки используется, если это включено в настройках задержки. Остальные подсказки не меняют настройки HWID или интерфейса.',
                    style: TextStyle(fontSize: 12, color: p.muted),
                  ),
                  const SizedBox(height: 8),
                  for (final entry in hints.entries)
                    SelectableText(
                      '${entry.key}: ${entry.value}',
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.6,
                        fontFamily: 'Consolas',
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _SubscriptionStat extends StatelessWidget {
  const _SubscriptionStat({
    required this.icon,
    required this.label,
    required this.value,
    this.primary = false,
    this.error = false,
    this.footer,
  });
  final IconData icon;
  final String label, value;
  final bool primary, error;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final p = appColors(context);
    final accent = primary && isExpressive(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: accent ? p.tonalSurface : p.canvas,
        borderRadius: BorderRadius.circular(isExpressive(context) ? 18 : 12),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Row(
              children: [
                SvoiIcon(icon, size: 16, color: accent ? p.accent : p.muted),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(fontSize: 13, color: p.muted),
                  ),
                ),
              ],
            ),
            Text(
              value,
              style: TextStyle(
                color: error ? p.error : p.ink,
                fontSize: 18,
                fontWeight: FontWeight.w600,
                height: 1.25,
                letterSpacing: -.2,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            ?footer,
          ],
        ),
      ),
    );
  }
}

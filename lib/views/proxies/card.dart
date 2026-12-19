import 'package:bett_box/common/common.dart';
import 'package:bett_box/enum/enum.dart';
import 'package:bett_box/models/models.dart';
import 'package:bett_box/providers/providers.dart';
import 'package:bett_box/state.dart';
import 'package:bett_box/views/proxies/actions.dart';
import 'package:bett_box/views/proxies/common.dart';
import 'package:bett_box/views/proxies/list.dart';
import 'package:bett_box/views/proxies/tab.dart';
import 'package:bett_box/widgets/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

final _proxyIconMatchersProvider = Provider.autoDispose<List<(RegExp, String)>>(
  (ref) {
    final iconMap = ref.watch(
      proxiesStyleSettingProvider.select((s) => s.iconMap),
    );
    final matchers = <(RegExp, String)>[];
    for (final entry in iconMap.entries) {
      try {
        matchers.add((RegExp(entry.key), entry.value));
      } catch (_) {}
    }
    return matchers;
  },
);

final proxyIconProvider = Provider.autoDispose.family<String, String>((
  ref,
  proxyName,
) {
  if (proxyName.isEmpty) return '';
  final style = ref.watch(
    proxiesStyleSettingProvider.select((s) => s.iconStyle),
  );
  if (style == ProxiesIconStyle.none) return '';

  for (final (pattern, icon) in ref.watch(_proxyIconMatchersProvider)) {
    if (pattern.hasMatch(proxyName)) {
      return icon;
    }
  }

  return ref.watch(
    groupsProvider.select((groups) => groups.getGroup(proxyName)?.icon ?? ''),
  );
});

class ProxyDelayText extends StatelessWidget {
  final Proxy proxy;
  final String? testUrl;
  final bool enableTest;

  /// True when rendered on the solid-gold selected card: foreground colors
  /// switch to dark-on-gold variants while the delay tier hue is kept.
  final bool emphasized;

  const ProxyDelayText({
    super.key,
    required this.proxy,
    this.testUrl,
    this.enableTest = true,
    this.emphasized = false,
  });

  bool get _isNonTestableProxy {
    return switch (proxy.name.toUpperCase()) {
      'REJECT' || 'REJECT-DROP' || 'PASS' => true,
      _ => proxy.type.toUpperCase() == 'REMATCH',
    };
  }

  void _handleTestCurrentDelay() {
    if (_isNonTestableProxy) return;
    proxyDelayTest(proxy, testUrl);
  }

  @override
  Widget build(BuildContext context) {
    if (_isNonTestableProxy) {
      return const SizedBox.shrink();
    }
    final labelSmallHeight = globalState.measure.labelSmallHeight;
    final colorScheme = context.colorScheme;
    return SizedBox(
      height: labelSmallHeight,
      child: Consumer(
        builder: (context, ref, _) {
          final delay = ref.watch(
            getDelayProvider(proxyName: proxy.name, testUrl: testUrl),
          );

          if (delay == 0) {
            final delayAnimation = ref.watch(
              proxiesStyleSettingProvider.select((s) => s.delayAnimation),
            );
            return RepaintBoundary(
              child: SizedBox.square(
                dimension: labelSmallHeight,
                child: DelayAnimation(
                  type: delayAnimation,
                  size: labelSmallHeight,
                  color: emphasized
                      ? colorScheme.onPrimary
                      : colorScheme.primary,
                ),
              ),
            );
          }

          if (delay == null) {
            if (!enableTest) return const SizedBox.shrink();
            return SizedBox.square(
              dimension: labelSmallHeight,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _handleTestCurrentDelay,
                child: Icon(
                  context.resolveIcon(Icons.bolt),
                  size: labelSmallHeight,
                  color: emphasized
                      ? colorScheme.onPrimary.withValues(alpha: 0.75)
                      : colorScheme.onSurfaceVariant,
                ),
              ),
            );
          }

          final delayColor = utils.getDelayColor(delay);
          // v0.1.0 delay pill: gold-tier text on a faint gold wash.
          final pill = Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
            decoration: BoxDecoration(
              color: (delayColor ?? colorScheme.primary)
                  .withValues(alpha: emphasized ? 0.22 : 0.13),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: (delayColor ?? colorScheme.primary)
                    .withValues(alpha: 0.35),
                width: 0.7,
              ),
            ),
            child: Text(
              delay > 0 ? '$delay ms' : 'Timeout',
              style: context.textTheme.labelSmall?.copyWith(
                overflow: TextOverflow.ellipsis,
                fontWeight: FontWeight.w700,
                height: 1.1,
                color: emphasized
                    ? Color.lerp(delayColor, Colors.black, 0.35)
                    : delayColor,
              ),
            ),
          );

          if (!enableTest) return pill;

          return GestureDetector(onTap: _handleTestCurrentDelay, child: pill);
        },
      ),
    );
  }
}

class ProxyCard extends StatelessWidget {
  final String groupName;
  final Proxy proxy;
  final GroupType groupType;
  final ProxyCardType type;
  final String? testUrl;

  const ProxyCard({
    super.key,
    required this.groupName,
    required this.testUrl,
    required this.proxy,
    required this.groupType,
    required this.type,
  });

  Measure get measure => globalState.measure;

  Widget _buildProxyNameWithIcon(
    WidgetRef ref, {
    required Widget nameWidget,
    required int markCount,
  }) {
    Widget wrapPadding(Widget child) {
      if (markCount > 0) {
        // Reserve room for the top-right mark badge(s) so a long name does
        // not run underneath them.
        return Padding(
          padding: EdgeInsets.only(right: markCount * 34.0),
          child: child,
        );
      }
      return child;
    }

    if (EmojiText.hasEmoji(proxy.name)) {
      return wrapPadding(nameWidget);
    }

    final subGroupIcon = ref.watch(proxyIconProvider(proxy.name));
    if (subGroupIcon.isEmpty) {
      return wrapPadding(nameWidget);
    }
    return wrapPadding(
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          CommonTargetIcon(src: subGroupIcon, size: measure.bodyMediumHeight),
          const SizedBox(width: 4),
          Flexible(child: nameWidget),
        ],
      ),
    );
  }

  bool _isSelectedProxy(WidgetRef ref) {
    return ref.watch(
      getSelectedProxyNameProvider(groupName)
          .select((name) => name == proxy.name),
    );
  }

  bool _isComputedMatch(WidgetRef ref) {
    return ref.watch(
      getProxyNameProvider(groupName).select((name) => name == proxy.name),
    );
  }

  Widget _buildProxyNameText(
    BuildContext context, {
    required bool isSelected,
  }) {
    final maxLines = type == ProxyCardType.min ? 1 : 2;
    return SizedBox(
      height: measure.bodyMediumHeight * maxLines,
      child: EmojiText(
        proxy.name,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        style: context.textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w600,
          color: isSelected ? context.colorScheme.onPrimary : null,
        ),
      ),
    );
  }

  Widget _buildFooter(
    BuildContext context,
    Widget delayText,
    String typeText, {
    required bool isSelected,
  }) {
    final colorScheme = context.colorScheme;
    final metaColor = isSelected
        ? colorScheme.onPrimary.withValues(alpha: 0.75)
        : null;
    if (type == ProxyCardType.expand) {
      final labelSmallHeight = measure.labelSmallHeight;
      return SizedBox(
        height: labelSmallHeight * 2 + 4,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            SizedBox(
              height: labelSmallHeight,
              child: _ProxyDesc(proxy: proxy, isSelected: isSelected),
            ),
            SizedBox(
              height: labelSmallHeight,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: 4,
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: _ProxyMetaTag(typeText, isSelected: isSelected),
                    ),
                  ),
                  delayText,
                ],
              ),
            ),
          ],
        ),
      );
    }
    final bodySmallStyle = context.textTheme.bodySmall;
    return SizedBox(
      height: measure.bodySmallHeight,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Flexible(
            flex: 1,
            child: TooltipText(
              text: Text(
                typeText,
                style: bodySmallStyle?.copyWith(
                  overflow: TextOverflow.ellipsis,
                  color: metaColor ?? bodySmallStyle.color?.opacity80,
                ),
              ),
            ),
          ),
          delayText,
        ],
      ),
    );
  }

  Future<void> _changeProxy(WidgetRef ref) async {
    final isComputedSelected = groupType.isComputedSelected;
    final isSelector = groupType == GroupType.Selector;
    if (isComputedSelected || isSelector) {
      final currentProxyName = ref.read(getProxyNameProvider(groupName));
      final nextProxyName = switch (isComputedSelected) {
        true => currentProxyName == proxy.name ? '' : proxy.name,
        false => proxy.name,
      };
      final appController = globalState.appController;
      appController.updateCurrentSelectedMap(groupName, nextProxyName);
      appController.changeProxyDebounce(groupName, nextProxyName);
      return;
    }
    globalState.showNotifier(appLocalizations.notSelectedTip);
  }

  bool get _hasActions {
    return switch (proxy.name.toUpperCase()) {
      'REJECT' || 'REJECT-DROP' || 'PASS' => false,
      _ => proxy.type.toUpperCase() != 'REMATCH',
    };
  }

  VoidCallback? _groupLocatorOf(BuildContext context) {
    final tabView = context.findAncestorStateOfType<ProxiesTabViewState>();
    if (tabView != null) return tabView.groupLocator(proxy.name);
    return context
        .findAncestorStateOfType<ProxiesListViewState>()
        ?.groupLocator(proxy.name);
  }

  void _openActions(BuildContext context, WidgetRef ref, {Offset? position}) {
    showProxyActions(
      context,
      groupName: groupName,
      groupType: groupType,
      proxy: proxy,
      testUrl: testUrl,
      locked:
          groupType.isComputedSelected &&
          ref.read(getProxyNameProvider(groupName)) == proxy.name,
      coreRunning: ref.read(runTimeProvider) != null,
      proxyGroup: ref.read(groupsProvider).getGroup(proxy.name),
      proxyGroupSelected: ref.read(selectedMapProvider)[proxy.name] ?? '',
      onLocateGroup: _groupLocatorOf(context),
      position: position,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer(
      builder: (context, ref, _) {
        final isSelected = _isSelectedProxy(ref);
        final hasActions = _hasActions;
        final isComputedMatch =
            groupType.isComputedSelected && _isComputedMatch(ref);
        final smartOn = ref.watch(
          proxiesStyleSettingProvider.select(
            (state) => state.delayStability && state.smartTakeover,
          ),
        );
        final isSmartPick =
            isSelected &&
            !isComputedMatch &&
            groupType == GroupType.URLTest &&
            smartOn;
        final hasStateMark = isComputedMatch || isSmartPick;
        final delayText = ProxyDelayText(
          proxy: proxy,
          testUrl: testUrl,
          emphasized: isSelected,
        );
        final footerWidget = _buildFooter(
          context,
          delayText,
          smartOn && proxy.type == GroupType.URLTest.name
              ? appLocalizations.smartGroupType
              : proxy.type,
          isSelected: isSelected,
        );
        final proxyNameWidget = _buildProxyNameWithIcon(
          ref,
          nameWidget: _buildProxyNameText(context, isSelected: isSelected),
          markCount: (isSelected ? 1 : 0) + (hasStateMark ? 1 : 0),
        );
        final colorScheme = context.colorScheme;
        final card = Stack(
          children: [
            // CommonCard takes no background parameter: its selected fill is
            // secondaryContainer and its idle fill derives from
            // surface/surfaceContainerLowest (light) or
            // surfaceContainerHigh (dark). Scope a scheme override to proxy
            // cards only so the selected card is solid brand gold and idle
            // cards sit on surfaceContainerLow, FlClash-style, while keeping
            // CommonCard's press scale, border and wallpaper translucency.
            Theme(
              data: Theme.of(context).copyWith(
                colorScheme: colorScheme.copyWith(
                  secondaryContainer: colorScheme.primary,
                  onSecondaryContainer: colorScheme.onPrimary,
                  surface: colorScheme.surfaceContainerLow,
                  surfaceContainerLowest: colorScheme.surfaceContainerLow,
                  surfaceContainerHigh: colorScheme.surfaceContainerLow,
                ),
              ),
              child: CommonCard(
                radius: 28.0,
                subtle: true,
                elevated: false,
                clipBehavior: Clip.antiAlias,
                onPressed: () => _changeProxy(ref),
                onLongPress: hasActions
                    ? () => _openActions(context, ref)
                    : null,
                isSelected: isSelected,
                child: Container(
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 10,
                    children: [proxyNameWidget, footerWidget],
                  ),
                ),
              ),
            ),
            if (isSelected)
              const Positioned(
                top: 0,
                right: 0,
                child: _ProxyMarkIcon(Icons.check, onSelected: true),
              ),
            if (hasStateMark)
              Positioned(
                top: 0,
                right: isSelected ? 36 : 0,
                child: _ProxyMarkIcon(
                  isComputedMatch
                      ? Icons.lock_outline
                      : Icons.auto_fix_high_outlined,
                  onSelected: isSelected,
                ),
              ),
          ],
        );
        if (!hasActions) return card;
        return GestureDetector(
          onSecondaryTapUp: (details) =>
              _openActions(context, ref, position: details.globalPosition),
          child: card,
        );
      },
    );
  }
}

class _ProxyDesc extends ConsumerWidget {
  final Proxy proxy;
  final bool isSelected;

  const _ProxyDesc({required this.proxy, this.isSelected = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isGroup = ref.watch(
      groupsProvider.select((groups) => groups.getGroup(proxy.name) != null),
    );
    if (!isGroup) return const SizedBox.shrink();
    final selectedName = ref.watch(
      getProxyCardStateProvider(proxy.name).select((s) => s.proxyName),
    );
    if (selectedName.isEmpty) return const SizedBox.shrink();
    return _ProxyMetaTag(selectedName, isSelected: isSelected);
  }
}

class _ProxyMetaTag extends StatelessWidget {
  final String text;
  final bool isSelected;

  const _ProxyMetaTag(this.text, {this.isSelected = false});

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return EmojiText(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: context.textTheme.labelSmall?.copyWith(
        height: 1,
        color: isSelected
            ? colorScheme.onPrimary.withValues(alpha: 0.75)
            : colorScheme.onSurfaceVariant.opacity80,
        fontWeight: FontWeight.w500,
      ),
    );
  }
}

class _ProxyMarkIcon extends StatelessWidget {
  final IconData icon;

  /// On the solid-gold selected card the badge inverts to a dark disc with
  /// a gold glyph; elsewhere it keeps the secondary-container pairing.
  final bool onSelected;

  const _ProxyMarkIcon(this.icon, {this.onSelected = false});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      alignment: Alignment.topRight,
      margin: const EdgeInsets.all(8),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: onSelected
              ? colorScheme.onPrimary
              : colorScheme.secondaryContainer,
        ),
        child: Icon(
          context.resolveIcon(icon),
          size: 18,
          color: onSelected
              ? colorScheme.primary
              : colorScheme.onSecondaryContainer,
        ),
      ),
    );
  }
}

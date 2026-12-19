import 'package:bett_box/common/common.dart';
import 'package:bett_box/enum/enum.dart';
import 'package:bett_box/providers/providers.dart';
import 'package:bett_box/state.dart';
import 'package:bett_box/widgets/widgets.dart';

import 'flclash_hero.dart';
import 'quick_options.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

class OutboundMode extends StatelessWidget {
  const OutboundMode({super.key});

  @override
  Widget build(BuildContext context) {
    final height = getWidgetHeight(context, 2);
    return SizedBox(
      height: height,
      child: Consumer(
        builder: (_, ref, _) {
          final mode = ref.watch(
            patchClashConfigProvider.select((state) => state.mode),
          );
          return CommonCard(
            radius: flClashCardRadius,
            info: Info(
              label: appLocalizations.outboundMode,
              iconData: Icons.call_split_sharp,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final item in Mode.values) ...[
                    if (item != Mode.values.first) const SizedBox(height: 8),
                    Expanded(
                      child: _OutboundModePill(
                        mode: item,
                        selected: item == mode,
                        vertical: false,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class OutboundModeV2 extends StatelessWidget {
  const OutboundModeV2({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: getWidgetHeight(context, 1),
      child: CommonCard(
        radius: flClashCardRadius,
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            InfoHeader(
              padding: EdgeInsets.fromLTRB(16.ap, 11.ap, 12.ap, 0),
              info: Info(
                label: appLocalizations.runningMode,
                iconData: Icons.call_split_sharp,
              ),
              actions: const [_OutboundStatusChips()],
            ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.fromLTRB(14.ap, 4.ap, 14.ap, 10.ap),
                child: Consumer(
                  builder: (_, ref, _) {
                    final mode = ref.watch(
                      patchClashConfigProvider.select((state) => state.mode),
                    );
                    // v0.1.0 segmented bar: one track, gold segment slides
                    // by selection (static track, zero extra animation cost
                    // beyond the existing pill color transition).
                    return Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: Theme.of(context)
                            .colorScheme
                            .surfaceContainer,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final item in Mode.values) ...[
                            if (item != Mode.values.first)
                              const SizedBox(width: 3),
                            Expanded(
                              child: _OutboundModePill(
                                mode: item,
                                selected: item == mode,
                                vertical: true,
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// FlClash-style outbound mode pill: solid gold fill when selected,
/// surfaceContainer fill otherwise. [vertical] puts the icon above the
/// label (wide card); horizontal keeps icon + label in a row (tall card).
class _OutboundModePill extends StatelessWidget {
  final Mode mode;
  final bool selected;
  final bool vertical;

  const _OutboundModePill({
    required this.mode,
    required this.selected,
    required this.vertical,
  });

  IconData get _icon => switch (mode) {
    Mode.rule => Icons.list_alt_rounded,
    Mode.global => Icons.language_rounded,
    Mode.direct => Icons.east_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final foreground = selected
        ? colorScheme.onPrimary
        : colorScheme.onSurfaceVariant;
    final label = Text(
      Intl.message(mode.name),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: context.textTheme.bodyMedium?.copyWith(
        color: foreground,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        height: 1,
      ),
    );
    return FocusStateBuilder(
      builder: (context, focused) {
        final isFocused = globalState.isAndroidTV && focused;
        return AnimatedContainer(
          duration: midDuration,
          curve: Curves.easeOutCubic,
          decoration: ShapeDecoration(
            color: selected
                ? colorScheme.primary
                : vertical
                ? Colors.transparent
                : colorScheme.surfaceContainer,
            shape: StadiumBorder(
              side: isFocused
                  ? BorderSide(color: colorScheme.primary, width: 2)
                  : BorderSide.none,
            ),
          ),
          child: Material(
            color: Colors.transparent,
            shape: const StadiumBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => globalState.appController.changeMode(mode),
              child: vertical
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AppIcon(_icon, size: 16, color: foreground),
                        const SizedBox(height: 2),
                        Flexible(child: label),
                      ],
                    )
                  : Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          AppIcon(_icon, size: 19, color: foreground),
                          const SizedBox(width: 10),
                          Flexible(child: label),
                          if (selected)
                            AppIcon(
                              Icons.check_rounded,
                              size: 18,
                              color: foreground,
                            ),
                        ],
                      ),
                    ),
            ),
          ),
        );
      },
    );
  }
}

class _OutboundStatusChips extends ConsumerWidget {
  const _OutboundStatusChips();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isStart = ref.watch(runTimeProvider.select((value) => value != null));
    final realTunEnable = ref.watch(realTunEnableProvider);
    final (tunEnable, systemProxyEnable) = system.isAndroid
        ? ref.watch(
            vpnSettingProvider.select(
              (state) => (state.enable, state.systemProxy),
            ),
          )
        : (
            ref.watch(
              patchClashConfigProvider.select((state) => state.tun.enable),
            ),
            ref.watch(
              networkSettingProvider.select((state) => state.systemProxy),
            ),
          );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _StatusChip(
          label: system.isAndroid ? 'VPN' : 'TUN',
          active: isStart && tunEnable && (system.isAndroid || realTunEnable),
          onTap: () =>
              system.isAndroid ? showVpnSheet(context) : showTunSheet(context),
        ),
        const SizedBox(width: 6),
        _StatusChip(
          label: appLocalizations.systemProxy,
          active: isStart && systemProxyEnable,
          onTap: () => showSystemProxySheet(context),
        ),
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _StatusChip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final isLight = colorScheme.brightness == Brightness.light;
    final color = active
        ? colorScheme.primary
        : colorScheme.onSurfaceVariant.withValues(alpha: 0.55);
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(999),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: AnimatedContainer(
          duration: midDuration,
          padding: const EdgeInsets.fromLTRB(9, 4, 10, 4),
          decoration: BoxDecoration(
            color: active
                ? colorScheme.primary.withValues(alpha: isLight ? 0.12 : 0.20)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: active
                  ? colorScheme.primary.withValues(alpha: isLight ? 0.28 : 0.36)
                  : colorScheme.outlineVariant.withValues(
                      alpha: isLight ? 0.9 : 0.6,
                    ),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: midDuration,
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: active ? colorScheme.primary : Colors.transparent,
                  border: Border.all(
                    color: active
                        ? colorScheme.primary
                        : colorScheme.outline.withValues(alpha: 0.8),
                    width: 1.2,
                  ),
                ),
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: context.textTheme.labelSmall?.copyWith(
                  fontSize: 11,
                  fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

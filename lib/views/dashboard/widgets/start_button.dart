import 'dart:async';

import 'package:bett_box/common/common.dart';
import 'package:bett_box/models/models.dart';
import 'package:bett_box/providers/providers.dart';
import 'package:bett_box/state.dart';
import 'package:bett_box/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:bett_box/views/profiles/add_profile.dart';
import 'package:bett_box/enum/enum.dart';
import 'package:intl/intl.dart' show Intl;

import 'zaneon_hero.dart';
import 'tile.dart';
import 'quick_options.dart';

class StartButton extends ConsumerStatefulWidget {
  final DashboardTileSize? size;

  const StartButton({super.key, this.size});

  @override
  ConsumerState<StartButton> createState() => _StartButtonState();
}

class _StartButtonState extends ConsumerState<StartButton>
    with StartToggleMixin {
  void _handleShowAddProfile() {
    showExtend(
      context,
      builder: (_, type) {
        return AdaptiveSheetScaffold(
          type: type,
          body: AddProfileView(context: context),
          title: appLocalizations.add,
        );
      },
    );
  }

  List<Widget> _buildChips() {
    final mode = ref.watch(patchClashConfigProvider.select((s) => s.mode));
    final tun = ref.watch(patchClashConfigProvider.select((s) => s.tun.enable));
    final systemProxy = ref.watch(
      networkSettingProvider.select((s) => s.systemProxy),
    );
    return [
      DashboardChip(
        icon: switch (mode) {
          Mode.rule => Icons.alt_route_rounded,
          Mode.global => Icons.language_rounded,
          Mode.direct => Icons.east_rounded,
        },
        label: Intl.message(mode.name),
        onTap: () => showOutboundModeSheet(context),
      ),
      if (system.isDesktop && tun)
        DashboardChip(
          icon: Icons.vpn_lock_rounded,
          label: appLocalizations.tun,
          onTap: () => showTunSheet(context),
        )
      else if (system.isDesktop && systemProxy)
        DashboardChip(
          icon: Icons.settings_ethernet_rounded,
          label: appLocalizations.systemProxy,
          onTap: () => showSystemProxySheet(context),
        ),
    ];
  }

  Widget _buildStatus(
    BuildContext context,
    StartButtonSelectorState state,
    bool isStart,
    bool isRestarting,
    bool isSmartStopped,
  ) {
    final colorScheme = context.colorScheme;
    // Hero headline: large status / run-time text, FlClash-style.
    final textStyle = context.textTheme.titleLarge?.copyWith(
      fontWeight: FontWeight.w600,
      height: 1.1,
    );
    if (isSmartStopped) {
      return Text(
        appLocalizations.coreSuspended,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: textStyle?.copyWith(color: colorScheme.outline),
      );
    }
    if (!state.isInit || isToggling || isRestarting) {
      return SpinKitThreeBounce(color: colorScheme.primary, size: 16);
    }
    if (!state.hasProfile) {
      return Text(
        appLocalizations.checkOrAddProfile,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: textStyle,
      );
    }
    if (!isStart) {
      return Text(
        appLocalizations.serviceReady,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: textStyle,
      );
    }
    return ValueListenableBuilder<int>(
      valueListenable: dashboardRefreshManager.tick1s,
      builder: (_, _, _) => Text(
        _formatRunTime(ref.read(runTimeProvider)),
        maxLines: 1,
        style: context.textTheme.headlineMedium?.copyWith(
          fontWeight: FontWeight.w700,
          height: 1,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }

  /// FlClash-style hero: status label + pill and big run-time text on the
  /// left, large scalloped solid button on the right. Tall tiles stack the
  /// button under the text instead, since they are only half width.
  Widget _buildHero(
    BuildContext context, {
    required DashboardTileSize size,
    required bool displayStart,
    required bool isSmartStopped,
    required Widget status,
    required List<Widget> chips,
    required VoidCallback? onPressed,
  }) {
    final isTall = size == DashboardTileSize.tall;
    final isSmall = size == DashboardTileSize.small;
    final pill = ZaneonStatusPill(
      running: displayStart,
      label: isSmartStopped
          ? appLocalizations.coreSuspended
          : displayStart
          ? 'Running'
          : 'Stopped',
    );
    final headerRow = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!isSmall) ...[
          Icon(
            context.resolveIcon(Icons.monitor_heart_outlined),
            size: 16,
            color: context.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 6),
          Text(
            appLocalizations.status,
            maxLines: 1,
            style: context.textTheme.titleSmall?.copyWith(
              color: context.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 8),
        ],
        pill,
      ],
    );
    final chipsRow = Wrap(spacing: 6, runSpacing: 6, children: chips);
    if (isTall) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: headerRow,
            ),
            const SizedBox(height: 10),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: status,
            ),
            if (chips.isNotEmpty) ...[
              const SizedBox(height: 10),
              chipsRow,
            ],
            Expanded(
              child: Center(
                child: DoubleNStartKey(
                  running: displayStart,
                  onPressed: onPressed,
                  dimension: 88,
                ),
              ),
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 16, 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: headerRow,
                      ),
                    ),
                    if (!isSmall && chips.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Flexible(child: chipsRow),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: status,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          DoubleNStartKey(
            running: displayStart,
            onPressed: onPressed,
            dimension: isSmall ? 54 : 60,
          ),
        ],
      ),
    );
  }

  Widget _buildTile(BuildContext context, DashboardTileSize size) {
    final state = ref.watch(startButtonSelectorStateProvider);
    final isSmartStopped = ref.watch(isSmartStoppedProvider);
    final isRestarting = ref.watch(isRestartingCoreProvider);
    final isStart = ref.watch(runTimeProvider.select((time) => time != null));
    final displayStart = isSmartStopped ? false : (optimisticStart ?? isStart);
    final canPress =
        state.isInit && state.hasProfile && !isToggling && !isRestarting;
    final hasNoProfile =
        state.isInit && !state.hasProfile && !isToggling && !isSmartStopped;
    final chips = isStart && !isSmartStopped ? _buildChips() : const <Widget>[];
    final status = _buildStatus(
      context,
      state,
      isStart,
      isRestarting,
      isSmartStopped,
    );
    final onPressed = canPress
        ? toggleStart
        : hasNoProfile
        ? _handleShowAddProfile
        : null;
    return DashboardTileCard(
      size: size,
      info: Info(
        label: appLocalizations.status,
        iconData: Icons.power_settings_new,
      ),
      showHeader: false,
      onPressed: null,
      onLongPress: null,
      child: _buildHero(
        context,
        size: size,
        displayStart: displayStart,
        isSmartStopped: isSmartStopped,
        status: status,
        chips: chips,
        onPressed: onPressed,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.size case final size?) return _buildTile(context, size);
    final state = ref.watch(startButtonSelectorStateProvider);
    final isSmartStopped = ref.watch(isSmartStoppedProvider);
    final isRestarting = ref.watch(isRestartingCoreProvider);
    final canPress =
        state.isInit && state.hasProfile && !isToggling && !isRestarting;
    final hasNoProfile =
        state.isInit && !state.hasProfile && !isToggling && !isSmartStopped;
    final isStart = ref.watch(runTimeProvider.select((time) => time != null));
    final displayStart = isSmartStopped ? false : (optimisticStart ?? isStart);
    final onPressed = canPress
        ? toggleStart
        : hasNoProfile
        ? _handleShowAddProfile
        : null;

    // Native (small) form gets the same FlClash hero treatment as the tile.
    return SizedBox(
      height: getWidgetHeight(context, 1),
      child: CommonCard(
        radius: zaneonCardRadius,
        onPressed: onPressed,
        child: _buildHero(
          context,
          size: DashboardTileSize.small,
          displayStart: displayStart,
          isSmartStopped: isSmartStopped,
          status: _buildStatus(
            context,
            state,
            isStart,
            isRestarting,
            isSmartStopped,
          ),
          chips: const [],
          onPressed: onPressed,
        ),
      ),
    );
  }

  String _formatRunTime(int? timeStamp) {
    if (timeStamp == null) return '00:00:00';

    final diff = timeStamp / 1000;
    int inHours = (diff / 3600).floor();
    int inMinutes = (diff / 60 % 60).floor();
    int inSeconds = (diff % 60).floor();

    // Limit maximum display to 999:59:59
    if (inHours > 999) {
      inHours = 999;
      inMinutes = 59;
      inSeconds = 59;
    }

    // If less than 100 hours, show 2 digits; otherwise 3
    final hourStr = inHours < 100
        ? inHours.toString().padLeft(2, '0')
        : inHours.toString().padLeft(3, '0');

    return '$hourStr:${inMinutes.toString().padLeft(2, '0')}:${inSeconds.toString().padLeft(2, '0')}';
  }
}

mixin StartToggleMixin<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  bool isToggling = false;
  bool? optimisticStart;

  Future<void> toggleStart() async {
    if (isToggling) return;
    final newState =
        ref.read(isSmartStoppedProvider) || ref.read(runTimeProvider) == null;
    setState(() {
      isToggling = true;
      optimisticStart = newState;
    });
    await globalState.appController.safeRun(
      () => globalState.appController.updateStatus(newState),
    );
    if (mounted) {
      setState(() {
        isToggling = false;
        optimisticStart = null;
      });
    }
  }
}

/// Center start/stop action for the bottom navigation dock (Zaneon):
/// the double-N key at its native 60dp, raised by the dock.
class NavStartButton extends ConsumerWidget {
  const NavStartButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return const _DoubleNStartKeyHost(dimension: 60);
  }
}

/// Dashboard-tile host: same double-N key, sized to the tile.
class DoubleNStartKey extends StatelessWidget {
  final bool running;
  final VoidCallback? onPressed;
  final double dimension;

  const DoubleNStartKey({
    super.key,
    required this.running,
    required this.onPressed,
    this.dimension = 60,
  });

  @override
  Widget build(BuildContext context) {
    return _DoubleNKey(
      running: running,
      onPressed: onPressed,
      dimension: dimension,
    );
  }
}

/// Wires providers/toggle into [_DoubleNKey] for the nav dock.
class _DoubleNStartKeyHost extends ConsumerStatefulWidget {
  final double dimension;

  const _DoubleNStartKeyHost({required this.dimension});

  @override
  ConsumerState<_DoubleNStartKeyHost> createState() =>
      _DoubleNStartKeyHostState();
}

class _DoubleNStartKeyHostState extends ConsumerState<_DoubleNStartKeyHost>
    with StartToggleMixin {
  void _handleShowAddProfile() {
    showExtend(
      context,
      builder: (_, type) {
        return AdaptiveSheetScaffold(
          type: type,
          body: AddProfileView(context: context),
          title: appLocalizations.add,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(startButtonSelectorStateProvider);
    final isSmartStopped = ref.watch(isSmartStoppedProvider);
    final isRestarting = ref.watch(isRestartingCoreProvider);
    final isStart = ref.watch(runTimeProvider.select((time) => time != null));
    final displayStart = isSmartStopped ? false : (optimisticStart ?? isStart);
    final canPress =
        state.isInit && state.hasProfile && !isToggling && !isRestarting;
    final hasNoProfile =
        state.isInit && !state.hasProfile && !isToggling && !isSmartStopped;
    final onPressed = canPress
        ? toggleStart
        : hasNoProfile
        ? _handleShowAddProfile
        : null;
    return _DoubleNKey(
      running: displayStart,
      onPressed: onPressed,
      dimension: widget.dimension,
    );
  }
}

/// v0.1.0 double-N start key, used on every platform (nav dock and
/// dashboard tile alike): stopped = black key, dim gold NN, red dot;
/// tap sweeps a bright light left-to-right along the NN to the dot, which
/// turns green (steady, never blinking); stopping sweeps back to red.
/// One short animation on toggle only, no resident animation, no label.
/// Geometry is authored at 60dp and scaled by [dimension].
class _DoubleNKey extends StatefulWidget {
  final bool running;
  final VoidCallback? onPressed;
  final double dimension;

  const _DoubleNKey({
    required this.running,
    required this.onPressed,
    required this.dimension,
  });

  @override
  State<_DoubleNKey> createState() => _DoubleNKeyState();
}

class _DoubleNKeyState extends State<_DoubleNKey>
    with SingleTickerProviderStateMixin {
  late final AnimationController _sweep = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
    value: widget.running ? 1 : 0,
  );

  @override
  void didUpdateWidget(_DoubleNKey oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.running != widget.running) {
      if (widget.running) {
        _sweep.forward(from: 0);
      } else {
        _sweep.reverse(from: 1);
      }
    }
  }

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final displayStart = widget.running;
    final onPressed = widget.onPressed;
    final scale = widget.dimension / 60;
    final logoWidth = 38 * scale;
    final logoHeight = 26 * scale;
    final gold = const Color(defaultPrimaryColor);
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: displayStart ? '停止' : '启动',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: AnimatedBuilder(
          animation: _sweep,
          builder: (context, _) {
            final v = Curves.easeInOut.transform(_sweep.value);
            final dotColor = Color.lerp(
              const Color(0xFFE5484D),
              const Color(0xFF30A46C),
              v,
            )!;
            return Opacity(
              opacity: onPressed == null ? 0.55 : 1,
              child: Container(
                width: widget.dimension,
                height: widget.dimension,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF101013),
                  border: Border.all(
                    color: gold.withValues(alpha: 0.35 + 0.65 * v),
                    width: 1.5 * scale,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: gold.withValues(alpha: 0.45 * v),
                      blurRadius: 18 * scale,
                      spreadRadius: 1,
                    ),
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.28),
                      blurRadius: 12 * scale,
                      offset: Offset(0, 4 * scale),
                    ),
                  ],
                ),
                // The mark stays mounted while toggling/restarting so the
                // sweep is never hidden behind a spinner; onPressed
                // already blocks taps in those states.
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // Dim NN base, bright NN revealed by the sweep.
                    Opacity(
                      opacity: 0.45,
                      child: Image.asset(
                        'assets/images/logo_nn.png',
                        width: logoWidth,
                        fit: BoxFit.contain,
                      ),
                    ),
                    // Bright NN revealed left-to-right, masked by
                    // the logo's own alpha (dstIn) so the light
                    // only ever appears inside the NN outline.
                    SizedBox(
                      width: logoWidth,
                      height: logoHeight,
                      child: ShaderMask(
                        blendMode: BlendMode.dstIn,
                        shaderCallback: (rect) {
                          final front = v.clamp(0.0, 1.0);
                          return LinearGradient(
                            colors: const [
                              Colors.white,
                              Colors.white,
                              Colors.transparent,
                            ],
                            stops: [0, front, front],
                          ).createShader(rect);
                        },
                        child: Image.asset(
                          'assets/images/logo_nn.png',
                          width: logoWidth,
                          height: logoHeight,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                    // Bright head riding the sweep front, likewise
                    // clipped to the NN outline; invisible at rest.
                    SizedBox(
                      width: logoWidth,
                      height: logoHeight,
                      child: Opacity(
                        opacity: (v > 0 && v < 1) ? 0.9 : 0,
                        child: ShaderMask(
                          blendMode: BlendMode.dstIn,
                          shaderCallback: (rect) {
                            const headWidth = 0.18;
                            return LinearGradient(
                              colors: const [
                                Colors.transparent,
                                Colors.white,
                                Colors.transparent,
                              ],
                              stops: [
                                (v - headWidth).clamp(0.0, 1.0),
                                v.clamp(0.0, 1.0),
                                (v + headWidth).clamp(0.0, 1.0),
                              ],
                            ).createShader(rect);
                          },
                          child: Image.asset(
                            'assets/images/logo_nn.png',
                            width: logoWidth,
                            height: logoHeight,
                            fit: BoxFit.contain,
                            color: const Color(0xFFFFE9A8),
                          ),
                        ),
                      ),
                    ),
                    // 5dp dot (at 60dp) centered on the logo's own gold
                    // dot. right/top include the 1.5dp border inset of
                    // the 60dp key, so the dot sits exactly over the
                    // gold dot (v0.1.3 re-measure); scaled with the key.
                    Positioned(
                      right: 8.56 * scale,
                      top: 23.18 * scale,
                      child: Container(
                        width: 5 * scale,
                        height: 5 * scale,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: dotColor,
                          boxShadow: [
                            BoxShadow(
                              color: dotColor.withValues(alpha: 0.7),
                              blurRadius: 6 * scale,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

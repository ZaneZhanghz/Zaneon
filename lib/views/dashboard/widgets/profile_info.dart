import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:bett_box/common/common.dart';
import 'package:bett_box/enum/enum.dart';
import 'package:bett_box/models/models.dart';
import 'package:bett_box/providers/providers.dart';
import 'package:bett_box/state.dart';
import 'package:bett_box/views/proxies/card.dart';
import 'package:bett_box/views/proxies/common.dart';
import 'package:bett_box/views/proxies/providers.dart';
import 'package:bett_box/widgets/widgets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:material_ui/material_ui.dart';

import 'tile.dart';

part 'profile_info/usage.dart';
part 'profile_info/sheets.dart';

const List<double> _emptySegments = [0];

extension on Profile {
  bool get canRefresh =>
      type != ProfileType.file || providerSubscriptions.isNotEmpty;
}

Future<void> _updateProfile(Profile profile) async {
  final appController = globalState.appController;
  try {
    appController.setProfile(profile.copyWith(isUpdating: true));
    await appController.updateProfile(profile, applyUnchanged: false);
  } on Object catch (e) {
    appController.setProfile(profile.copyWith(isUpdating: false));
    unawaited(
      globalState.showMessage(
        title: appLocalizations.tip,
        message: TextSpan(
          text: '${profile.label ?? profile.id}: ${e.formatError}',
        ),
        cancelable: false,
      ),
    );
  }
}

Future<void> refreshProfileSubscription(
  BuildContext context,
  WidgetRef ref,
  Profile profile,
) async {
  if (profile.type == ProfileType.bundle) {
    final appController = globalState.appController;
    await appController.safeRun(
      () => appController.generateBundle(profile.id, refresh: true),
      silence: false,
    );
    return;
  }
  if (profile.providerSubscriptions.isNotEmpty) {
    await updateExternalProviders(ref, context, type: 'Proxy');
  }
  if (profile.type != ProfileType.url || !context.mounted) return;
  await _updateProfile(ref.read(currentProfileProvider) ?? profile);
}

void showProfileSwitchSheet(BuildContext context) {
  showSheet(
    context: context,
    builder: (_, type) => AdaptiveSheetScaffold(
      type: type,
      title: appLocalizations.profiles,
      actions: [
        IconButton(
          tooltip: appLocalizations.profiles,
          onPressed: () => globalState.appController.toProfiles(),
          icon: const AppIcon(Icons.open_in_new),
        ),
      ],
      body: const _ProfileSwitchList(),
    ),
  );
}

void showGroupProxySheet(BuildContext context, String groupName) {
  showSheet(
    context: context,
    builder: (_, type) => _GroupProxySheet(type: type, groupName: groupName),
  );
}

class ProfileInfo extends ConsumerWidget {
  final DashboardTileSize? size;

  const ProfileInfo({super.key, this.size});

  Widget _buildEmpty(BuildContext context, DashboardTileSize size) {
    return DashboardTileCard(
      size: size,
      info: Info(
        label: appLocalizations.profile,
        iconData: Icons.description_outlined,
      ),
      mark: DashboardDecor.icon(context, Icons.description_outlined, 80),
      markAngle: -0.2,
      onPressed: () => globalState.appController.toProfiles(),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
        child: Align(
          alignment: Alignment.bottomLeft,
          child: Text(
            appLocalizations.nullProfileDesc,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: context.textTheme.labelMedium?.copyWith(
              color: context.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildExpireText(
    BuildContext context,
    Profile profile,
    ProfileUsage? usage,
  ) {
    final text = profile.usageExpireText(usage);
    if (text == null) return const SizedBox.shrink();
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: context.textTheme.labelSmall?.copyWith(
        color: usage?.isExpired == true
            ? context.colorScheme.error
            : context.colorScheme.onSurfaceVariant,
      ),
    );
  }

  List<Widget> _buildActions(Profile profile) => [
    if (profile.canRefresh) _RefreshButton(profile: profile),
  ];

  Widget _buildName(BuildContext context, Profile profile, TextStyle? style) {
    return _TapArea(
      onTap: () => showProfileSwitchSheet(context),
      child: _ProfileName(name: profile.label ?? profile.id, style: style),
    );
  }

  Widget _buildWide(BuildContext context, Profile profile) {
    final usage = ProfileUsage.of(profile);
    final segments = usage?.segments ?? _emptySegments;
    final expireText = profile.usageExpireText(usage);
    final colorScheme = context.colorScheme;
    return SizedBox(
      height: getWidgetHeight(context, 1),
      child: CommonCard(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(16.ap, 11.ap, 10.ap, 0),
              child: Row(
                children: [
                  AppIcon(
                    Icons.description_outlined,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: _buildName(
                        context,
                        profile,
                        context.textTheme.titleSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (expireText != null)
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 140),
                      child: _buildExpireText(context, profile, usage),
                    ),
                  if (expireText != null && profile.canRefresh)
                    const SizedBox(width: 4),
                  ..._buildActions(profile),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.fromLTRB(16.ap, 4.ap, 10.ap, 10.ap),
                child: LayoutBuilder(
                  builder: (_, constraints) => Row(
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              usage?.usageText ?? appLocalizations.noUsageData,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.textTheme.labelMedium?.copyWith(
                                color: usage == null
                                    ? colorScheme.onSurfaceVariant
                                    : null,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            if (segments.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              _SegmentBar(segments: segments, height: 4),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: constraints.maxWidth / 2,
                        ),
                        child: const _CurrentNode(style: _NodeStyle.pill),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLarge(BuildContext context, Profile profile) {
    final usage = ProfileUsage.of(profile);
    final ratio = usage?.ratio;
    final segments = usage?.segments ?? _emptySegments;
    final colorScheme = context.colorScheme;
    final small = context.textTheme.labelSmall?.copyWith(
      color: colorScheme.onSurfaceVariant,
    );
    final subtitle = [
      ?profile.lastUpdateDate?.lastUpdateTimeDesc,
      ?profile.usageExpireText(usage),
    ].join(' · ');
    return DashboardTileCard(
      size: DashboardTileSize.large,
      info: Info(
        label: appLocalizations.profile,
        iconData: Icons.description_outlined,
      ),
      mark: DashboardDecor.icon(context, Icons.description_outlined, 80),
      markAngle: -0.2,
      actions: _buildActions(profile),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildName(
              context,
              profile,
              context.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            if (usage?.isMulti != true && subtitle.isNotEmpty)
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: usage?.isExpired == true
                    ? small?.copyWith(color: colorScheme.error)
                    : small,
              ),
            const Spacer(),
            if (usage == null)
              Text(
                appLocalizations.noUsageData,
                style: context.textTheme.labelMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              )
            else
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    TrafficValue(value: usage.used).show,
                    style: context.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                      height: 1,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  Expanded(
                    child: Text(
                      '  / ${usage.totalText}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.textTheme.labelMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  if (ratio != null)
                    // Usage ring with the percent inside (static paint,
                    // same painter as the tall tile).
                    SizedBox.square(
                      dimension: 40,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox.expand(
                            child: _UsageRing(segments: segments),
                          ),
                          // Scale down instead of touching the ring
                          // stroke at three digits (100%) or large
                          // text scales; 5dp each side leaves the
                          // 30dp inner diameter of the 40dp ring.
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '${(ratio * 100).round()}%',
                                maxLines: 1,
                                style: context.textTheme.labelSmall?.copyWith(
                                  color: colorScheme.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            if (segments.isNotEmpty) ...[
              const SizedBox(height: 6),
              _SegmentBar(segments: segments, height: 5),
            ],
            if (usage != null && usage.isMulti) ...[
              const SizedBox(height: 4),
              Text(
                usage.breakdown,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: small,
              ),
            ],
            const SizedBox(height: 10),
            const _CurrentNode(style: _NodeStyle.grouped),
          ],
        ),
      ),
    );
  }

  Widget _buildTall(BuildContext context, Profile profile) {
    final usage = ProfileUsage.of(profile);
    final ratio = usage?.ratio;
    final colorScheme = context.colorScheme;
    return DashboardTileCard(
      size: DashboardTileSize.tall,
      info: Info(
        label: appLocalizations.profile,
        iconData: Icons.description_outlined,
      ),
      mark: DashboardDecor.icon(context, Icons.description_outlined, 80),
      markAngle: -0.2,
      actions: _buildActions(profile),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildName(
              context,
              profile,
              context.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            _buildExpireText(context, profile, usage),
            const Spacer(),
            Row(
              children: [
                SizedBox.square(
                  dimension: 44,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox.expand(
                        child: _UsageRing(segments: usage?.segments ?? []),
                      ),
                      // FittedBox scaleDown inside the 34dp inner
                      // diameter (44dp ring, 5dp each side), so the
                      // percent shrinks instead of clipping at large
                      // text scales.
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            ratio == null
                                ? '—'
                                : '${(ratio * 100).round()}%',
                            maxLines: 1,
                            style: context.textTheme.labelSmall,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: usage == null
                      ? Text(
                          appLocalizations.noUsageData,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: context.textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              TrafficValue(value: usage.used).show,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.textTheme.labelMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              '/ ${usage.totalText}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.textTheme.labelSmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                ),
              ],
            ),
            const Spacer(),
            const _CurrentNode(style: _NodeStyle.plain),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final size = this.size ?? DashboardTileSize.wide;
    final profile = ref.watch(currentProfileProvider);
    if (profile == null) return _buildEmpty(context, size);
    final card = switch (size) {
      DashboardTileSize.large => _buildLarge(context, profile),
      DashboardTileSize.tall => _buildTall(context, profile),
      _ => _buildWide(context, profile),
    };
    // Current-profile card: one gold sweep around the border when it
    // becomes current (and once on mount), then it stops for good.
    return _GoldBorderSweep(
      profileId: profile.id,
      radius: size == DashboardTileSize.wide ? 24 : 32,
      child: card,
    );
  }
}

class _TapArea extends StatelessWidget {
  final VoidCallback? onTap;
  final Widget child;

  const _TapArea({required this.onTap, required this.child});

  @override
  Widget build(BuildContext context) {
    if (onTap == null) return child;
    return Transform.translate(
      offset: const Offset(-6, 0),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _ProfileName extends StatelessWidget {
  final String name;
  final TextStyle? style;

  const _ProfileName({required this.name, this.style});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: EmojiText(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
        const SizedBox(width: 5),
        AppIcon(
          Icons.expand_more,
          size: 18,
          color: context.colorScheme.onSurfaceVariant,
        ),
      ],
    );
  }
}

class _RefreshButton extends ConsumerWidget {
  final Profile profile;

  const _RefreshButton({required this.profile});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = context.colorScheme;
    final isProviderUpdating = ref.watch(
      providersProvider.select(
        (providers) =>
            providers.any((item) => item.type == 'Proxy' && item.isUpdating),
      ),
    );
    return SizedBox.square(
      dimension: 24,
      child: profile.isUpdating || isProviderUpdating
          ? Padding(
              padding: const EdgeInsets.all(4),
              child: SyncedLoading(
                size: 16,
                child: SpinKitFadingCircle(
                  color: colorScheme.primary,
                  size: 16,
                ),
              ),
            )
          : IconButton(
              padding: EdgeInsets.zero,
              tooltip: appLocalizations.update,
              onPressed: () =>
                  refreshProfileSubscription(context, ref, profile),
              icon: AppIcon(
                Icons.sync,
                size: 16.ap,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
    );
  }
}

enum _NodeStyle { pill, grouped, plain }

class _CurrentNode extends ConsumerWidget {
  final _NodeStyle style;

  const _CurrentNode({required this.style});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDirect = ref.watch(
      patchClashConfigProvider.select((state) => state.mode == Mode.direct),
    );
    final groupName = ref.watch(currentMainGroupNameProvider);
    if (isDirect) {
      return _NodeLabel(style: style, nodeName: appLocalizations.direct);
    }
    if (groupName == null) return const SizedBox.shrink();
    return _GroupNode(style: style, groupName: groupName);
  }
}

class _GroupNode extends ConsumerWidget {
  final _NodeStyle style;
  final String groupName;

  const _GroupNode({required this.style, required this.groupName});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nodeName = ref.watch(
      getProxyCardStateProvider(groupName).select((state) => state.proxyName),
    );
    final delay = ref.watch(getDelayProvider(proxyName: groupName));
    return _NodeLabel(
      style: style,
      nodeName: nodeName,
      delay: delay,
      onTap: () => showGroupProxySheet(context, groupName),
    );
  }
}

class _NodeLabel extends StatelessWidget {
  final _NodeStyle style;
  final String nodeName;
  final int? delay;
  final VoidCallback? onTap;

  const _NodeLabel({
    required this.style,
    required this.nodeName,
    this.delay,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final delay = this.delay;
    final isPlain = style == _NodeStyle.plain;
    final row = Row(
      mainAxisSize: style == _NodeStyle.pill
          ? MainAxisSize.min
          : MainAxisSize.max,
      children: [
        if (style == _NodeStyle.grouped) ...[
          Text(
            appLocalizations.currentSelection,
            style: context.textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          AppIcon(
            Icons.chevron_right,
            size: 14,
            color: colorScheme.onSurfaceVariant,
          ),
        ],
        Flexible(
          fit: isPlain ? FlexFit.tight : FlexFit.loose,
          child: EmojiText(
            nodeName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.textTheme.labelMedium?.copyWith(
              fontWeight: isPlain ? null : FontWeight.w600,
            ),
          ),
        ),
        if (delay != null) ...[
          const SizedBox(width: 8),
          Text(
            delay > 0 ? '$delay ms' : 'Timeout',
            style: context.textTheme.labelSmall?.copyWith(
              color: utils.getDelayColor(delay),
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ],
    );
    if (isPlain) return _TapArea(onTap: onTap, child: row);
    final radius = BorderRadius.circular(10);
    return Material(
      color: colorScheme.primary.withValues(alpha: 0.08),
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: row,
        ),
      ),
    );
  }
}

/// One-shot gold light sweep around the current card's border: runs a
/// single lap on mount and again when the current profile changes, then
/// stops (no resident animation, controller idle afterwards).
class _GoldBorderSweep extends StatefulWidget {
  final String profileId;
  final double radius;
  final Widget child;

  const _GoldBorderSweep({
    required this.profileId,
    required this.radius,
    required this.child,
  });

  @override
  State<_GoldBorderSweep> createState() => _GoldBorderSweepState();
}

class _GoldBorderSweepState extends State<_GoldBorderSweep>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void initState() {
    super.initState();
    _controller.forward();
  }

  @override
  void didUpdateWidget(_GoldBorderSweep oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profileId != widget.profileId) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) => CustomPaint(
                  painter: _GoldBorderSweepPainter(
                    progress: Curves.easeInOut.transform(_controller.value),
                    radius: widget.radius,
                    color: const Color(defaultPrimaryColor),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _GoldBorderSweepPainter extends CustomPainter {
  final double progress;
  final double radius;
  final Color color;

  const _GoldBorderSweepPainter({
    required this.progress,
    required this.radius,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0 || progress >= 1 || size.isEmpty) return;
    const strokeWidth = 1.5;
    final rect = (Offset.zero & size).deflate(strokeWidth / 2);
    final path = ui.Path()
      ..addRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(radius)),
      );
    final metrics = path.computeMetrics().toList();
    if (metrics.isEmpty) return;
    final metric = metrics.first;
    final total = metric.length;
    if (total <= 0) return;
    // A short lit segment whose head laps the whole perimeter; it
    // starts and ends fully off-path so the card is left clean.
    final segment = total * 0.18;
    final head = progress * (total + segment);
    final tail = head - segment;
    final paint = Paint()
      ..color = color.withValues(alpha: 0.9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    final start = math.max(0.0, tail);
    final end = math.min(total, head);
    if (end > start) {
      canvas.drawPath(metric.extractPath(start, end), paint);
    }
  }

  @override
  bool shouldRepaint(_GoldBorderSweepPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.radius != radius ||
      oldDelegate.color != color;
}

import 'package:bett_box/common/common.dart';
import 'package:bett_box/enum/enum.dart';
import 'package:bett_box/models/models.dart';
import 'package:bett_box/providers/app.dart';
import 'package:bett_box/state.dart';
import 'package:bett_box/pages/speed_test.dart';
import 'package:bett_box/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'flclash_hero.dart';
import 'tile.dart';

class NetworkSpeed extends ConsumerWidget {
  final DashboardTileSize? size;

  const NetworkSpeed({super.key, this.size});

  // Cache as const
  static const _initPoints = [Point(0, 0), Point(1, 0)];

  static List<Point> _getPoints(List<Traffic> traffics, {required bool up}) {
    if (traffics.isEmpty) return _initPoints;
    final count = traffics.length;
    return List<Point>.generate(count + 2, (index) {
      if (index == 0) return _initPoints[0];
      if (index == 1) return _initPoints[1];
      final traffic = traffics[index - 2];
      return Point(
        index.toDouble(),
        (up ? traffic.up.value : traffic.down.value).toDouble(),
      );
    }, growable: false);
  }

  static Traffic _getLastTraffic(List<Traffic> traffics) {
    if (traffics.isEmpty) return Traffic();
    return traffics.last;
  }

  /// FlClash-style inner block: label row, big value + unit, Total line,
  /// waveform along the bottom when there is room for it.
  Widget _speedBlock(
    BuildContext context, {
    required IconData icon,
    required String label,
    required TrafficValue value,
    required TrafficValue total,
    required List<Point>? points,
  }) {
    final colorScheme = context.colorScheme;
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon(icon, size: 14, color: colorScheme.primary),
            const SizedBox(width: 4),
            Text(
              label,
              maxLines: 1,
              style: context.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
                height: 1,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              value.showValue,
              maxLines: 1,
              style: context.textTheme.headlineSmall?.copyWith(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                height: 1,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: 4),
            Text(
              '${value.showUnit}/s',
              maxLines: 1,
              style: context.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
                height: 1,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          '${appLocalizations.dashboardTotal} ${total.show}',
          maxLines: 1,
          style: context.textTheme.labelSmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
            height: 1,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(24),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          if (points != null)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 36,
              child: LineChart(
                gradient: true,
                color: colorScheme.primary,
                points: points,
              ),
            ),
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.topStart,
                child: content,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _blocks(
    BuildContext context,
    WidgetRef ref, {
    required bool stacked,
    required bool withChart,
  }) {
    return RepaintBoundary(
      child: ValueListenableBuilder<int>(
        valueListenable: dashboardRefreshManager.tick1s,
        builder: (_, _, _) {
          final traffics = ref.read(trafficsProvider).list;
          final traffic = _getLastTraffic(traffics);
          final total = ref.read(totalTrafficProvider);
          final up = _speedBlock(
            context,
            icon: Icons.arrow_upward_rounded,
            label: appLocalizations.upload,
            value: traffic.up,
            total: total.up,
            points: withChart ? _getPoints(traffics, up: true) : null,
          );
          final down = _speedBlock(
            context,
            icon: Icons.arrow_downward_rounded,
            label: appLocalizations.download,
            value: traffic.down,
            total: total.down,
            points: withChart ? _getPoints(traffics, up: false) : null,
          );
          if (stacked) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: up),
                const SizedBox(height: 10),
                Expanded(child: down),
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: up),
              const SizedBox(width: 12),
              Expanded(child: down),
            ],
          );
        },
      ),
    );
  }

  Widget _buildTile(
    BuildContext context,
    WidgetRef ref,
    DashboardTileSize size,
  ) {
    final isTall = size == DashboardTileSize.tall;
    final isLarge = size == DashboardTileSize.large;
    return DashboardTileCard(
      size: size,
      info: Info(
        label: appLocalizations.networkSpeed,
        iconData: Icons.speed_sharp,
      ),
      // One-row tiles hide the header: the blocks already carry
      // upload/download labels, and the numbers need the height.
      showHeader: isTall || isLarge,
      onPressed: () => BaseNavigator.push(context, const SpeedTestPage()),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          isTall ? 12 : 16,
          isTall || isLarge ? 6 : 12,
          isTall ? 12 : 16,
          isTall || isLarge ? 16 : 12,
        ),
        child: _blocks(
          context,
          ref,
          stacked: isTall,
          withChart: isTall || isLarge,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final size = this.size;
    if (size != null) return _buildTile(context, ref, size);
    // Native (large) form: same inner blocks as the tile version.
    return SizedBox(
      height: getWidgetHeight(context, 2),
      child: CommonCard(
        radius: flClashCardRadius,
        onPressed: () => BaseNavigator.push(context, const SpeedTestPage()),
        info: Info(
          label: appLocalizations.networkSpeed,
          iconData: Icons.speed_sharp,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
          child: _blocks(context, ref, stacked: false, withChart: true),
        ),
      ),
    );
  }
}

import 'dart:math';

import 'package:bett_box/common/common.dart';
import 'package:bett_box/enum/enum.dart';
import 'package:bett_box/models/config.dart';
import 'package:bett_box/providers/providers.dart';
import 'package:bett_box/state.dart';
import 'package:bett_box/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';

import '../../models/common.dart';
import 'common.dart';
import 'source_groups.dart';

typedef ProxyGroupViewKeyMap =
    Map<String, GlobalObjectKey<_ProxyGroupViewState>>;

class ProxiesTabView extends ConsumerStatefulWidget {
  const ProxiesTabView({super.key});

  static Map<String, PageStorageKey<String>> pageListStoreMap = {};

  @override
  ConsumerState<ProxiesTabView> createState() => ProxiesTabViewState();
}

class ProxiesTabViewState extends ConsumerState<ProxiesTabView>
    with TickerProviderStateMixin {
  TabController? _tabController;
  final _hasMoreButtonNotifier = ValueNotifier<bool>(false);
  final _moreMenuOpenNotifier = ValueNotifier<bool>(false);
  ProxyGroupViewKeyMap _keyMap = {};

  @override
  void initState() {
    super.initState();
    ref.listenManual(proxiesTabControllerStateProvider, (prev, next) {
      if (prev == next) {
        return;
      }
      if (!stringListEquality.equals(prev?.a, next.a)) {
        _destroyTabController();
        final index = next.a.indexWhere((item) => item == next.b);
        if (mounted) {
          setState(() {
            _updateTabController(next.a.length, index);
          });
        }
      }
    }, fireImmediately: true);
    // Listen for groups change from empty to non-empty
    ref.listenManual(groupsProvider, (prev, next) {
      if (prev?.isEmpty == true && next.isNotEmpty) {
        // Force rebuild
        if (mounted) {
          setState(() {});
        }
      }
    });
  }

  @override
  void dispose() {
    _destroyTabController();
    _hasMoreButtonNotifier.dispose();
    _moreMenuOpenNotifier.dispose();
    super.dispose();
  }

  void scrollToGroupSelected() {
    final currentGroupName = globalState.appController.getCurrentGroupName();
    _keyMap[currentGroupName]?.currentState?.scrollToSelected();
  }

  VoidCallback? groupLocator(String groupName) {
    final index = ref
        .read(proxiesTabStateProvider)
        .groups
        .indexWhere((group) => group.name == groupName);
    if (index == -1) return null;
    return () => _locateGroup(groupName, index);
  }

  Future<void> _locateGroup(String groupName, int index) async {
    final controller = _tabController;
    if (controller == null || index >= controller.length) return;
    controller.animateTo(index);
    globalState.appController.updateCurrentGroupName(groupName);
    await Future<void>.delayed(kTabScrollDuration);
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _keyMap[groupName]?.currentState?.scrollToSelected();
    });
  }

  Future<void> delayTestCurrentGroup() async {
    final currentGroupName = globalState.appController.getCurrentGroupName();
    final currentState = _keyMap[currentGroupName]?.currentState;
    final currentGroups = globalState.appController.getCurrentGroups();
    final group = currentGroups.getGroup(currentGroupName ?? '');
    await delayTest(
      group?.all ?? currentState?.proxies ?? [],
      testUrl: group?.testUrl ?? currentState?.testUrl,
      groupName: currentGroupName,
    );
  }

  Widget _buildMoreButton() {
    return Consumer(
      builder: (_, ref, _) {
        final isMobileView = ref.watch(isMobileViewProvider);
        return IconButton(
          onPressed: _showMoreMenu,
          icon: Icon(
            context.resolveIcon(
              isMobileView ? Icons.expand_more : Icons.chevron_right,
            ),
          ),
        );
      },
    );
  }

  Future<void> _openMoreMenu() async {
    _moreMenuOpenNotifier.value = true;
    await _showMoreMenu();
    if (!mounted) return;
    _moreMenuOpenNotifier.value = false;
  }

  Future<void> _showMoreMenu() {
    return showSheet(
      context: context,
      props: const SheetProps(expandable: false),
      builder: (sheetContext, type) {
        return AdaptiveSheetScaffold(
          type: type,
          body: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              16,
              16,
              16,
              16 + MediaQuery.paddingOf(sheetContext).bottom,
            ),
            child: Consumer(
              builder: (_, ref, _) {
                final state = ref.watch(proxiesTabControllerStateProvider);
                final groupNames = state.a;
                final currentGroupName = state.b;
                return SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    runSpacing: 8,
                    spacing: 8,
                    children: [
                      for (final groupName in groupNames)
                        SettingTextCard(
                          groupName,
                          onPressed: () {
                            final index = groupNames.indexWhere(
                              (item) => item == groupName,
                            );
                            if (index == -1) return;
                            _tabController?.animateTo(
                              index,
                              duration: const Duration(milliseconds: 220),
                              curve: Curves.easeOutCubic,
                            );
                            globalState.appController.updateCurrentGroupName(
                              groupName,
                            );
                            Navigator.of(context).pop();
                          },
                          isSelected: groupName == currentGroupName,
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
          title: appLocalizations.proxyGroup,
        );
      },
    );
  }

  Widget _buildDelayTestButton() {
    return AnimatedBuilder(
      animation: delayTestCoordinator,
      builder: (_, _) {
        final isTesting = delayTestCoordinator.isTesting;
        return IconButton(
          onPressed: isTesting
              ? () => cancelProxyDelayTests(ref)
              : delayTestCurrentGroup,
          icon: Icon(
            context.resolveIcon(
              isTesting ? Icons.stop_circle_outlined : Icons.network_ping,
            ),
          ),
          tooltip: isTesting ? '取消测速' : appLocalizations.startTest,
        );
      },
    );
  }

  void _tabControllerListener([int? index]) {
    int? groupIndex = index;
    if (groupIndex == -1) {
      return;
    }
    final appController = globalState.appController;
    groupIndex ??= _tabController?.index;
    if (groupIndex == null) {
      return;
    }
    final currentGroups = appController.getCurrentGroups();
    if (groupIndex < 0 || groupIndex >= currentGroups.length) {
      return;
    }
    final currentGroup = currentGroups[groupIndex];
    if (appController.getCurrentGroupName() == currentGroup.name) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      globalState.appController.updateCurrentGroupName(currentGroup.name);
    });
  }

  void _destroyTabController() {
    _tabController?.removeListener(_tabControllerListener);
    _tabController?.dispose();
    _tabController = null;
  }

  void _updateTabController(int length, int index) {
    if (length == 0) {
      _destroyTabController();
      return;
    }
    final realIndex = index == -1 ? 0 : index;
    _tabController ??= TabController(
      length: length,
      initialIndex: realIndex,
      vsync: this,
    );
    _tabControllerListener(realIndex);
    _tabController?.addListener(_tabControllerListener);
  }

  Widget _buildTvTabBar(List<Group> groups) {
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (scrollNotification) {
        _hasMoreButtonNotifier.value =
            scrollNotification.metrics.maxScrollExtent > 0;
        return false;
      },
      child: ValueListenableBuilder(
        valueListenable: _hasMoreButtonNotifier,
        builder: (_, value, child) {
          return Stack(
            alignment: AlignmentDirectional.centerStart,
            children: [
              TabBar(
                controller: _tabController,
                padding: EdgeInsets.only(left: 16, right: 48),
                dividerColor: Colors.transparent,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                // FlClash-style group strip: the selected group is a solid
                // brand-gold pill with dark text, idle groups stay bare.
                indicator: BoxDecoration(
                  color: context.colorScheme.primary,
                  borderRadius: BorderRadius.circular(999),
                ),
                indicatorColor: Colors.transparent,
                labelColor: context.colorScheme.onPrimary,
                unselectedLabelColor: context.colorScheme.onSurfaceVariant,
                labelStyle: context.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
                unselectedLabelStyle: context.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
                tabs: [
                  for (final group in groups)
                    Tab(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            EmojiText(group.name),
                            const SizedBox(width: 6),
                            // No color: inherits the tab label color, so the
                            // count flips with the selected pill.
                            Text(
                              '${group.all.length}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              Positioned(
                right: 0,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [_buildDelayTestButton(), if (value) child!],
                ),
              ),
            ],
          );
        },
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                context.colorScheme.pageColor.opacity10,
                context.colorScheme.pageColor,
              ],
              stops: const [0.0, 0.1],
            ),
          ),
          child: _buildMoreButton(),
        ),
      ),
    );
  }

  Widget _buildGroupTabBar(List<Group> groups) {
    final controller = _tabController;
    if (controller == null) return const SizedBox();
    final colorScheme = context.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      // GroupTabBar (lib/widgets/group_tab_bar.dart) paints its selected
      // pill from secondaryContainer/onSecondaryContainer in light mode;
      // scope those to the brand gold here so the selected group reads as
      // a solid gold pill with dark text, FlClash-style. Its dark-mode
      // pill is a fixed primary-alpha tint inside that widget and cannot
      // be strengthened from this file.
      child: Theme(
        data: Theme.of(context).copyWith(
          colorScheme: colorScheme.copyWith(
            secondaryContainer: colorScheme.primary,
            onSecondaryContainer: colorScheme.onPrimary,
          ),
        ),
        child: GroupTabBar(
          controller: controller,
          // GroupTabBar takes plain label strings, so the node count rides
          // in the label at the same size; a smaller count needs a label
          // API change in group_tab_bar.dart.
          labels: [
            for (final group in groups) '${group.name} · ${group.all.length}',
          ],
          onMore: _openMoreMenu,
          moreOpen: _moreMenuOpenNotifier,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(themeSettingProvider.select((state) => state.textScale));
    final groups = ref.watch(
      proxiesTabStateProvider.select((state) => state.groups),
    );
    final columns = ref.watch(
      proxiesTabStateProvider.select((state) => state.columns),
    );
    final cardType = ref.watch(
      proxiesTabStateProvider.select((state) => state.proxyCardType),
    );

    if (groups.isEmpty) {
      return NullStatus(
        label: appLocalizations.nullTip(appLocalizations.proxies),
        icon: Icons.cloud_off_outlined,
      );
    }
    // Safety check: ensure controller matches groups count
    if (_tabController != null && _tabController!.length != groups.length) {
      _destroyTabController();
      _updateTabController(groups.length, _tabController?.index ?? 0);
    }
    // Also handle case where controller is null but we have groups
    if (_tabController == null && groups.isNotEmpty) {
      _updateTabController(groups.length, 0);
    }

    final ProxyGroupViewKeyMap keyMap = {};
    final children = groups.map((group) {
      final key = _keyMap.putIfAbsent(
        group.name,
        () => GlobalObjectKey<_ProxyGroupViewState>(group.name),
      );
      keyMap[group.name] = key;
      return KeepScope(
        keep: true,
        child: ProxyGroupView(
          key: key,
          group: group,
          columns: columns,
          cardType: cardType,
        ),
      );
    }).toList();
    _keyMap = keyMap;
    return Column(
      mainAxisAlignment: MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        globalState.isAndroidTV
            ? _buildTvTabBar(groups)
            : _buildGroupTabBar(groups),
        Expanded(
          child: TabBarView(controller: _tabController, children: children),
        ),
      ],
    );
  }
}

class ProxyGroupView extends ConsumerStatefulWidget {
  final Group group;
  final int columns;
  final ProxyCardType cardType;

  const ProxyGroupView({
    super.key,
    required this.group,
    required this.columns,
    required this.cardType,
  });

  @override
  ConsumerState<ProxyGroupView> createState() => _ProxyGroupViewState();
}

class _ProxyGroupViewState extends ConsumerState<ProxyGroupView> {
  late final ScrollController _controller;
  final ProxySourceExpansion _sourceExpansion = ProxySourceExpansion();

  List<Proxy> proxies = [];
  String? testUrl;

  @override
  void initState() {
    super.initState();
    _controller = ScrollController();
  }

  PageStorageKey<String> _getPageStorageKey() {
    final profile = globalState.config.currentProfile;
    final key =
        '${profile?.id}_${ScrollPositionCacheKeys.proxiesTabList.name}_${widget.group.name}';
    return ProxiesTabView.pageListStoreMap.updateCacheValue(
      key,
      () => PageStorageKey(key),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<ProxySourceSection> _sectionsOf(List<Proxy> sortedProxies) {
    return buildProxySourceSections(
      proxies: sortedProxies,
      currentProfile: ref.read(currentProfileProvider),
      profiles: ref.read(profilesProvider),
      groupNames: {for (final group in ref.read(groupsProvider)) group.name},
    );
  }

  List<ProxySourceRow> _rowsOf(List<Proxy> sortedProxies) {
    final sections = _sectionsOf(sortedProxies);
    final selectedName = ref
        .read(getSelectedProxyNameProvider(widget.group.name))
        .getSafeValue('');
    final searching = ref.read(queryProvider).isNotEmpty;
    // Cards keep the slightly taller tab extent; 12 is the grid gap.
    final itemExtent = getItemHeight(widget.cardType) + 4;
    return buildProxySourceRows(
      sections: sections,
      columns: widget.columns,
      nodeRowExtent: itemExtent + 12,
      headerExtent: proxySourceHeaderHeight + 12,
      isExpandedOf: (section) => _sourceExpansion.isExpanded(
        groupName: widget.group.name,
        section: section,
        sections: sections,
        selectedName: selectedName,
        searching: searching,
      ),
    );
  }

  void scrollToSelected() {
    final selectedName = ref
        .read(getSelectedProxyNameProvider(widget.group.name))
        .getSafeValue('');
    final sections = _sectionsOf(proxies);
    if (sections.length > 1) {
      for (final section in sections) {
        if (section.contains(selectedName)) {
          _sourceExpansion.expand(widget.group.name, section.key);
        }
      }
    }
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.hasClients) return;
      final rowOffset = selectedName.isEmpty
          ? null
          : proxySourceRowOffsetOf(_rowsOf(proxies), selectedName);
      _controller.animateTo(
        min(12 + (rowOffset ?? 0), _controller.position.maxScrollExtent),
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeIn,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(themeSettingProvider.select((state) => state.textScale));
    final isMobileView = ref.watch(isMobileViewProvider);
    final sortedProxies = ref.watch(
      sortedGroupProxiesProvider(ref.watch(queryProvider), widget.group.name),
    );
    if (sortedProxies == null) {
      return const SizedBox.shrink();
    }
    proxies = sortedProxies;
    testUrl = widget.group.testUrl;
    // Rebuild sections when bundle membership or member labels change.
    ref.watch(
      currentProfileProvider.select((profile) {
        final bundle = profile?.bundle;
        if (profile == null) return '';
        if (bundle == null) return profile.id;
        return '${profile.id}|${bundle.members.map((m) => '${m.id}:${m.prefix}').join(',')}';
      }),
    );
    ref.watch(
      profilesProvider.select(
        (profiles) => profiles
            .map((profile) => '${profile.id}:${profile.label}')
            .join('|'),
      ),
    );
    final rows = _rowsOf(sortedProxies);
    final baseBottom =
        sortedProxies.isNotEmpty && sortedProxies.length % widget.columns == 0
        ? 88.0
        : 16.0;
    final extra = isMobileView
        ? getFloatingBottomBarReserveHeight(context)
        : 0.0;

    return Align(
      alignment: Alignment.topCenter,
      child: CommonScrollBar(
        controller: _controller,
        child: CustomScrollView(
          key: _getPageStorageKey(),
          controller: _controller,
          slivers: [
            SliverPadding(
              padding: EdgeInsets.only(
                top: 12,
                left: 16,
                right: 16,
                bottom: baseBottom + extra,
              ),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final row = rows[index];
                    return ProxySourceRowView(
                      key: ValueKey(
                        row.isHeader
                            ? 'src_${row.section.key}'
                            : row.proxyKeys.first,
                      ),
                      group: widget.group,
                      row: row,
                      columns: widget.columns,
                      cardType: widget.cardType,
                      gap: 12,
                      onToggleSection: row.isHeader
                          ? () {
                              _sourceExpansion.toggle(
                                widget.group.name,
                                row.section.key,
                                row.expanded,
                              );
                              setState(() {});
                            }
                          : null,
                    );
                  },
                  childCount: rows.length,
                  addAutomaticKeepAlives: false,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DelayTestButton extends ConsumerStatefulWidget {
  final String groupName;
  final Future<void> Function() onClick;

  const DelayTestButton({
    super.key,
    required this.groupName,
    required this.onClick,
  });

  @override
  ConsumerState<DelayTestButton> createState() => _DelayTestButtonState();
}

class _DelayTestButtonState extends ConsumerState<DelayTestButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scale;

  bool get _isTesting => delayTestCoordinator.isTestingGroup(widget.groupName);

  Future<void> _healthcheck() async {
    if (_isTesting) {
      cancelProxyDelayTests(ref);
      return;
    }
    if (delayTestCoordinator.isTesting) {
      return;
    }
    await widget.onClick();
  }

  void _handleTestingChanged() {
    if (!mounted) return;
    if (_isTesting) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
    setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    _scale = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(parent: _controller, curve: const Interval(0, 1)),
    );
    delayTestCoordinator.addListener(_handleTestingChanged);
    _handleTestingChanged();
  }

  @override
  void didUpdateWidget(covariant DelayTestButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.groupName != widget.groupName) {
      _handleTestingChanged();
    }
  }

  @override
  void dispose() {
    delayTestCoordinator.removeListener(_handleTestingChanged);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appSettingProvider.select((state) => state.locale));
    return AnimatedBuilder(
      animation: _controller.view,
      builder: (_, child) {
        final showLoading = _isTesting && _controller.isCompleted;
        final contentScale = showLoading ? 0.0 : _scale.value;
        return Stack(
          alignment: Alignment.center,
          children: [
            WallpaperFab(
              child: FloatingActionButton.extended(
                heroTag: null,
                tooltip: _isTesting ? '取消测速' : appLocalizations.startTest,
                onPressed:
                    widget.groupName.isEmpty ||
                        (delayTestCoordinator.isTesting && !_isTesting)
                    ? null
                    : _healthcheck,
                icon: Transform.scale(
                  scale: contentScale,
                  child: Icon(context.resolveIcon(Icons.network_ping)),
                ),
                label: Transform.scale(
                  scale: contentScale,
                  child: Text(appLocalizations.startTest),
                ),
              ),
            ),
            if (showLoading)
              IgnorePointer(
                child: SizedBox(
                  width: 30,
                  height: 16,
                  child: OverflowBox(
                    maxWidth: 30,
                    maxHeight: 16,
                    child: SpinKitThreeBounce(
                      color:
                          FloatingActionButtonTheme.of(context)
                              .foregroundColor ??
                          context.colorScheme.onPrimaryContainer,
                      size: 16,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

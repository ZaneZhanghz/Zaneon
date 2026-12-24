import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:ui';

import 'package:bett_box/common/common.dart';
import 'package:bett_box/enum/enum.dart';
import 'package:bett_box/models/models.dart';
import 'package:bett_box/pages/editor.dart';
import 'package:bett_box/providers/providers.dart';
import 'package:bett_box/state.dart';
import 'package:bett_box/views/profiles/edit_profile.dart';
import 'package:bett_box/views/profiles/merge_profile.dart';
import 'package:bett_box/views/profiles/override_profile.dart';
import 'package:bett_box/views/profiles/scripts.dart';
import 'package:bett_box/widgets/widgets.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';

import 'add_profile.dart';
import 'nodes.dart';

part 'profiles/node_tree.dart';
part 'profiles/profile_item.dart';
part 'profiles/reorder_sheet.dart';

class ProfilesView extends ConsumerStatefulWidget {
  const ProfilesView({super.key});

  @override
  ConsumerState<ProfilesView> createState() => _ProfilesViewState();
}

class _ProfilesViewState extends ConsumerState<ProfilesView>
    with TickerProviderStateMixin {
  Function? applyConfigDebounce;
  late final AnimationController _flashController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );
  static final _flashCurve = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(
        begin: 0.0,
        end: 1.0,
      ).chain(CurveTween(curve: Curves.easeOut)),
      weight: 25,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: 1.0,
        end: 0.0,
      ).chain(CurveTween(curve: Curves.easeIn)),
      weight: 75,
    ),
  ]);
  static const _searchLimit = 12;

  String _query = '';
  final _scrollController = ScrollController();
  bool get _showNodes => ref.read(profilesSlideProvider).showNodes;

  void _handleSearch(String value) {
    if (_query == value) return;
    setState(() => _query = value);
  }

  void _handleSearchProfiles(String value) => _handleSearch(value);

  void _handleSearchNodes(String value) => _handleSearch(value);

  void _handleSlideChanged(int index) {
    final showNodes = index == 1;
    if (_showNodes == showNodes) return;
    ref.read(profilesSlideProvider.notifier).show(showNodes);
  }

  void _handleShowAddNode() {
    final context = globalState.navigatorKey.currentState?.context;
    if (context == null) return;
    showEditNode(context);
  }

  void _toggleExpanded(String id) {
    if (system.isAndroid &&
        ref.read(
          appSettingProvider.select((s) => s.enableNavBarHapticFeedback),
        )) {
      HapticFeedback.selectionClick();
    }
    setState(() {
      if (!_profileTreeExpandedCards.remove(id)) {
        _profileTreeExpandedCards.add(id);
      }
    });
  }

  @override
  void dispose() {
    _flashController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Widget _buildProfileItem(
    Profile profile,
    List<Profile> profiles,
    String? currentProfileId, {
    bool nested = false,
  }) {
    return ProfileItem(
      key: Key(profile.id),
      profile: profile,
      profiles: profiles,
      nested: nested,
      expanded: _profileTreeExpandedCards.contains(profile.id),
      onToggleExpanded: () => _toggleExpanded(profile.id),
      mergedInto: switch (profiles.bundlesOf(profile.id).firstOrNull) {
        final bundle? => bundle.label ?? bundle.id,
        null => null,
      },
      groupValue: currentProfileId,
      currentLabel: switch (profile.bundle) {
        null => null,
        final bundle =>
          currentProfileId == profile.id
              ? '当前：合并'
              : switch (bundle.members
                    .where((member) => member.id == currentProfileId)
                    .firstOrNull) {
                  final member? =>
                    '当前：${profiles.getProfile(member.id)?.label ?? member.id}',
                  null => null,
                },
      },
      onChanged: (profileId) {
        ref.read(currentProfileIdProvider.notifier).value = profileId;
      },
    );
  }

  GridItem _buildGridItem(
    Profile profile,
    List<Profile> profiles,
    String? currentProfileId,
    int columns, {
    bool nested = false,
  }) {
    return GridItem(
      key: ValueKey(profile.id),
      // Merged (bundle) profile spans the full row; standalone
      // profiles flow from the second row.
      crossAxisCellCount:
          _profileTreeExpandedCards.contains(profile.id) ||
              profile.bundle != null
          ? columns
          : 1,
      child: _buildProfileItem(
        profile,
        profiles,
        currentProfileId,
        nested: nested,
      ),
    );
  }

  List<GridItem> _buildGridItems(
    List<Profile> profiles,
    String? currentProfileId,
    int columns,
    Set<String> folded,
  ) {
    // v0.0.9: no extra nested member card under a bundle; the bundle
    // header shows 当前：合并/成员名 and the member switch marks it.
    final visible = [
      for (final profile in profiles)
        if (!folded.contains(profile.id)) profile,
    ];
    final ordered = [
      ...visible.where((p) => p.bundle != null),
      ...visible.where((p) => p.bundle == null),
    ];
    return [
      for (final profile in ordered)
        _buildGridItem(profile, profiles, currentProfileId, columns),
    ];
  }

  void _handleShowAddExtendPage() {
    showExtend(
      globalState.navigatorKey.currentState!.context,
      builder: (_, type) {
        return AdaptiveSheetScaffold(
          type: type,
          body: AddProfileView(
            context: globalState.navigatorKey.currentState!.context,
          ),
          title: appLocalizations.add,
        );
      },
    );
  }

  Future<void> _updateProfiles() async {
    final profiles = globalState.config.profiles;
    final messages = <String>[];
    final updateProfiles = profiles.map<Future<void>>((profile) async {
      if (profile.type != ProfileType.url) return;
      globalState.appController.setProfile(profile.copyWith(isUpdating: true));
      try {
        await globalState.appController.updateProfile(profile);
      } on Object catch (e) {
        messages.add('${profile.label ?? profile.id}: ${e.formatError}\n');
        globalState.appController.setProfile(
          profile.copyWith(isUpdating: false),
        );
      }
    });
    await Future.wait(updateProfiles);
    if (messages.isNotEmpty) {
      unawaited(
        globalState.showMessage(
          title: appLocalizations.tip,
          message: TextSpan(
            children: [for (final message in messages) TextSpan(text: message)],
          ),
          cancelable: false,
        ),
      );
    }
  }

  Widget _buildSwitchAction() {
    final color = context.colorScheme.secondaryContainer;
    return AnimatedBuilder(
      animation: _flashController,
      builder: (_, child) => IconButton(
        onPressed: () => ref.read(profilesSlideProvider.notifier).toggle(),
        tooltip: _showNodes ? appLocalizations.profiles : appLocalizations.node,
        style: IconButton.styleFrom(
          backgroundColor: color.withValues(
            alpha: _flashCurve.evaluate(_flashController),
          ),
        ),
        icon: child!,
      ),
      child: AppIcon(
        _showNodes ? Icons.description_outlined : Icons.hive_outlined,
      ),
    );
  }

  void _handleSort() {
    final profiles = globalState.config.profiles;
    showSheet(
      context: context,
      builder: (_, type) {
        return _ReorderableSheet<Profile>(
          type: type,
          title: appLocalizations.profilesSort,
          items: profiles,
          keyOf: (profile) => profile.id,
          labelOf: (profile) => profile.label ?? profile.id,
          onSave: globalState.appController.setProfiles,
        );
      },
    );
  }

  void _handleSortNodes() {
    final nodes = ref.read(nodesProvider);
    showSheet(
      context: context,
      builder: (_, type) {
        return _ReorderableSheet<ProxyNode>(
          type: type,
          title: appLocalizations.nodesSort,
          items: nodes,
          keyOf: (node) => node.id,
          labelOf: (node) => node.name,
          onSave: (list) => ref.read(nodesProvider.notifier).value = list,
        );
      },
    );
  }

  List<Widget> _buildActions() {
    return [
      IconButton(
        onPressed: () {
          showExtend(
            context,
            builder: (_, type) {
              return const ScriptsView();
            },
          );
        },
        tooltip: appLocalizations.script,
        icon: Consumer(
          builder: (_, ref, _) {
            final isScriptMode =
                ref.watch(currentProfileScriptProvider) != null ||
                ref.watch(
                  currentProfileProvider.select(
                    (profile) => profile?.isManaged ?? false,
                  ),
                );
            return AppIcon(
              Icons.terminal_outlined,
              color: isScriptMode ? context.colorScheme.primary : null,
            );
          },
        ),
      ),
      _buildSwitchAction(),
      if (_showNodes)
        IconButton(
          onPressed: _handleSortNodes,
          tooltip: appLocalizations.sort,
          icon: const AppIcon(Icons.sort),
        )
      else
        CommonPopupBox(
          popup: CommonPopupMenu(
            items: [
              PopupMenuItemData(
                icon: Icons.sync,
                label: appLocalizations.syncAll,
                onPressed: _updateProfiles,
              ),
              PopupMenuItemData(
                icon: Icons.sort,
                label: appLocalizations.sort,
                onPressed: _handleSort,
              ),
            ],
          ),
          targetBuilder: (open) => IconButton(
            onPressed: open,
            tooltip: appLocalizations.more,
            icon: const AppIcon(Icons.more_vert),
          ),
        ),
    ];
  }

  Widget _buildFAB() {
    final isMobileView = ref.watch(isMobileViewProvider);
    final label = _showNodes
        ? appLocalizations.addNode
        : appLocalizations.addProfile;
    return Padding(
      padding: EdgeInsets.only(
        bottom: isMobileView
            ? getFloatingBottomBarFABReserveHeight(context)
            : 0,
      ),
      child: WallpaperFab(
        child: FloatingActionButton.extended(
          heroTag: null,
          onPressed: _showNodes ? _handleShowAddNode : _handleShowAddExtendPage,
          icon: const AppIcon(Icons.add),
          label: Text(label),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appSettingProvider.select((state) => state.locale));
    final (:showNodes, :animate) = ref.watch(profilesSlideProvider);
    final nodesEmpty = ref.watch(
      nodesProvider.select((nodes) => nodes.isEmpty),
    );
    final searchable = showNodes
        ? ref.watch(
            nodesProvider.select((nodes) => nodes.length > _searchLimit),
          )
        : ref.watch(
            profilesProvider.select(
              (profiles) => profiles.length > _searchLimit,
            ),
          );
    ref.listen(profilesSlideProvider, (prev, next) {
      if (prev?.showNodes == next.showNodes) return;
      _handleSearch('');
      if (!next.animate) return;
      _flashController.forward(from: 0);
    });
    ref.listen(
      profilesProvider.select((profiles) => profiles.length > _searchLimit),
      (_, next) {
        if (!next && !_showNodes) _handleSearch('');
      },
    );
    ref.listen(nodesProvider.select((nodes) => nodes.length > _searchLimit), (
      _,
      next,
    ) {
      if (!next && _showNodes) _handleSearch('');
    });
    return CommonScaffold(
      title: showNodes ? appLocalizations.node : appLocalizations.profiles,
      floatingActionButton: _buildFAB(),
      searchState: searchable
          ? AppBarSearchState(
              onSearch: showNodes ? _handleSearchNodes : _handleSearchProfiles,
            )
          : null,
      actions: _buildActions(),
      body: SlidePages(
        index: showNodes ? 1 : 0,
        animate: animate,
        scrollable: !(system.isAndroid && nodesEmpty && !showNodes),
        onChanged: _handleSlideChanged,
        children: [
          _buildProfiles(showNodes ? '' : _query),
          if (showNodes) NodesBody(query: _query) else const NodesBody(),
        ],
      ),
    );
  }

  Widget _buildProfiles(String query) {
    final keyword = query.toLowerCase();
    return ActiveConsumer(
      builder: (_, ref) {
        final profilesSelectorState = ref.watch(profilesSelectorStateProvider);
        final isMobileView = ref.watch(isMobileViewProvider);
        final profiles = profilesSelectorState.profiles;
        if (profiles.isEmpty) {
          return NullStatus(
            label: appLocalizations.nullProfileDesc,
            icon: Icons.description_outlined,
          );
        }
        final matches = keyword.isEmpty
            ? null
            : [
                for (final profile in profiles)
                  if ((profile.label ?? profile.id).toLowerCase().contains(
                    keyword,
                  ))
                    profile,
              ];
        if (matches != null && matches.isEmpty) {
          return NullStatus(label: appLocalizations.noData, icon: Icons.search);
        }
        final folded = matches == null
            ? profiles.collapsedMemberIds
            : const <String>{};
        final topLevel =
            matches?.length ??
            profiles.where((profile) => !folded.contains(profile.id)).length;
        final columns = system.isAndroid
            ? 1
            : topLevel < profilesSelectorState.columns
            ? topLevel
            : profilesSelectorState.columns;
        final currentProfileId = profilesSelectorState.currentProfileId;
        final items = matches == null
            ? _buildGridItems(profiles, currentProfileId, columns, folded)
            : [
                for (final profile in [
                  ...matches.where((p) => p.bundle != null),
                  ...matches.where((p) => p.bundle == null),
                ])
                  _buildGridItem(
                    profile,
                    profiles,
                    currentProfileId,
                    columns,
                  ),
              ];
        return ScrollEdgeRise(
          builder: (context, rise) {
            final padding = EdgeInsets.only(
              left: 16,
              right: 16,
              top: 16 + rise,
              bottom:
                  (topLevel % columns == 0 ? 88 : 16) +
                  (isMobileView
                      ? getFloatingBottomBarReserveHeight(context)
                      : 0),
            );
            return CommonScrollBar(
              controller: _scrollController,
              child: ScrollConfiguration(
                behavior: ScrollConfiguration.of(context)
                    .copyWith(scrollbars: false),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: columns == 1
                      ? ListView.separated(
                          key: profilesStoreKey,
                          controller: _scrollController,
                          padding: padding,
                          itemCount: items.length,
                          itemBuilder: (_, index) => KeyedSubtree(
                            key: items[index].key,
                            child: items[index].child,
                          ),
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 14),
                        )
                      : SingleChildScrollView(
                          key: profilesStoreKey,
                          controller: _scrollController,
                          padding: padding,
                          child: Grid(
                            rowAligned: true,
                            mainAxisSpacing: 14,
                            crossAxisSpacing: 14,
                            crossAxisCount: columns,
                            children: items,
                          ),
                        ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}


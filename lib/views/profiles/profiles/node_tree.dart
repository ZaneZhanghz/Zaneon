part of '../profiles.dart';

/// Read-only node tree shown when a profile card is expanded.
///
/// Node data comes from `globalState.writeExpandedConfig` with
/// `refresh: false`: the core exports the profile with proxy-providers
/// expanded from their local cache, so expanding a card never switches,
/// refreshes or writes back the profile. Only each proxy's name and type
/// are kept; credentials in the exported config are never displayed.

typedef _ProfileNodeEntry = ({String name, String type});

class _ProfileNodesResult {
  final List<_ProfileNodeEntry> nodes;
  final bool failed;

  const _ProfileNodesResult(this.nodes, {this.failed = false});
}

/// Session-level expansion memory: survives list recycling and leaving the
/// profiles page, but is not persisted.
final Set<String> _profileTreeExpandedCards = {};
final Set<String> _profileTreeExpandedMembers = {};

/// Weighted LRU for parsed node trees (v0.0.7): cost is the node count,
/// so one huge aggregated profile cannot pin the whole budget and many
/// small ones cannot accumulate without bound. Keyed by profile id; the
/// stamp (subscription revision proxy: lastUpdateDate + file/provider
/// mtimes) decides validity, so an unchanged subscription is never
/// re-exported or re-decoded.
const _profileNodesCacheMaxCost = 4000;
const _profileNodesCacheMaxEntries = 12;
final Map<String, ({String stamp, _ProfileNodesResult result})>
_profileNodesCache = {};
int _profileNodesCacheCost = 0;
int _profileNodesCacheHits = 0;
int _profileNodesCacheMisses = 0;
int _profileNodesCacheEvictions = 0;

/// Debug metrics for the node-tree cache (hits/misses/evictions/cost).
({int hits, int misses, int evictions, int cost, int entries})
get profileNodesCacheMetrics => (
  hits: _profileNodesCacheHits,
  misses: _profileNodesCacheMisses,
  evictions: _profileNodesCacheEvictions,
  cost: _profileNodesCacheCost,
  entries: _profileNodesCache.length,
);

void _cacheProfileNodes(
  String id,
  String stamp,
  _ProfileNodesResult result,
) {
  final cost = result.nodes.length;
  final old = _profileNodesCache.remove(id);
  if (old != null) _profileNodesCacheCost -= old.result.nodes.length;
  // A single tree larger than the whole budget is not cached; the caller
  // still holds the result for this expansion.
  if (cost > _profileNodesCacheMaxCost) return;
  _profileNodesCache[id] = (stamp: stamp, result: result);
  _profileNodesCacheCost += cost;
  while (_profileNodesCache.length > _profileNodesCacheMaxEntries ||
      _profileNodesCacheCost > _profileNodesCacheMaxCost) {
    final eldest = _profileNodesCache.keys.first;
    if (eldest == id) break;
    final evicted = _profileNodesCache.remove(eldest)!;
    _profileNodesCacheCost -= evicted.result.nodes.length;
    _profileNodesCacheEvictions++;
  }
}
final Map<String, Future<_ProfileNodesResult>> _profileNodesInFlight = {};

List<_ProfileNodeEntry> _parseProfileNodes(String text) {
  final decoded = jsonDecode(text);
  if (decoded is! Map) {
    throw const FormatException('Profile config is not a map');
  }
  final proxies = decoded['proxies'];
  if (proxies == null) return const [];
  if (proxies is! List) {
    throw const FormatException('Profile proxies is not a list');
  }
  return [
    for (final proxy in proxies)
      if (proxy is Map)
        if (proxy['name'] case final String name when name.isNotEmpty)
          (
            name: name,
            type: switch (proxy['type']) {
              final String type => type,
              _ => '',
            },
          ),
  ];
}

Future<_ProfileNodesResult> _loadProfileNodes(Profile profile) async {
  var stamp = '';
  try {
    final stat = await File(await appPath.getProfilePath(profile.id)).stat();
    stamp = '${stat.modified.microsecondsSinceEpoch}:${stat.size}';
    // Provider files can change without the profile file changing.
    final providersDir = Directory(
      '${await appPath.getProvidersDirPath(profile.id)}'
      '${Platform.pathSeparator}proxies',
    );
    if (await providersDir.exists()) {
      final files = [
        await for (final entity in providersDir.list())
          if (entity is File) entity,
      ]..sort((a, b) => a.path.compareTo(b.path));
      for (final file in files) {
        final providerStat = await file.stat();
        stamp =
            '$stamp|${providerStat.modified.microsecondsSinceEpoch}'
            ':${providerStat.size}';
      }
    }
  } catch (_) {
    // A missing file surfaces as a failed export below.
  }
  final cached = _profileNodesCache[profile.id];
  if (stamp.isNotEmpty && cached != null && cached.stamp == stamp) {
    _profileNodesCacheHits++;
    // Refresh LRU order.
    _profileNodesCache.remove(profile.id);
    _profileNodesCache[profile.id] = cached;
    return cached.result;
  }
  _profileNodesCacheMisses++;
  final key = '${profile.id}:$stamp';
  final inFlight = _profileNodesInFlight[key];
  if (inFlight != null) return inFlight;
  final future = _exportProfileNodes(profile, stamp);
  _profileNodesInFlight[key] = future;
  try {
    return await future;
  } finally {
    if (identical(_profileNodesInFlight[key], future)) {
      // The future was already awaited above; removing it only drops
      // the in-flight bookkeeping entry.
      final removed = _profileNodesInFlight.remove(key);
      if (removed != null) unawaited(removed);
    }
  }
}

Future<_ProfileNodesResult> _exportProfileNodes(
  Profile profile,
  String stamp,
) async {
  String? exportedPath;
  try {
    exportedPath = await globalState.writeExpandedConfig(profile);
    final text = await File(exportedPath).readAsString();
    final nodes = await Isolate.run(() => _parseProfileNodes(text));
    final result = _ProfileNodesResult(nodes);
    if (stamp.isNotEmpty) {
      _cacheProfileNodes(profile.id, stamp, result);
    }
    return result;
  } catch (_) {
    // The raw error may embed a subscription or provider URL, so only a
    // generic parse-failure message is shown in the tree.
    return const _ProfileNodesResult([], failed: true);
  } finally {
    if (exportedPath != null) {
      try {
        await File(exportedPath).delete();
      } catch (_) {}
    }
  }
}

/// Animates [builder]'s content open and closed over [midDuration] (200ms),
/// building it only after the section has been expanded once so collapsed
/// cards never load node data.
class _TreeExpandSection extends StatefulWidget {
  final bool expanded;
  final Widget Function(BuildContext context) builder;

  const _TreeExpandSection({required this.expanded, required this.builder});

  @override
  State<_TreeExpandSection> createState() => _TreeExpandSectionState();
}

class _TreeExpandSectionState extends State<_TreeExpandSection>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: midDuration,
    value: widget.expanded ? 1 : 0,
  );
  late final Animation<double> _animation = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );
  late bool _everExpanded = widget.expanded;

  @override
  void initState() {
    super.initState();
    // Unload the subtree once the collapse animation finishes so folded
    // cards release their lists instead of staying alive all session.
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.dismissed &&
          !widget.expanded &&
          _everExpanded &&
          mounted) {
        setState(() => _everExpanded = false);
      }
    });
  }

  @override
  void didUpdateWidget(_TreeExpandSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.expanded == oldWidget.expanded) return;
    if (widget.expanded) {
      _everExpanded = true;
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizeTransition(
      sizeFactor: _animation,
      alignment: Alignment.topCenter,
      child: _everExpanded
          ? widget.builder(context)
          : const SizedBox(width: double.infinity, height: 0),
    );
  }
}

class _ProfileNodeTree extends StatefulWidget {
  final Profile profile;
  final List<Profile> profiles;
  final bool expanded;
  final String? groupValue;
  final void Function(String? value) onChanged;

  const _ProfileNodeTree({
    required this.profile,
    required this.profiles,
    required this.expanded,
    required this.groupValue,
    required this.onChanged,
  });

  @override
  State<_ProfileNodeTree> createState() => _ProfileNodeTreeState();
}

class _ProfileNodeTreeState extends State<_ProfileNodeTree> {
  final Map<String, _ProfileNodesResult> _results = {};
  final Map<String, DateTime?> _targetDates = {};
  final Set<String> _loading = {};
  final Set<String> _expandedMembers = {};

  List<Profile> get _targets {
    final bundle = widget.profile.bundle;
    if (bundle == null) return [widget.profile];
    return [
      for (final member in bundle.members)
        ?widget.profiles.getProfile(member.id),
    ];
  }

  String _memberKey(String memberId) => '${widget.profile.id}/$memberId';

  @override
  void initState() {
    super.initState();
    _expandedMembers.addAll([
      for (final member
          in widget.profile.bundle?.members ?? const <BundleMember>[])
        if (_profileTreeExpandedMembers.contains(_memberKey(member.id)))
          member.id,
    ]);
    if (widget.expanded) _loadTargets();
  }

  @override
  void didUpdateWidget(_ProfileNodeTree oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profile.id != widget.profile.id) {
      _results.clear();
      _targetDates.clear();
      _expandedMembers
        ..clear()
        ..addAll([
          for (final member
              in widget.profile.bundle?.members ?? const <BundleMember>[])
            if (_profileTreeExpandedMembers.contains(_memberKey(member.id)))
              member.id,
        ]);
    }
    if (widget.expanded) {
      _loadTargets(retryFailed: !oldWidget.expanded);
    }
  }

  void _loadTargets({bool retryFailed = false}) {
    // Bundle member cards own their node trees and load them when their
    // expand control is used. Do not issue a second load from the bundle
    // tree; standalone profile cards load their own tree here.
    if (widget.profile.bundle != null) return;
    for (final target in _targets) {
      final result = _results[target.id];
      if (result != null &&
          _targetDates[target.id] == target.lastUpdateDate &&
          !(retryFailed && result.failed)) {
        continue;
      }
      unawaited(_load(target));
    }
  }

  Future<void> _load(Profile target) async {
    if (!_loading.add(target.id)) return;
    _targetDates[target.id] = target.lastUpdateDate;
    final result = await _loadProfileNodes(target);
    _loading.remove(target.id);
    if (!mounted) return;
    setState(() => _results[target.id] = result);
    final current = _targets
        .where((item) => item.id == target.id)
        .firstOrNull;
    if (current != null && current.lastUpdateDate != target.lastUpdateDate) {
      unawaited(_load(current));
    }
  }

  void _toggleMember(String memberId) {
    setState(() {
      if (_expandedMembers.remove(memberId)) {
        _profileTreeExpandedMembers.remove(_memberKey(memberId));
      } else {
        _expandedMembers.add(memberId);
        _profileTreeExpandedMembers.add(_memberKey(memberId));
      }
    });
  }

  Widget _buildMessage(
    BuildContext context,
    String text, {
    bool error = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
      child: Text(
        text,
        style: error
            ? context.textTheme.bodyMedium?.copyWith(
                color: context.colorScheme.error,
              )
            : context.textTheme.bodyMedium?.toLight,
      ),
    );
  }

  Widget _buildNodeRow(BuildContext context, _ProfileNodeEntry node) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          Expanded(
            child: EmojiText(
              node.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.textTheme.bodyMedium,
            ),
          ),
          if (node.type.isNotEmpty) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: context.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                node.type.toUpperCase(),
                style: context.textTheme.labelSmall?.toLight,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildNodes(BuildContext context, String profileId) {
    final result = _results[profileId];
    if (result == null) {
      return const SizedBox(
        height: 48,
        child: Center(
          child: SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    if (result.failed) {
      return _buildMessage(
        context,
        appLocalizations.profileParseErrorDesc,
        error: true,
      );
    }
    final nodes = result.nodes;
    if (nodes.isEmpty) {
      return _buildMessage(context, appLocalizations.nodeImportEmpty);
    }
    return SizedBox(
      height: math.min(nodes.length * 36.0, 320.0),
      child: ListView.builder(
        primary: false,
        itemExtent: 36,
        itemCount: nodes.length,
        itemBuilder: (context, index) => KeyedSubtree(
          key: ValueKey('$profileId#$index'),
          child: _buildNodeRow(context, nodes[index]),
        ),
      ),
    );
  }

  Widget _buildMember(BuildContext context, BundleMember member) {
    final target = widget.profiles.getProfile(member.id);
    if (target == null) {
      return SizedBox(
        height: 44,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: [
              Expanded(
                child: EmojiText(
                  member.id,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.textTheme.bodyMedium?.toLight,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                appLocalizations.noData,
                style: context.textTheme.labelSmall?.toLight,
              ),
            ],
          ),
        ),
      );
    }
    // v0.0.9: member renders as a full original-style profile card
    // (expiry, usage bar, traffic/nodes/update, three-dot menu), plus
    // the member switch and the expand arrow for its node tree.
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ProfileItem(
        key: Key('member-${widget.profile.id}-${target.id}'),
        profile: target,
        profiles: widget.profiles,
        nested: true,
        mergedInto: widget.profile.label ?? widget.profile.id,
        expanded: _expandedMembers.contains(member.id),
        onToggleExpanded: () => _toggleMember(member.id),
        groupValue: widget.groupValue,
        onChanged: widget.onChanged,
        memberSwitchValue: target.id == widget.groupValue,
        onMemberSwitchChanged: (value) =>
            widget.onChanged(value ? target.id : widget.profile.id),
      ),
    );
  }

  Widget _buildBundle(BuildContext context) {
    final members = widget.profile.bundle?.members ?? const <BundleMember>[];
    if (members.isEmpty) {
      return _buildMessage(context, appLocalizations.bundleNoMembers);
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final member in members) _buildMember(context, member),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return _TreeExpandSection(
      expanded: widget.expanded,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Divider(
              height: 1,
              thickness: 1,
              color: context.colorScheme.outlineVariant,
            ),
            const SizedBox(height: 10),
            if (widget.profile.bundle != null)
              _buildBundle(context)
            else
              _buildNodes(context, widget.profile.id),
          ],
        ),
      ),
    );
  }
}

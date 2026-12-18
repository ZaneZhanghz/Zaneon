import 'package:bett_box/common/common.dart';
import 'package:bett_box/enum/enum.dart';
import 'package:bett_box/models/models.dart';
import 'package:bett_box/providers/providers.dart';
import 'package:bett_box/state.dart';
import 'package:bett_box/widgets/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'card.dart';
import 'common.dart';

/// Three-level proxy browsing: policy group -> source (profile) -> node.
///
/// Source attribution, in order of reliability:
/// 1. Bundle (aggregated) profiles: the core merge renames every member
///    node to `[ <prefix> ] - <original>` (core/profile_merge.go
///    prefixProxyName), where prefix is BundleMember.prefix or, when unset,
///    bundlePrefixOf(member label). Matching that bracket form against the
///    current bundle's members is therefore authoritative. The bracket is
///    not required at position 0: the built-in managed script normalizes
///    node names and prepends a region flag (`🇭🇰 [ <prefix> ] - ...`),
///    which used to break attribution and flatten managed profiles to a
///    single level (fixed v0.0.7). Section titles show the member's
///    explicit prefix label when set, otherwise the subscription name.
///    Members sharing one prefix are merged into a single section because
///    their nodes are indistinguishable by name; members with an empty
///    prefix cannot be told apart either, so their nodes land in the
///    unlabelled section and the header says so.
/// 2. Any other profile: if node names carry at least two distinct
///    `[ <prefix> ] - ` brackets (script aggregation), group by bracket.
/// 3. Otherwise a single section, which callers render flat (no header),
///    preserving the previous two-level layout for plain profiles.
///
/// Sub-groups (region groups etc.) and built-ins are never attributed to a
/// source; they get their own section so they stay usable as before.
class ProxySourceSection {
  final String key;
  final String title;
  final String? subtitle;
  final List<Proxy> proxies;
  final bool isGroupSection;

  ProxySourceSection({
    required this.key,
    required this.title,
    this.subtitle,
    required this.proxies,
    this.isGroupSection = false,
  });

  late final Set<String> _names = {for (final proxy in proxies) proxy.name};

  bool contains(String proxyName) =>
      proxyName.isNotEmpty && _names.contains(proxyName);
}

const _groupTypes = {'Selector', 'URLTest', 'Fallback', 'LoadBalance'};
const _builtinTypes = {
  'Direct',
  'Reject',
  'RejectDrop',
  'Pass',
  'Compatible',
  'Rematch',
  'Dns',
};

final _bracketPrefixPattern = RegExp(r'\[ (.+?) \] - ');

/// True when [name] carries the `[ <prefix> ] - ` source bracket at the
/// start or right after a prepended region flag / short decoration.
bool _hasSourceBracket(String name, String prefix) {
  final index = name.indexOf('[ $prefix ] - ');
  return index == 0 || (index > 0 && index <= 8);
}

bool _isGroupLike(Proxy proxy, Set<String> groupNames) {
  return groupNames.contains(proxy.name) ||
      _groupTypes.contains(proxy.type) ||
      _builtinTypes.contains(proxy.type);
}

/// Memoized sections (v0.0.7): grouping is a topology snapshot, rebuilt
/// only when the proxy list identity or the profile/bundle fingerprint
/// changes. Delay and selection updates reuse the same list, so they
/// never trigger regrouping; repeated calls within one build (header,
/// rows, height) compute once.
final Map<String, List<ProxySourceSection>> _sectionsCache = {};
final Expando<Map<String, ProxySourceSection>> _sectionIndexByName =
    Expando('proxySourceSectionIndex');

String _sectionsCacheKey(
  List<Proxy> proxies,
  Profile? currentProfile,
  List<Profile> profiles,
  Set<String> groupNames,
) {
  final bundle = currentProfile?.bundle;
  final members = bundle == null
      ? ''
      : bundle.members.map((m) => '${m.id}:${m.prefix}').join(',');
  final labels = profiles.map((p) => '${p.id}:${p.label}').join('|');
  return '${identityHashCode(proxies)}:${proxies.length}'
      ':${currentProfile?.id}:${currentProfile?.lastUpdateDate}'
      ':$members:$labels:${groupNames.length}';
}

/// O(1) selected-source lookup for collapsed group headers.
String? proxySourceTitleOf(
  List<ProxySourceSection> sections,
  String proxyName,
) {
  if (sections.length <= 1 || proxyName.isEmpty) return null;
  var index = _sectionIndexByName[sections];
  if (index == null) {
    index = {
      for (final section in sections)
        for (final proxy in section.proxies) proxy.name: section,
    };
    _sectionIndexByName[sections] = index;
  }
  return index[proxyName]?.title;
}

List<ProxySourceSection> buildProxySourceSections({
  required List<Proxy> proxies,
  required Profile? currentProfile,
  required List<Profile> profiles,
  required Set<String> groupNames,
}) {
  if (proxies.isEmpty) return const [];
  final cacheKey = _sectionsCacheKey(
    proxies,
    currentProfile,
    profiles,
    groupNames,
  );
  final cached = _sectionsCache.remove(cacheKey);
  if (cached != null) {
    _sectionsCache[cacheKey] = cached;
    return cached;
  }
  final sections = _buildProxySourceSections(
    proxies: proxies,
    currentProfile: currentProfile,
    profiles: profiles,
    groupNames: groupNames,
  );
  if (_sectionsCache.length >= 64) _sectionsCache.clear();
  _sectionsCache[cacheKey] = sections;
  return sections;
}

List<ProxySourceSection> _buildProxySourceSections({
  required List<Proxy> proxies,
  required Profile? currentProfile,
  required List<Profile> profiles,
  required Set<String> groupNames,
}) {
  final groupLike = <Proxy>[];
  final nodes = <Proxy>[];
  for (final proxy in proxies) {
    (_isGroupLike(proxy, groupNames) ? groupLike : nodes).add(proxy);
  }

  final nodeSections = _buildNodeSections(nodes, currentProfile, profiles);
  return [
    if (groupLike.isNotEmpty)
      ProxySourceSection(
        key: 'groups',
        title: '策略组',
        proxies: groupLike,
        isGroupSection: true,
      ),
    ...nodeSections,
  ];
}

List<ProxySourceSection> _buildNodeSections(
  List<Proxy> nodes,
  Profile? currentProfile,
  List<Profile> profiles,
) {
  if (nodes.isEmpty) return const [];
  final bundle = currentProfile?.bundle;
  if (bundle != null && bundle.members.isNotEmpty) {
    return _bundleSections(nodes, bundle, profiles);
  }
  return _bracketSections(nodes, currentProfile);
}

List<ProxySourceSection> _bundleSections(
  List<Proxy> nodes,
  ProfileBundle bundle,
  List<Profile> profiles,
) {
  // prefix -> member titles, in bundle order. Same prefix merges.
  // Title: the explicit prefix label when the user set one, otherwise
  // the subscription (profile) name.
  final labelsByPrefix = <String, List<String>>{};
  final emptyPrefixLabels = <String>[];
  for (final member in bundle.members) {
    final profile = profiles.getProfile(member.id);
    // Mirror controller/bundles.dart exactly so the prefix we match is
    // the prefix the core merge actually wrote into node names.
    final prefix =
        member.prefix ?? bundlePrefixOf(profile?.label ?? member.id);
    final label =
        member.prefix ?? profile?.label ?? (prefix.isEmpty ? member.id : prefix);
    if (prefix.isEmpty) {
      if (!emptyPrefixLabels.contains(label)) emptyPrefixLabels.add(label);
      continue;
    }
    final labels = labelsByPrefix.putIfAbsent(prefix, () => []);
    if (!labels.contains(label)) labels.add(label);
  }

  // Longest prefix first: `[ A ] - x` must not swallow `[ A ] - x ] - y`
  // when both `A` and `A ] - x` are member prefixes.
  final prefixes = labelsByPrefix.keys.toList()
    ..sort((a, b) => b.length.compareTo(a.length));
  final byPrefix = <String, List<Proxy>>{
    for (final prefix in labelsByPrefix.keys) prefix: [],
  };
  final unmatched = <Proxy>[];
  for (final node in nodes) {
    String? matched;
    for (final prefix in prefixes) {
      if (_hasSourceBracket(node.name, prefix)) {
        matched = prefix;
        break;
      }
    }
    if (matched == null) {
      unmatched.add(node);
    } else {
      byPrefix[matched]!.add(node);
    }
  }

  return [
    for (final entry in labelsByPrefix.entries)
      if (byPrefix[entry.key]!.isNotEmpty)
        ProxySourceSection(
          key: 'bundle:${entry.key}',
          title: entry.value.join(' / '),
          subtitle: entry.value.length > 1
              ? '同前缀 [ ${entry.key} ]，节点无法区分来源'
              : '[ ${entry.key} ]',
          proxies: byPrefix[entry.key]!,
        ),
    if (unmatched.isNotEmpty)
      ProxySourceSection(
        key: 'unmatched',
        title: '未标注来源',
        subtitle: emptyPrefixLabels.isEmpty
            ? null
            : '含无前缀配置：${emptyPrefixLabels.join('、')}',
        proxies: unmatched,
      ),
  ];
}

List<ProxySourceSection> _bracketSections(
  List<Proxy> nodes,
  Profile? currentProfile,
) {
  final byPrefix = <String, List<Proxy>>{};
  final unmatched = <Proxy>[];
  for (final node in nodes) {
    final match = _bracketPrefixPattern.firstMatch(node.name);
    final prefix = (match != null && match.start <= 8)
        ? match.group(1)
        : null;
    if (prefix == null || prefix.isEmpty) {
      unmatched.add(node);
    } else {
      byPrefix.putIfAbsent(prefix, () => []).add(node);
    }
  }
  if (byPrefix.length < 2) {
    return [
      ProxySourceSection(
        key: 'all',
        title: currentProfile?.label ?? '节点',
        proxies: nodes,
      ),
    ];
  }
  return [
    for (final entry in byPrefix.entries)
      ProxySourceSection(
        key: 'bracket:${entry.key}',
        title: entry.key,
        proxies: entry.value,
      ),
    if (unmatched.isNotEmpty)
      ProxySourceSection(
        key: 'unmatched',
        title: '未标注来源',
        proxies: unmatched,
      ),
  ];
}

/// Manual expand/collapse state for source sections, keyed by
/// (group, section). Defaults: the section holding the current selection
/// is expanded (so group -> source -> node path is visible on open), or
/// the first section when the selection is elsewhere/absent. Searching
/// forces every section open so filtered nodes are never hidden.
class ProxySourceExpansion {
  final Map<String, bool> _manual = {};
  final Map<String, int> _versions = {};

  /// Per-group change counter so toggling one group's section does not
  /// invalidate other groups' cached slivers.
  int versionOf(String groupName) => _versions[groupName] ?? 0;

  void _bump(String groupName) =>
      _versions[groupName] = versionOf(groupName) + 1;

  String _key(String groupName, String sectionKey) =>
      '$groupName\u0000$sectionKey';

  bool isExpanded({
    required String groupName,
    required ProxySourceSection section,
    required List<ProxySourceSection> sections,
    required String selectedName,
    required bool searching,
  }) {
    if (sections.length <= 1 || searching) return true;
    final manual = _manual[_key(groupName, section.key)];
    if (manual != null) return manual;
    if (section.contains(selectedName)) return true;
    final anyContains = sections.any((s) => s.contains(selectedName));
    return !anyContains && identical(section, sections.first);
  }

  void toggle(String groupName, String sectionKey, bool currentlyExpanded) {
    _manual[_key(groupName, sectionKey)] = !currentlyExpanded;
    _bump(groupName);
  }

  void expand(String groupName, String sectionKey) {
    final key = _key(groupName, sectionKey);
    if (_manual[key] != true) {
      _manual[key] = true;
      _bump(groupName);
    }
  }
}

/// One rendered row: either a source header or a row of node cards.
/// Extents are exact (gap included) so scroll-to-selected offsets are
/// computed arithmetically instead of measured.
class ProxySourceRow {
  final ProxySourceSection section;
  final bool isHeader;
  final bool expanded;
  final List<Proxy> proxies;
  final List<String> proxyKeys;
  final double extent;

  const ProxySourceRow({
    required this.section,
    required this.isHeader,
    this.expanded = false,
    this.proxies = const [],
    this.proxyKeys = const [],
    required this.extent,
  });
}

/// Title + subtitle lines plus padding, following the text scale so row
/// extents stay exact at any font size.
double get proxySourceHeaderHeight {
  final measure = globalState.measure;
  return 18 + measure.titleMediumHeight + measure.labelSmallHeight;
}

List<ProxySourceRow> buildProxySourceRows({
  required List<ProxySourceSection> sections,
  required int columns,
  required double nodeRowExtent,
  required double headerExtent,
  required bool Function(ProxySourceSection section) isExpandedOf,
}) {
  final rows = <ProxySourceRow>[];
  final occurrences = <String, int>{};
  void addNodeRows(ProxySourceSection section) {
    for (var start = 0; start < section.proxies.length; start += columns) {
      final end = start + columns > section.proxies.length
          ? section.proxies.length
          : start + columns;
      final chunk = section.proxies.sublist(start, end);
      rows.add(
        ProxySourceRow(
          section: section,
          isHeader: false,
          proxies: chunk,
          proxyKeys: [
            for (final proxy in chunk)
              () {
                final count = occurrences[proxy.name] ?? 0;
                occurrences[proxy.name] = count + 1;
                return '${section.key}\u0000${proxy.name}\u0000$count';
              }(),
          ],
          extent: nodeRowExtent,
        ),
      );
    }
  }

  if (sections.length <= 1) {
    for (final section in sections) {
      addNodeRows(section);
    }
    return rows;
  }
  for (final section in sections) {
    final expanded = isExpandedOf(section);
    rows.add(
      ProxySourceRow(
        section: section,
        isHeader: true,
        expanded: expanded,
        extent: headerExtent,
      ),
    );
    if (expanded) addNodeRows(section);
  }
  return rows;
}

double proxySourceRowsHeight(List<ProxySourceRow> rows) =>
    rows.fold(0.0, (sum, row) => sum + row.extent);

/// Offset of the row containing [proxyName], or null when it is not
/// rendered (collapsed section or absent).
double? proxySourceRowOffsetOf(List<ProxySourceRow> rows, String proxyName) {
  var offset = 0.0;
  for (final row in rows) {
    if (!row.isHeader && row.proxies.any((proxy) => proxy.name == proxyName)) {
      return offset;
    }
    offset += row.extent;
  }
  return null;
}

void cancelProxyDelayTests(WidgetRef ref) {
  cancelDelayTests();
  // Drop the in-flight (value 0) entries so cards stop spinning and the
  // last cached delay, if any, is what remains visible.
  ref.read(delayDataSourceProvider.notifier).dropTesting();
}

class ProxySourceHeader extends ConsumerWidget {
  final Group group;
  final ProxySourceSection section;
  final bool expanded;
  final VoidCallback onToggle;

  const ProxySourceHeader({
    super.key,
    required this.group,
    required this.section,
    required this.expanded,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedName = ref
        .watch(getSelectedProxyNameProvider(group.name))
        .getSafeValue('');
    final containsSelected = section.contains(selectedName);
    final colorScheme = context.colorScheme;
    final subtitle = containsSelected
        ? '当前：$selectedName'
        : section.subtitle;
    return CommonCard(
      radius: 16.0,
      subtle: true,
      elevated: false,
      type: CommonCardType.filled,
      onPressed: onToggle,
      child: Padding(
        padding: const EdgeInsets.only(left: 8, right: 4),
        child: Row(
          children: [
            CommonExpandIcon(
              expand: expanded,
              duration: const Duration(milliseconds: 250),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: EmojiText(
                          section.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${section.proxies.length}',
                        style: context.textTheme.labelMedium?.toLight,
                      ),
                      if (containsSelected) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: colorScheme.primary,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '当前',
                            style: context.textTheme.labelSmall?.copyWith(
                              color: colorScheme.onPrimary,
                              fontWeight: FontWeight.w700,
                              height: 1.2,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (subtitle != null)
                    EmojiText(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.textTheme.labelSmall?.copyWith(
                        color: containsSelected
                            ? colorScheme.primary
                            : colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            AnimatedBuilder(
              animation: delayTestCoordinator,
              builder: (_, _) {
                final testingThis = delayTestCoordinator.isTestingScope(
                  group.name,
                  section.key,
                );
                final testingAny = delayTestCoordinator.isTesting;
                return IconButton(
                  padding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                  icon: testingThis
                      ? const RepaintBoundary(
                          child: SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : Icon(context.resolveIcon(Icons.network_ping)),
                  onPressed: testingThis
                      ? () => cancelProxyDelayTests(ref)
                      : testingAny
                      ? null
                      : () => delayTest(
                          section.proxies,
                          testUrl: group.testUrl,
                          groupName: group.name,
                          scope: section.key,
                        ),
                  tooltip: testingThis ? '取消测速' : '测速（本配置）',
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Renders one [ProxySourceRow] at exactly [ProxySourceRow.extent] height,
/// with [gap] of trailing space included in the extent.
class ProxySourceRowView extends StatelessWidget {
  final Group group;
  final ProxySourceRow row;
  final int columns;
  final ProxyCardType cardType;
  final double gap;
  final VoidCallback? onToggleSection;

  const ProxySourceRowView({
    super.key,
    required this.group,
    required this.row,
    required this.columns,
    required this.cardType,
    required this.gap,
    this.onToggleSection,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: row.extent,
      child: Padding(
        padding: EdgeInsets.only(bottom: gap),
        child: row.isHeader
            ? ProxySourceHeader(
                group: group,
                section: row.section,
                expanded: row.expanded,
                onToggle: onToggleSection ?? () {},
              )
            : Row(
                children: [
                  for (var i = 0; i < columns; i++) ...[
                    if (i > 0) SizedBox(width: gap),
                    Expanded(
                      child: i < row.proxies.length
                          ? ProxyCard(
                              key: ValueKey(
                                '${group.name}\u0000${row.proxyKeys[i]}',
                              ),
                              proxy: row.proxies[i],
                              groupName: group.name,
                              type: cardType,
                              groupType: group.type,
                              testUrl: group.testUrl,
                            )
                          : const SizedBox(),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}

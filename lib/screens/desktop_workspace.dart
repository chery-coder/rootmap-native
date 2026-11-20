import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/app_state.dart';
import '../services/speech_service.dart';
import '../services/sync_service.dart';
import '../theme.dart';
import '../widgets/line_scene.dart';
import '../widgets/pronounce_buttons.dart';

enum _NavSection { allRoots, devRoots, favorites, notes }

enum _OverviewMode { grid, orbit }

enum _TerritoryMode { cards, orbit }

/// Desktop / PC Web three-column workbench layout (active when width >= 900).
///
/// Left: navigation & searchable root index.
/// Center: 3-ring non-overlapping orbital map / root card matrix / territory
///         word cards / global search results.
/// Right: persistent word detail inspector with split breakdown, line-art
///        scene, mnemonic hook, favorite toggle, and inline notes editor.
class DesktopWorkspace extends StatefulWidget {
  const DesktopWorkspace({super.key, required this.app});

  final AppState app;

  @override
  State<DesktopWorkspace> createState() => _DesktopWorkspaceState();
}

class _DesktopWorkspaceState extends State<DesktopWorkspace> {
  _NavSection _section = _NavSection.allRoots;
  _OverviewMode _overviewMode = _OverviewMode.orbit;
  _TerritoryMode _territoryMode = _TerritoryMode.cards;

  RootEntry? _selectedRoot;
  WordEntry? _selectedWord;
  RootEntry? _hoveredRoot;
  Offset? _hoverLocalPos;

  final TextEditingController _globalSearchCtrl = TextEditingController();
  final TextEditingController _sidebarFilterCtrl = TextEditingController();
  final TransformationController _orbitTransformCtrl =
      TransformationController();

  String _globalQuery = '';
  String _sidebarFilter = '';

  AppState get app => widget.app;

  @override
  void initState() {
    super.initState();
    // Pre-select the first word of the first root in the inspector so the
    // right panel immediately showcases RootMap's visual identity instead of
    // looking empty.
    if (app.repo.roots.isNotEmpty && app.repo.roots.first.words.isNotEmpty) {
      _selectedWord = app.repo.roots.first.words.first;
    }
  }

  @override
  void dispose() {
    _globalSearchCtrl.dispose();
    _sidebarFilterCtrl.dispose();
    _orbitTransformCtrl.dispose();
    super.dispose();
  }

  RootEntry _rootOfWord(WordEntry word) {
    return app.repo.roots.firstWhere(
      (r) => r.id == word.rootId,
      orElse: () => app.repo.roots.first,
    );
  }

  void _selectRoot(RootEntry root, {WordEntry? focusWord}) {
    setState(() {
      _selectedRoot = root;
      _globalQuery = '';
      _globalSearchCtrl.clear();
      if (focusWord != null) {
        _selectedWord = focusWord;
        app.markUnlocked(focusWord.en);
      } else if (root.words.isNotEmpty) {
        _selectedWord = root.words.first;
        app.markUnlocked(root.words.first.en);
      }
    });
  }

  void _selectWord(WordEntry word, {bool alsoEnterRoot = false}) {
    app.markUnlocked(word.en);
    setState(() {
      _selectedWord = word;
      if (alsoEnterRoot) {
        _selectedRoot = _rootOfWord(word);
      }
    });
  }

  void _randomFly() {
    final word = app.randomWord();
    final root = _rootOfWord(word);
    setState(() {
      _section = _NavSection.allRoots;
      _selectedRoot = root;
      _selectedWord = word;
      _globalQuery = '';
      _globalSearchCtrl.clear();
    });
    app.markUnlocked(word.en);
  }

  void _zoomOrbit(double factor) {
    final current = _orbitTransformCtrl.value.clone();
    final scale = current.getMaxScaleOnAxis();
    final nextScale = (scale * factor).clamp(0.65, 3.0);
    final ratio = nextScale / scale;
    final scaled = Matrix4.identity()
      ..scaleByDouble(ratio, ratio, 1.0, 1.0);
    _orbitTransformCtrl.value = current.multiplied(scaled);
  }

  void _resetOrbit() {
    _orbitTransformCtrl.value = Matrix4.identity();
  }

  Future<void> _showSyncDialog() async {
    final controller = TextEditingController(text: app.sync.baseUrl);
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: RootMapTheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Color(0xFF2A2A2A)),
        ),
        title: const Text('云端同步设置', style: TextStyle(color: Colors.white)),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '填入同步服务器地址，留空则仅保存在当前浏览器本地。进度、收藏、笔记按最后修改时间自动合并。',
                style: TextStyle(color: RootMapTheme.textMuted, height: 1.5),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: controller,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  hintText: 'https://rootmap-sync.jingguohua.cc.cd',
                ),
              ),
              if (app.sync.lastError != null &&
                  app.sync.lastError!.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  '上次同步异常：${app.sync.lastError}',
                  style: const TextStyle(
                    color: Colors.redAccent,
                    fontSize: 12,
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('保存并同步'),
          ),
        ],
      ),
    );
    if (saved == true) {
      await app.setSyncUrl(controller.text);
      if (app.sync.enabled) {
        await app.syncNow();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final showRightPanel = width >= 1120;

    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: RootMapTheme.background,
          body: Column(
            children: [
              _buildTopBar(),
              Expanded(
                child: Row(
                  children: [
                    _buildLeftSidebar(),
                    const VerticalDivider(
                      width: 1,
                      thickness: 1,
                      color: Color(0xFF222222),
                    ),
                    Expanded(child: _buildCenterStage(showRightPanel)),
                    if (showRightPanel) ...[
                      const VerticalDivider(
                        width: 1,
                        thickness: 1,
                        color: Color(0xFF222222),
                      ),
                      SizedBox(
                        width: width >= 1440 ? 410 : 360,
                        child: _WordInspectorPanel(
                          app: app,
                          word: _selectedWord,
                          root: _selectedWord == null
                              ? null
                              : _rootOfWord(_selectedWord!),
                          onSelectWord: (w) => _selectWord(w),
                          onSelectRoot: (r) => _selectRoot(r),
                          onRandomFly: _randomFly,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTopBar() {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final showStatsBadge = screenWidth >= 1180;
    final progressBarWidth = screenWidth >= 1120 ? 84.0 : 52.0;

    final statusText = switch (app.sync.status) {
      SyncStatus.syncing => '同步中…',
      SyncStatus.synced => '已同步',
      SyncStatus.offline => '离线',
      SyncStatus.error => '同步失败',
      SyncStatus.idle => app.sync.enabled ? '未同步' : '仅本机',
    };
    final syncTooltip = app.sync.enabled
        ? (app.sync.lastError != null
            ? '上次同步失败：${app.sync.lastError}'
            : '同步地址：${app.sync.baseUrl}（点击管理）')
        : '点击配置云端同步服务器';

    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(
        color: Color(0xFF101010),
        border: Border(bottom: BorderSide(color: Color(0xFF222222))),
      ),
      child: Row(
        children: [
          // Brand
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => setState(() {
              _selectedRoot = null;
              _globalQuery = '';
              _globalSearchCtrl.clear();
              _section = _NavSection.allRoots;
            }),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              child: Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: RootMapTheme.orange.withAlpha(32),
                      border: Border.all(color: RootMapTheme.orange, width: 1.8),
                    ),
                    child: const Center(
                      child: Text(
                        'R',
                        style: TextStyle(
                          color: RootMapTheme.orange,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Text(
                    '词根地图',
                    softWrap: false,
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      letterSpacing: 0.5,
                    ),
                  ),
                  if (showStatsBadge) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: RootMapTheme.surfaceMuted,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${app.repo.roots.length} 词根 · ${app.totalWords} 词',
                        softWrap: false,
                        style: const TextStyle(
                          color: RootMapTheme.textMuted,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(width: 16),

          // Global search
          Expanded(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: SizedBox(
                height: 36,
                child: TextField(
                  controller: _globalSearchCtrl,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  decoration: InputDecoration(
                    hintText: '搜索英文单词、中文释义或词根…',
                    hintStyle: const TextStyle(
                      color: RootMapTheme.textMuted,
                      fontSize: 13,
                    ),
                    prefixIcon: const Icon(
                      Icons.search,
                      size: 18,
                      color: RootMapTheme.textMuted,
                    ),
                    suffixIcon: _globalQuery.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close, size: 16),
                            onPressed: () {
                              _globalSearchCtrl.clear();
                              setState(() => _globalQuery = '');
                            },
                          ),
                    contentPadding: const EdgeInsets.symmetric(vertical: 0),
                    filled: true,
                    fillColor: const Color(0xFF1A1A1A),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: Color(0xFF2B2B2B)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: Color(0xFF2B2B2B)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: RootMapTheme.orange),
                    ),
                  ),
                  onChanged: (v) => setState(() => _globalQuery = v.trim()),
                ),
              ),
            ),
          ),

          const SizedBox(width: 14),

          // Progress pill
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFF181818),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFF262626)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '已解锁 ${app.unlockedCount}/${app.totalWords}',
                  softWrap: false,
                  style: const TextStyle(
                    color: RootMapTheme.orange,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: progressBarWidth,
                  child: LinearProgressIndicator(
                    value: app.progress,
                    backgroundColor: const Color(0xFF2A2A2A),
                    color: RootMapTheme.orange,
                    minHeight: 5,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 8),

          // Random fly button
          OutlinedButton.icon(
            onPressed: _randomFly,
            icon: const Icon(Icons.shuffle, size: 15),
            label: const Text(
              '随机漫游',
              softWrap: false,
              style: TextStyle(fontSize: 12),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: const BorderSide(color: Color(0xFF2F2F2F)),
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),

          const SizedBox(width: 8),

          // Sync button
          Tooltip(
            message: syncTooltip,
            child: OutlinedButton.icon(
              onPressed: _showSyncDialog,
              icon: app.syncing
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(
                      Icons.cloud_sync,
                      size: 15,
                      color: app.sync.enabled
                          ? RootMapTheme.teal
                          : RootMapTheme.textMuted,
                    ),
              label: Text(
                statusText,
                softWrap: false,
                style: TextStyle(
                  fontSize: 12,
                  color: app.sync.enabled
                      ? RootMapTheme.teal
                      : RootMapTheme.textMuted,
                ),
              ),
              style: OutlinedButton.styleFrom(
                side: BorderSide(
                  color: app.sync.enabled
                      ? RootMapTheme.teal.withAlpha(90)
                      : const Color(0xFF2F2F2F),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 10,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLeftSidebar() {
    final allRoots = app.repo.roots;
    final devRoots = allRoots.where((r) => r.dev).toList();
    final favWords = app.favoriteWords;
    final notedWords = app.notedWords;

    final baseRoots = _section == _NavSection.devRoots ? devRoots : allRoots;
    final q = _sidebarFilter.toLowerCase();
    final filteredRoots = q.isEmpty
        ? baseRoots
        : baseRoots.where((r) {
            return r.root.toLowerCase().contains(q) ||
                r.meaning.toLowerCase().contains(q) ||
                r.id.toLowerCase().contains(q);
          }).toList();

    return Container(
      width: 268,
      color: const Color(0xFF0E0E0E),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: Column(
              children: [
                _SidebarNavTile(
                  icon: Icons.public,
                  label: '全部词根',
                  count: allRoots.length,
                  selected: _section == _NavSection.allRoots,
                  accent: RootMapTheme.orange,
                  onTap: () => setState(() {
                    _section = _NavSection.allRoots;
                    _selectedRoot = null;
                  }),
                ),
                const SizedBox(height: 4),
                _SidebarNavTile(
                  icon: Icons.code,
                  label: '开发词根',
                  count: devRoots.length,
                  selected: _section == _NavSection.devRoots,
                  accent: RootMapTheme.teal,
                  onTap: () => setState(() {
                    _section = _NavSection.devRoots;
                    _selectedRoot = null;
                  }),
                ),
                const SizedBox(height: 4),
                _SidebarNavTile(
                  icon: Icons.star,
                  label: '我的收藏',
                  count: favWords.length,
                  selected: _section == _NavSection.favorites,
                  accent: RootMapTheme.teal,
                  onTap: () => setState(() {
                    _section = _NavSection.favorites;
                    _selectedRoot = null;
                  }),
                ),
                const SizedBox(height: 4),
                _SidebarNavTile(
                  icon: Icons.edit_note,
                  label: '我的笔记',
                  count: notedWords.length,
                  selected: _section == _NavSection.notes,
                  accent: RootMapTheme.orange,
                  onTap: () => setState(() {
                    _section = _NavSection.notes;
                    _selectedRoot = null;
                  }),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFF202020)),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            child: SizedBox(
              height: 32,
              child: TextField(
                controller: _sidebarFilterCtrl,
                style: const TextStyle(color: Colors.white, fontSize: 12),
                decoration: InputDecoration(
                  hintText: '快速定位词根…',
                  hintStyle: const TextStyle(
                    color: RootMapTheme.textMuted,
                    fontSize: 12,
                  ),
                  prefixIcon: const Icon(
                    Icons.filter_list,
                    size: 15,
                    color: RootMapTheme.textMuted,
                  ),
                  contentPadding: const EdgeInsets.symmetric(vertical: 0),
                  filled: true,
                  fillColor: const Color(0xFF171717),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide.none,
                  ),
                ),
                onChanged: (v) => setState(() => _sidebarFilter = v.trim()),
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
              itemCount: filteredRoots.length,
              itemBuilder: (context, i) {
                final root = filteredRoots[i];
                final selected = _selectedRoot?.id == root.id;
                final unlockedCount = root.words
                    .where((w) => app.stateFor(w.en).unlocked)
                    .length;
                final hasUnlocked = unlockedCount > 0;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => _selectRoot(root),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? RootMapTheme.orange.withAlpha(28)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                        border: selected
                            ? Border.all(
                                color: RootMapTheme.orange.withAlpha(110),
                              )
                            : null,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: hasUnlocked
                                  ? RootMapTheme.orange
                                  : Colors.transparent,
                              border: Border.all(
                                color: root.dev
                                    ? RootMapTheme.teal
                                    : RootMapTheme.orange,
                                width: 1.5,
                              ),
                            ),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        root.root,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: selected
                                              ? RootMapTheme.orange
                                              : Colors.white,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                    if (root.dev) ...[
                                      const SizedBox(width: 5),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 4,
                                          vertical: 1,
                                        ),
                                        decoration: BoxDecoration(
                                          color: RootMapTheme.teal.withAlpha(32),
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: const Text(
                                          'DEV',
                                          style: TextStyle(
                                            color: RootMapTheme.teal,
                                            fontSize: 9,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  root.meaning,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: RootMapTheme.textMuted,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '$unlockedCount/${root.words.length}',
                            style: TextStyle(
                              color: hasUnlocked
                                  ? RootMapTheme.orange
                                  : const Color(0xFF666666),
                              fontSize: 11,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCenterStage(bool showRightPanel) {
    if (_globalQuery.isNotEmpty) {
      return _buildSearchResults(showRightPanel);
    }
    if (_selectedRoot != null) {
      return _buildTerritoryStage(_selectedRoot!, showRightPanel);
    }
    if (_section == _NavSection.favorites) {
      return _buildWordCollectionStage(
        title: '我的收藏',
        emptyHint: '还没有收藏任何单词。点击任意单词右上角的星标即可加入收藏。',
        words: app.favoriteWords,
        showNote: false,
        showRightPanel: showRightPanel,
      );
    }
    if (_section == _NavSection.notes) {
      return _buildWordCollectionStage(
        title: '我的笔记',
        emptyHint: '还没有写下任何笔记。选中任意单词，在右侧面板写下联想或例句。',
        words: app.notedWords,
        showNote: true,
        showRightPanel: showRightPanel,
      );
    }
    return _buildOverviewStage();
  }

  Widget _buildOverviewStage() {
    final roots = _section == _NavSection.devRoots
        ? app.repo.roots.where((r) => r.dev).toList()
        : app.repo.roots;

    return Column(
      children: [
        // Stage toolbar
        LayoutBuilder(
          builder: (context, constraints) {
            final showInlineLegend = constraints.maxWidth >= 600;
            return Container(
              height: 50,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              decoration: const BoxDecoration(
                color: Color(0xFF0D0D0D),
                border: Border(bottom: BorderSide(color: Color(0xFF1E1E1E))),
              ),
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      _section == _NavSection.devRoots
                          ? '开发高频词根 (${roots.length})'
                          : '全景词根星图 (${roots.length})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  if (showInlineLegend) ...[
                    const SizedBox(width: 14),
                    _dotLegend(RootMapTheme.orange, '通用词根'),
                    const SizedBox(width: 10),
                    _dotLegend(RootMapTheme.teal, '开发词根'),
                    const SizedBox(width: 10),
                    _dotLegend(Colors.white, '已解锁'),
                  ],
                  const Spacer(),
                  const SizedBox(width: 10),
                  SegmentedButton<_OverviewMode>(
                    showSelectedIcon: false,
                    style: ButtonStyle(
                      visualDensity: VisualDensity.compact,
                      backgroundColor: WidgetStateProperty.resolveWith((
                        states,
                      ) {
                        if (states.contains(WidgetState.selected)) {
                          return RootMapTheme.orange.withAlpha(36);
                        }
                        return const Color(0xFF171717);
                      }),
                      foregroundColor: WidgetStateProperty.resolveWith((
                        states,
                      ) {
                        if (states.contains(WidgetState.selected)) {
                          return RootMapTheme.orange;
                        }
                        return RootMapTheme.textMuted;
                      }),
                      side: WidgetStateProperty.all(
                        const BorderSide(color: Color(0xFF2B2B2B)),
                      ),
                    ),
                    segments: const [
                      ButtonSegment(
                        value: _OverviewMode.orbit,
                        icon: Icon(Icons.radar, size: 15),
                        label: Text(
                          '星图',
                          softWrap: false,
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                      ButtonSegment(
                        value: _OverviewMode.grid,
                        icon: Icon(Icons.grid_view, size: 15),
                        label: Text(
                          '矩阵',
                          softWrap: false,
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                    selected: {_overviewMode},
                    onSelectionChanged: (s) =>
                        setState(() => _overviewMode = s.first),
                  ),
                ],
              ),
            );
          },
        ),
        Expanded(
          child: _overviewMode == _OverviewMode.orbit
              ? _buildMultiRingOrbit(roots)
              : _buildRootCardGrid(roots),
        ),
      ],
    );
  }

  /// 3-ring concentric orbital map: eliminates the 103-node single-ring crowding!
  Widget _buildMultiRingOrbit(List<RootEntry> roots) {
    // Partition into 3 balanced concentric rings when showing all roots, or
    // 1 clean ring when showing the 26 dev roots.
    final List<List<RootEntry>> rings;
    if (roots.length <= 32) {
      rings = [roots];
    } else {
      final dev = roots.where((r) => r.dev).toList();
      final rest = roots.where((r) => !r.dev).toList();
      final midCount = (rest.length * 0.45).round();
      rings = [
        dev,
        rest.sublist(0, midCount),
        rest.sublist(midCount),
      ];
    }

    return LayoutBuilder(
      builder: (context, stageConstraints) {
        const cardWidth = 276.0;
        const cardHeight = 128.0;
        double cardLeft = 18;
        double cardTop = 16;
        if (_hoverLocalPos != null) {
          final p = _hoverLocalPos!;
          cardLeft = (p.dx + 18 + cardWidth <= stageConstraints.maxWidth - 12)
              ? p.dx + 18
              : p.dx - cardWidth - 18;
          cardLeft = cardLeft.clamp(
            12.0,
            math.max(12.0, stageConstraints.maxWidth - cardWidth - 12),
          );
          cardTop = (p.dy - 24).clamp(
            12.0,
            math.max(12.0, stageConstraints.maxHeight - cardHeight - 12),
          );
        }

        return MouseRegion(
          onHover: (event) {
            if (_hoveredRoot != null) {
              setState(() => _hoverLocalPos = event.localPosition);
            } else {
              _hoverLocalPos = event.localPosition;
            }
          },
          onExit: (_) {
            if (_hoveredRoot != null || _hoverLocalPos != null) {
              setState(() {
                _hoveredRoot = null;
                _hoverLocalPos = null;
              });
            }
          },
          child: Stack(
            children: [
              InteractiveViewer(
                transformationController: _orbitTransformCtrl,
                minScale: 0.7,
                maxScale: 3.5,
                boundaryMargin: const EdgeInsets.all(160),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: FittedBox(
                      fit: BoxFit.contain,
                      child: Builder(
                        builder: (context) {
                          const canvasSize = 1120.0;
                          const center = Offset(canvasSize / 2, canvasSize / 2);
                          final radii = rings.length == 1
                              ? <double>[360.0]
                              : <double>[240.0, 365.0, 495.0];

                          return SizedBox(
                            width: canvasSize,
                            height: canvasSize,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                CustomPaint(
                                  size: const Size(canvasSize, canvasSize),
                                  painter: _MultiOrbitPainter(
                                    center: center,
                                    radii: radii,
                                  ),
                                ),
                                // Center Hub
                                Positioned(
                                  left: center.dx - 82,
                                  top: center.dy - 82,
                                  child: Container(
                                    width: 164,
                                    height: 164,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: const Color(0xFF141414),
                                      border: Border.all(
                                        color: RootMapTheme.orange,
                                        width: 2.2,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: RootMapTheme.orange.withAlpha(42),
                                          blurRadius: 36,
                                          spreadRadius: 6,
                                        ),
                                      ],
                                    ),
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          '${roots.length} 词根',
                                          style: const TextStyle(
                                            color: RootMapTheme.orange,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 22,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          '${app.totalWords} 词',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 15,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        const Text(
                                          '悬停预览 · 点击进入',
                                          style: TextStyle(
                                            color: RootMapTheme.textMuted,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                // Nodes per ring
                                for (var ringIdx = 0;
                                    ringIdx < rings.length;
                                    ringIdx++)
                                  for (var i = 0; i < rings[ringIdx].length; i++)
                                    _DesktopOrbitNode(
                                      root: rings[ringIdx][i],
                                      app: app,
                                      center: center,
                                      radius: radii[ringIdx],
                                      angle:
                                          (i / rings[ringIdx].length) *
                                              math.pi *
                                              2 -
                                          math.pi / 2 +
                                          (ringIdx * 0.08),
                                      isHovered:
                                          _hoveredRoot?.id ==
                                          rings[ringIdx][i].id,
                                      onHover: (hovered) {
                                        setState(() {
                                          _hoveredRoot = hovered
                                              ? rings[ringIdx][i]
                                              : (_hoveredRoot?.id ==
                                                      rings[ringIdx][i].id
                                                  ? null
                                                  : _hoveredRoot);
                                        });
                                      },
                                      onTap: () => _selectRoot(rings[ringIdx][i]),
                                    ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),

              // Cursor-following hover preview card (clamped within stage bounds)
              if (_hoveredRoot != null)
                Positioned(
                  left: cardLeft,
                  top: cardTop,
                  child: IgnorePointer(
                    child: Container(
                      width: cardWidth,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xF2161616),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _hoveredRoot!.dev
                              ? RootMapTheme.teal.withAlpha(160)
                              : RootMapTheme.orange.withAlpha(160),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withAlpha(160),
                            blurRadius: 18,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                _hoveredRoot!.root,
                                style: TextStyle(
                                  color: _hoveredRoot!.dev
                                      ? RootMapTheme.teal
                                      : RootMapTheme.orange,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 17,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                '${_hoveredRoot!.words.length} 词',
                                style: const TextStyle(
                                  color: RootMapTheme.textMuted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _hoveredRoot!.meaning,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                            ),
                          ),
                          if (_hoveredRoot!.origin.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              _hoveredRoot!.origin,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: RootMapTheme.textMuted,
                                fontSize: 12,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),

              // Floating zoom controls (bottom-right)
              Positioned(
                right: 18,
                bottom: 18,
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xE6161616),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFF2C2C2C)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: '放大',
                        icon: const Icon(Icons.add, size: 18),
                        onPressed: () => _zoomOrbit(1.25),
                      ),
                      IconButton(
                        tooltip: '缩小',
                        icon: const Icon(Icons.remove, size: 18),
                        onPressed: () => _zoomOrbit(0.8),
                      ),
                      IconButton(
                        tooltip: '重置视图',
                        icon: const Icon(Icons.center_focus_strong, size: 17),
                        onPressed: _resetOrbit,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRootCardGrid(List<RootEntry> roots) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = (constraints.maxWidth / 230).floor().clamp(2, 5);
        return GridView.builder(
          padding: const EdgeInsets.all(20),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            crossAxisSpacing: 14,
            mainAxisSpacing: 14,
            mainAxisExtent: 132,
          ),
          itemCount: roots.length,
          itemBuilder: (context, i) {
            final root = roots[i];
            final unlocked = root.words
                .where((w) => app.stateFor(w.en).unlocked)
                .length;
            final ratio = root.words.isEmpty ? 0.0 : unlocked / root.words.length;
            final accent = root.dev ? RootMapTheme.teal : RootMapTheme.orange;

            return InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _selectRoot(root),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF141414),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: unlocked > 0
                        ? accent.withAlpha(110)
                        : const Color(0xFF252525),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            root.root,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: accent,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        if (root.dev)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: RootMapTheme.teal.withAlpha(30),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: const Text(
                              'DEV',
                              style: TextStyle(
                                color: RootMapTheme.teal,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      root.meaning,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                    ),
                    const SizedBox(height: 4),
                    Expanded(
                      child: Text(
                        root.origin,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: RootMapTheme.textMuted,
                          fontSize: 11,
                          height: 1.35,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: LinearProgressIndicator(
                            value: ratio,
                            backgroundColor: const Color(0xFF252525),
                            color: accent,
                            minHeight: 4,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '$unlocked/${root.words.length}',
                          style: const TextStyle(
                            color: RootMapTheme.textMuted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildTerritoryStage(RootEntry root, bool showRightPanel) {
    final unlockedHere = root.words
        .where((w) => app.stateFor(w.en).unlocked)
        .length;
    final accent = root.dev ? RootMapTheme.teal : RootMapTheme.orange;

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          decoration: const BoxDecoration(
            color: Color(0xFF0E0E0E),
            border: Border(bottom: BorderSide(color: Color(0xFF202020))),
          ),
          child: Row(
            children: [
              OutlinedButton.icon(
                onPressed: () => setState(() => _selectedRoot = null),
                icon: const Icon(Icons.arrow_back, size: 15),
                label: const Text('返回全景', style: TextStyle(fontSize: 12)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Color(0xFF2F2F2F)),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          root.root,
                          style: TextStyle(
                            color: accent,
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                          ),
                        ),
                        Text(
                          '· ${root.meaning}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                          ),
                        ),
                        if (root.dev)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: RootMapTheme.teal.withAlpha(32),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: const Text(
                              'DEV',
                              style: TextStyle(
                                color: RootMapTheme.teal,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        Text(
                          '已解锁 $unlockedHere/${root.words.length}',
                          style: const TextStyle(
                            color: RootMapTheme.orange,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    if (root.origin.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        root.origin,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: RootMapTheme.textMuted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              SegmentedButton<_TerritoryMode>(
                showSelectedIcon: false,
                style: ButtonStyle(
                  visualDensity: VisualDensity.compact,
                  backgroundColor: WidgetStateProperty.resolveWith((states) {
                    if (states.contains(WidgetState.selected)) {
                      return RootMapTheme.orange.withAlpha(36);
                    }
                    return const Color(0xFF171717);
                  }),
                  foregroundColor: WidgetStateProperty.resolveWith((states) {
                    if (states.contains(WidgetState.selected)) {
                      return RootMapTheme.orange;
                    }
                    return RootMapTheme.textMuted;
                  }),
                  side: WidgetStateProperty.all(
                    const BorderSide(color: Color(0xFF2B2B2B)),
                  ),
                ),
                segments: const [
                  ButtonSegment(
                    value: _TerritoryMode.cards,
                    icon: Icon(Icons.view_module, size: 15),
                    label: Text('卡片', style: TextStyle(fontSize: 12)),
                  ),
                  ButtonSegment(
                    value: _TerritoryMode.orbit,
                    icon: Icon(Icons.donut_large, size: 15),
                    label: Text('星环', style: TextStyle(fontSize: 12)),
                  ),
                ],
                selected: {_territoryMode},
                onSelectionChanged: (s) =>
                    setState(() => _territoryMode = s.first),
              ),
            ],
          ),
        ),
        Expanded(
          child: _territoryMode == _TerritoryMode.cards
              ? _buildWordCardsGrid(root.words, showRightPanel: showRightPanel)
              : _buildTerritoryRing(root, showRightPanel: showRightPanel),
        ),
      ],
    );
  }

  Widget _buildWordCardsGrid(
    List<WordEntry> words, {
    required bool showRightPanel,
    bool showNote = false,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = (constraints.maxWidth / 250).floor().clamp(2, 4);
        return GridView.builder(
          padding: const EdgeInsets.all(20),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            mainAxisExtent: showNote ? 128 : 114,
          ),
          itemCount: words.length,
          itemBuilder: (context, i) {
            final word = words[i];
            final state = app.stateFor(word.en);
            final selected = _selectedWord?.en == word.en;
            return InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () {
                _selectWord(word);
                if (!showRightPanel) _openWordDialog(word);
              },
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: selected
                      ? RootMapTheme.orange.withAlpha(24)
                      : const Color(0xFF141414),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: selected
                        ? RootMapTheme.orange
                        : (state.unlocked
                            ? RootMapTheme.orange.withAlpha(80)
                            : const Color(0xFF252525)),
                    width: selected ? 1.5 : 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: RichText(
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            text: TextSpan(
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                              ),
                              children: [
                                for (final part in word.parts)
                                  TextSpan(
                                    text: part.text,
                                    style: TextStyle(
                                      color: switch (part.part) {
                                        WordPart.prefix => RootMapTheme.teal,
                                        WordPart.root => RootMapTheme.orange,
                                        WordPart.suffix => Colors.white,
                                      },
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        if (state.favorite)
                          const Icon(
                            Icons.star,
                            size: 15,
                            color: RootMapTheme.teal,
                          ),
                        if (state.note.isNotEmpty) ...[
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.note_alt,
                            size: 14,
                            color: RootMapTheme.orange,
                          ),
                        ],
                        const SizedBox(width: 2),
                        SpeakIconButton(word: word.en),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      word.cn,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                    ),
                    const SizedBox(height: 4),
                    Expanded(
                      child: Text(
                        showNote && state.note.isNotEmpty
                            ? '笔记：${state.note}'
                            : word.hook,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: showNote && state.note.isNotEmpty
                              ? RootMapTheme.teal
                              : RootMapTheme.textMuted,
                          fontSize: 11,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildTerritoryRing(RootEntry root, {required bool showRightPanel}) {
    return InteractiveViewer(
      minScale: 0.7,
      maxScale: 3.0,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = math.max(
            520.0,
            math.min(constraints.maxWidth, constraints.maxHeight) - 24,
          );
          final center = Offset(size / 2, size / 2);
          final radius = size / 2 - 72;
          return Center(
            child: SizedBox(
              width: size,
              height: size,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  CustomPaint(
                    size: Size(size, size),
                    painter: _MultiOrbitPainter(
                      center: center,
                      radii: [radius],
                    ),
                  ),
                  Positioned(
                    left: center.dx - 58,
                    top: center.dy - 58,
                    child: Container(
                      width: 116,
                      height: 116,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFF151515),
                        border: Border.all(
                          color: root.dev
                              ? RootMapTheme.teal
                              : RootMapTheme.orange,
                          width: 2,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            root.root,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: root.dev
                                  ? RootMapTheme.teal
                                  : RootMapTheme.orange,
                              fontWeight: FontWeight.bold,
                              fontSize: 17,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            root.meaning,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: RootMapTheme.textMuted,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  for (var i = 0; i < root.words.length; i++)
                    _buildTerritoryWordNode(
                      word: root.words[i],
                      center: center,
                      radius: radius,
                      angle:
                          (i / root.words.length) * math.pi * 2 - math.pi / 2,
                      showRightPanel: showRightPanel,
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildTerritoryWordNode({
    required WordEntry word,
    required Offset center,
    required double radius,
    required double angle,
    required bool showRightPanel,
  }) {
    final x = center.dx + radius * math.cos(angle);
    final y = center.dy + radius * math.sin(angle);
    final state = app.stateFor(word.en);
    final selected = _selectedWord?.en == word.en;
    const pillW = 92.0;
    const pillH = 34.0;

    return Positioned(
      left: x - pillW / 2,
      top: y - pillH / 2,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: () {
            _selectWord(word);
            if (!showRightPanel) _openWordDialog(word);
          },
          child: Container(
            width: pillW,
            height: pillH,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: selected
                  ? RootMapTheme.orange
                  : (state.unlocked
                      ? RootMapTheme.orange.withAlpha(42)
                      : const Color(0xFF151515)),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: selected || state.unlocked
                    ? RootMapTheme.orange
                    : const Color(0xFF3A3A3A),
                width: selected ? 2 : 1.2,
              ),
            ),
            child: Center(
              child: Text(
                word.en,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected
                      ? Colors.black
                      : (state.favorite ? RootMapTheme.teal : Colors.white),
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWordCollectionStage({
    required String title,
    required String emptyHint,
    required List<WordEntry> words,
    required bool showNote,
    required bool showRightPanel,
  }) {
    return Column(
      children: [
        Container(
          height: 50,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          decoration: const BoxDecoration(
            color: Color(0xFF0D0D0D),
            border: Border(bottom: BorderSide(color: Color(0xFF1E1E1E))),
          ),
          child: Row(
            children: [
              Text(
                '$title (${words.length})',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: words.isEmpty
              ? Center(
                  child: Text(
                    emptyHint,
                    style: const TextStyle(color: RootMapTheme.textMuted),
                  ),
                )
              : _buildWordCardsGrid(
                  words,
                  showRightPanel: showRightPanel,
                  showNote: showNote,
                ),
        ),
      ],
    );
  }

  Widget _buildSearchResults(bool showRightPanel) {
    final q = _globalQuery.toLowerCase();
    final matchedRoots = app.repo.roots.where((r) {
      return r.root.toLowerCase().contains(q) ||
          r.meaning.toLowerCase().contains(q);
    }).toList();
    final matchedWords = app.repo.search(_globalQuery);

    return Column(
      children: [
        Container(
          height: 50,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          decoration: const BoxDecoration(
            color: Color(0xFF0D0D0D),
            border: Border(bottom: BorderSide(color: Color(0xFF1E1E1E))),
          ),
          child: Row(
            children: [
              Text(
                '搜索 “$_globalQuery” — 找到 ${matchedRoots.length} 个词根、${matchedWords.length} 个单词',
                style: const TextStyle(color: Colors.white, fontSize: 13),
              ),
              const Spacer(),
              TextButton(
                onPressed: () {
                  _globalSearchCtrl.clear();
                  setState(() => _globalQuery = '');
                },
                child: const Text('清除搜索'),
              ),
            ],
          ),
        ),
        Expanded(
          child: matchedWords.isEmpty && matchedRoots.isEmpty
              ? const Center(
                  child: Text(
                    '没有匹配的词根或单词',
                    style: TextStyle(color: RootMapTheme.textMuted),
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (matchedRoots.isNotEmpty) ...[
                        const Text(
                          '匹配词根',
                          style: TextStyle(
                            color: RootMapTheme.textMuted,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            for (final r in matchedRoots)
                              ActionChip(
                                backgroundColor: const Color(0xFF181818),
                                side: BorderSide(
                                  color: r.dev
                                      ? RootMapTheme.teal.withAlpha(120)
                                      : RootMapTheme.orange.withAlpha(120),
                                ),
                                label: Text(
                                  '${r.root} · ${r.meaning}',
                                  style: const TextStyle(color: Colors.white),
                                ),
                                onPressed: () => _selectRoot(r),
                              ),
                          ],
                        ),
                        const SizedBox(height: 20),
                      ],
                      if (matchedWords.isNotEmpty) ...[
                        const Text(
                          '匹配单词',
                          style: TextStyle(
                            color: RootMapTheme.textMuted,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 10),
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate:
                              const SliverGridDelegateWithMaxCrossAxisExtent(
                                maxCrossAxisExtent: 280,
                                crossAxisSpacing: 12,
                                mainAxisSpacing: 12,
                                mainAxisExtent: 114,
                              ),
                          itemCount: matchedWords.length,
                          itemBuilder: (context, i) {
                            final word = matchedWords[i];
                            final selected = _selectedWord?.en == word.en;
                            return InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () {
                                _selectWord(word);
                                if (!showRightPanel) _openWordDialog(word);
                              },
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? RootMapTheme.orange.withAlpha(24)
                                      : const Color(0xFF141414),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: selected
                                        ? RootMapTheme.orange
                                        : const Color(0xFF252525),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: RichText(
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            text: TextSpan(
                                              style: const TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.bold,
                                              ),
                                              children: [
                                                for (final part in word.parts)
                                                  TextSpan(
                                                    text: part.text,
                                                    style: TextStyle(
                                                      color: switch (part.part) {
                                                        WordPart.prefix =>
                                                          RootMapTheme.teal,
                                                        WordPart.root =>
                                                          RootMapTheme.orange,
                                                        WordPart.suffix =>
                                                          Colors.white,
                                                      },
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        SpeakIconButton(word: word.en),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      word.cn,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 13,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      word.hook,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: RootMapTheme.textMuted,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  Future<void> _openWordDialog(WordEntry word) async {
    await showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: const Color(0xFF121212),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFF2A2A2A)),
        ),
        child: SizedBox(
          width: 460,
          height: 680,
          child: _WordInspectorPanel(
            app: app,
            word: word,
            root: _rootOfWord(word),
            onSelectWord: (w) {
              _selectWord(w);
              Navigator.of(context).pop();
              _openWordDialog(w);
            },
            onSelectRoot: (r) {
              Navigator.of(context).pop();
              _selectRoot(r);
            },
            onRandomFly: () {
              Navigator.of(context).pop();
              _randomFly();
            },
          ),
        ),
      ),
    );
  }

  Widget _dotLegend(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(color: RootMapTheme.textMuted, fontSize: 11),
        ),
      ],
    );
  }
}

class _SidebarNavTile extends StatelessWidget {
  const _SidebarNavTile({
    required this.icon,
    required this.label,
    required this.count,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final int count;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? accent.withAlpha(28) : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? accent : RootMapTheme.textMuted,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: selected ? Colors.white : RootMapTheme.textMuted,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
                  fontSize: 13,
                ),
              ),
            ),
            Text(
              '$count',
              style: TextStyle(
                color: selected ? accent : const Color(0xFF666666),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DesktopOrbitNode extends StatelessWidget {
  const _DesktopOrbitNode({
    required this.root,
    required this.app,
    required this.center,
    required this.radius,
    required this.angle,
    required this.isHovered,
    required this.onHover,
    required this.onTap,
  });

  final RootEntry root;
  final AppState app;
  final Offset center;
  final double radius;
  final double angle;
  final bool isHovered;
  final ValueChanged<bool> onHover;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const pillW = 54.0;
    const pillH = 24.0;
    final x = center.dx + radius * math.cos(angle);
    final y = center.dy + radius * math.sin(angle);
    final unlocked = root.words.any((w) => app.stateFor(w.en).unlocked);
    final accent = root.dev ? RootMapTheme.teal : RootMapTheme.orange;
    final shortName = root.root.split(' ').first;

    return Positioned(
      left: x - pillW / 2,
      top: y - pillH / 2,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => onHover(true),
        onExit: (_) => onHover(false),
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            width: pillW,
            height: pillH,
            decoration: BoxDecoration(
              color: isHovered
                  ? accent
                  : (unlocked ? accent.withAlpha(46) : const Color(0xFF141414)),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isHovered || unlocked ? accent : accent.withAlpha(140),
                width: isHovered ? 2 : 1.3,
              ),
              boxShadow: isHovered
                  ? [
                      BoxShadow(
                        color: accent.withAlpha(90),
                        blurRadius: 12,
                        spreadRadius: 1,
                      ),
                    ]
                  : null,
            ),
            child: Center(
              child: Text(
                shortName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: isHovered ? Colors.black : Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 11,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MultiOrbitPainter extends CustomPainter {
  _MultiOrbitPainter({required this.center, required this.radii});

  final Offset center;
  final List<double> radii;

  @override
  void paint(Canvas canvas, Size size) {
    final outerR = radii.isEmpty ? 0.0 : radii.last;
    final spokePaint = Paint()
      ..color = RootMapTheme.orange.withAlpha(22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var i = 0; i < 12; i++) {
      final a = (i / 12) * math.pi * 2;
      canvas.drawLine(
        center,
        Offset(
          center.dx + outerR * math.cos(a),
          center.dy + outerR * math.sin(a),
        ),
        spokePaint,
      );
    }

    for (var i = 0; i < radii.length; i++) {
      final ringPaint = Paint()
        ..color = (i == 0 && radii.length > 1)
            ? RootMapTheme.teal.withAlpha(75)
            : RootMapTheme.orange.withAlpha(65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2;
      canvas.drawCircle(center, radii[i], ringPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _MultiOrbitPainter oldDelegate) =>
      oldDelegate.center != center || oldDelegate.radii.length != radii.length;
}

class _WordInspectorPanel extends StatefulWidget {
  const _WordInspectorPanel({
    required this.app,
    required this.word,
    required this.root,
    required this.onSelectWord,
    required this.onSelectRoot,
    required this.onRandomFly,
  });

  final AppState app;
  final WordEntry? word;
  final RootEntry? root;
  final ValueChanged<WordEntry> onSelectWord;
  final ValueChanged<RootEntry> onSelectRoot;
  final VoidCallback onRandomFly;

  @override
  State<_WordInspectorPanel> createState() => _WordInspectorPanelState();
}

class _WordInspectorPanelState extends State<_WordInspectorPanel> {
  final TextEditingController _noteCtrl = TextEditingController();
  bool _noteDirty = false;
  String? _loadedWordEn;

  @override
  void initState() {
    super.initState();
    _syncController();
  }

  @override
  void didUpdateWidget(covariant _WordInspectorPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.word?.en != _loadedWordEn) {
      _syncController();
    }
  }

  void _syncController() {
    final w = widget.word;
    _loadedWordEn = w?.en;
    _noteCtrl.text = w == null ? '' : widget.app.stateFor(w.en).note;
    _noteDirty = false;
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final word = widget.word;
    final root = widget.root;
    if (word == null || root == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.auto_stories,
                size: 42,
                color: RootMapTheme.orange,
              ),
              const SizedBox(height: 12),
              const Text(
                '选择任意词根或单词',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                '右侧面板将展示构词拆解、线条助记场景与个人笔记。',
                textAlign: TextAlign.center,
                style: TextStyle(color: RootMapTheme.textMuted, fontSize: 13),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: widget.onRandomFly,
                icon: const Icon(Icons.shuffle, size: 16),
                label: const Text('随机探索一个单词'),
              ),
            ],
          ),
        ),
      );
    }

    final state = widget.app.stateFor(word.en);
    final idx = root.words.indexWhere((w) => w.en == word.en);
    final hasPrev = idx > 0;
    final hasNext = idx >= 0 && idx < root.words.length - 1;

    return Container(
      color: const Color(0xFF111111),
      child: Column(
        children: [
          // Inspector top bar
          Container(
            height: 50,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: Color(0xFF202020))),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Tooltip(
                      message: '${root.root} · ${root.meaning}（点击进入领地）',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => widget.onSelectRoot(root),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1A1A1A),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: root.dev
                                  ? RootMapTheme.teal.withAlpha(120)
                                  : RootMapTheme.orange.withAlpha(120),
                            ),
                          ),
                          child: Text(
                            '${root.root} · ${root.meaning}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                IconButton(
                  tooltip: '上一个',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 30,
                    height: 30,
                  ),
                  icon: const Icon(Icons.chevron_left, size: 19),
                  onPressed: hasPrev
                      ? () => widget.onSelectWord(root.words[idx - 1])
                      : null,
                ),
                Text(
                  '${idx + 1}/${root.words.length}',
                  softWrap: false,
                  style: const TextStyle(
                    color: RootMapTheme.textMuted,
                    fontSize: 12,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                IconButton(
                  tooltip: '下一个',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 30,
                    height: 30,
                  ),
                  icon: const Icon(Icons.chevron_right, size: 19),
                  onPressed: hasNext
                      ? () => widget.onSelectWord(root.words[idx + 1])
                      : null,
                ),
                IconButton(
                  tooltip: state.favorite ? '取消收藏' : '收藏',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 32,
                    height: 32,
                  ),
                  icon: state.favorite
                      ? const Icon(
                          Icons.star,
                          color: RootMapTheme.teal,
                          size: 19,
                        )
                      : const Icon(
                          Icons.star_border,
                          color: Colors.white,
                          size: 19,
                        ),
                  onPressed: () => widget.app.toggleFavorite(word.en),
                ),
              ],
            ),
          ),

          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Big color-coded word (click to pronounce)
                  Center(
                    child: MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        onTap: () => SpeechService.instance.speak(word.en),
                        child: RichText(
                          textAlign: TextAlign.center,
                          text: TextSpan(
                            style: const TextStyle(
                              fontSize: 36,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                            ),
                            children: [
                              for (final part in word.parts)
                                TextSpan(
                                  text: part.text,
                                  style: TextStyle(
                                    color: switch (part.part) {
                                      WordPart.prefix => RootMapTheme.teal,
                                      WordPart.root => RootMapTheme.orange,
                                      WordPart.suffix => Colors.white,
                                    },
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Center(child: PronounceBar(word: word.en)),
                  const SizedBox(height: 10),
                  Center(
                    child: Text(
                      word.cn,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 18,
                        color: Colors.white,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Morpheme breakdown pills
                  Center(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      alignment: WrapAlignment.center,
                      children: [
                        if (word.prefix.isNotEmpty)
                          _partBadge(
                            '前缀 ${word.prefix}',
                            word.prefixMeaning,
                            RootMapTheme.teal,
                          ),
                        _partBadge(
                          '词根 ${word.rootPart.isEmpty ? root.root : word.rootPart}',
                          root.meaning,
                          RootMapTheme.orange,
                        ),
                        if (word.suffix.isNotEmpty)
                          _partBadge(
                            '后缀 ${word.suffix}',
                            word.suffixMeaning,
                            Colors.white70,
                          ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  // Line-art scene card
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF171717),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFF252525)),
                    ),
                    child: Center(child: LineScene(kind: word.kind, size: 168)),
                  ),

                  const SizedBox(height: 14),

                  // Scene text + Hook
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF171717),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFF242424)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          word.scene,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            height: 1.55,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '口诀：${word.hook}',
                          style: const TextStyle(
                            color: RootMapTheme.orange,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  // Notes editor
                  Row(
                    children: [
                      const Text(
                        '我的笔记',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      const Spacer(),
                      FilledButton(
                        onPressed: _noteDirty
                            ? () async {
                                final messenger = ScaffoldMessenger.of(context);
                                await widget.app.saveNote(
                                  word.en,
                                  _noteCtrl.text,
                                );
                                if (mounted) {
                                  setState(() => _noteDirty = false);
                                  messenger.showSnackBar(
                                    const SnackBar(
                                      content: Text('笔记已保存'),
                                      duration: Duration(seconds: 2),
                                    ),
                                  );
                                }
                              }
                            : null,
                        style: FilledButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                        ),
                        child: const Text('保存', style: TextStyle(fontSize: 12)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _noteCtrl,
                    maxLines: 3,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    decoration: const InputDecoration(
                      hintText: '写下你的联想、例句或易错点…',
                      hintStyle: TextStyle(fontSize: 12),
                    ),
                    onChanged: (_) {
                      if (!_noteDirty) setState(() => _noteDirty = true);
                    },
                  ),

                  const SizedBox(height: 18),

                  // Same-root quick jump chips
                  const Text(
                    '同词根单词',
                    style: TextStyle(
                      color: RootMapTheme.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final w in root.words)
                        ChoiceChip(
                          visualDensity: VisualDensity.compact,
                          showCheckmark: false,
                          label: Text(
                            w.en,
                            style: TextStyle(
                              fontSize: 12,
                              color: w.en == word.en
                                  ? Colors.black
                                  : Colors.white,
                            ),
                          ),
                          selected: w.en == word.en,
                          selectedColor: RootMapTheme.orange,
                          backgroundColor: widget.app.stateFor(w.en).unlocked
                              ? RootMapTheme.orange.withAlpha(24)
                              : const Color(0xFF1A1A1A),
                          side: BorderSide(
                            color: w.en == word.en
                                ? RootMapTheme.orange
                                : (widget.app.stateFor(w.en).unlocked
                                    ? RootMapTheme.orange.withAlpha(90)
                                    : const Color(0xFF2B2B2B)),
                          ),
                          onSelected: (_) {
                            if (w.en != word.en) widget.onSelectWord(w);
                          },
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _partBadge(String title, String meaning, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withAlpha(22),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withAlpha(90)),
      ),
      child: Text(
        meaning.isEmpty ? title : '$title · $meaning',
        style: TextStyle(color: color, fontSize: 11),
      ),
    );
  }
}

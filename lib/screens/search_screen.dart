import 'package:flutter/material.dart';

import '../services/app_state.dart';
import '../theme.dart';
import 'lists_screen.dart';

/// Search by English word or Chinese meaning.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, required this.app});

  final AppState app;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final results = _query.isEmpty
        ? const []
        : widget.app.repo.search(_query);
    return Scaffold(
      appBar: AppBar(title: const Text('搜索')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _controller,
              autofocus: false,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: '搜单词或中文，如 import / 进口',
                prefixIcon: const Icon(Icons.search, color: RootMapTheme.textMuted),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _controller.clear();
                          setState(() => _query = '');
                        },
                      ),
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          if (_query.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '找到 ${results.length} 个词',
                  style: const TextStyle(color: RootMapTheme.textMuted),
                ),
              ),
            ),
          Expanded(
            child: _query.isEmpty
                ? const Center(
                    child: Text(
                      '输入英文或中文开始搜索',
                      style: TextStyle(color: RootMapTheme.textMuted),
                    ),
                  )
                : ListView.separated(
                    itemCount: results.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, i) => WordListTile(
                      app: widget.app,
                      word: results[i],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../services/app_state.dart';
import 'lists_screen.dart';
import 'map_screen.dart';
import 'search_screen.dart';

/// Bottom-tab shell: Map / Search / Favorites / Notes.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.app});

  final AppState app;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      MapScreen(app: widget.app),
      SearchScreen(app: widget.app),
      FavoritesScreen(app: widget.app),
      NotesScreen(app: widget.app),
    ];
    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _index,
        onTap: (i) => setState(() => _index = i),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.map), label: '地图'),
          BottomNavigationBarItem(icon: Icon(Icons.search), label: '搜索'),
          BottomNavigationBarItem(icon: Icon(Icons.star), label: '收藏'),
          BottomNavigationBarItem(icon: Icon(Icons.note), label: '笔记'),
        ],
      ),
    );
  }
}

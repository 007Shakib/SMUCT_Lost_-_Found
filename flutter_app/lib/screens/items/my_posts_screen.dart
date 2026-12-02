import 'package:flutter/material.dart';
import '../../config/app_routes.dart';
import '../../config/app_theme.dart';
import '../../models/item.dart';
import '../../services/item_service.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/item_card.dart';

/// Manage Own Published Posts Screen with Tabs (All, Lost, Found)
class MyPostsScreen extends StatefulWidget {
  const MyPostsScreen({super.key});

  @override
  State<MyPostsScreen> createState() => _MyPostsScreenState();
}

class _MyPostsScreenState extends State<MyPostsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _itemService = ItemService();

  List<Item> _posts = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadPosts();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadPosts() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final posts = await _itemService.myPosts();
      if (!mounted) return;
      setState(() {
        _posts = posts;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('MyPostsScreen._loadPosts error: $e');
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Could not load your posts. Please try again.';
        _isLoading = false;
      });
    }
  }

  List<Item> _getPostsByType(String typeFilter) {
    if (typeFilter == 'All') return _posts;
    return _posts
        .where((i) => i.type.toLowerCase() == typeFilter.toLowerCase())
        .toList();
  }

  Future<void> _confirmDelete(Item item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Delete Post?',
          style: TextStyle(color: AppTheme.textMain, fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Are you sure you want to delete "${item.title}"? This action cannot be undone.',
          style: const TextStyle(color: AppTheme.textMuted, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel',
                style: TextStyle(color: AppTheme.textMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    try {
      await _itemService.deleteItem(item);
      if (!mounted) return;
      setState(() {
        _posts.removeWhere((p) => p.id == item.id);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('"${item.title}" deleted successfully.')),
      );
    } catch (e) {
      debugPrint('MyPostsScreen._confirmDelete error: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not delete post. Please try again.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.lightBackground,
      appBar: AppBar(
        title: const Text('My Published Posts'),
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.textMain,
        elevation: 0.5,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadPosts,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppTheme.accentCyan,
          labelColor: AppTheme.accentCyan,
          unselectedLabelColor: const Color(0xFF64748B),
          tabs: const [
            Tab(text: 'All Posts'),
            Tab(text: 'Lost'),
            Tab(text: 'Found'),
          ],
        ),
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _errorMessage != null
                ? EmptyState(
                    title: 'Could Not Load Posts',
                    description: _errorMessage!,
                    buttonText: 'Retry',
                    onButtonPressed: _loadPosts,
                  )
                : TabBarView(
                    controller: _tabController,
                    children: [
                      _buildPostList('All'),
                      _buildPostList('Lost'),
                      _buildPostList('Found'),
                    ],
                  ),
      ),
    );
  }

  Widget _buildPostList(String typeFilter) {
    final posts = _getPostsByType(typeFilter);

    if (posts.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadPosts,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 48),
            EmptyState(
              icon: Icons.post_add_rounded,
              title: 'No $typeFilter Posts',
              description:
                  'You have not published any $typeFilter item reports yet.',
              buttonText: 'Report Item',
              onButtonPressed: () async {
                await Navigator.pushNamed(context, AppRoutes.reportItem);
                _loadPosts();
              },
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadPosts,
      child: ListView.builder(
        padding: const EdgeInsets.all(20),
        itemCount: posts.length,
        itemBuilder: (ctx, idx) {
          final item = posts[idx];
          return Stack(
            children: [
              ItemCard.fromItem(
                item: item,
                onTap: () => Navigator.pushNamed(
                  context,
                  AppRoutes.itemDetail,
                  arguments: item,
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: IconButton(
                  tooltip: 'Delete post',
                  icon: const Icon(Icons.delete_outline_rounded,
                      color: Colors.redAccent, size: 20),
                  onPressed: () => _confirmDelete(item),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

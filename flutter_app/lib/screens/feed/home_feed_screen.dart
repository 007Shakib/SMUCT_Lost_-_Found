import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../config/app_routes.dart';
import '../../config/app_theme.dart';
import '../../models/item.dart';
import '../../services/auth_service.dart';
import '../../services/item_service.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/category_chip.dart';
import '../../widgets/custom_search_bar.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/item_card.dart';

/// Main Explore Feed Screen powered by Supabase ItemService
class HomeFeedScreen extends StatefulWidget {
  const HomeFeedScreen({super.key});

  @override
  State<HomeFeedScreen> createState() => _HomeFeedScreenState();
}

class _HomeFeedScreenState extends State<HomeFeedScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final ItemService _itemService = ItemService();
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;

  List<Item> _items = [];
  List<Map<String, dynamic>> _categories = [];

  bool _isLoading = true;
  bool _isCategoriesLoading = true;
  String? _errorMessage;
  String? _categoriesError;

  String? _selectedType; // null (All), 'lost', 'found'
  int? _selectedCategoryId;
  int? _selectedLocationId;
  String _selectedDateWindow = 'All'; // 'All', '24h', '7d', '30d'
  String _searchQuery = '';

  int _lostCount = 0;
  int _foundCount = 0;

  @override
  void initState() {
    super.initState();
    _loadInitial();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  DateTime? _sinceFromWindow(String window) {
    final now = DateTime.now();
    switch (window) {
      case '24h':
        return now.subtract(const Duration(hours: 24));
      case '7d':
        return now.subtract(const Duration(days: 7));
      case '30d':
        return now.subtract(const Duration(days: 30));
      default:
        return null;
    }
  }

  Future<void> _loadCategories() async {
    setState(() {
      _isCategoriesLoading = true;
      _categoriesError = null;
    });
    try {
      final cats = await _itemService.fetchCategories();
      if (!mounted) return;
      setState(() {
        _categories = cats;
        _isCategoriesLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _categoriesError = 'Failed';
        _isCategoriesLoading = false;
      });
    }
  }

  Future<void> _loadCounts() async {
    try {
      final lost = await _itemService.countItems(type: 'lost');
      final found = await _itemService.countItems(type: 'found');
      if (!mounted) return;
      setState(() {
        _lostCount = lost;
        _foundCount = found;
      });
    } catch (_) {}
  }

  Future<void> _loadInitial() async {
    _loadCategories();
    _loadCounts();
    await _loadFeed();
  }

  Future<void> _loadFeed() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final items = await _itemService.fetchFeed(
        type: _selectedType,
        categoryId: _selectedCategoryId,
        locationId: _selectedLocationId,
        since: _sinceFromWindow(_selectedDateWindow),
        search: _searchQuery,
      );
      if (!mounted) return;
      setState(() {
        _items = items;
        _isLoading = false;
      });
      _loadCounts();
    } catch (e) {
      debugPrint('HomeFeedScreen._loadFeed error: $e');
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Could not load campus feed. Please try again.';
        _isLoading = false;
      });
    }
  }

  void _onSearchChanged(String val) {
    _searchQuery = val;
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), _loadFeed);
  }

  void _resetFilters() {
    _searchController.clear();
    setState(() {
      _selectedType = null;
      _selectedCategoryId = null;
      _selectedLocationId = null;
      _selectedDateWindow = 'All';
      _searchQuery = '';
    });
    _loadFeed();
  }

  @override
  Widget build(BuildContext context) {
    final avatarUrl = AuthService().currentUser?.profilePhotoUrl;

    return Scaffold(
      key: _scaffoldKey,
      drawer: const AppDrawer(),
      backgroundColor: AppTheme.lightBackground,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadInitial,
          color: AppTheme.accentCyan,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Header Bar
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        GestureDetector(
                          onTap: () => _scaffoldKey.currentState?.openDrawer(),
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF0284C7)
                                      .withValues(alpha: 0.18),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.asset(
                                'assets/images/app_logo.png',
                                width: 40,
                                height: 40,
                                fit: BoxFit.contain,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'PORTAL',
                              style: GoogleFonts.outfit(
                                color: AppTheme.accentCyan,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.8,
                              ),
                            ),
                            Text(
                              'SMUCT Lost & Found',
                              style: GoogleFonts.outfit(
                                color: AppTheme.textMain,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Open Menu',
                          icon: const Icon(Icons.menu_rounded,
                              color: AppTheme.textMain, size: 24),
                          onPressed: () =>
                              _scaffoldKey.currentState?.openDrawer(),
                        ),
                        if (AuthService().isAdmin)
                          IconButton(
                            tooltip: 'Admin Console',
                            icon: const Icon(
                              Icons.admin_panel_settings_rounded,
                              color: AppTheme.accentCyan,
                              size: 22,
                            ),
                            onPressed: () => Navigator.pushNamed(
                                context, AppRoutes.adminDashboard),
                          ),
                        const SizedBox(width: 4),
                        GestureDetector(
                          onTap: () =>
                              Navigator.pushNamed(context, AppRoutes.profile),
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                  color: AppTheme.accentCyan, width: 1.5),
                            ),
                            child: CircleAvatar(
                              radius: 16,
                              backgroundColor: const Color(0xFFE2E8F0),
                              backgroundImage: avatarUrl != null
                                  ? NetworkImage(avatarUrl)
                                  : null,
                              child: avatarUrl == null
                                  ? const Icon(Icons.person,
                                      size: 18, color: AppTheme.textMuted)
                                  : null,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Search Bar + Filter Icon
                CustomSearchBar(
                  controller: _searchController,
                  hintText: 'Search lost/found items...',
                  onChanged: _onSearchChanged,
                  onFilterTap: () =>
                      Navigator.pushNamed(context, AppRoutes.searchFilter),
                ),
                const SizedBox(height: 16),

                // Lost vs Found Counter Cards
                Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          setState(() {
                            _selectedType =
                                _selectedType == 'lost' ? null : 'lost';
                          });
                          _loadFeed();
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: _selectedType == 'lost'
                                  ? AppTheme.statusLost
                                  : AppTheme.borderSubtle,
                              width: _selectedType == 'lost' ? 2 : 1,
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: const BoxDecoration(
                                      color: Color(0xFFFEE2E2),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.search_off_rounded,
                                      color: AppTheme.statusLost,
                                      size: 18,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Lost items',
                                    style: GoogleFonts.inter(
                                      color: AppTheme.textMain,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                '$_lostCount',
                                style: GoogleFonts.outfit(
                                  color: AppTheme.statusLost,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          setState(() {
                            _selectedType =
                                _selectedType == 'found' ? null : 'found';
                          });
                          _loadFeed();
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFECFDF5),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: _selectedType == 'found'
                                  ? AppTheme.statusFound
                                  : AppTheme.borderSubtle,
                              width: _selectedType == 'found' ? 2 : 1,
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: const BoxDecoration(
                                      color: Color(0xFFD1FAE5),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.check_circle_outline_rounded,
                                      color: AppTheme.statusFound,
                                      size: 18,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Found items',
                                    style: GoogleFonts.inter(
                                      color: AppTheme.textMain,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                '$_foundCount',
                                style: GoogleFonts.outfit(
                                  color: AppTheme.statusFound,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // Categories Horizontal Chips
                SizedBox(
                  height: 38,
                  child: _isCategoriesLoading
                      ? const Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)))
                      : _categoriesError != null
                          ? Row(
                              children: [
                                const Text('Failed to load categories', style: TextStyle(fontSize: 12, color: Colors.red)),
                                const SizedBox(width: 8),
                                TextButton(onPressed: _loadCategories, child: const Text('Retry', style: TextStyle(fontSize: 12))),
                              ],
                            )
                          : ListView(
                              scrollDirection: Axis.horizontal,
                              children: [
                                CategoryChip(
                                  label: 'All',
                                  isSelected: _selectedCategoryId == null,
                                  onTap: () {
                                    setState(() => _selectedCategoryId = null);
                                    _loadFeed();
                                  },
                                ),
                                ..._categories.map((c) {
                                  final id = c['id'] as int;
                                  final name = c['name'] as String;
                                  final isSel = _selectedCategoryId == id;
                                  return Padding(
                                    padding: const EdgeInsets.only(left: 8),
                                    child: CategoryChip(
                                      label: name,
                                      isSelected: isSel,
                                      onTap: () {
                                        setState(() => _selectedCategoryId = isSel ? null : id);
                                        _loadFeed();
                                      },
                                    ),
                                  );
                                }),
                              ],
                            ),
                ),
                const SizedBox(height: 16),

                // Section Header: RECENT ACTIVITY
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'RECENT ACTIVITY (${_items.length})',
                      style: GoogleFonts.outfit(
                        color: AppTheme.textSubtle,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                    if (_selectedType != null ||
                        _selectedCategoryId != null ||
                        _selectedLocationId != null ||
                        _selectedDateWindow != 'All' ||
                        _searchQuery.isNotEmpty)
                      TextButton(
                        onPressed: _resetFilters,
                        child: Text(
                          'Clear Filters',
                          style: GoogleFonts.outfit(
                            color: AppTheme.accentCyan,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),

                // Feed List
                if (_isLoading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_errorMessage != null)
                  EmptyState(
                    icon: Icons.error_outline_rounded,
                    title: 'Feed Error',
                    description: _errorMessage!,
                    buttonText: 'Retry',
                    onButtonPressed: _loadFeed,
                  )
                else if (_items.isEmpty)
                  const EmptyState(
                    icon: Icons.search_off_rounded,
                    title: 'No Items Found',
                    description: 'Try adjusting your search query or filter options.',
                  )
                else
                  ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _items.length,
                    itemBuilder: (context, index) {
                      final item = _items[index];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: ItemCard.fromItem(
                          item: item,
                          onTap: () => Navigator.pushNamed(
                            context,
                            AppRoutes.itemDetail,
                            arguments: item.id,
                          ),
                        ),
                      );
                    },
                  ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

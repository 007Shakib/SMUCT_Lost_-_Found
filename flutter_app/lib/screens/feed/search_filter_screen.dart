import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../config/app_routes.dart';
import '../../models/item.dart';
import '../../services/item_service.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_search_bar.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/item_card.dart';

/// Search and Advanced Filter Screen powered by Supabase ItemService
class SearchFilterScreen extends StatefulWidget {
  const SearchFilterScreen({super.key});

  @override
  State<SearchFilterScreen> createState() => _SearchFilterScreenState();
}

class _SearchFilterScreenState extends State<SearchFilterScreen> {
  final ItemService _itemService = ItemService();
  final _searchController = TextEditingController();
  Timer? _searchDebounce;

  List<Item> _results = [];
  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _locations = [];

  bool _isLoading = true;
  bool _isCategoriesLoading = true;
  bool _isLocationsLoading = true;
  String? _errorMessage;
  String? _categoriesError;
  String? _locationsError;

  String _searchQuery = '';
  String _selectedStatus = 'All Items'; // 'All Items', 'Lost Only', 'Found Only'
  int? _selectedCategoryId;
  int? _selectedLocationId;
  String _selectedDateWindow = 'All'; // 'All', 'Past 24h', 'Past 7 days', 'This Month'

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

  String? get _typeParam {
    if (_selectedStatus == 'Lost Only') return 'lost';
    if (_selectedStatus == 'Found Only') return 'found';
    return null;
  }

  DateTime? get _sinceParam {
    final now = DateTime.now();
    switch (_selectedDateWindow) {
      case 'Past 24h':
        return now.subtract(const Duration(hours: 24));
      case 'Past 7 days':
        return now.subtract(const Duration(days: 7));
      case 'This Month':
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

  Future<void> _loadLocations() async {
    setState(() {
      _isLocationsLoading = true;
      _locationsError = null;
    });
    try {
      final locs = await _itemService.fetchLocations();
      if (!mounted) return;
      setState(() {
        _locations = locs;
        _isLocationsLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _locationsError = 'Failed';
        _isLocationsLoading = false;
      });
    }
  }

  Future<void> _loadInitial() async {
    _loadCategories();
    _loadLocations();
    await _fetchResults();
  }

  Future<void> _fetchResults() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final items = await _itemService.fetchFeed(
        type: _typeParam,
        categoryId: _selectedCategoryId,
        locationId: _selectedLocationId,
        since: _sinceParam,
        search: _searchQuery,
      );
      if (!mounted) return;
      setState(() {
        _results = items;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('SearchFilterScreen._fetchResults error: $e');
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Could not load search results. Please try again.';
        _isLoading = false;
      });
    }
  }

  void _onSearchChanged(String val) {
    _searchQuery = val;
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), _fetchResults);
  }

  void _resetAllFilters() {
    _searchController.clear();
    setState(() {
      _searchQuery = '';
      _selectedStatus = 'All Items';
      _selectedCategoryId = null;
      _selectedLocationId = null;
      _selectedDateWindow = 'All';
    });
    _fetchResults();
  }

  void _showFilterModal() {
    String tempStatus = _selectedStatus;
    int? tempCategoryId = _selectedCategoryId;
    int? tempLocationId = _selectedLocationId;
    String tempDateWindow = _selectedDateWindow;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: EdgeInsets.only(
            top: 12,
            left: 20,
            right: 20,
            bottom: MediaQuery.of(context).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 5,
                    decoration: BoxDecoration(
                      color: const Color(0xFFCBD5E1),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Title Row
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE0F2FE),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.tune_rounded,
                              color: Color(0xFF0284C7), size: 20),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Filters',
                          style: GoogleFonts.outfit(
                            color: const Color(0xFF0F172A),
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _resetAllFilters();
                      },
                      child: Text(
                        'Reset',
                        style: GoogleFonts.outfit(
                          color: const Color(0xFF0284C7),
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // 1. REPORT STATUS
                _buildFilterLabel('REPORT STATUS'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: ['All Items', 'Lost Only', 'Found Only'].map((st) {
                    final isSel = tempStatus == st;
                    return GestureDetector(
                      onTap: () => setModalState(() => tempStatus = st),
                      child: _buildFilterChip(st, isSel),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 18),

                // 2. ITEM CATEGORY
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _buildFilterLabel('ITEM CATEGORY'),
                    if (_isCategoriesLoading)
                      const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                    else if (_categoriesError != null)
                      TextButton(onPressed: _loadCategories, child: const Text('Retry', style: TextStyle(fontSize: 11))),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _categories.map((c) {
                    final id = c['id'] as int;
                    final name = c['name'] as String;
                    final isSel = tempCategoryId == id;
                    return GestureDetector(
                      onTap: () => setModalState(
                        () => tempCategoryId = isSel ? null : id,
                      ),
                      child: _buildFilterChip(name, isSel),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 18),

                // 3. CAMPUS LOCATION
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _buildFilterLabel('CAMPUS LOCATION'),
                    if (_isLocationsLoading)
                      const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                    else if (_locationsError != null)
                      TextButton(onPressed: _loadLocations, child: const Text('Retry', style: TextStyle(fontSize: 11))),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _locations.map((loc) {
                    final id = loc['id'] as int;
                    final name = loc['name'] as String;
                    final isSel = tempLocationId == id;
                    return GestureDetector(
                      onTap: () => setModalState(
                        () => tempLocationId = isSel ? null : id,
                      ),
                      child: _buildFilterChip(name, isSel),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 18),

                // 4. DATE WINDOW
                _buildFilterLabel('DATE WINDOW'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: ['All', 'Past 24h', 'Past 7 days', 'This Month']
                      .map((dt) {
                    final isSel = tempDateWindow == dt;
                    return GestureDetector(
                      onTap: () => setModalState(() => tempDateWindow = dt),
                      child: _buildFilterChip(dt, isSel),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 24),

                // Apply Filters Button
                CustomButton(
                  text: 'Apply Filters',
                  icon: Icons.filter_list_rounded,
                  onPressed: () {
                    setState(() {
                      _selectedStatus = tempStatus;
                      _selectedCategoryId = tempCategoryId;
                      _selectedLocationId = tempLocationId;
                      _selectedDateWindow = tempDateWindow;
                    });
                    Navigator.pop(ctx);
                    _fetchResults();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFilterLabel(String title) {
    return Text(
      title,
      style: GoogleFonts.outfit(
        color: const Color(0xFF64748B),
        fontSize: 11,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.8,
      ),
    );
  }

  Widget _buildFilterChip(String label, bool isSelected) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        gradient: isSelected
            ? const LinearGradient(
                colors: [Color(0xFF00C6FF), Color(0xFF00E676)],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              )
            : null,
        color: isSelected ? null : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(20),
        boxShadow: isSelected
            ? [
                BoxShadow(
                  color: const Color(0xFF00C6FF).withValues(alpha: 0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                )
              ]
            : [],
      ),
      child: Text(
        label,
        style: GoogleFonts.outfit(
          color: isSelected ? Colors.white : const Color(0xFF475569),
          fontSize: 13,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FB),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF0F172A)),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                'assets/images/app_logo.png',
                width: 32,
                height: 32,
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('PORTAL',
                    style: GoogleFonts.outfit(
                        color: const Color(0xFF0284C7),
                        fontSize: 10,
                        fontWeight: FontWeight.w800)),
                Text('SMUCT Lost & Found',
                    style: GoogleFonts.outfit(
                        color: const Color(0xFF0F172A),
                        fontSize: 15,
                        fontWeight: FontWeight.w800)),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_none_rounded,
                color: Color(0xFF0F172A)),
            onPressed: () =>
                Navigator.pushNamed(context, AppRoutes.notifications),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CustomSearchBar(
                controller: _searchController,
                hintText: 'Search items, tags, buildings...',
                onChanged: _onSearchChanged,
                onFilterTap: _showFilterModal,
              ),
              const SizedBox(height: 14),

              // Results Counter Bar
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Search Results (${_results.length})',
                    style: GoogleFonts.outfit(
                      color: const Color(0xFF0F172A),
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _showFilterModal,
                    icon: const Icon(Icons.filter_list_rounded, size: 16),
                    label: const Text('Filters'),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Results List
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _errorMessage != null
                        ? EmptyState(
                            icon: Icons.error_outline_rounded,
                            title: 'Search Error',
                            description: _errorMessage!,
                            buttonText: 'Retry',
                            onButtonPressed: _fetchResults,
                          )
                        : _results.isEmpty
                            ? const EmptyState(
                                icon: Icons.search_off_rounded,
                                title: 'No Results Found',
                                description: 'Try adjusting your search query or filter criteria.',
                              )
                            : ListView.builder(
                                itemCount: _results.length,
                                itemBuilder: (context, index) {
                                  final item = _results[index];
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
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
              ),
            ],
          ),
        ),
      ),
    );
  }
}

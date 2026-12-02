import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../config/app_routes.dart';
import '../../config/app_theme.dart';
import '../../models/item.dart';
import '../../services/saved_service.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/item_card.dart';

/// Saved Items Tab backed by Supabase SavedService
class SavedItemsScreen extends StatefulWidget {
  const SavedItemsScreen({super.key});

  @override
  State<SavedItemsScreen> createState() => _SavedItemsScreenState();
}

class _SavedItemsScreenState extends State<SavedItemsScreen> {
  final SavedService _savedService = SavedService();
  List<Item> _items = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadSaved();
  }

  Future<void> _loadSaved() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final items = await _savedService.savedItems();
      if (!mounted) return;
      setState(() {
        _items = items;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('SavedItemsScreen._loadSaved error: $e');
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Could not load saved items. Please try again.';
        _isLoading = false;
      });
    }
  }

  Future<void> _unsaveItem(Item item) async {
    try {
      await _savedService.unsave(item.id);
      if (!mounted) return;
      setState(() {
        _items.removeWhere((i) => i.id == item.id);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Removed from saved items.')),
      );
    } catch (e) {
      debugPrint('SavedItemsScreen._unsaveItem error: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not remove item. Please try again.'),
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
        backgroundColor: Colors.white,
        elevation: 0.5,
        automaticallyImplyLeading: false,
        title: Text(
          'Saved Items',
          style: GoogleFonts.outfit(
            color: AppTheme.textMain,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded, color: AppTheme.textMain),
            onPressed: _loadSaved,
          ),
        ],
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(color: AppTheme.accentCyan),
              )
            : _errorMessage != null
                ? EmptyState(
                    title: 'Could Not Load Saved Items',
                    description: _errorMessage!,
                    buttonText: 'Retry',
                    onButtonPressed: _loadSaved,
                  )
                : _items.isEmpty
                    ? RefreshIndicator(
                        onRefresh: _loadSaved,
                        child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            const SizedBox(height: 60),
                            EmptyState(
                              title: 'No Saved Items',
                              description:
                                  'Tap the heart icon on any item to bookmark it here.',
                              buttonText: 'Refresh',
                              onButtonPressed: _loadSaved,
                            ),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _loadSaved,
                        child: ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: _items.length,
                          itemBuilder: (ctx, idx) {
                            final item = _items[idx];
                            return Stack(
                              children: [
                                ItemCard.fromItem(
                                  item: item,
                                  onTap: () async {
                                    await Navigator.pushNamed(
                                      context,
                                      AppRoutes.itemDetail,
                                      arguments: item,
                                    );
                                    _loadSaved();
                                  },
                                ),
                                Positioned(
                                  top: 8,
                                  right: 8,
                                  child: IconButton(
                                    tooltip: 'Remove from saved',
                                    icon: const Icon(
                                      Icons.favorite_rounded,
                                      color: Colors.redAccent,
                                      size: 20,
                                    ),
                                    onPressed: () => _unsaveItem(item),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
      ),
    );
  }
}

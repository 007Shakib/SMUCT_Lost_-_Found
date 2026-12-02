import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../../config/app_routes.dart';
import '../../config/app_theme.dart';
import '../../models/item.dart';
import '../../services/claim_service.dart';
import '../../services/item_service.dart';
import '../../services/saved_service.dart';
import '../../services/supabase_client.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/empty_state.dart';

/// Item Detail & Claim Screen backed by Supabase ItemService, SavedService, and ClaimService
class ItemDetailScreen extends StatefulWidget {
  const ItemDetailScreen({super.key});

  @override
  State<ItemDetailScreen> createState() => _ItemDetailScreenState();
}

class _ItemDetailScreenState extends State<ItemDetailScreen> {
  final _itemService = ItemService();
  final _savedService = SavedService();
  final _claimService = ClaimService();
  final _imagePicker = ImagePicker();
  final _claimDescriptionController = TextEditingController();

  bool _initialized = false;
  bool _isLoading = true;
  String? _errorMessage;

  Item? _item;
  String? _hiddenDetails;
  bool _isSaved = false;
  bool _togglingSave = false;

  XFile? _evidencePhoto;
  bool _isSubmittingClaim = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;

    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is Item) {
      _item = args;
      _loadDetails(args.id);
    } else if (args is String) {
      _loadDetails(args);
    } else {
      setState(() {
        _isLoading = false;
        _errorMessage = 'No item selected.';
      });
    }
  }

  @override
  void dispose() {
    _claimDescriptionController.dispose();
    super.dispose();
  }

  Future<void> _loadDetails(String itemId) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final item = await _itemService.getItem(itemId);
      final savedIds = await _savedService.savedIds();
      String? hidden;
      if (item.userId == currentUid) {
        hidden = await _itemService.getHiddenDetails(item.id);
      }
      if (!mounted) return;
      setState(() {
        _item = item;
        _isSaved = savedIds.contains(item.id);
        _hiddenDetails = hidden;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('ItemDetailScreen._loadDetails error: $e');
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Could not load item details. Please try again.';
        _isLoading = false;
      });
    }
  }

  Future<void> _toggleSave() async {
    final item = _item;
    if (item == null || _togglingSave) return;
    setState(() => _togglingSave = true);
    try {
      if (_isSaved) {
        await _savedService.unsave(item.id);
      } else {
        await _savedService.save(item.id);
      }
      if (!mounted) return;
      setState(() {
        _isSaved = !_isSaved;
        _togglingSave = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isSaved ? 'Saved to your bookmarks.' : 'Removed from saved.',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      debugPrint('ItemDetailScreen._toggleSave error: $e');
      if (!mounted) return;
      setState(() => _togglingSave = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not update saved status.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Future<void> _pickEvidence() async {
    try {
      final picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 70,
        maxWidth: 1280,
      );
      if (picked != null && mounted) {
        setState(() => _evidencePhoto = picked);
      }
    } catch (e) {
      debugPrint('ItemDetailScreen._pickEvidence error: $e');
    }
  }

  Future<void> _submitClaim() async {
    final item = _item;
    if (item == null || _isSubmittingClaim) return;

    if (item.userId == currentUid) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You cannot claim your own item.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    final desc = _claimDescriptionController.text.trim();
    if (desc.length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please provide at least 10 characters describing proof of ownership.',
          ),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _isSubmittingClaim = true);
    try {
      await _claimService.submitClaim(
        itemId: item.id,
        description: desc,
        evidence: _evidencePhoto,
      );
      if (!mounted) return;
      setState(() {
        _isSubmittingClaim = false;
        _claimDescriptionController.clear();
        _evidencePhoto = null;
      });
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          backgroundColor: Colors.white,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Column(
            children: [
              const Icon(Icons.hourglass_top_rounded,
                  color: AppTheme.statusPending, size: 52),
              const SizedBox(height: 12),
              Text(
                'Claim Submitted',
                style: GoogleFonts.outfit(
                  color: AppTheme.textMain,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          content: Text(
            'Your claim is waiting for administrator review. You will be notified once verified.',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              color: AppTheme.textMuted,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          actions: [
            CustomButton(
              text: 'View My Claims',
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.pushNamed(context, AppRoutes.myClaims);
              },
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmittingClaim = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ClaimService.friendlyError(e)),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Future<void> _showReportListingDialog() async {
    final item = _item;
    if (item == null) return;
    final reasonCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Report Listing',
          style: GoogleFonts.outfit(
            color: AppTheme.textMain,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: reasonCtrl,
            maxLines: 3,
            style: GoogleFonts.inter(color: AppTheme.textMain, fontSize: 13),
            decoration: const InputDecoration(
              hintText: 'Why are you reporting this listing?',
              border: OutlineInputBorder(),
            ),
            validator: (val) => (val == null || val.trim().isEmpty)
                ? 'Please enter a reason'
                : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(ctx, true);
              }
            },
            child: const Text('Report', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    try {
      await _itemService.reportListing(item.id, reasonCtrl.text.trim());
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Listing reported to campus administrators.'),
          backgroundColor: Color(0xFF10B981),
        ),
      );
    } catch (e) {
      debugPrint('ItemDetailScreen._reportListing error: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not submit report. Please try again.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = _item;

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FB),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF0F172A)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                'assets/images/app_logo.png',
                width: 28,
                height: 28,
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'Item Details',
              style: GoogleFonts.outfit(
                color: const Color(0xFF0F172A),
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        centerTitle: true,
        actions: [
          if (item != null)
            IconButton(
              tooltip: 'Report listing',
              icon: const Icon(Icons.flag_outlined, color: Color(0xFF64748B)),
              onPressed: _showReportListingDialog,
            ),
        ],
      ),
      body: SafeArea(
        child: _isLoading && item == null
            ? const Center(child: CircularProgressIndicator())
            : _errorMessage != null && item == null
                ? EmptyState(
                    title: 'Item Unavailable',
                    description: _errorMessage!,
                    buttonText: 'Retry',
                    onButtonPressed: () {
                      final args = ModalRoute.of(context)?.settings.arguments;
                      if (args is Item) _loadDetails(args.id);
                      if (args is String) _loadDetails(args);
                    },
                  )
                : _buildBody(item!),
      ),
    );
  }

  Widget _buildBody(Item item) {
    final isOwner = item.userId == currentUid;
    final isLost = item.type.toLowerCase() == 'lost';
    final urls = item.imageUrls;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Hero Image with Overlays
          Container(
            margin: const EdgeInsets.all(16),
            height: 240,
            child: Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: urls.isEmpty
                      ? Container(
                          width: double.infinity,
                          height: 240,
                          color: const Color(0xFFE2E8F0),
                          child: const Center(
                            child: Icon(Icons.image_outlined,
                                size: 48, color: Color(0xFF94A3B8)),
                          ),
                        )
                      : PageView.builder(
                          itemCount: urls.length,
                          itemBuilder: (_, idx) => CachedNetworkImage(
                            imageUrl: urls[idx],
                            width: double.infinity,
                            height: 240,
                            fit: BoxFit.cover,
                            placeholder: (_, __) => Container(
                              color: const Color(0xFFE2E8F0),
                              child: const Center(
                                  child: CircularProgressIndicator()),
                            ),
                            errorWidget: (_, __, ___) => Container(
                              color: const Color(0xFFE2E8F0),
                              child: const Center(
                                child: Icon(Icons.image_not_supported_rounded,
                                    size: 48, color: Color(0xFF94A3B8)),
                              ),
                            ),
                          ),
                        ),
                ),

                // Top Left Status Badge
                Positioned(
                  top: 12,
                  left: 12,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: isLost
                          ? const Color(0xFFE0F2FE)
                          : const Color(0xFFDCFCE7),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: isLost
                                ? const Color(0xFF0284C7)
                                : const Color(0xFF10B981),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          isLost ? 'LOST PROPERTY' : 'FOUND PROPERTY',
                          style: GoogleFonts.outfit(
                            color: isLost
                                ? const Color(0xFF0369A1)
                                : const Color(0xFF047857),
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Top Right Heart (Save) Button
                Positioned(
                  top: 12,
                  right: 12,
                  child: GestureDetector(
                    onTap: _toggleSave,
                    child: CircleAvatar(
                      radius: 18,
                      backgroundColor: Colors.white,
                      child: Icon(
                        _isSaved
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        size: 20,
                        color:
                            _isSaved ? Colors.redAccent : const Color(0xFF0F172A),
                      ),
                    ),
                  ),
                ),

                // Bottom Overlays (Location & Date)
                Positioned(
                  bottom: 12,
                  left: 12,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.location_on_outlined,
                            color: Colors.white, size: 12),
                        const SizedBox(width: 4),
                        Text(
                          item.locationName ?? 'SMUCT Campus',
                          style: GoogleFonts.inter(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  bottom: 12,
                  right: 12,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.access_time,
                            color: Colors.white, size: 12),
                        const SizedBox(width: 4),
                        Text(
                          DateFormat('MMM d, h:mm a').format(item.eventDate),
                          style: GoogleFonts.inter(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Tags row
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE0F2FE),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        (item.categoryName ?? 'OTHER').toUpperCase(),
                        style: GoogleFonts.outfit(
                          color: const Color(0xFF0284C7),
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFDCFCE7),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        item.status.toUpperCase(),
                        style: GoogleFonts.outfit(
                          color: const Color(0xFF047857),
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      'REF #${item.refNo}',
                      style: GoogleFonts.outfit(
                        color: const Color(0xFF0284C7),
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // Title
                Text(
                  item.title,
                  style: GoogleFonts.outfit(
                    color: const Color(0xFF0F172A),
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (item.locationDetail != null &&
                    item.locationDetail!.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    item.locationDetail!,
                    style: GoogleFonts.inter(
                        color: const Color(0xFF64748B), fontSize: 13),
                  ),
                ],
                const SizedBox(height: 14),

                // Description Box
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'DESCRIPTION',
                        style: GoogleFonts.outfit(
                          color: const Color(0xFF94A3B8),
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item.description?.isNotEmpty == true
                            ? item.description!
                            : 'No description provided.',
                        style: GoogleFonts.inter(
                          color: const Color(0xFF334155),
                          fontSize: 13,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Poster & Location Cards
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0F9FF),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFBAE6FD)),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE0F2FE),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(Icons.person_outline_rounded,
                                  size: 16, color: Color(0xFF0284C7)),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'POSTED BY',
                                    style: GoogleFonts.outfit(
                                      color: const Color(0xFF64748B),
                                      fontSize: 9,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    item.posterName ?? 'Campus User',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.outfit(
                                      color: const Color(0xFF0F172A),
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0FDF4),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFBBF7D0)),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: const Color(0xFFDCFCE7),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(Icons.place_outlined,
                                  size: 16, color: Color(0xFF10B981)),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'LOCATION',
                                    style: GoogleFonts.outfit(
                                      color: const Color(0xFF64748B),
                                      fontSize: 9,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    item.locationName ?? 'Campus',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.outfit(
                                      color: const Color(0xFF0F172A),
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Hidden Details (Visible only to poster)
                if (isOwner) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFFDE68A)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.lock_outline_rounded,
                                size: 16, color: Color(0xFFB45309)),
                            const SizedBox(width: 6),
                            Text(
                              'HIDDEN MARKINGS (PRIVATE TO YOU)',
                              style: GoogleFonts.outfit(
                                color: const Color(0xFFB45309),
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _hiddenDetails?.isNotEmpty == true
                              ? _hiddenDetails!
                              : 'No hidden markings were added for this post.',
                          style: GoogleFonts.inter(
                            color: const Color(0xFF78350F),
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Text(
                      'This is your own listing. You cannot submit a claim on your own item.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(
                        color: const Color(0xFF64748B),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ] else ...[
                  // Claim Section Container
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color:
                              const Color(0xFF0F172A).withValues(alpha: 0.05),
                          blurRadius: 16,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.verified_user_outlined,
                                    color: Color(0xFF0284C7), size: 18),
                                const SizedBox(width: 6),
                                Text(
                                  'Claim This Property',
                                  style: GoogleFonts.outfit(
                                    color: const Color(0xFF0F172A),
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                            TextButton(
                              onPressed: () => Navigator.pushNamed(
                                context,
                                AppRoutes.submitClaim,
                                arguments: item,
                              ),
                              child: Text(
                                'Full Form',
                                style: GoogleFonts.outfit(
                                  color: const Color(0xFF0284C7),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Text(
                          'Specify distinctive markings, serial numbers, or upload proof of ownership.',
                          style: GoogleFonts.inter(
                            color: const Color(0xFF64748B),
                            fontSize: 11,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Ownership Description',
                          style: GoogleFonts.outfit(
                            color: const Color(0xFF475569),
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _claimDescriptionController,
                          maxLines: 3,
                          style: GoogleFonts.inter(
                              color: Colors.black, fontSize: 12),
                          decoration: InputDecoration(
                            hintText:
                                'Describe unique stickers, contents, or serial numbers...',
                            hintStyle: GoogleFonts.inter(
                                color: Colors.grey, fontSize: 11),
                            filled: true,
                            fillColor: const Color(0xFFF8FAFC),
                            contentPadding: const EdgeInsets.all(12),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide:
                                  const BorderSide(color: Color(0xFFE2E8F0)),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide:
                                  const BorderSide(color: Color(0xFFE2E8F0)),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(
                                color: AppTheme.accentCyan,
                                width: 1.5,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Photo Evidence (Optional)',
                          style: GoogleFonts.outfit(
                            color: const Color(0xFF475569),
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        GestureDetector(
                          onTap: _pickEvidence,
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                                vertical: 14, horizontal: 12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF0F9FF),
                              borderRadius: BorderRadius.circular(14),
                              border:
                                  Border.all(color: const Color(0xFFBAE6FD)),
                            ),
                            child: _evidencePhoto != null
                                ? Row(
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: Image.file(
                                          File(_evidencePhoto!.path),
                                          width: 56,
                                          height: 56,
                                          fit: BoxFit.cover,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          'Evidence photo attached',
                                          style: GoogleFonts.outfit(
                                            color: const Color(0xFF0284C7),
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.close,
                                            color: Colors.redAccent),
                                        onPressed: () => setState(
                                            () => _evidencePhoto = null),
                                      ),
                                    ],
                                  )
                                : Column(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: const BoxDecoration(
                                          color: Color(0xFFE0F2FE),
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.add_a_photo_outlined,
                                          color: Color(0xFF0284C7),
                                          size: 20,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        '+ Upload Screenshot or Receipt',
                                        style: GoogleFonts.outfit(
                                          color: const Color(0xFF0284C7),
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        CustomButton(
                          text: 'Submit Ownership Claim ➔',
                          isLoading: _isSubmittingClaim,
                          onPressed: _isSubmittingClaim ? null : _submitClaim,
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 28),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../../services/auth_service.dart';
import '../../services/item_service.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';

/// Report Lost or Found Item Screen powered by Supabase ItemService
class ReportItemScreen extends StatefulWidget {
  const ReportItemScreen({super.key});

  @override
  State<ReportItemScreen> createState() => _ReportItemScreenState();
}

class _ReportItemScreenState extends State<ReportItemScreen> {
  final _formKey = GlobalKey<FormState>();
  final _itemService = ItemService();
  final _imagePicker = ImagePicker();

  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _locationDetailController = TextEditingController();
  final _hiddenDetailsController = TextEditingController();

  String _status = 'Lost Item'; // 'Lost Item' or 'Found Item'
  DateTime _selectedDate = DateTime.now();

  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _locations = [];
  int? _selectedCategoryId;
  int? _selectedLocationId;
  bool _loadingMeta = true;
  String? _metaError;

  final List<XFile> _photos = [];
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _loadMetadata();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final initialStatus = ModalRoute.of(context)?.settings.arguments as String?;
    if (initialStatus != null &&
        (initialStatus.contains('Lost') || initialStatus.contains('Found'))) {
      _status = initialStatus.contains('Lost') ? 'Lost Item' : 'Found Item';
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _locationDetailController.dispose();
    _hiddenDetailsController.dispose();
    super.dispose();
  }

  Future<void> _loadMetadata() async {
    setState(() {
      _loadingMeta = true;
      _metaError = null;
    });
    try {
      final res = await Future.wait([
        _itemService.fetchCategories(),
        _itemService.fetchLocations(),
      ]);
      if (!mounted) return;
      final cats = res[0];
      final locs = res[1];
      setState(() {
        _categories = cats;
        _locations = locs;
        if (cats.isNotEmpty && _selectedCategoryId == null) {
          _selectedCategoryId = cats.first['id'] as int;
        }
        if (locs.isNotEmpty && _selectedLocationId == null) {
          _selectedLocationId = locs.first['id'] as int;
        }
        _loadingMeta = false;
      });
    } catch (e) {
      debugPrint('ReportItemScreen._loadMetadata error: $e');
      if (!mounted) return;
      setState(() {
        _metaError = 'Could not load categories & locations.';
        _loadingMeta = false;
      });
    }
  }

  Future<void> _pickPhoto(ImageSource source) async {
    if (_photos.length >= 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Maximum 4 photos allowed.')),
      );
      return;
    }
    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        imageQuality: 70,
        maxWidth: 1280,
      );
      if (picked == null || !mounted) return;
      setState(() => _photos.add(picked));
    } catch (e) {
      debugPrint('ImagePicker error: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not pick photo. Please check permissions.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  void _showPhotoSourceSheet() {
    if (_photos.length >= 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Maximum 4 photos allowed.')),
      );
      return;
    }
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library_outlined,
                    color: Color(0xFF0284C7)),
                title: const Text('Choose from Gallery'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickPhoto(ImageSource.gallery);
                },
              ),
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined,
                    color: Color(0xFF0284C7)),
                title: const Text('Take a Photo'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickPhoto(ImageSource.camera);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickDateTime() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now,
    );
    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_selectedDate),
    );
    if (!mounted) return;
    setState(() {
      _selectedDate = DateTime(
        date.year,
        date.month,
        date.day,
        time?.hour ?? _selectedDate.hour,
        time?.minute ?? _selectedDate.minute,
      );
    });
  }

  Future<void> _handlePublish() async {
    if (_isSubmitting) return;
    if (!_formKey.currentState!.validate()) return;

    if (_selectedCategoryId == null || _selectedLocationId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select both a category and a campus location.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final isLost = _status.contains('Lost');
      await _itemService.reportItem(
        type: isLost ? 'lost' : 'found',
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim().isEmpty
            ? null
            : _descriptionController.text.trim(),
        categoryId: _selectedCategoryId!,
        locationId: _selectedLocationId!,
        locationDetail: _locationDetailController.text.trim().isEmpty
            ? null
            : _locationDetailController.text.trim(),
        eventDate: _selectedDate,
        hiddenDetails: _hiddenDetailsController.text.trim().isEmpty
            ? null
            : _hiddenDetailsController.text.trim(),
        photos: _photos,
      );

      if (!mounted) return;
      setState(() => _isSubmitting = false);
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          backgroundColor: Colors.white,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Column(
            children: [
              const Icon(Icons.check_circle_rounded,
                  color: Color(0xFF10B981), size: 56),
              const SizedBox(height: 12),
              Text(
                'Item Posted Successfully',
                style: GoogleFonts.outfit(
                  color: const Color(0xFF0F172A),
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          content: Text(
            'Your $_status report for "${_titleController.text.trim()}" is now live on the SMUCT campus network.',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              color: const Color(0xFF64748B),
              fontSize: 13,
            ),
          ),
          actions: [
            CustomButton(
              text: 'Done',
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.pop(context, true);
              },
            ),
          ],
        ),
      );
    } catch (e) {
      debugPrint('ReportItemScreen._handlePublish error: $e');
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(kDebugMode ? 'Error: $e' : 'Could not submit report. Please try again.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final avatarUrl = AuthService().currentUser?.profilePhotoUrl;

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
              'Report Item',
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
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: CircleAvatar(
              radius: 14,
              backgroundColor: const Color(0xFFE2E8F0),
              backgroundImage: (avatarUrl != null && avatarUrl.isNotEmpty)
                  ? NetworkImage(avatarUrl)
                  : null,
              child: (avatarUrl == null || avatarUrl.isEmpty)
                  ? const Icon(Icons.person_rounded,
                      size: 16, color: Color(0xFF64748B))
                  : null,
            ),
          )
        ],
      ),
      body: SafeArea(
        child: _loadingMeta
            ? const Center(child: CircularProgressIndicator())
            : _metaError != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_metaError!,
                              style: GoogleFonts.inter(
                                  color: const Color(0xFF64748B))),
                          const SizedBox(height: 12),
                          ElevatedButton(
                            onPressed: _loadMetadata,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Top Segmented Pill Toggle (Lost Item | Found Item)
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE2E8F0),
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: Row(
                              children: ['Lost Item', 'Found Item'].map((st) {
                                final isSelected = _status == st;
                                return Expanded(
                                  child: GestureDetector(
                                    onTap: () => setState(() => _status = st),
                                    child: AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 200),
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 10),
                                      decoration: BoxDecoration(
                                        gradient: isSelected
                                            ? const LinearGradient(
                                                colors: [
                                                  Color(0xFF00C6FF),
                                                  Color(0xFF00E676),
                                                ],
                                                begin: Alignment.centerLeft,
                                                end: Alignment.centerRight,
                                              )
                                            : null,
                                        color: isSelected
                                            ? null
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(20),
                                        boxShadow: isSelected
                                            ? [
                                                BoxShadow(
                                                  color: const Color(0xFF00C6FF)
                                                      .withValues(alpha: 0.3),
                                                  blurRadius: 8,
                                                  offset: const Offset(0, 3),
                                                )
                                              ]
                                            : [],
                                      ),
                                      child: Text(
                                        st,
                                        textAlign: TextAlign.center,
                                        style: GoogleFonts.outfit(
                                          color: isSelected
                                              ? Colors.white
                                              : const Color(0xFF64748B),
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                          const SizedBox(height: 20),

                          // Photos Header Row
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.camera_alt_outlined,
                                      size: 18, color: Color(0xFF0F172A)),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Photos (${_photos.length}/4)',
                                    style: GoogleFonts.outfit(
                                      color: const Color(0xFF0F172A),
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE0F2FE),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  'Up to 4 photos',
                                  style: GoogleFonts.outfit(
                                    color: const Color(0xFF0284C7),
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // Photo List Row
                          SizedBox(
                            height: 90,
                            child: ListView(
                              scrollDirection: Axis.horizontal,
                              children: [
                                if (_photos.length < 4)
                                  GestureDetector(
                                    onTap: _showPhotoSourceSheet,
                                    child: Container(
                                      width: 80,
                                      height: 90,
                                      margin: const EdgeInsets.only(right: 10),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                            color: const Color(0xFFCBD5E1)),
                                      ),
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.all(6),
                                            decoration: const BoxDecoration(
                                              color: Color(0xFFE0F2FE),
                                              shape: BoxShape.circle,
                                            ),
                                            child: const Icon(
                                              Icons.add_a_photo_outlined,
                                              size: 18,
                                              color: Color(0xFF0284C7),
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            'Add Photo',
                                            style: GoogleFonts.outfit(
                                              color: const Color(0xFF0284C7),
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ..._photos.asMap().entries.map((entry) {
                                  final idx = entry.key;
                                  final file = entry.value;
                                  return Container(
                                    margin: const EdgeInsets.only(right: 10),
                                    child: Stack(
                                      children: [
                                        ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          child: Image.file(
                                            File(file.path),
                                            width: 90,
                                            height: 90,
                                            fit: BoxFit.cover,
                                          ),
                                        ),
                                        if (idx == 0)
                                          Positioned(
                                            bottom: 4,
                                            left: 4,
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 2),
                                              decoration: BoxDecoration(
                                                color: Colors.black
                                                    .withValues(alpha: 0.7),
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                'Main',
                                                style: GoogleFonts.outfit(
                                                  color: Colors.white,
                                                  fontSize: 9,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                          ),
                                        Positioned(
                                          top: 4,
                                          right: 4,
                                          child: GestureDetector(
                                            onTap: () => setState(
                                                () => _photos.removeAt(idx)),
                                            child: Container(
                                              padding: const EdgeInsets.all(2),
                                              decoration: const BoxDecoration(
                                                color: Colors.black54,
                                                shape: BoxShape.circle,
                                              ),
                                              child: const Icon(Icons.close,
                                                  size: 12,
                                                  color: Colors.white),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),

                          // Item Title Field
                          CustomTextField(
                            label: 'Item Title',
                            hint: 'e.g. Matte Navy Hydro Flask',
                            controller: _titleController,
                            suffixIcon: const Icon(Icons.edit_outlined,
                                color: Color(0xFF94A3B8), size: 18),
                            validator: (val) {
                              if (val == null || val.trim().isEmpty) {
                                return 'Enter item title';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 18),

                          // Category Row
                          Text(
                            'Category',
                            style: GoogleFonts.outfit(
                              color: const Color(0xFF475569),
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            height: 38,
                            child: ListView(
                              scrollDirection: Axis.horizontal,
                              children: _categories.map((cat) {
                                final id = cat['id'] as int;
                                final name = cat['name'] as String;
                                final isSel = _selectedCategoryId == id;
                                return Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ChoiceChip(
                                    label: Text(
                                      name,
                                      style: GoogleFonts.outfit(
                                        fontSize: 12,
                                        fontWeight: isSel
                                            ? FontWeight.bold
                                            : FontWeight.w600,
                                      ),
                                    ),
                                    selected: isSel,
                                    selectedColor: const Color(0xFF0284C7),
                                    backgroundColor: Colors.white,
                                    labelStyle: TextStyle(
                                      color: isSel
                                          ? Colors.white
                                          : const Color(0xFF475569),
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    side: BorderSide(
                                      color: isSel
                                          ? Colors.transparent
                                          : const Color(0xFFE2E8F0),
                                    ),
                                    onSelected: (_) => setState(
                                        () => _selectedCategoryId = id),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                          const SizedBox(height: 18),

                          // Location on Campus Dropdown
                          Text(
                            'Location on Campus',
                            style: GoogleFonts.outfit(
                              color: const Color(0xFF475569),
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          DropdownButtonFormField<int>(
                            initialValue: _selectedLocationId,
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: Colors.white,
                              prefixIcon: const Icon(
                                Icons.location_on_outlined,
                                color: Color(0xFF0284C7),
                                size: 20,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide:
                                    const BorderSide(color: Color(0xFFE2E8F0)),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide:
                                    const BorderSide(color: Color(0xFFE2E8F0)),
                              ),
                            ),
                            dropdownColor: Colors.white,
                            style: GoogleFonts.inter(
                              color: const Color(0xFF0F172A),
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                            items: _locations
                                .map((loc) => DropdownMenuItem<int>(
                                      value: loc['id'] as int,
                                      child: Text(loc['name'] as String),
                                    ))
                                .toList(),
                            onChanged: (val) =>
                                setState(() => _selectedLocationId = val),
                            validator: (val) =>
                                val == null ? 'Select a campus location' : null,
                          ),
                          const SizedBox(height: 14),

                          // Specific Location Detail
                          CustomTextField(
                            label: 'Specific Spot (Optional)',
                            hint: 'e.g. 2nd Floor Quiet Zone, Table 4',
                            controller: _locationDetailController,
                          ),
                          const SizedBox(height: 18),

                          // Date & Time Picker Card
                          GestureDetector(
                            onTap: _pickDateTime,
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                border:
                                    Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          const Icon(
                                            Icons.calendar_today_outlined,
                                            size: 14,
                                            color: Color(0xFF0284C7),
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            'Date & Time',
                                            style: GoogleFonts.outfit(
                                              color: const Color(0xFF64748B),
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        DateFormat('MMM d, y • h:mm a')
                                            .format(_selectedDate),
                                        style: GoogleFonts.inter(
                                          color: const Color(0xFF0F172A),
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const Icon(Icons.edit_calendar_outlined,
                                      color: Color(0xFF0284C7), size: 20),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),

                          // Public Description
                          CustomTextField(
                            label: 'Public Description',
                            hint: 'Describe color, brand, size, or where it was seen...',
                            controller: _descriptionController,
                            maxLines: 3,
                            validator: (val) {
                              if (val == null || val.trim().isEmpty) {
                                return 'Enter a brief description';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),

                          // Private Distinctive Details / Markings -> item_private
                          CustomTextField(
                            label: 'Distinctive Markings (Hidden / Private)',
                            hint: 'Serial number, unique stickers, contents (only visible to you & admins)...',
                            controller: _hiddenDetailsController,
                            maxLines: 2,
                          ),
                          const SizedBox(height: 14),

                          // Privacy Shield Banner
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              const Icon(Icons.shield_outlined,
                                  size: 16, color: Color(0xFF0284C7)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Hidden markings stay private in item_private and help verify real owners.',
                                  style: GoogleFonts.inter(
                                    color: const Color(0xFF64748B),
                                    fontSize: 11,
                                    height: 1.3,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),

                          // Primary Button
                          CustomButton(
                            text:
                                '➢ Post ${_status == 'Lost Item' ? 'Lost' : 'Found'} Report',
                            isLoading: _isSubmitting,
                            onPressed: _isSubmitting ? null : _handlePublish,
                          ),
                        ],
                      ),
                    ),
                  ),
      ),
    );
  }
}

import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../../config/app_routes.dart';
import '../../config/app_theme.dart';
import '../../models/claim.dart';
import '../../models/item.dart';
import '../../services/auth_service.dart';
import '../../services/claim_service.dart';
import '../../services/item_service.dart';
import '../../services/notification_service.dart';
import '../../services/profile_service.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/item_card.dart';

/// Profile Screen backed by Supabase ProfileService, ItemService, and ClaimService
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _profileService = ProfileService();
  final _itemService = ItemService();
  final _claimService = ClaimService();
  final _imagePicker = ImagePicker();

  Map<String, dynamic>? _profile;
  List<Item> _myPosts = [];
  List<Claim> _myClaims = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final res = await Future.wait([
        _profileService.getMyProfile(),
        _itemService.myPosts(),
        _claimService.myClaims(),
      ]);
      if (!mounted) return;
      setState(() {
        _profile = res[0] as Map<String, dynamic>?;
        _myPosts = res[1] as List<Item>;
        _myClaims = res[2] as List<Claim>;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('ProfileScreen._loadData error: $e');
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Could not load profile. Pull down to retry.';
        _isLoading = false;
      });
    }
  }

  void _showEditProfileModal() {
    final p = _profile ?? {};
    final nameCtrl =
        TextEditingController(text: (p['full_name'] as String?) ?? '');
    final studentIdCtrl =
        TextEditingController(text: (p['student_id'] as String?) ?? '');
    final deptCtrl =
        TextEditingController(text: (p['department'] as String?) ?? '');
    XFile? pickedAvatar;
    bool saving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 24,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Edit Profile',
                  style: GoogleFonts.outfit(
                    color: AppTheme.textMain,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 16),
                Center(
                  child: GestureDetector(
                    onTap: () async {
                      final picked = await _imagePicker.pickImage(
                        source: ImageSource.gallery,
                        imageQuality: 70,
                        maxWidth: 1280,
                      );
                      if (picked != null) {
                        setModalState(() => pickedAvatar = picked);
                      }
                    },
                    child: Stack(
                      children: [
                        CircleAvatar(
                          radius: 36,
                          backgroundColor: const Color(0xFFE2E8F0),
                          backgroundImage: pickedAvatar != null
                              ? FileImage(File(pickedAvatar!.path))
                              : ((p['avatar_url'] as String?)?.isNotEmpty ==
                                      true
                                  ? CachedNetworkImageProvider(
                                      p['avatar_url'] as String)
                                  : null) as ImageProvider?,
                          child: (pickedAvatar == null &&
                                  ((p['avatar_url'] as String?)?.isEmpty ??
                                      true))
                              ? const Icon(Icons.person_rounded,
                                  size: 36, color: AppTheme.textMuted)
                              : null,
                        ),
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: Container(
                            padding: const EdgeInsets.all(5),
                            decoration: const BoxDecoration(
                              color: Color(0xFF0284C7),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.camera_alt_rounded,
                                color: Colors.white, size: 14),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                CustomTextField(
                  label: 'Full Name',
                  controller: nameCtrl,
                  prefixIcon: Icons.person_outline,
                ),
                const SizedBox(height: 14),
                CustomTextField(
                  label: 'Student / Staff ID',
                  controller: studentIdCtrl,
                  prefixIcon: Icons.badge_outlined,
                ),
                const SizedBox(height: 14),
                CustomTextField(
                  label: 'Department',
                  hint: 'e.g. Computer Science & Engineering',
                  controller: deptCtrl,
                  prefixIcon: Icons.school_outlined,
                ),
                const SizedBox(height: 24),
                CustomButton(
                  text: 'Save Changes',
                  isLoading: saving,
                  onPressed: saving
                      ? null
                      : () async {
                          if (nameCtrl.text.trim().isEmpty) {
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              const SnackBar(
                                  content: Text('Full name cannot be empty.')),
                            );
                            return;
                          }
                          setModalState(() => saving = true);
                          try {
                            await _profileService.updateProfile(
                              fullName: nameCtrl.text.trim(),
                              studentId: studentIdCtrl.text.trim(),
                              department: deptCtrl.text.trim(),
                              avatarFile: pickedAvatar,
                            );
                            if (!ctx.mounted) return;
                            Navigator.pop(ctx);
                            await _loadData();
                            if (!mounted) return;
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              const SnackBar(
                                  content:
                                      Text('Profile updated successfully!')),
                            );
                          } catch (e) {
                            debugPrint('Failed to update profile: $e');
                            if (ctx.mounted) {
                              setModalState(() => saving = false);
                            }
                            if (!mounted) return;
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              const SnackBar(
                                content: Text('Could not update profile.'),
                                backgroundColor: Colors.redAccent,
                              ),
                            );
                          }
                        },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showItemsModal(String title, List<Item> items) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        minChildSize: 0.4,
        maxChildSize: 0.85,
        expand: false,
        builder: (context, scrollController) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.outfit(
                      color: AppTheme.textMain,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: items.isEmpty
                    ? Center(
                        child: Text(
                          'No items in $title',
                          style: GoogleFonts.inter(color: AppTheme.textMuted),
                        ),
                      )
                    : ListView.builder(
                        controller: scrollController,
                        itemCount: items.length,
                        itemBuilder: (c, idx) {
                          final item = items[idx];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: ItemCard.fromItem(
                              item: item,
                              onTap: () {
                                Navigator.pop(ctx);
                                Navigator.pushNamed(
                                  context,
                                  AppRoutes.itemDetail,
                                  arguments: item.id,
                                );
                              },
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

  @override
  Widget build(BuildContext context) {
    final p = _profile;
    final fullName = (p?['full_name'] as String?) ??
        AuthService().currentFirebaseUser?.displayName ??
        'Student';
    final email = (p?['university_email'] as String?) ??
        AuthService().currentFirebaseUser?.email ??
        '';
    final department = (p?['department'] as String?)?.isNotEmpty == true
        ? p!['department'] as String
        : 'Department not set';
    final studentId = (p?['student_id'] as String?)?.isNotEmpty == true
        ? p!['student_id'] as String
        : 'Not set';
    final avatarUrl = p?['avatar_url'] as String?;
    final isAdmin = (p?['role'] as String?) == 'admin';
    final isVerified = p?['is_verified'] == true;

    final lostCount =
        _myPosts.where((i) => i.type.toLowerCase() == 'lost').length;
    final foundCount =
        _myPosts.where((i) => i.type.toLowerCase() == 'found').length;
    final resolvedCount =
        _myPosts.where((i) => i.status.toLowerCase() == 'resolved').length;
    final activePostsCount =
        _myPosts.where((i) => i.status.toLowerCase() == 'active').length;
    final pendingClaimsCount =
        _myClaims.where((c) => c.status.toLowerCase() == 'pending').length;

    return Scaffold(
      backgroundColor: AppTheme.lightBackground,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'SMUCT L&F',
              style: GoogleFonts.outfit(
                color: AppTheme.accentCyan,
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
              ),
            ),
            Text(
              'Profile',
              style: GoogleFonts.outfit(
                color: AppTheme.textMain,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        actions: [
          StreamBuilder<int>(
            stream: NotificationService().unreadCountStream(),
            builder: (context, snapshot) {
              final unread = snapshot.data ?? 0;
              return Stack(
                alignment: Alignment.center,
                children: [
                  IconButton(
                    icon: const Icon(Icons.notifications_none_rounded,
                        color: AppTheme.textMain),
                    onPressed: () =>
                        Navigator.pushNamed(context, AppRoutes.notifications),
                  ),
                  if (unread > 0)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: Colors.redAccent,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          unread > 9 ? '9+' : '$unread',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                'assets/images/app_logo.png',
                width: 32,
                height: 32,
                fit: BoxFit.contain,
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: _isLoading && _profile == null
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _loadData,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_errorMessage != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(
                            _errorMessage!,
                            style: const TextStyle(color: Colors.redAccent),
                          ),
                        ),

                      // User Profile White Card
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(22),
                          border:
                              Border.all(color: AppTheme.borderSubtle, width: 1),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x0C000000),
                              blurRadius: 16,
                              offset: Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Stack(
                                  children: [
                                    CircleAvatar(
                                      radius: 34,
                                      backgroundColor: const Color(0xFFE2E8F0),
                                      backgroundImage: (avatarUrl != null &&
                                              avatarUrl.isNotEmpty)
                                          ? CachedNetworkImageProvider(
                                              avatarUrl)
                                          : null,
                                      child: (avatarUrl == null ||
                                              avatarUrl.isEmpty)
                                          ? const Icon(Icons.person_rounded,
                                              size: 34,
                                              color: AppTheme.textMuted)
                                          : null,
                                    ),
                                    if (isVerified)
                                      Positioned(
                                        right: 0,
                                        bottom: 0,
                                        child: Container(
                                          padding: const EdgeInsets.all(3),
                                          decoration: const BoxDecoration(
                                            color: Colors.white,
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(
                                            Icons.check_circle_rounded,
                                            color: AppTheme.statusFound,
                                            size: 16,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        fullName,
                                        style: GoogleFonts.outfit(
                                          color: AppTheme.textMain,
                                          fontSize: 18,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        department,
                                        style: GoogleFonts.inter(
                                          color: AppTheme.textMuted,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      Text(
                                        'ID: $studentId',
                                        style: GoogleFonts.inter(
                                          color: AppTheme.textSubtle,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF0F9FF),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.email_outlined,
                                      size: 14, color: AppTheme.accentCyan),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      email,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.inter(
                                        color: AppTheme.textMain,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: isAdmin || AuthService().isEmailVerified
                                        ? const Color(0xFFECFDF5)
                                        : const Color(0xFFFEF3C7),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(Icons.shield_outlined,
                                          size: 14,
                                          color: isAdmin || AuthService().isEmailVerified
                                              ? AppTheme.statusFound
                                              : Colors.orange.shade800),
                                      const SizedBox(width: 6),
                                      Text(
                                        isAdmin
                                            ? 'Administrator'
                                            : (AuthService().isEmailVerified
                                                ? 'Email verified'
                                                : 'Email unverified'),
                                        style: GoogleFonts.outfit(
                                          color: isAdmin || AuthService().isEmailVerified
                                              ? AppTheme.statusFound
                                              : Colors.orange.shade800,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Activity Quick Stats Grid (Lost, Found, Resolved)
                      Row(
                        children: [
                          _buildStatCard(
                            '$lostCount',
                            'Lost Posts',
                            Icons.search_rounded,
                            const Color(0xFF0284C7),
                            () => _showItemsModal(
                              'Lost Posts',
                              _myPosts.where((i) => i.type.toLowerCase() == 'lost').toList(),
                            ),
                          ),
                          const SizedBox(width: 10),
                          _buildStatCard(
                            '$foundCount',
                            'Found Posts',
                            Icons.assignment_outlined,
                            const Color(0xFF10B981),
                            () => _showItemsModal(
                              'Found Posts',
                              _myPosts.where((i) => i.type.toLowerCase() == 'found').toList(),
                            ),
                          ),
                          const SizedBox(width: 10),
                          _buildStatCard(
                            '$resolvedCount',
                            'Resolved',
                            Icons.check_circle_outline_rounded,
                            const Color(0xFF10B981),
                            () => _showItemsModal(
                              'Resolved Items',
                              _myPosts.where((i) => i.status.toLowerCase() == 'resolved').toList(),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 22),

                      // CAMPUS ACTIVITY Section
                      Text(
                        'CAMPUS ACTIVITY',
                        style: GoogleFonts.outfit(
                          color: AppTheme.textSubtle,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 10),

                      _buildFigmaTile(
                        icon: Icons.description_outlined,
                        iconBg: const Color(0xFFF0F9FF),
                        iconColor: AppTheme.accentCyan,
                        title: 'My Posts',
                        badgeText: '$activePostsCount Active',
                        badgeColor: const Color(0xFF00D2FF),
                        onTap: () =>
                            Navigator.pushNamed(context, AppRoutes.myPosts),
                      ),
                      _buildFigmaTile(
                        icon: Icons.check_box_outlined,
                        iconBg: const Color(0xFFECFDF5),
                        iconColor: AppTheme.statusFound,
                        title: 'My Claims',
                        badgeText: '$pendingClaimsCount Pending',
                        badgeColor: const Color(0xFF34D399),
                        onTap: () =>
                            Navigator.pushNamed(context, AppRoutes.myClaims),
                      ),
                      _buildFigmaTile(
                        icon: Icons.bookmark_border_rounded,
                        iconBg: const Color(0xFFEEF2FF),
                        iconColor: const Color(0xFF4F46E5),
                        title: 'Saved Items',
                        onTap: () =>
                            Navigator.pushNamed(context, AppRoutes.savedItems),
                      ),

                      const SizedBox(height: 20),

                      // CAMPUS ADMIN PORTAL Section
                      if (isAdmin) ...[
                        Text(
                          'ADMINISTRATION & GOVERNANCE',
                          style: GoogleFonts.outfit(
                            color: AppTheme.textSubtle,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _buildFigmaTile(
                          icon: Icons.admin_panel_settings_rounded,
                          iconBg: const Color(0xFFE0F2FE),
                          iconColor: const Color(0xFF0284C7),
                          title: 'Admin Console',
                          subtitle:
                              'Adjudication, Flagged Moderation & Metrics',
                          badgeText: 'Admin',
                          badgeColor: const Color(0xFF0284C7),
                          onTap: () => Navigator.pushNamed(
                              context, AppRoutes.adminDashboard),
                        ),
                        const SizedBox(height: 20),
                      ],

                      // ACCOUNT & SAFETY Section
                      Text(
                        'ACCOUNT & SAFETY',
                        style: GoogleFonts.outfit(
                          color: AppTheme.textSubtle,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 10),

                      _buildFigmaTile(
                        icon: Icons.notifications_none_rounded,
                        iconBg: const Color(0xFFEEF2FF),
                        iconColor: const Color(0xFF4F46E5),
                        title: 'Notifications',
                        onTap: () => Navigator.pushNamed(
                            context, AppRoutes.notifications),
                      ),
                      _buildFigmaTile(
                        icon: Icons.person_outline_rounded,
                        iconBg: const Color(0xFFEEF2FF),
                        iconColor: const Color(0xFF4F46E5),
                        title: 'Edit Profile',
                        onTap: _showEditProfileModal,
                      ),
                      const SizedBox(height: 10),
                      _buildFigmaTile(
                        icon: Icons.logout_rounded,
                        iconBg: const Color(0xFFFEE2E2),
                        iconColor: const Color(0xFFEF4444),
                        title: 'Sign Out',
                        titleColor: const Color(0xFFEF4444),
                        onTap: () async {
                          await AuthService().signOut();
                          if (context.mounted) {
                            Navigator.pushNamedAndRemoveUntil(
                                context, AppRoutes.login, (route) => false);
                          }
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

  Widget _buildStatCard(
      String value, String label, IconData icon, Color color, VoidCallback onTap) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppTheme.borderSubtle),
            boxShadow: const [
              BoxShadow(
                color: Color(0x06000000),
                blurRadius: 10,
                offset: Offset(0, 3),
              )
            ],
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 16, color: color),
                  const SizedBox(width: 4),
                  Text(
                    value,
                    style: GoogleFonts.outfit(
                      color: AppTheme.textMain,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: GoogleFonts.inter(
                  color: AppTheme.textMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFigmaTile({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    String? subtitle,
    String? badgeText,
    Color? badgeColor,
    Color? titleColor,
    required VoidCallback onTap,
  }) {
    // ...
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderSubtle),
        boxShadow: const [
          BoxShadow(
            color: Color(0x06000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          )
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: iconColor, size: 20),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: GoogleFonts.outfit(
                          color: titleColor ?? AppTheme.textMain,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 1),
                        Text(
                          subtitle,
                          style: GoogleFonts.inter(
                            color: AppTheme.textSubtle,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (badgeText != null) ...[
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: badgeColor ?? AppTheme.accentCyan,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      badgeText,
                      style: GoogleFonts.outfit(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                const Icon(Icons.arrow_forward_ios_rounded,
                    color: AppTheme.textSubtle, size: 14),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

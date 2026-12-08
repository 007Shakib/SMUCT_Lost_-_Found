import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../config/app_routes.dart';
import '../../config/app_theme.dart';
import '../../models/claim.dart';
import '../../models/item.dart';
import '../../services/admin_service.dart';
import '../../services/auth_service.dart';
import '../../widgets/empty_state.dart';

/// Admin Dashboard Screen backed by Supabase AdminService (stats, claims, reports)
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen>
    with SingleTickerProviderStateMixin {
  final AdminService _adminService = AdminService.instance;
  late TabController _tabController;

  Map<String, dynamic> _stats = {};
  List<Claim> _pendingClaims = [];
  List<Map<String, dynamic>> _reports = [];
  List<Item> _pendingPosts = [];
  bool _isLoading = true;
  String? _errorMessage;
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!AuthService().isAdmin) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Access Denied: Administrator role required.'),
            backgroundColor: Color(0xFFEF4444),
          ),
        );
        Navigator.pushReplacementNamed(context, AppRoutes.home);
      } else {
        _loadAll();
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final res = await Future.wait([
        _adminService.stats(),
        _adminService.pendingClaims(),
        _adminService.flaggedReports(),
        _adminService.pendingPosts(),
      ]);
      if (!mounted) return;
      setState(() {
        _stats = res[0] as Map<String, dynamic>;
        _pendingClaims = res[1] as List<Claim>;
        _reports = res[2] as List<Map<String, dynamic>>;
        _pendingPosts = res[3] as List<Item>;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('AdminDashboardScreen._loadAll error: $e');
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Could not load admin dashboard. Please try again.';
        _isLoading = false;
      });
    }
  }

  Future<void> _viewEvidence(String evidencePath) async {
    try {
      final signedUrl = await _adminService.getEvidenceSignedUrl(evidencePath);
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Colors.white,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(
            'Claim Evidence',
            style: GoogleFonts.outfit(
              color: AppTheme.textMain,
              fontWeight: FontWeight.w800,
            ),
          ),
          content: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: CachedNetworkImage(
              imageUrl: signedUrl,
              placeholder: (_, __) =>
                  const Center(child: CircularProgressIndicator()),
              errorWidget: (_, __, ___) =>
                  const Center(child: Text('Could not load evidence image.')),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } catch (e) {
      debugPrint('AdminDashboardScreen._viewEvidence error: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not load evidence URL.')),
      );
    }
  }

  Future<void> _reviewClaim(String claimId, bool approve) async {
    setState(() => _isProcessing = true);
    try {
      await _adminService.reviewClaim(claimId, approve);
      await _loadAll();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(approve ? 'Claim approved successfully.' : 'Claim rejected.'),
          backgroundColor: approve ? AppTheme.statusFound : Colors.redAccent,
        ),
      );
    } catch (e) {
      debugPrint('AdminDashboardScreen._reviewClaim error: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not update claim status. Please try again.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _resolveReport(String reportId) async {
    setState(() => _isProcessing = true);
    try {
      await _adminService.resolveReport(reportId);
      await _loadAll();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Report marked as resolved.')),
      );
    } catch (e) {
      debugPrint('AdminDashboardScreen._resolveReport error: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not resolve report. Please try again.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _removeListing(String itemId, String reportId) async {
    setState(() => _isProcessing = true);
    try {
      await _adminService.removeListing(itemId, reportId);
      await _loadAll();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Listing removed successfully.')),
      );
    } catch (e) {
      debugPrint('AdminDashboardScreen._removeListing error: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not remove listing. Please try again.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.lightBackground,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: AppTheme.textMain),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'CAMPUS ADMIN',
              style: GoogleFonts.outfit(
                color: AppTheme.accentCyan,
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
              ),
            ),
            Text(
              'Admin Console',
              style: GoogleFonts.outfit(
                color: AppTheme.textMain,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Home Feed',
            icon: const Icon(Icons.home_rounded, color: AppTheme.textMain),
            onPressed: () => Navigator.pushReplacementNamed(context, AppRoutes.home),
          ),
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded, color: AppTheme.textMain),
            onPressed: _loadAll,
          ),
          IconButton(
            tooltip: 'Sign Out',
            icon: const Icon(Icons.logout_rounded, color: Colors.redAccent),
            onPressed: () async {
              await AuthService().signOut();
              if (context.mounted) {
                Navigator.pushNamedAndRemoveUntil(
                  context,
                  AppRoutes.login,
                  (route) => false,
                );
              }
            },
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppTheme.accentCyan,
          labelColor: AppTheme.accentCyan,
          unselectedLabelColor: const Color(0xFF64748B),
          tabs: [
            const Tab(text: 'Overview'),
            Tab(text: 'Claims (${_pendingClaims.length})'),
            Tab(text: 'Posts (${_pendingPosts.length})'),
            Tab(
              text:
                  'Reports (${_reports.where((r) => r['status'] != 'resolved').length})',
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _errorMessage != null
                ? EmptyState(
                    title: 'Admin Console Error',
                    description: _errorMessage!,
                    buttonText: 'Retry',
                    onButtonPressed: _loadAll,
                  )
                : TabBarView(
                    controller: _tabController,
                    children: [
                      _buildOverviewTab(),
                      _buildClaimsTab(),
                      _buildPostsTab(),
                      _buildReportsTab(),
                    ],
                  ),
      ),
    );
  }

  Widget _buildOverviewTab() {
    final entries = _stats.entries.toList();
    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'PLATFORM METRICS',
            style: GoogleFonts.outfit(
              color: AppTheme.textSubtle,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 12),
          if (entries.isEmpty)
            const EmptyState(
              title: 'No Stats Available',
              description: 'No statistics were returned by admin_stats().',
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: entries.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: 1.5,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
              ),
              itemBuilder: (ctx, idx) {
                final e = entries[idx];
                final label = e.key
                    .replaceAll('_', ' ')
                    .split(' ')
                    .map((w) => w.isEmpty
                        ? ''
                        : '${w[0].toUpperCase()}${w.substring(1)}')
                    .join(' ');
                return Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppTheme.borderSubtle),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          color: AppTheme.textMuted,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '${e.value}',
                        style: GoogleFonts.outfit(
                          color: const Color(0xFF0284C7),
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildClaimsTab() {
    if (_pendingClaims.isEmpty) {
      return const EmptyState(
        title: 'No Pending Claims',
        description: 'All submitted item claims have been reviewed.',
      );
    }
    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _pendingClaims.length,
        itemBuilder: (ctx, idx) {
          final claim = _pendingClaims[idx];
          return Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppTheme.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      claim.itemTitle ?? 'Item #${claim.refNo ?? ''}',
                      style: GoogleFonts.outfit(
                        color: AppTheme.textMain,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        claim.status.toUpperCase(),
                        style: GoogleFonts.outfit(
                          color: Colors.amber.shade900,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Claimant: ${claim.claimantName ?? 'Unknown'}',
                  style: GoogleFonts.inter(
                      color: AppTheme.textMuted, fontSize: 13),
                ),
                const SizedBox(height: 4),
                Text(
                  'Proof: ${claim.description}',
                  style: GoogleFonts.inter(
                      color: AppTheme.textMain, fontSize: 13),
                ),
                if (claim.evidencePath != null &&
                    claim.evidencePath!.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () => _viewEvidence(claim.evidencePath!),
                    icon: const Icon(Icons.image_outlined, size: 16),
                    label: const Text('View Evidence Photo'),
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: _isProcessing
                          ? null
                          : () => _reviewClaim(claim.id, false),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.redAccent,
                      ),
                      child: const Text('Reject'),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton(
                      onPressed: _isProcessing
                          ? null
                          : () => _reviewClaim(claim.id, true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.statusFound,
                      ),
                      child: const Text('Approve'),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildPostsTab() {
    if (_pendingPosts.isEmpty) {
      return const EmptyState(
        title: 'No Pending Posts',
        description: 'All submitted student items have been reviewed.',
      );
    }
    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _pendingPosts.length,
        itemBuilder: (ctx, idx) {
          final item = _pendingPosts[idx];
          return Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppTheme.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      item.type.toUpperCase(),
                      style: GoogleFonts.outfit(
                        color: item.type == 'lost' ? AppTheme.statusLost : AppTheme.statusFound,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      'Ref #${item.refNo}',
                      style: GoogleFonts.inter(color: AppTheme.textSubtle, fontSize: 11),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  item.title,
                  style: GoogleFonts.outfit(color: AppTheme.textMain, fontSize: 16, fontWeight: FontWeight.bold),
                ),
                if (item.description != null && item.description!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    item.description!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(color: AppTheme.textMuted, fontSize: 12),
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: _isProcessing
                          ? null
                          : () async {
                              setState(() => _isProcessing = true);
                              try {
                                await _adminService.removeListing(item.id, '');
                                await _loadAll();
                              } catch (_) {}
                              if (mounted) setState(() => _isProcessing = false);
                            },
                      style: OutlinedButton.styleFrom(foregroundColor: Colors.redAccent),
                      child: const Text('Reject / Remove'),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton(
                      onPressed: _isProcessing
                          ? null
                          : () async {
                              setState(() => _isProcessing = true);
                              try {
                                await _adminService.approvePost(item.id);
                                await _loadAll();
                              } catch (_) {}
                              if (mounted) setState(() => _isProcessing = false);
                            },
                      style: ElevatedButton.styleFrom(backgroundColor: AppTheme.statusFound),
                      child: const Text('Approve'),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildReportsTab() {
    final activeReports = _reports.where((r) => r['status'] != 'resolved').toList();
    if (activeReports.isEmpty) {
      return const EmptyState(
        title: 'No Open Reports',
        description: 'All listing reports have been resolved.',
      );
    }
    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: activeReports.length,
        itemBuilder: (ctx, idx) {
          final r = activeReports[idx];
          final item = r['items'] as Map<String, dynamic>?;
          final itemTitle = item?['title'] ?? 'Listing #${item?['ref_no'] ?? ''}';
          final reason = r['reason'] ?? 'No reason provided';
          final reportId = r['id'] as String;
          final itemId = r['item_id'] as String;

          return Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppTheme.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      itemTitle,
                      style: GoogleFonts.outfit(
                        color: AppTheme.textMain,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEE2E2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'FLAGGED',
                        style: GoogleFonts.outfit(
                          color: Colors.red.shade800,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Reason: $reason',
                  style: GoogleFonts.inter(
                      color: AppTheme.textMuted, fontSize: 13),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: _isProcessing
                          ? null
                          : () => _resolveReport(reportId),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.accentCyan,
                      ),
                      child: const Text('Dismiss'),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton(
                      onPressed: _isProcessing
                          ? null
                          : () => _removeListing(itemId, reportId),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.redAccent,
                      ),
                      child: const Text('Remove Listing'),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

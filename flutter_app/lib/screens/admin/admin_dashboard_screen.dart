import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../config/app_routes.dart';
import '../../config/app_theme.dart';
import '../../models/claim.dart';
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
  bool _isLoading = true;
  String? _errorMessage;
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);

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
      ]);
      if (!mounted) return;
      setState(() {
        _stats = res[0] as Map<String, dynamic>;
        _pendingClaims = res[1] as List<Claim>;
        _reports = res[2] as List<Map<String, dynamic>>;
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
              fit: BoxFit.contain,
              placeholder: (_, __) => const SizedBox(
                height: 180,
                child: Center(child: CircularProgressIndicator()),
              ),
              errorWidget: (_, __, ___) => const SizedBox(
                height: 120,
                child: Center(child: Text('Could not load evidence image.')),
              ),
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
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not load evidence URL.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Future<void> _reviewClaim(Claim claim, bool approve) async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);
    try {
      await _adminService.reviewClaim(claim.id, approve);
      if (!mounted) return;
      setState(() {
        _pendingClaims.removeWhere((c) => c.id == claim.id);
        _isProcessing = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor:
              approve ? const Color(0xFF10B981) : const Color(0xFFEF4444),
          content: Text(
            approve
                ? 'Claim approved! Item marked resolved.'
                : 'Claim rejected.',
          ),
        ),
      );
      _loadAll();
    } catch (e) {
      debugPrint('AdminDashboardScreen._reviewClaim error: $e');
      if (!mounted) return;
      setState(() => _isProcessing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Color(0xFFEF4444),
          content: Text('Could not process claim review.'),
        ),
      );
    }
  }

  Future<void> _resolveReport(String reportId) async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);
    try {
      await _adminService.resolveReport(reportId);
      if (!mounted) return;
      setState(() => _isProcessing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Report marked as resolved.')),
      );
      _loadAll();
    } catch (e) {
      debugPrint('AdminDashboardScreen._resolveReport error: $e');
      if (!mounted) return;
      setState(() => _isProcessing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Color(0xFFEF4444),
          content: Text('Could not resolve report.'),
        ),
      );
    }
  }

  Future<void> _removeListing(String itemId, String reportId) async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);
    try {
      await _adminService.removeListing(itemId, reportId);
      if (!mounted) return;
      setState(() => _isProcessing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Color(0xFFEF4444),
          content: Text('Listing removed and report resolved.'),
        ),
      );
      _loadAll();
    } catch (e) {
      debugPrint('AdminDashboardScreen._removeListing error: $e');
      if (!mounted) return;
      setState(() => _isProcessing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Color(0xFFEF4444),
          content: Text('Could not remove listing.'),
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
        foregroundColor: AppTheme.textMain,
        elevation: 0.5,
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
            tooltip: 'Student Feed',
            icon: const Icon(Icons.home_outlined),
            onPressed: () =>
                Navigator.pushReplacementNamed(context, AppRoutes.home),
          ),
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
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
      return RefreshIndicator(
        onRefresh: _loadAll,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 60),
            EmptyState(
              icon: Icons.fact_check_outlined,
              title: 'No Pending Claims',
              description: 'All ownership claims have been reviewed.',
            ),
          ],
        ),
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
                    Expanded(
                      child: Text(
                        claim.itemTitle ?? 'Item #${claim.refNo ?? ''}',
                        style: GoogleFonts.outfit(
                          color: AppTheme.textMain,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      DateFormat('MMM d, h:mm a').format(claim.createdAt),
                      style: GoogleFonts.inter(
                        color: AppTheme.textSubtle,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Claimant: ${claim.claimantName ?? 'Student'}',
                  style: GoogleFonts.inter(
                    color: AppTheme.textMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  claim.description,
                  style: GoogleFonts.inter(
                    color: const Color(0xFF334155),
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
                if (claim.evidencePath != null &&
                    claim.evidencePath!.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () => _viewEvidence(claim.evidencePath!),
                    icon: const Icon(Icons.image_outlined, size: 18),
                    label: const Text('View Evidence Photo'),
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _isProcessing
                            ? null
                            : () => _reviewClaim(claim, false),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.redAccent,
                          side: const BorderSide(color: Colors.redAccent),
                        ),
                        child: const Text('Reject'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _isProcessing
                            ? null
                            : () => _reviewClaim(claim, true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF10B981),
                          foregroundColor: Colors.white,
                        ),
                        child: const Text('Approve'),
                      ),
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
    if (_reports.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadAll,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 60),
            EmptyState(
              icon: Icons.flag_outlined,
              title: 'No Flagged Reports',
              description: 'No listings have been reported.',
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _reports.length,
        itemBuilder: (ctx, idx) {
          final report = _reports[idx];
          final reportId = report['id'].toString();
          final reason = (report['reason'] as String?) ?? 'No reason provided';
          final status = (report['status'] as String?) ?? 'open';
          final item = report['items'] as Map<String, dynamic>?;
          final itemId = (item?['id'] ?? report['item_id']).toString();
          final itemTitle = (item?['title'] as String?) ?? 'Listing';
          final itemStatus = (item?['status'] as String?) ?? '';
          final reporter =
              (report['profiles']?['full_name'] as String?) ?? 'User';
          final isResolved = status == 'resolved';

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
                    Expanded(
                      child: Text(
                        itemTitle,
                        style: GoogleFonts.outfit(
                          color: AppTheme.textMain,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: isResolved
                            ? const Color(0xFFDCFCE7)
                            : const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        status.toUpperCase(),
                        style: GoogleFonts.outfit(
                          color: isResolved
                              ? const Color(0xFF047857)
                              : const Color(0xFFB45309),
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Reported by: $reporter • Item status: $itemStatus',
                  style: GoogleFonts.inter(
                    color: AppTheme.textMuted,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Reason: $reason',
                  style: GoogleFonts.inter(
                    color: const Color(0xFF334155),
                    fontSize: 13,
                  ),
                ),
                if (!isResolved) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _isProcessing
                              ? null
                              : () => _resolveReport(reportId),
                          child: const Text('Resolve'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: _isProcessing
                              ? null
                              : () => _removeListing(itemId, reportId),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.redAccent,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Remove Listing'),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

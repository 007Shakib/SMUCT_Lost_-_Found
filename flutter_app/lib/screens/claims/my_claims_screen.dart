import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../config/app_routes.dart';
import '../../config/app_theme.dart';
import '../../models/claim.dart';
import '../../services/claim_service.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/status_badge.dart';

/// My Submitted Claims Screen backed by Supabase ClaimService
class MyClaimsScreen extends StatefulWidget {
  const MyClaimsScreen({super.key});

  @override
  State<MyClaimsScreen> createState() => _MyClaimsScreenState();
}

class _MyClaimsScreenState extends State<MyClaimsScreen> {
  final ClaimService _claimService = ClaimService();
  List<Claim> _claims = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadClaims();
  }

  Future<void> _loadClaims() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final claims = await _claimService.myClaims();
      if (!mounted) return;
      setState(() {
        _claims = claims;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('MyClaimsScreen._loadClaims error: $e');
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Could not load your claims. Please try again.';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.lightBackground,
      appBar: AppBar(
        title: const Text('My Claims'),
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.textMain,
        elevation: 0.5,
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _errorMessage != null
                ? EmptyState(
                    title: 'Could Not Load Claims',
                    description: _errorMessage!,
                    buttonText: 'Retry',
                    onButtonPressed: _loadClaims,
                  )
                : _claims.isEmpty
                    ? RefreshIndicator(
                        onRefresh: _loadClaims,
                        child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            const SizedBox(height: 60),
                            EmptyState(
                              icon: Icons.fact_check_outlined,
                              title: "You haven't submitted any claims",
                              description:
                                  'When you claim an item on campus, your claim status will appear here.',
                              buttonText: 'Browse Items',
                              onButtonPressed: () =>
                                  Navigator.pushReplacementNamed(
                                      context, AppRoutes.home),
                            ),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _loadClaims,
                        child: ListView.builder(
                          padding: const EdgeInsets.all(20),
                          itemCount: _claims.length,
                          itemBuilder: (ctx, idx) {
                            final claim = _claims[idx];
                            final formattedDate =
                                DateFormat('MMM d, yyyy • h:mm a')
                                    .format(claim.createdAt);

                            return GestureDetector(
                              onTap: () => Navigator.pushNamed(
                                context,
                                AppRoutes.itemDetail,
                                arguments: claim.itemId,
                              ),
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 14),
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  border:
                                      Border.all(color: AppTheme.borderSubtle),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        StatusBadge(status: claim.status),
                                        Text(
                                          formattedDate,
                                          style: const TextStyle(
                                            color: Color(0xFF64748B),
                                            fontSize: 11,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      claim.itemTitle ?? 'Item #${claim.refNo ?? ''}',
                                      style: const TextStyle(
                                        color: AppTheme.textMain,
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF8FAFC),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                            color: const Color(0xFFE2E8F0)),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const Text(
                                            'Ownership Description:',
                                            style: TextStyle(
                                              color: AppTheme.accentCyan,
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            claim.description,
                                            style: const TextStyle(
                                              color: Color(0xFF334155),
                                              fontSize: 12,
                                              height: 1.4,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
      ),
    );
  }
}

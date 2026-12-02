import '../models/claim.dart';
import 'supabase_client.dart';

/// Admin Service backed by Supabase RPCs, storage signed URLs, and tables.
class AdminService {
  static final AdminService instance = AdminService._internal();
  factory AdminService() => instance;
  AdminService._internal();

  Future<void> seedInitialDataIfEmpty() async {}

  Future<Map<String, dynamic>> stats() async {
    final res = await supabase.rpc('admin_stats');
    if (res is Map<String, dynamic>) return res;
    if (res is List && res.isNotEmpty && res.first is Map<String, dynamic>) {
      return res.first as Map<String, dynamic>;
    }
    return {};
  }

  Future<List<Claim>> pendingClaims() async {
    final data = await supabase
        .from('claims')
        .select('*, items(title, ref_no), profiles!claims_claimant_id_fkey(full_name)')
        .eq('status', 'pending')
        .order('created_at', ascending: false);
    return data.map<Claim>((e) => Claim.fromJson(e)).toList();
  }

  Future<String> getEvidenceSignedUrl(String path) async {
    return await supabase.storage
        .from('claim-evidence')
        .createSignedUrl(path, 300);
  }

  Future<void> reviewClaim(String claimId, bool approve) async {
    await supabase.rpc('review_claim', params: {
      'p_claim_id': claimId,
      'p_approve': approve,
    });
  }

  Future<List<Map<String, dynamic>>> flaggedReports() async {
    final data = await supabase
        .from('reports')
        .select('*, items(id, title, ref_no, status, type), profiles!reports_user_id_fkey(full_name)')
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(data);
  }

  Future<void> resolveReport(String reportId) async {
    await supabase
        .from('reports')
        .update({'status': 'resolved'})
        .eq('id', reportId);
  }

  Future<void> removeListing(String itemId, String reportId) async {
    await supabase
        .from('items')
        .update({'status': 'removed'})
        .eq('id', itemId);
    await resolveReport(reportId);
  }
}

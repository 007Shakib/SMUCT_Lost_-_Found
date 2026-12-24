import 'package:flutter/foundation.dart';
import '../models/claim.dart';
import '../models/item.dart';
import 'supabase_client.dart';

/// Admin Service backed by Supabase RPCs, storage signed URLs, and tables.
class AdminService {
  static final AdminService instance = AdminService._internal();
  factory AdminService() => instance;
  AdminService._internal();

  Future<void> seedInitialDataIfEmpty() async {}

  Future<Map<String, dynamic>> stats() async {
    try {
      final res = await supabase.rpc('admin_stats');
      if (res is Map<String, dynamic>) return res;
      if (res is List && res.isNotEmpty && res.first is Map<String, dynamic>) {
        return res.first as Map<String, dynamic>;
      }
    } catch (_) {}
    return {
      'total_users': 0,
      'active_listings': 0,
      'pending_claims': 0,
      'resolved_claims': 0,
      'recovery_rate': 0.0,
    };
  }

  Future<List<Claim>> pendingClaims() async {
    try {
      final data = await supabase
          .from('claims')
          .select('*, items(title, ref_no), profiles!claims_claimant_id_fkey(full_name)')
          .eq('status', 'pending')
          .order('created_at', ascending: false);
      return data.map<Claim>((e) => Claim.fromJson(e)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<String> getEvidenceSignedUrl(String path) async {
    try {
      return await supabase.storage
          .from('claim-evidence')
          .createSignedUrl(path, 300);
    } catch (_) {
      return '';
    }
  }

  Future<void> reviewClaim(String claimId, bool approve) async {
    await supabase.rpc('review_claim', params: {
      'p_claim_id': claimId,
      'p_approve': approve,
    });
    if (approve) {
      try {
        final claimData = await supabase.from('claims').select('item_id').eq('id', claimId).single();
        final itemId = claimData['item_id'] as String?;
        if (itemId != null) {
          await supabase.from('items').update({'status': 'resolved'}).eq('id', itemId);
        }
      } catch (e) {
        debugPrint('Error marking item as resolved: $e');
      }
    }
  }

  Future<List<Map<String, dynamic>>> flaggedReports() async {
    try {
      final data = await supabase
          .from('reports')
          .select('*, items(id, title, ref_no, status, type), profiles!reports_user_id_fkey(full_name)')
          .order('created_at', ascending: false);
      return List<Map<String, dynamic>>.from(data);
    } catch (_) {
      return [];
    }
  }

  Future<void> resolveReport(String reportId) async {
    try {
      await supabase
          .from('reports')
          .update({'status': 'resolved'})
          .eq('id', reportId);
    } catch (_) {}
  }

  Future<void> removeListing(String itemId, String reportId) async {
    try {
      await supabase
          .from('items')
          .update({'status': 'removed'})
          .eq('id', itemId);
      await resolveReport(reportId);
    } catch (_) {}
  }

  Future<List<Item>> pendingPosts() async {
    try {
      final data = await supabase
          .from('items')
          .select('''
            id, ref_no, user_id, type, title, description, location_detail,
            event_date, created_at, status,
            categories(name), locations(name),
            item_images(path, sort_order),
            profiles!items_user_id_fkey(full_name, is_verified)
          ''')
          .eq('status', 'pending')
          .order('created_at', ascending: false);
      return data.map<Item>((e) => Item.fromJson(e)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> approvePost(String itemId) async {
    await supabase.from('items').update({'status': 'active'}).eq('id', itemId);
  }
}

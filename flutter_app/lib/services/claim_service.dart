import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../models/claim.dart';
import 'supabase_client.dart';

class ClaimService {
  static String friendlyError(Object e) {
    debugPrint('ClaimService error [${e.runtimeType}]: $e');
    if (kDebugMode) {
      return 'Error: $e';
    }
    if (e is PostgrestException) {
      final msg = e.message.toLowerCase();
      if (e.code == '23505' ||
          msg.contains('duplicate') ||
          msg.contains('unique')) {
        return 'You have already submitted a claim for this item.';
      }
      if (e.code == '42501' ||
          msg.contains('own') ||
          msg.contains('row-level security')) {
        return 'You cannot claim your own item.';
      }
    }
    return 'Could not submit your claim. Please try again.';
  }

  Future<void> submitClaim({
    required String itemId, required String description, XFile? evidence,
  }) async {
    String? path;
    if (evidence != null) {
      path = '$currentUid/${const Uuid().v4()}.jpg';
      await supabase.storage.from('claim-evidence').upload(path, File(evidence.path));
    }
    await supabase.from('claims').insert({
      'item_id': itemId,
      'claimant_id': currentUid,
      'ownership_description': description,
      'evidence_path': path,
    });
  }

  Future<List<Claim>> myClaims() async {
    final data = await supabase.from('claims')
        .select('*, items(title, ref_no)')
        .eq('claimant_id', currentUid)
        .order('created_at', ascending: false);
    return data.map<Claim>((e) => Claim.fromJson(e)).toList();
  }
}

import 'dart:convert';
import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'supabase_client.dart';

class ProfileService {
  static String pendingKey(String uid) => 'pending_profile_$uid';

  Future<void> createProfile({
    required String id,
    required String fullName,
    required String email,
    String? studentId,
    String? department,
    String? avatarUrl,
  }) async {
    await supabase.from('profiles').insert({
      'id': id,
      'full_name': fullName,
      'university_email': email,
      if (studentId != null && studentId.trim().isNotEmpty)
        'student_id': studentId.trim(),
      if (department != null && department.trim().isNotEmpty)
        'department': department.trim(),
      if (avatarUrl != null && avatarUrl.trim().isNotEmpty)
        'avatar_url': avatarUrl.trim(),
    });
  }

  Future<Map<String, dynamic>?> getMyProfile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    return await supabase
        .from('profiles')
        .select()
        .eq('id', user.uid)
        .maybeSingle();
  }

  Future<bool> isAdmin() async => (await getMyProfile())?['role'] == 'admin';

  bool _isRlsOrPermissionError(Object e) {
    if (e is PostgrestException) {
      final msg = e.message.toLowerCase();
      return e.code == '42501' ||
          msg.contains('permission') ||
          msg.contains('row-level security') ||
          msg.contains('jwt');
    }
    return false;
  }

  Future<Map<String, dynamic>> ensureProfile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw StateError('No signed-in Firebase user.');
    }

    final prefs = await SharedPreferences.getInstance();
    final key = pendingKey(user.uid);
    Map<String, dynamic>? pending;
    final rawPending = prefs.getString(key);
    if (rawPending != null && rawPending.isNotEmpty) {
      try {
        pending = jsonDecode(rawPending) as Map<String, dynamic>;
      } catch (_) {}
    }

    Future<Map<String, dynamic>> runEnsure() async {
      final existing = await getMyProfile();
      if (existing != null) {
        return existing;
      }

      final pendingName = (pending?['full_name'] as String?)?.trim();
      final fullName = (pendingName != null && pendingName.isNotEmpty)
          ? pendingName
          : ((user.displayName != null && user.displayName!.trim().isNotEmpty)
              ? user.displayName!.trim()
              : (user.email?.split('@').first ?? 'Student'));

      await createProfile(
        id: user.uid,
        fullName: fullName,
        email: user.email ?? '',
        studentId: pending?['student_id'] as String?,
        department: pending?['department'] as String?,
        avatarUrl: user.photoURL,
      );

      final created = await getMyProfile();
      if (created == null) {
        throw StateError('Profile was created but could not be read back.');
      }
      return created;
    }

    try {
      final profile = await runEnsure();
      await prefs.remove(key);
      return profile;
    } catch (e) {
      if (_isRlsOrPermissionError(e)) {
        await Future.delayed(const Duration(seconds: 1));
        await user.getIdToken(true);
        final profile = await runEnsure();
        await prefs.remove(key);
        return profile;
      }
      rethrow;
    }
  }

  Future<void> updateStudentId(String studentId) async {
    await supabase
        .from('profiles')
        .update({'student_id': studentId})
        .eq('id', currentUid);
  }

  Future<void> updateProfile({
    required String fullName,
    String? studentId,
    String? department,
    XFile? avatarFile,
  }) async {
    String? avatarUrl;
    if (avatarFile != null) {
      final path = '$currentUid/${const Uuid().v4()}.jpg';
      await supabase.storage
          .from('item-images')
          .upload(path, File(avatarFile.path));
      avatarUrl = supabase.storage.from('item-images').getPublicUrl(path);
    }

    final updates = <String, dynamic>{
      'full_name': fullName.trim(),
      'student_id': studentId?.trim().isEmpty == true ? null : studentId?.trim(),
      'department': department?.trim().isEmpty == true ? null : department?.trim(),
      if (avatarUrl != null) 'avatar_url': avatarUrl,
    };

    await supabase.from('profiles').update(updates).eq('id', currentUid);
    await FirebaseAuth.instance.currentUser?.updateDisplayName(fullName.trim());
  }
}

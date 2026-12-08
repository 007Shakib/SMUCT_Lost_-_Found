import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'supabase_client.dart';

class ProfileService {
  static String pendingKey(String uid) => 'pending_profile_$uid';

  Future<void> createProfile({required String fullName, required String email, String? studentId, String? department}) async {
    final user = FirebaseAuth.instance.currentUser;
    await supabase.from('profiles').insert({
      if (user != null) 'id': user.uid,
      'full_name': fullName,
      'university_email': email,
      'student_id': studentId,
      'department': department,
    });
  }

  Future<Map<String, dynamic>?> getMyProfile() async {
    return await supabase.from('profiles').select().eq('id', currentUid).maybeSingle();
  }

  Future<bool> isAdmin() async {
    final p = await getMyProfile();
    return (p?['role'] as String?)?.toLowerCase() == 'admin';
  }

  Future<Map<String, dynamic>> ensureProfile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception('No authenticated user');
    
    await user.getIdToken(true);

    var existing = await getMyProfile();
    if (existing == null) {
      await createProfile(
        fullName: user.displayName ?? user.email?.split('@').first ?? 'User',
        email: user.email ?? '',
      );
      existing = await getMyProfile();
    }
    return existing ?? {};
  }

  Future<void> updateProfile({required String fullName, String? studentId, String? department, XFile? avatarFile}) async {
    final updateData = <String, dynamic>{
      'full_name': fullName,
      if (studentId != null) 'student_id': studentId,
      if (department != null) 'department': department,
    };
    if (avatarFile != null) {
      final path = '$currentUid/avatar.jpg';
      try {
        await supabase.storage.from('item-images').remove([path]);
      } catch (_) {}
      await supabase.storage.from('item-images').upload(path, File(avatarFile.path));
      updateData['avatar_url'] = supabase.storage.from('item-images').getPublicUrl(path);
    }
    await supabase.from('profiles').update(updateData).eq('id', currentUid);
  }

  Future<void> updateStudentId(String studentId) async {
    await supabase
        .from('profiles')
        .update({'student_id': studentId})
        .eq('id', currentUid);
  }
}

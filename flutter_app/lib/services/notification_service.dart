import 'supabase_client.dart';

/// Supabase Realtime Notification Service
class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  Stream<List<Map<String, dynamic>>> watch() {
    return supabase
        .from('notifications')
        .stream(primaryKey: ['id'])
        .eq('user_id', currentUid)
        .order('created_at', ascending: false);
  }

  Stream<int> unreadCountStream() {
    return watch().map(
      (rows) => rows.where((r) => r['is_read'] != true).length,
    );
  }

  Future<void> markAsRead(String id) async {
    await supabase
        .from('notifications')
        .update({'is_read': true})
        .eq('id', id);
  }

  Future<void> markAllAsRead() async {
    await supabase
        .from('notifications')
        .update({'is_read': true})
        .eq('user_id', currentUid)
        .eq('is_read', false);
  }
}

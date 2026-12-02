import '../models/item.dart';
import 'supabase_client.dart';

class SavedService {
  Future<Set<String>> savedIds() async {
    final d = await supabase.from('saved_items').select('item_id');
    return d.map<String>((e) => e['item_id'] as String).toSet();
  }

  Future<void> save(String itemId) async {
    await supabase.from('saved_items').insert({'item_id': itemId});
  }

  Future<void> unsave(String itemId) async {
    await supabase.from('saved_items').delete().eq('item_id', itemId);
  }

  Future<List<Item>> savedItems() async {
    final d = await supabase.from('saved_items').select('''
      items(id, ref_no, user_id, type, title, description, location_detail,
            event_date, created_at, status, categories(name), locations(name),
            item_images(path, sort_order), profiles!items_user_id_fkey(full_name, is_verified))
    ''').order('created_at', ascending: false);
    return d
        .where((e) => e['items'] != null)
        .map<Item>((e) => Item.fromJson(e['items']))
        .toList();
  }
}

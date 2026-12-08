import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';
import '../models/item.dart';
import 'supabase_client.dart';

class ItemService {
  static const _select = '''
    id, ref_no, user_id, type, title, description, location_detail,
    event_date, created_at, status,
    categories(name), locations(name),
    item_images(path, sort_order),
    profiles!items_user_id_fkey(full_name, is_verified)
  ''';

  Future<List<Map<String, dynamic>>> fetchCategories() async =>
      await supabase.from('categories').select().order('name');

  Future<List<Map<String, dynamic>>> fetchLocations() async =>
      await supabase.from('locations').select().order('name');

  Future<int> countItems({String? type}) async {
    try {
      var q = supabase.from('items').select('id').eq('status', 'active');
      if (type != null) q = q.eq('type', type);
      final res = await q;
      return res.length;
    } catch (e) {
      debugPrint('ItemService.countItems error: $e');
      return 0;
    }
  }

  Future<List<Item>> fetchFeed({
    String? type, int? categoryId, int? locationId,
    DateTime? since, String? search,
  }) async {
    var q = supabase.from('items').select(_select).eq('status', 'active');
    if (type != null) q = q.eq('type', type);
    if (categoryId != null) q = q.eq('category_id', categoryId);
    if (locationId != null) q = q.eq('location_id', locationId);
    if (since != null) q = q.gte('event_date', since.toUtc().toIso8601String());
    if (search != null && search.trim().isNotEmpty) {
      final s = search.trim().replaceAll(',', ' ');
      q = q.or('title.ilike.%$s%,description.ilike.%$s%');
    }
    final data = await q.order('created_at', ascending: false).limit(50);
    return data.map<Item>((e) => Item.fromJson(e)).toList();
  }

  Future<Item> getItem(String id) async {
    final data = await supabase.from('items').select(_select).eq('id', id).single();
    return Item.fromJson(data);
  }

  Future<List<Item>> myPosts() async {
    final data = await supabase.from('items').select(_select)
        .eq('user_id', currentUid).order('created_at', ascending: false);
    return data.map<Item>((e) => Item.fromJson(e)).toList();
  }

  Future<String?> getHiddenDetails(String itemId) async {
    final r = await supabase.from('item_private')
        .select('hidden_details').eq('item_id', itemId).maybeSingle();
    return r?['hidden_details'] as String?;
  }

  Future<String> reportItem({
    required String type, required String title, String? description,
    required int categoryId, required int locationId, String? locationDetail,
    required DateTime eventDate, String? hiddenDetails,
    List<XFile> photos = const [],
  }) async {
    final item = await supabase.from('items').insert({
      'user_id': currentUid,
      'type': type,
      'title': title,
      'description': description,
      'category_id': categoryId,
      'location_id': locationId,
      'location_detail': locationDetail,
      'event_date': eventDate.toUtc().toIso8601String(),
      'status': 'pending',
    }).select().single();

    final itemId = item['id'] as String;

    for (var i = 0; i < photos.length; i++) {
      final path = '$currentUid/${const Uuid().v4()}.jpg';
      await supabase.storage.from('item-images').upload(path, File(photos[i].path));
      await supabase.from('item_images')
          .insert({'item_id': itemId, 'path': path, 'sort_order': i});
    }
    if (hiddenDetails != null && hiddenDetails.trim().isNotEmpty) {
      await supabase.from('item_private')
          .insert({'item_id': itemId, 'hidden_details': hiddenDetails});
    }
    return itemId;
  }

  Future<void> deleteItem(Item item) async {
    if (item.imagePaths.isNotEmpty) {
      await supabase.storage.from('item-images').remove(item.imagePaths);
    }
    await supabase.from('items').delete().eq('id', item.id);
  }

  Future<void> reportListing(String itemId, String reason) async {
    await supabase.from('reports').insert({'item_id': itemId, 'reason': reason});
  }
}

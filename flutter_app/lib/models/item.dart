import '../services/supabase_client.dart';

class Item {
  final String id, userId, type, title, status;
  final int refNo;
  final String? description, categoryName, locationName, locationDetail, posterName;
  final bool posterVerified;
  final DateTime eventDate, createdAt;
  final List<String> imagePaths;

  Item({required this.id, required this.userId, required this.type,
    required this.title, required this.status, required this.refNo,
    this.description, this.categoryName, this.locationName,
    this.locationDetail, this.posterName, this.posterVerified = false,
    required this.eventDate, required this.createdAt, required this.imagePaths});

  factory Item.fromJson(Map<String, dynamic> j) {
    final imgs = ((j['item_images'] ?? []) as List).cast<Map<String, dynamic>>()
      ..sort((a, b) => (a['sort_order'] as int).compareTo(b['sort_order'] as int));
    return Item(
      id: j['id'], userId: j['user_id'], type: j['type'],
      title: j['title'], status: j['status'], refNo: j['ref_no'],
      description: j['description'],
      categoryName: j['categories']?['name'],
      locationName: j['locations']?['name'],
      locationDetail: j['location_detail'],
      posterName: j['profiles']?['full_name'],
      posterVerified: j['profiles']?['is_verified'] ?? false,
      eventDate: DateTime.parse(j['event_date']).toLocal(),
      createdAt: DateTime.parse(j['created_at']).toLocal(),
      imagePaths: imgs.map((e) => e['path'] as String).toList(),
    );
  }

  List<String> get imageUrls => imagePaths
      .map((p) => supabase.storage.from('item-images').getPublicUrl(p))
      .toList();
  String? get firstImageUrl => imageUrls.isEmpty ? null : imageUrls.first;
}

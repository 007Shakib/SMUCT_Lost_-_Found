class Claim {
  final String id, itemId, status, description;
  final String? evidencePath, itemTitle, claimantName;
  final int? refNo;
  final DateTime createdAt;

  Claim({required this.id, required this.itemId, required this.status,
    required this.description, this.evidencePath, this.itemTitle,
    this.claimantName, this.refNo, required this.createdAt});

  factory Claim.fromJson(Map<String, dynamic> j) => Claim(
        id: j['id'], itemId: j['item_id'], status: j['status'],
        description: j['ownership_description'],
        evidencePath: j['evidence_path'],
        itemTitle: j['items']?['title'],
        refNo: j['items']?['ref_no'],
        claimantName: j['profiles']?['full_name'],
        createdAt: DateTime.parse(j['created_at']).toLocal(),
      );
}

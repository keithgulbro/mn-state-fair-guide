/// The annual "new foods" list — the most-read item on the fair's website
/// each summer. Each entry references a vendor by `vendorId`.
class NewFood {
  const NewFood({
    required this.id,
    required this.name,
    required this.vendorId,
    required this.description,
    this.priceCents,
    this.imageUrl,
    this.tags = const [],
    this.year = 2026,
  });

  final String id;
  final String name;
  final String vendorId;
  final String description;
  final int? priceCents;
  final String? imageUrl;
  final List<String> tags;
  final int year;

  String get formattedPrice {
    final p = priceCents;
    if (p == null) return '';
    final dollars = p ~/ 100;
    final cents = p % 100;
    if (cents == 0) return '\$$dollars';
    return '\$$dollars.${cents.toString().padLeft(2, '0')}';
  }

  factory NewFood.fromJson(Map<String, dynamic> j) {
    int? cents;
    final rawPrice = j['price'];
    if (rawPrice is num) {
      cents = (rawPrice * 100).round();
    } else if (rawPrice is String) {
      final cleaned = rawPrice.replaceAll(RegExp(r'[^0-9.]'), '');
      final n = double.tryParse(cleaned);
      if (n != null) cents = (n * 100).round();
    }
    return NewFood(
      id: j['id'] as String,
      name: j['name'] as String,
      vendorId: j['vendor_id'] as String,
      description: (j['description'] as String?) ?? '',
      priceCents: cents,
      imageUrl: j['image_url'] as String?,
      tags: (j['tags'] as List?)?.cast<String>() ?? const [],
      year: (j['year'] as int?) ?? 2026,
    );
  }
}

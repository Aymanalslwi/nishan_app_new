class Category {
  final int id;
  final String name;
  final String? nameAr;
  final String? nameEn;
  final String image;
  final bool isActive;
  final int sortOrder;
  final bool hasDiscount;

  Category({
    required this.id,
    required this.name,
    this.nameAr,
    this.nameEn,
    required this.image,
    this.isActive = true,
    this.sortOrder = 0,
    this.hasDiscount = false,
  });

  factory Category.fromJson(Map<String, dynamic> json) {
    return Category(
      id: json['id'] is int
          ? json['id']
          : int.tryParse(json['id']?.toString() ?? '') ?? 0,
      name: json['name'] ?? '',
      nameAr: json['name_ar'],
      nameEn: json['name_en'],
      image: json['image_url'] ?? json['image'] ?? '',
      isActive: json['is_active'] ?? true,
      sortOrder: json['sort_order'] is int
          ? json['sort_order']
          : (int.tryParse(json['sort_order']?.toString() ?? '') ?? 0),
      hasDiscount: json['has_discount'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'name_ar': nameAr,
        'name_en': nameEn,
        'image': image,
        'is_active': isActive,
        'sort_order': sortOrder,
        'has_discount': hasDiscount,
      };
}

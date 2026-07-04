class PackageModel {
  final int? id;
  final String name;
  final String? nameAr;
  final String? nameEn;
  final int amount;
  final int price;
  final String? image;
  final String? note;
  final String? noteAr;
  final String? noteEn;
  final int discountPercent;
  final bool isOnSale;
  final int? discountPrice;
  final String? promotionEndDate;

  PackageModel(
      {this.id,
      required this.name,
      this.nameAr,
      this.nameEn,
      required this.amount,
      required this.price,
      this.image,
      this.note,
      this.noteAr,
      this.noteEn,
      this.discountPercent = 0,
      this.isOnSale = false,
      this.discountPrice,
      this.promotionEndDate});

  Map<String, dynamic> toJson() => {
        if (id != null) 'id': id,
        'name': name,
        'name_ar': nameAr,
        'name_en': nameEn,
        'amount': amount,
        'price': price,
        'image': image,
        'note': note,
        'note_ar': noteAr,
        'note_en': noteEn,
        'discount_percent': discountPercent,
        'is_on_sale': isOnSale,
        'discount_price': discountPrice,
        'promotion_end_date': promotionEndDate,
      };

  factory PackageModel.fromJson(Map<String, dynamic> json) {
    return PackageModel(
      id: json['id'] is int
          ? json['id']
          : (json['id'] != null ? int.tryParse(json['id'].toString()) : null),
      name: json['name'] ?? '',
      nameAr: json['name_ar'],
      nameEn: json['name_en'],
      amount: json['amount'] ?? 0,
      price: (json['price'] is num)
          ? (json['price'] as num).toInt()
          : (int.tryParse(json['price']?.toString() ?? '') ?? 0),
      image: json['image_url'] ?? json['image'] ?? null,
      note: json['note'] ?? null,
      noteAr: json['note_ar'],
      noteEn: json['note_en'],
      discountPercent: json['discount_percent'] is int
          ? json['discount_percent']
          : (int.tryParse(json['discount_percent']?.toString() ?? '') ?? 0),
      isOnSale: json['is_on_sale'] == true,
      discountPrice: json['discount_price'] is int
          ? json['discount_price']
          : (json['discount_price'] != null ? int.tryParse(json['discount_price'].toString()) : null),
      promotionEndDate: json['promotion_end_date']?.toString(),
    );
  }
}

class Game {
  final String id;
  final String name;
  final String? nameAr;
  final String? nameEn;
  final String iconPath;
  final int? categoryId;
  final String? categoryName;
  String currencyIconPath;
  final String? inputType;
  final DateTime? createdAt;
  final bool hasDiscount;
  List<PackageModel> packages;

  Game({
    required this.id,
    required this.name,
    this.nameAr,
    this.nameEn,
    required this.iconPath,
    this.categoryId,
    this.categoryName,
    this.inputType,
    this.createdAt,
    this.currencyIconPath = '',
    this.hasDiscount = false,
    List<PackageModel>? packages,
  }) : packages = packages ?? [];

  factory Game.fromJson(Map<String, dynamic> json) {
    final pkgs = <PackageModel>[];
    if (json['packages'] is List) {
      for (final p in json['packages']) {
        if (p is Map<String, dynamic>) {
          pkgs.add(PackageModel.fromJson(p));
        }
      }
    }

    return Game(
      id: json['id'],
      name: json['name'],
      nameAr: json['name_ar'],
      nameEn: json['name_en'],
      iconPath: json['icon_url'] ?? json['icon_path'] ?? '',
      categoryId: json['category_id'] is int
          ? json['category_id']
          : (json['category_id'] != null
              ? int.tryParse(json['category_id'].toString())
              : null),
      categoryName: json['category_name'] ?? '',
      inputType: json['input_type']?.toString(),
      currencyIconPath:
          json['currency_icon_path'] ?? json['currency_icon_url'] ?? '',
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : null,
      hasDiscount: json['has_discount'] == true,
      packages: pkgs,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'name_ar': nameAr,
      'name_en': nameEn,
      'icon_path': iconPath,
      'category_id': categoryId,
      'category_name': categoryName,
      'input_type': inputType,
      'currency_icon_path': currencyIconPath,
      'created_at': createdAt?.toIso8601String(),
      'has_discount': hasDiscount,
      'packages': packages.map((p) => p.toJson()).toList(),
    };
  }
}

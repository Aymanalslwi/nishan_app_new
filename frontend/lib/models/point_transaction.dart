class PointTransaction {
  final int id;
  final int amount;
  final String source;
  final String description;
  final DateTime createdAt;

  PointTransaction({
    required this.id,
    required this.amount,
    required this.source,
    required this.description,
    required this.createdAt,
  });

  factory PointTransaction.fromJson(Map<String, dynamic> json) {
    return PointTransaction(
      id: json['id'] as int? ?? 0,
      amount: json['amount'] as int? ?? 0,
      source: json['source'] as String? ?? 'Other',
      description: json['description'] as String? ?? '',
      createdAt: json['created_at'] != null 
          ? DateTime.parse(json['created_at']) 
          : DateTime.now(),
    );
  }
}

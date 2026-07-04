class Transaction {
  final int id;
  final int userId;
  final String? username;
  final String gameId;
  final String? gameName;
  final String? gameIcon;
  final String playerIdentifier;
  final int amount;
  final String status;
  final String? providerResponse;
  final String? packageName;
  final String? deliveryCode;
  final DateTime createdAt;

  Transaction({
    required this.id,
    required this.userId,
    this.username,
    required this.gameId,
    this.gameName,
    this.gameIcon,
    required this.playerIdentifier,
    required this.amount,
    required this.status,
    this.providerResponse,
    this.packageName,
    this.deliveryCode,
    required this.createdAt,
  });

  factory Transaction.fromJson(Map<String, dynamic> json) {
    return Transaction(
      id: json['id'],
      userId: json['user'],
      username: json['username'],
      gameId: json['game'],
      gameName: json['game_name'],
      gameIcon: json['game_icon'],
      playerIdentifier: json['player_identifier'] ?? '',
      amount: (json['amount'] as num).toInt(),
      status: json['status'],
      providerResponse: json['provider_response'],
      packageName:
          (json['package_name'] ?? json['packageName'] ?? json['package'])
              ?.toString(),
      deliveryCode: json['delivery_code']?.toString(),
      createdAt: DateTime.parse(json['created_at']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user': userId,
      'username': username,
      'game': gameId,
      'game_name': gameName,
      'game_icon': gameIcon,
      'player_identifier': playerIdentifier,
      'amount': amount,
      'status': status,
      'provider_response': providerResponse,
      'package_name': packageName,
      'delivery_code': deliveryCode,
      'created_at': createdAt.toIso8601String(),
    };
  }

  bool get isCompleted => status == 'Completed';
  bool get isFailed => status == 'Failed';
  bool get isPending => status == 'Pending';
}

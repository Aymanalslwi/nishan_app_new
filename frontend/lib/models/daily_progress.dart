class DailyProgress {
  final String date;
  final int tier1Count;
  final int tier2Points;
  final int tier3Points;
  final int tier4Points;
  final int tier5Points;

  DailyProgress({
    required this.date,
    this.tier1Count = 0,
    this.tier2Points = 0,
    this.tier3Points = 0,
    this.tier4Points = 0,
    this.tier5Points = 0,
  });

  factory DailyProgress.fromJson(Map<String, dynamic> json) {
    return DailyProgress(
      date: json['date'] ?? '',
      tier1Count: json['tier_1_count'] ?? 0,
      tier2Points: json['tier_2_points'] ?? 0,
      tier3Points: json['tier_3_points'] ?? 0,
      tier4Points: json['tier_4_points'] ?? 0,
      tier5Points: json['tier_5_points'] ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'date': date,
      'tier_1_count': tier1Count,
      'tier_2_points': tier2Points,
      'tier_3_points': tier3Points,
      'tier_4_points': tier4Points,
      'tier_5_points': tier5Points,
    };
  }

  int get totalPointsEarned {
    // Tier 1 gives 3 points per ad (max 5 ads = 15 points)
    int cappedTier1Count = tier1Count > 5 ? 5 : tier1Count;
    int tier1Points = cappedTier1Count * 3;
    
    int cappedTier2 = tier2Points > 20 ? 20 : tier2Points;
    int cappedTier3 = tier3Points > 25 ? 25 : tier3Points;
    int cappedTier4 = tier4Points > 30 ? 30 : tier4Points;
    int cappedTier5 = tier5Points > 10 ? 10 : tier5Points;
    
    return tier1Points + cappedTier2 + cappedTier3 + cappedTier4 + cappedTier5;
  }
}

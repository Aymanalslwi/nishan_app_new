import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import '../models/game.dart';
import '../models/transaction.dart' as tmodel;
import '../models/user.dart';
import '../utils/constants.dart';

class CacheService {
  static const _keyGames = 'cached_games';
  static const _keyTransactions = 'cached_transactions';
  static const _keyBalance = 'cached_balance';
  static const _keyPoints = 'cached_points';

  // Games
  static Future<void> saveGames(List<Game> games) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(games.map((g) => g.toJson()).toList());
    await prefs.setString(_keyGames, encoded);
  }

  static Future<List<Game>> loadGames() async {
    final prefs = await SharedPreferences.getInstance();
    final s = prefs.getString(_keyGames);
    if (s == null || s.isEmpty) return [];
    try {
      final List<dynamic> data = jsonDecode(s);
      return data
          .map((e) => Game.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (e) {
      return [];
    }
  }

  // Transactions history
  static Future<void> saveTransactions(List<tmodel.Transaction> txs) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(txs.map((t) => t.toJson()).toList());
    await prefs.setString(_keyTransactions, encoded);
  }

  static Future<List<tmodel.Transaction>> loadTransactions() async {
    final prefs = await SharedPreferences.getInstance();
    final s = prefs.getString(_keyTransactions);
    if (s == null || s.isEmpty) return [];
    try {
      final List<dynamic> data = jsonDecode(s);
      return data
          .map((e) => tmodel.Transaction.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (e) {
      return [];
    }
  }

  // Points (store as an integer inside JSON)
  static Future<void> savePoints(int points) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyPoints, jsonEncode({'points': points}));
  }

  static Future<int?> loadPoints() async {
    final prefs = await SharedPreferences.getInstance();
    final s = prefs.getString(_keyPoints);
    if (s == null || s.isEmpty) return null;
    try {
      final Map<String, dynamic> m = jsonDecode(s);
      if (m['points'] is num) return (m['points'] as num).toInt();
      return null;
    } catch (e) {
      return null;
    }
  }

  static const _keyIsGridView = 'pref_is_grid_view';

  static Future<void> saveIsGridView(bool isGrid) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyIsGridView, isGrid);
  }

  static Future<bool> loadIsGridView() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyIsGridView) ?? true;
  }

  static const _keyIsPackagesGridView = 'pref_is_packages_grid_view';

  static Future<void> savePackagesIsGridView(bool isGrid) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyIsPackagesGridView, isGrid);
  }

  static Future<bool> loadPackagesIsGridView() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyIsPackagesGridView) ?? false;
  }

  static const _keyIsCategoryGridView = 'pref_is_category_grid_view';

  static Future<void> saveCategoryIsGridView(bool isGrid) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyIsCategoryGridView, isGrid);
  }

  static Future<bool> loadCategoryIsGridView() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyIsCategoryGridView) ?? true;
  }

  static const _keyRewardsSummary = 'cached_rewards_summary_v1';

  static Future<void> saveRewardsSummary(Map<String, dynamic> summary) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyRewardsSummary, jsonEncode(summary));
    } catch (_) {}
  }

  static Future<Map<String, dynamic>?> loadRewardsSummary() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final s = prefs.getString(_keyRewardsSummary);
      if (s == null || s.isEmpty) return null;
      final decoded = jsonDecode(s);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return null;
  }
}

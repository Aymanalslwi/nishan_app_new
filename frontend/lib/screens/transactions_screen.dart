import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../utils/app_theme.dart';
import '../widgets/topup_receipt_dialog.dart';
import '../services/api_service.dart';
import '../models/point_transaction.dart';
import '../models/transaction.dart' as models;
import '../l10n/app_translations.dart';
import '../utils/package_translator.dart';

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key});

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  String _filter = 'All';
  List<models.Transaction>? _items;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final token = Provider.of<AuthProvider>(context, listen: false).token ?? '';
      _load(token);
      _timer = Timer.periodic(const Duration(seconds: 8), (_) {
        if (!mounted) return;
        final hasPending = _items?.any((t) => t.status == 'Pending') ?? true;
        if (hasPending) {
          final t = Provider.of<AuthProvider>(context, listen: false).token ?? '';
          _load(t);
        }
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load(String token) async {
    if (token.isEmpty) return;
    final list = await ApiService.getTransactions(token);
    if (!mounted) return;
    setState(() => _items = list);
  }

  Map<String, dynamic> _toRequestMap(models.Transaction t) {
    final st = t.status == 'Completed'
        ? 'completed'
        : t.status == 'Failed'
            ? 'rejected'
            : 'pending';
    return {
      'transactionId': t.id.toString(),
      'gameName': t.gameName ?? '',
      'packageName': t.packageName ?? '',
      'playerId': t.playerIdentifier,
      'pricePoints': t.amount,
      'gameImage': t.gameIcon ?? '',
      'status': st,
      'timestamp': Timestamp.fromDate(t.createdAt.toLocal()),
      'deliveryCode': t.deliveryCode ?? '',
      'providerResponse': t.providerResponse ?? '',
    };
  }

  String? _statusForFilter(String filter) {
    switch (filter) {
      case 'All':
        return null;
      case 'Completed':
        return 'completed';
      case 'Pending':
        return 'pending';
      case 'Failed':
        return 'rejected';
      default:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);

    if (authProvider.isGuest) {
      final isDark = Provider.of<ThemeProvider>(context).isDark;
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 90,
                height: 90,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: (isDark ? const Color(0xFF3B82F6) : AppColors.royalBlue).withValues(alpha: 0.1),
                ),
                child: Icon(Icons.receipt_long_rounded,
                    size: 44, color: isDark ? const Color(0xFF60A5FA) : AppColors.royalBlue),
              ),
              const SizedBox(height: 20),
              Text(
                context.tr('login_to_view_history'),
                style: TextStyle(
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                context.tr('no_records_for_guests'),
                style: TextStyle(
                  color: isDark
                      ? AppColors.darkTextMuted
                      : AppColors.lightTextMuted,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final isDark = Provider.of<ThemeProvider>(context).isDark;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(
            context.tr('history_nav'),
            style: TextStyle(
              color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
              fontWeight: FontWeight.bold,
            ),
          ),
          backgroundColor: Colors.transparent,
          bottom: TabBar(
            labelColor: isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB),
            unselectedLabelColor: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
            indicator: UnderlineTabIndicator(
              borderSide: BorderSide(
                width: 3.5,
                color: isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB),
              ),
              insets: const EdgeInsets.symmetric(horizontal: 48),
            ),
            labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            tabs: [
              Tab(text: context.tr('recharge_history'), icon: const Icon(Icons.receipt_long)),
              Tab(
                text: context.tr('points_history'),
                icon: Image.asset('assets/images/nishan_coin.png', width: 36, height: 36),
              ),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            // Tab 1: Recharge History
            Column(
              children: [
          // Filters
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(16),
            child: Row(
              children: ['All', 'Completed', 'Pending', 'Failed'].map((filter) {
                final isSelected = _filter == filter;
                final primary = isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB);
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: GestureDetector(
                    onTap: () => setState(() => _filter = filter),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? primary.withValues(alpha: 0.12)
                            : (isDark ? AppColors.darkElevated : AppColors.lightElevated),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isSelected
                              ? primary
                              : (isDark ? Colors.white10 : AppColors.royalBlue.withValues(alpha: 0.08)),
                          width: isSelected ? 1.5 : 1,
                        ),
                        boxShadow: isSelected ? [
                          BoxShadow(
                            color: primary.withValues(alpha: 0.15),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ] : [],
                      ),
                      child: Text(
                        context.tr('filter_${filter.toLowerCase()}'),
                        style: TextStyle(
                          color: isSelected
                              ? primary
                              : (isDark
                                  ? AppColors.darkTextMuted
                                  : AppColors.lightTextMuted),
                          fontWeight: isSelected
                              ? FontWeight.bold
                              : FontWeight.normal,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          // Transactions List (Firestore-backed)
          Expanded(
            child: Builder(builder: (context) {
              final user = authProvider.user;
              final currentUserId = user != null ? user.id.toString() : null;
              if (currentUserId == null) {
                return Center(
                  child: Text(
                      context.tr('user_data_not_loaded')),
                );
              }

              final status = _statusForFilter(_filter);
              if (_items == null) {
                return const Center(child: CircularProgressIndicator());
              }

              final docs = _items!
                  .map(_toRequestMap)
                  .where((m) => status == null || m['status'] == status)
                  .toList();
              if (docs.isEmpty) {
                return RefreshIndicator(
                  onRefresh: () => _load(authProvider.token ?? ''),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      SizedBox(height: MediaQuery.of(context).size.height * 0.25),
                      Center(
                        child: Text(context.tr('no_transactions'),
                            style: Theme.of(context).textTheme.titleMedium),
                      ),
                    ],
                  ),
                );
              }

              return RefreshIndicator(
                onRefresh: () => _load(authProvider.token ?? ''),
                child: ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    final data = docs[index];
                    return _buildRequestCard(data, data['transactionId'].toString());
                  },
                ),
              );
              }),
            ),
          ],
        ),
        // Tab 2: Points History
        _buildPointsHistoryTab(isDark, authProvider.token ?? ''),
      ],
     ),
    ),
  );
}

Widget _buildPointsHistoryTab(bool isDark, String token) {
  if (token.isEmpty) {
    return Center(child: Text(context.tr('unauthorized')));
  }
  
  return FutureBuilder<List<PointTransaction>>(
    future: ApiService.getPointTransactions(token),
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        return Center(child: Text('${context.tr('error_title')}: ${snapshot.error}'));
      }
      final transactions = snapshot.data ?? [];
      if (transactions.isEmpty) {
        return Center(
          child: Text(context.tr('no_transactions'),
              style: Theme.of(context).textTheme.titleMedium),
        );
      }

      return ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: transactions.length,
        itemBuilder: (context, index) {
          final pt = transactions[index];
          final isPositive = pt.amount > 0;
          final color = isPositive ? Colors.green : Colors.red;
          
          IconData icon;
          String titleText = pt.description.isNotEmpty ? pt.description : pt.source;
          String localizedTitle = titleText;
          
          final lowerSource = pt.source.toLowerCase();
          final lowerDesc = pt.description.toLowerCase();
          
          if (lowerSource == 'refund' || lowerDesc.contains('إرجاع') || lowerDesc.contains('استرجاع') || lowerDesc.contains('refund')) {
             icon = Icons.settings_backup_restore_rounded;
             localizedTitle = pt.description.isNotEmpty ? pt.description : 'تم استرجاع النقاط';
          } else if (lowerSource == 'store' || lowerSource == 'purchase' || lowerDesc.contains('شراء') || lowerDesc.contains('شحن')) {
             icon = Icons.shopping_bag_rounded;
             localizedTitle = pt.description.isNotEmpty ? pt.description : 'عملية شراء';
          } else if (lowerSource == 'ad' || lowerDesc.contains('إعلان') || lowerDesc.contains('ad')) {
             icon = Icons.play_circle_filled_rounded;
             localizedTitle = pt.description.isNotEmpty ? pt.description : context.tr('transaction_ad');
          } else if (lowerDesc.contains('عجلة') || lowerSource == 'wheel') {
             icon = Icons.casino_rounded;
             localizedTitle = pt.description.isNotEmpty ? pt.description : context.tr('transaction_wheel');
          } else if (lowerDesc.contains('خدش') || lowerDesc.contains('scratch') || (lowerDesc.contains('بطاقة') && !lowerDesc.contains('شحن') && !lowerDesc.contains('تفعيل'))) {
             icon = Icons.style_rounded;
             localizedTitle = pt.description.isNotEmpty ? pt.description : context.tr('transaction_scratch');
          } else if (lowerDesc.contains('استريك') || lowerDesc.contains('شعلة') || lowerDesc.contains('streak')) {
             icon = Icons.local_fire_department_rounded;
             localizedTitle = pt.description.isNotEmpty ? pt.description : context.tr('transaction_streak');
          } else if (lowerDesc.contains('تحدي') || lowerDesc.contains('كرة') || lowerDesc.contains('soccer')) {
             icon = Icons.sports_soccer_rounded;
             localizedTitle = pt.description.isNotEmpty ? pt.description : context.tr('transaction_head_soccer');
          } else if (lowerDesc.contains('أبطال') || lowerDesc.contains('ساحة') || lowerDesc.contains('arena')) {
             icon = Icons.emoji_events_rounded;
             localizedTitle = pt.description.isNotEmpty ? pt.description : context.tr('transaction_arena');
          } else if (lowerDesc.contains('تيك') || lowerDesc.contains('tic')) {
             icon = Icons.grid_3x3_rounded;
             localizedTitle = pt.description.isNotEmpty ? pt.description : context.tr('transaction_tic_tac_toe');
          } else if (lowerDesc.contains('تيكيت') || lowerDesc.contains('ticket')) {
             icon = Icons.confirmation_num_rounded;
             localizedTitle = pt.description.isNotEmpty ? pt.description : context.tr('transaction_ticket');
          } else {
             icon = isPositive ? Icons.add_circle_rounded : Icons.remove_circle_rounded;
             localizedTitle = pt.description.isNotEmpty ? pt.description : context.tr('transaction_default');
          }
          
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkElevated : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isDark ? Colors.white10 : AppColors.royalBlue.withValues(alpha: 0.08),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: isDark ? 0.03 : 0.05),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, color: color, size: 26),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          localizedTitle,
                          style: TextStyle(
                            color: isDark ? Colors.white : AppColors.darkSurface,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          DateFormat('yyyy-MM-dd HH:mm').format(pt.createdAt),
                          style: TextStyle(
                            color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${isPositive ? '+' : ''}${pt.amount}',
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.w900,
                      fontSize: 18,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

  String _getFilterLabel(String filter) {
    switch (filter) {
      case 'All':
        return 'All';
      case 'Completed':
        return 'Completed';
      case 'Pending':
        return 'Pending';
      case 'Failed':
        return 'Failed';
      default:
        return filter;
    }
  }

  // Helper: map common game names to local asset images. Return null if unknown.
  String? getGameAsset(String gameName) {
    final name = gameName.toLowerCase();
    if (name.contains('free') && name.contains('fire') ||
        name.contains('free_fire') ||
        name.contains('freefire')) {
      return 'assets/images/games/free_fire.png';
    }
    if (name.contains('pubg')) return 'assets/images/games/pubg.png';
    if (name.contains('roblox')) return 'assets/images/games/roblox.png';
    if (name.contains('mobile') && name.contains('legend') ||
        name.contains('mobile_legends')) {
      return 'assets/images/games/mobile_legends.png';
    }
    if (name.contains('valorant')) return 'assets/images/games/valorant.png';
    if (name.contains('call') && name.contains('duty') ||
        name.contains('cod')) {
      return 'assets/images/games/call_of_duty.png';
    }
    return null;
  }

  Widget _buildRequestCard(Map<String, dynamic> data, String docId) {
    final gameName =
        (data['gameName'] ?? data['game'] ?? context.tr('unknown')).toString();
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final packageName = PackageTranslator.translate((data['packageName'] ?? data['package'] ?? '').toString(), isAr);
    final playerId =
        (data['playerId'] ?? data['player_identifier'] ?? '').toString();
    final price = (data['pricePoints'] ?? data['price'] ?? 0).toString();
    final status = (data['status'] ?? 'pending').toString();
    final timestamp = data['timestamp'] is Timestamp
        ? (data['timestamp'] as Timestamp).toDate()
        : null;

    final rawId = (data['transactionId'] ?? data['id'] ?? docId).toString();
    final displayId = int.tryParse(rawId) != null && rawId.length < 6
        ? (1000000 + int.parse(rawId)).toString()
        : (rawId.length > 8 ? rawId.substring(0, 8) : rawId);

    Color statusColor;
    IconData statusIcon;
    if (status.toLowerCase() == 'completed') {
      statusColor = Colors.green;
      statusIcon = Icons.check_circle;
    } else if (status.toLowerCase() == 'rejected') {
      statusColor = Colors.red;
      statusIcon = Icons.cancel;
    } else {
      statusColor = Colors.orange;
      statusIcon = Icons.pending;
    }

    final isDark2 = Provider.of<ThemeProvider>(context, listen: false).isDark;
    final primary2 = isDark2 ? const Color(0xFF60A5FA) : const Color(0xFF2563EB);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isDark2 ? AppColors.darkElevated : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark2 ? Colors.white10 : AppColors.royalBlue.withValues(alpha: 0.08),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: (status.toLowerCase() == 'completed'
                ? Colors.green
                : status.toLowerCase() == 'rejected'
                    ? Colors.red
                    : Colors.orange).withValues(alpha: isDark2 ? 0.03 : 0.05),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: InkWell(
        onTap: () => _showRequestDetails(data, docId),
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              // Game image from server (gameImage) or fallback to local asset/icon
              Builder(builder: (context) {
                final gameImage = (data['gameImage'] ?? '').toString();
                if (gameImage.isNotEmpty) {
                  // Network image with rounded corners and error fallback
                  return Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                            color: Colors.black12,
                            blurRadius: 6,
                            offset: Offset(0, 2)),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: gameImage.startsWith('http')
                          ? Image.network(
                              gameImage,
                              fit: BoxFit.cover,
                              errorBuilder: (c, e, s) => Container(
                                color: primary2.withValues(alpha: 0.12),
                                child: Icon(Icons.videogame_asset, color: primary2),
                              ),
                            )
                          : Image.asset(
                              gameImage,
                              fit: BoxFit.cover,
                              errorBuilder: (c, e, s) => Container(
                                color: primary2.withValues(alpha: 0.12),
                                child: Icon(Icons.videogame_asset, color: primary2),
                              ),
                            ),
                    ),
                  );
                }

                // Fallback: try local mapping first, then circular icon
                final asset = getGameAsset(gameName);
                if (asset != null) {
                  return Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                            color: Colors.black12,
                            blurRadius: 6,
                            offset: Offset(0, 2)),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.asset(asset, fit: BoxFit.cover),
                    ),
                  );
                }

                return Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: isDark2 
                        ? const LinearGradient(colors: [Color(0xFF1E3A8A), Color(0xFF3B82F6)], begin: Alignment.topLeft, end: Alignment.bottomRight) 
                        : const LinearGradient(colors: [AppColors.royalBlue, Color(0xFF1E3A8A)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                  ),
                  child: const Icon(Icons.videogame_asset, color: Colors.white),
                );
              }),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        '$gameName ${packageName.isNotEmpty ? '- $packageName' : ''}',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text('${context.tr('player_id_label')}: $playerId',
                        style: Theme.of(context).textTheme.bodyMedium),
                    const SizedBox(height: 4),
                    Text('${context.tr('transaction_id_label')}: #$displayId',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: isDark2 ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                          fontWeight: FontWeight.bold,
                        )),
                    const SizedBox(height: 4),
                    Text(
                      timestamp != null
                          ? DateFormat('yyyy-MM-dd HH:mm').format(timestamp)
                          : '-',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                      '-${NumberFormat.decimalPattern('en').format(int.tryParse(price) ?? 0)} ${context.tr('point_suffix')}',
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(statusIcon, size: 16, color: statusColor),
                      const SizedBox(width: 4),
                      Text(status,
                          style: TextStyle(
                              color: statusColor,
                              fontSize: 12,
                              fontWeight: FontWeight.w600)),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showRequestDetails(Map<String, dynamic> data, String docId) {
    final gameName = (data['gameName'] ?? data['game'] ?? context.tr('unknown')).toString();
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final packageName = PackageTranslator.translate((data['packageName'] ?? data['package'] ?? context.tr('not_specified')).toString(), isAr);
    final playerId =
        (data['playerId'] ?? data['player_identifier'] ?? '').toString();
    final price = (data['pricePoints'] ?? data['price'] ?? 0).toString();
    final status = (data['status'] ?? '').toString();
    final timestamp = data['timestamp'] is Timestamp
        ? (data['timestamp'] as Timestamp).toDate()
        : null;
    final providerResp =
        (data['providerResponse'] ?? data['response'])?.toString();

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) {
        final gameImage = (data['gameImage'] ?? '').toString();
        String finalIcon = gameImage;
        if (finalIcon.isEmpty) {
          finalIcon = getGameAsset(gameName) ?? '';
        }
        
        final rawId = (data['transactionId'] ?? data['id'] ?? docId).toString();
        final displayId = int.tryParse(rawId) != null && rawId.length < 6
            ? (1000000 + int.parse(rawId)).toString()
            : (rawId.length > 8 ? rawId.substring(0, 8) : rawId);

        final deliveryCode = data['deliveryCode']?.toString() ?? data['delivery_code']?.toString();
        final inputType = data['inputType']?.toString() ?? data['input_type']?.toString();
        final providerResponse = data['providerResponse']?.toString() ?? data['provider_response']?.toString();

        return TopupReceiptDialog(
          gameName: gameName,
          gameIcon: finalIcon,
          packageName: packageName,
          price: price,
          playerIdentifier: playerId,
          transactionId: displayId,
          rawTransactionId: rawId,
          createdAt: timestamp ?? DateTime.now(),
          status: status,
          deliveryCode: deliveryCode,
          inputType: inputType,
          providerResponse: providerResponse,
        );
      },
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}

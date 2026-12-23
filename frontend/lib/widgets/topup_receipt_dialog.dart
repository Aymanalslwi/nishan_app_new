import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../l10n/app_translations.dart';
import '../utils/app_theme.dart';
import '../services/api_service.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../utils/package_translator.dart';
import '../providers/locale_provider.dart';

class TopupReceiptDialog extends StatefulWidget {
  final String gameName;
  final String gameIcon;
  final String packageName;
  final String price;
  final String playerIdentifier;
  final String transactionId;
  final String? rawTransactionId;
  final DateTime createdAt;
  final String status;
  final String? deliveryCode;
  final String? inputType;
  final String? providerResponse;

  const TopupReceiptDialog({
    super.key,
    required this.gameName,
    required this.gameIcon,
    required this.packageName,
    required this.price,
    required this.playerIdentifier,
    required this.transactionId,
    this.rawTransactionId,
    required this.createdAt,
    this.status = 'Pending',
    this.deliveryCode,
    this.inputType,
    this.providerResponse,
  });

  @override
  State<TopupReceiptDialog> createState() => _TopupReceiptDialogState();
}

class _TopupReceiptDialogState extends State<TopupReceiptDialog>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  
  late String _status;
  String? _deliveryCode;
  String? _providerResponse;
  StreamSubscription? _subscription;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _status = _normalizeStatus(widget.status);
    _deliveryCode = widget.deliveryCode;
    _providerResponse = widget.providerResponse;
    
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _scaleAnimation =
        CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);

    _controller.forward();

    // Listen to real-time changes in Firestore (handled with try-catch for offline/non-firebase support)
    try {
      final txId = widget.rawTransactionId ?? widget.transactionId;
      _subscription = FirebaseFirestore.instance
          .collection('requests')
          .where('transactionId', isEqualTo: txId)
          .snapshots()
          .listen((snapshot) {
        if (snapshot.docs.isNotEmpty) {
          final data = snapshot.docs.first.data();
          final newStatus = data['status']?.toString() ?? _status;
          final newCode = data['deliveryCode']?.toString() ?? data['delivery_code']?.toString();
          final newNote = data['providerResponse']?.toString() ?? data['provider_response']?.toString();

          if (mounted) {
            final normalizedNew = _normalizeStatus(newStatus);
            final wasPending = _status.toLowerCase() == 'pending';
            // Never let a stale Firestore 'pending' write revert a terminal Failed/Completed state.
            if (!wasPending && normalizedNew == 'Pending') {
              return;
            }
            setState(() {
              _status = normalizedNew;
              if (newCode != null && newCode.isNotEmpty) {
                _deliveryCode = newCode;
              }
              if (newNote != null && newNote.isNotEmpty) {
                _providerResponse = newNote;
              }
            });

            // Trigger profile points refresh immediately when status updates
            if (wasPending && (_status == 'Completed' || _status == 'Failed')) {
              _pollTimer?.cancel();
              try {
                Provider.of<AuthProvider>(context, listen: false).refreshProfile();
              } catch (e) {
                debugPrint('Real-time points refresh failed: $e');
              }
            }
          }
        }
      }, onError: (err) {
        debugPrint('Firestore stream error: $err');
      });
    } catch (e) {
      debugPrint('Firestore listen failed: $e');
    }

    // Backend polling fallback (source of truth)
    if (_status.toLowerCase() == 'pending') {
      _pollTimer = Timer.periodic(const Duration(seconds: 4), (_) => _pollBackend());
    }
  }

  String _normalizeStatus(String raw) {
    switch (raw.trim().toLowerCase()) {
      case 'completed':
        return 'Completed';
      case 'rejected':
      case 'failed':
        return 'Failed';
      case 'pending':
        return 'Pending';
      default:
        return raw;
    }
  }

  Future<void> _pollBackend() async {
    if (!mounted || _status.toLowerCase() != 'pending') {
      _pollTimer?.cancel();
      return;
    }
    try {
      final auth = Provider.of<AuthProvider>(context, listen: false);
      final token = auth.token;
      final id = int.tryParse(widget.rawTransactionId ?? widget.transactionId);
      if (token == null || id == null) return;

      // Prefer lightweight single-transaction sync endpoint; fall back to full list if unavailable
      var tx = await ApiService.getTransactionStatus(token, id);
      if (tx == null) {
        final list = await ApiService.getTransactions(token);
        for (final t in list) {
          if (t.id == id) {
            tx = t;
            break;
          }
        }
      }
      if (!mounted || tx == null) return;

      final normalized = _normalizeStatus(tx.status);
      final respNote = tx.providerResponse;
      if (normalized != 'Pending' || (respNote != null && respNote.isNotEmpty && respNote != _providerResponse)) {
        setState(() {
          if (normalized != 'Pending') {
            _status = normalized;
          }
          if (tx!.deliveryCode != null && tx.deliveryCode!.isNotEmpty) {
            _deliveryCode = tx.deliveryCode;
          }
          if (respNote != null && respNote.isNotEmpty) {
            _providerResponse = respNote;
          }
        });
        if (normalized != 'Pending') {
          _pollTimer?.cancel();
          auth.refreshProfile();
        }
      }
    } catch (e) {
      debugPrint('Backend poll failed: $e');
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _pollTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Widget _buildRow(String label, String value, Color textColor,
      {bool isHighlight = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Colors.grey,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: isHighlight ? AppColors.accent : textColor,
                fontSize: isHighlight ? 15 : 14,
                fontWeight: isHighlight ? FontWeight.bold : FontWeight.w600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final textColor = isDark ? Colors.white : Colors.black87;
    final bool hasDeliveryCode = _deliveryCode != null && _deliveryCode!.trim().isNotEmpty;
    final bool isDigitalCard = widget.inputType == 'none' ||
        hasDeliveryCode ||
        (widget.inputType == null && (widget.playerIdentifier.isEmpty || widget.playerIdentifier == '-'));

    // Build network image URL for game icon
    String imageUrl = widget.gameIcon;
    final baseRaw = ApiService.baseUrl;
    var base = baseRaw;
    if (base.endsWith('/api')) base = base.substring(0, base.length - 4);
    if (!imageUrl.startsWith('assets/') &&
        imageUrl.isNotEmpty &&
        !imageUrl.startsWith('http')) {
      if (!imageUrl.startsWith('/')) imageUrl = '/$imageUrl';
      imageUrl = base + imageUrl;
    }

    return ScaleTransition(
      scale: _scaleAnimation,
      child: Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20),
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(maxWidth: 400),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(isDark ? 0.5 : 0.1),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
            border: Border.all(
              color: const Color(0xFF3B82F6).withOpacity(isDark ? 0.25 : 0.15),
              width: 1.5,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header with Status
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: _getHeaderColors(_status),
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(23)),
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(_getHeaderIcon(_status),
                          color: Colors.white, size: 36),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _getHeaderTitle(_status),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _getHeaderSubtitle(_status),
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),

              Flexible(
                child: SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Game Info
                        Row(
                          children: [
                            Container(
                              width: 50,
                              height: 50,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black12,
                                    blurRadius: 4,
                                    offset: const Offset(0, 2),
                                  )
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: imageUrl.startsWith('http')
                                    ? Image.network(imageUrl, fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => const Icon(
                                            Icons.videogame_asset, size: 30))
                                    : Image.asset(imageUrl, fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => const Icon(
                                            Icons.videogame_asset, size: 30)),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    widget.gameName,
                                    style: TextStyle(
                                      color: textColor,
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    PackageTranslator.translate(widget.packageName, Provider.of<LocaleProvider>(context, listen: false).isArabic),
                                    style: const TextStyle(
                                      color: AppColors.accent,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),

                        // Divider
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16.0),
                          child: Divider(
                            color: isDark ? Colors.white.withOpacity(0.08) : Colors.black.withOpacity(0.06),
                            thickness: 1,
                          ),
                        ),
                        
                        // Highlighted Player ID Box (Only show if valid)
                        if (widget.playerIdentifier.isNotEmpty && widget.playerIdentifier != '-') ...[
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                            decoration: BoxDecoration(
                              color: isDark 
                                  ? const Color(0xFF3B82F6).withOpacity(0.08) 
                                  : const Color(0xFFEFF6FF),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: isDark 
                                    ? const Color(0xFF3B82F6).withOpacity(0.4) 
                                    : const Color(0xFFBFDBFE),
                                width: 1.2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF3B82F6).withOpacity(isDark ? 0.03 : 0.05),
                                  blurRadius: 8,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  widget.inputType == 'email' || (widget.inputType == null && widget.playerIdentifier.contains('@'))
                                      ? 'البريد الإلكتروني' 
                                      : widget.inputType == 'phone'
                                        ? 'رقم الهاتف'
                                        : context.tr('player_id_label'),
                                  style: TextStyle(
                                    color: isDark ? const Color(0xFF60A5FA) : const Color(0xFF1E40AF),
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    widget.playerIdentifier,
                                    textAlign: TextAlign.end,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: isDark ? const Color(0xFF60A5FA) : const Color(0xFF1E40AF),
                                      fontSize: 17,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],

                        // Activation Code Box (Only for digital cards)
                        if (isDigitalCard) ...[
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: isDark 
                                  ? Colors.grey.withOpacity(0.08) 
                                  : Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: isDark 
                                    ? Colors.grey.withOpacity(0.3) 
                                    : Colors.grey.shade300,
                                width: 1.2,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          hasDeliveryCode ? Icons.vpn_key_rounded : Icons.hourglass_empty_rounded,
                                          color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                                          size: 18,
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          'كود التفعيل / PIN Code',
                                          style: TextStyle(
                                            color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                                            fontSize: 13,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (hasDeliveryCode)
                                      Material(
                                        color: Colors.transparent,
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(8),
                                          onTap: () {
                                            Clipboard.setData(ClipboardData(text: _deliveryCode!.trim()));
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              const SnackBar(
                                                content: Text('تم نسخ كود التفعيل بنجاح!'),
                                                backgroundColor: Color(0xFF3B82F6),
                                                duration: Duration(seconds: 2),
                                              ),
                                            );
                                          },
                                          child: Padding(
                                            padding: const EdgeInsets.all(6.0),
                                            child: Icon(
                                              Icons.copy_rounded, 
                                              color: isDark ? Colors.grey.shade400 : Colors.grey.shade600, 
                                              size: 18
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                  decoration: BoxDecoration(
                                    color: isDark 
                                        ? Colors.black.withOpacity(0.3) 
                                        : Colors.white.withOpacity(0.8),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: isDark 
                                          ? Colors.white.withOpacity(0.05) 
                                          : Colors.black.withOpacity(0.05),
                                    ),
                                  ),
                                  child: Center(
                                    child: SelectableText(
                                      hasDeliveryCode
                                          ? _deliveryCode!.trim()
                                          : (_status.toLowerCase() == 'failed' || _status.toLowerCase() == 'rejected'
                                              ? 'فشل الطلب - لم يتم إصدار كود' 
                                              : 'جاري تجهيز الكود...'),
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: hasDeliveryCode 
                                            ? (isDark ? Colors.white : Colors.black87)
                                            : (isDark ? Colors.grey.shade400 : Colors.grey.shade600),
                                        fontSize: hasDeliveryCode ? 19 : 14,
                                        fontWeight: FontWeight.bold,
                                        fontFamily: hasDeliveryCode ? 'monospace' : null,
                                        letterSpacing: hasDeliveryCode ? 1.5 : null,
                                      ),
                                    ),
                                  ),
                                ),
                                if (!hasDeliveryCode && _status.toLowerCase() != 'failed' && _status.toLowerCase() != 'rejected') ...[
                                  const SizedBox(height: 10),
                                  Text(
                                    '* سيصلك الكود هنا فور اكتمال الطلب. يمكنك إغلاق النافذة ومتابعة حالته من السجل.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                                      fontSize: 11,
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],

                        // Details Divider
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8.0),
                          child: Divider(
                            color: isDark ? Colors.white.withOpacity(0.08) : Colors.black.withOpacity(0.06),
                            thickness: 1,
                          ),
                        ),

                        // Receipt Details Block (Contiguous!)
                        _buildRow(context.tr('transaction_id_label'), '#${widget.transactionId}', textColor),
                        _buildRow(
                            context.tr('date_label'),
                            DateFormat('yyyy/MM/dd').format(widget.createdAt),
                            textColor),
                        _buildRow(
                            context.tr('time_label'),
                            DateFormat('hh:mm a').format(widget.createdAt),
                            textColor),
                        _buildRow(context.tr('total_price_label'), '${widget.price} ${context.tr('point_suffix')}', textColor),

                        // Optional Note Container
                        if (_providerResponse != null && _providerResponse!.trim().isNotEmpty) ...[
                          const SizedBox(height: 16),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: isDark ? Colors.white.withOpacity(0.03) : Colors.black.withOpacity(0.02),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isDark ? Colors.white.withOpacity(0.08) : Colors.black.withOpacity(0.06),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'ملاحظة الإدارة:',
                                  style: TextStyle(
                                    color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _providerResponse!.trim(),
                                  style: TextStyle(
                                    color: isDark ? Colors.white70 : Colors.black87,
                                    fontSize: 13,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],

                        const SizedBox(height: 24),

                        // Actions
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: ElevatedButton(
                            onPressed: () => Navigator.of(context).pop(),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: isDark ? const Color(0xFF3B82F6) : const Color(0xFF2563EB),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              elevation: 0,
                            ),
                            child: Text(
                              context.tr('ok_got_it_btn'),
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --- Helpers for dynamic status UI ---

  List<Color> _getHeaderColors(String status) {
    switch (status.toLowerCase()) {
      case 'completed':
        return [Colors.green.shade800, Colors.green.shade500];
      case 'rejected':
      case 'failed':
        return [Colors.red.shade800, Colors.red.shade600];
      case 'pending':
      default:
        return [const Color(0xFF1E3A8A), const Color(0xFF3B82F6)];
    }
  }

  IconData _getHeaderIcon(String status) {
    switch (status.toLowerCase()) {
      case 'completed':
        return Icons.check_circle_rounded;
      case 'rejected':
      case 'failed':
        return Icons.error_outline_rounded;
      case 'pending':
      default:
        return Icons.hourglass_top_rounded;
    }
  }

  String _getHeaderTitle(String status) {
    switch (status.toLowerCase()) {
      case 'completed':
        return context.tr('successful_operation');
      case 'rejected':
      case 'failed':
        return context.tr('rejected_operation');
      case 'pending':
      default:
        return context.tr('processing_operation');
    }
  }

  String _getHeaderSubtitle(String status) {
    switch (status.toLowerCase()) {
      case 'completed':
        return context.tr('topup_success_msg');
      case 'rejected':
      case 'failed':
        return context.tr('topup_failed_msg');
      case 'pending':
      default:
        return context.tr('topup_processing_msg');
    }
  }
}

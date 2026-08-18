import 'dart:async';
import 'package:flutter/material.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'api_service.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../l10n/app_translations.dart';

class IAPService {
  static final IAPService _instance = IAPService._internal();
  factory IAPService() => _instance;
  IAPService._internal();

  final InAppPurchase _inAppPurchase = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _subscription;
  
  // Callback when a purchase is completed successfully
  Function(int points)? _onPurchaseSuccess;
  // Callback when a purchase fails
  Function(String error)? _onPurchaseFailed;
  
  // List of active product IDs in Google Play Console
  static const Set<String> _productIds = {
    'nishan_points_1000',
    'nishan-points-1000',
  };

  void initialize(
    BuildContext context, {
    required Function(int points) onPurchaseSuccess,
    required Function(String error) onPurchaseFailed,
  }) {
    _onPurchaseSuccess = onPurchaseSuccess;
    _onPurchaseFailed = onPurchaseFailed;

    final Stream<List<PurchaseDetails>> purchaseUpdated = _inAppPurchase.purchaseStream;
    _subscription?.cancel();
    _subscription = purchaseUpdated.listen(
      (purchaseDetailsList) {
        _listenToPurchaseUpdated(context, purchaseDetailsList);
      },
      onDone: () {
        _subscription?.cancel();
      },
      onError: (error) {
        _onPurchaseFailed?.call(error.toString());
      },
    );
  }

  void dispose() {
    _subscription?.cancel();
  }

  /// Request products from Google Play
  Future<List<ProductDetails>> getProducts() async {
    final bool available = await _inAppPurchase.isAvailable();
    if (!available) {
      return [];
    }
    
    final ProductDetailsResponse response = await _inAppPurchase.queryProductDetails(_productIds);
    if (response.notFoundIDs.isNotEmpty) {
      // Products not found
    }
    return response.productDetails;
  }

  /// Trigger buying consumable points
  Future<void> buyPoints(ProductDetails productDetails) async {
    final PurchaseParam purchaseParam = PurchaseParam(productDetails: productDetails);
    await _inAppPurchase.buyConsumable(purchaseParam: purchaseParam);
  }

  /// Handle updates from Google Play Billing
  Future<void> _listenToPurchaseUpdated(BuildContext context, List<PurchaseDetails> purchaseDetailsList) async {
    for (var purchaseDetails in purchaseDetailsList) {
      if (purchaseDetails.status == PurchaseStatus.pending) {
        // Purchase is pending approval/payment
      } else if (purchaseDetails.status == PurchaseStatus.error) {
        final errMsg = purchaseDetails.error?.message?.toLowerCase() ?? '';
        final errCode = purchaseDetails.error?.code?.toLowerCase() ?? '';
        final isCancel = errCode.contains('cancel') || errMsg.contains('cancel') || errMsg.contains('user');
        
        if (isCancel) {
          _onPurchaseFailed?.call(context.tr('purchase_cancelled'));
        } else {
          if (errMsg.contains('developererror') || errCode.contains('developererror')) {
            _onPurchaseFailed?.call('عذراً، التطبيق قيد المراجعة حالياً من قبل جوجل بلاي أو لم يتم تفعيل الدفع بالكامل. يرجى المحاولة لاحقاً.');
          } else {
            _onPurchaseFailed?.call('حدث خطأ غير متوقع أثناء معالجة الدفع، يرجى المحاولة لاحقاً.');
          }
        }
        if (purchaseDetails.pendingCompletePurchase) {
          await _inAppPurchase.completePurchase(purchaseDetails);
        }
      } else if (purchaseDetails.status == PurchaseStatus.canceled) {
        _onPurchaseFailed?.call(context.tr('purchase_cancelled'));
        if (purchaseDetails.pendingCompletePurchase) {
          await _inAppPurchase.completePurchase(purchaseDetails);
        }
      } else if (purchaseDetails.status == PurchaseStatus.purchased ||
                 purchaseDetails.status == PurchaseStatus.restored) {
        
        // Verify purchase and award points
        bool valid = await _verifyPurchase(context, purchaseDetails);
        if (valid) {
          // Award points (e.g. 1000 points for 'nishan_points_1000')
          int pointsToAward = 1000;
          if (purchaseDetails.productID == 'nishan_points_1000' || purchaseDetails.productID == 'nishan-points-1000') {
            pointsToAward = 1000;
          }
          _onPurchaseSuccess?.call(pointsToAward);
        } else {
          _onPurchaseFailed?.call('فشل التحقق من عملية الشراء');
        }

        if (purchaseDetails.pendingCompletePurchase) {
          await _inAppPurchase.completePurchase(purchaseDetails);
        }
      }
    }
  }

  /// Verify purchase details on backend server
  Future<bool> _verifyPurchase(BuildContext context, PurchaseDetails purchaseDetails) async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final token = authProvider.token;
    if (token == null) return false;

    // Call update user points endpoint
    int points = 1000;
    if (purchaseDetails.productID == 'nishan_points_1000' || purchaseDetails.productID == 'nishan-points-1000') {
      points = 1000;
    }

    final updatedUser = await ApiService.updateUser(
      token,
      pointsDelta: points,
      description: 'شراء نقاط عبر جوجل بلاي (ID: ${purchaseDetails.purchaseID})',
      source: 'Google Play'
    );

    if (updatedUser != null) {
      await authProvider.refreshProfile();
      return true;
    }
    return false;
  }
}

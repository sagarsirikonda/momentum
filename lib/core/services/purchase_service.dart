import 'dart:async';

import 'package:in_app_purchase/in_app_purchase.dart';

import 'firestore_service.dart';

class PurchaseService {
  PurchaseService._();
  static final PurchaseService instance = PurchaseService._();

  // Set this product ID in Google Play Console under Monetise → Products →
  // In-app products. Type: One-time, non-consumable.
  static const productId = 'momentum_pro_lifetime';

  final _iap = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _sub;
  String? _uid;

  // Broadcast so SubscriptionScreen can listen for errors without holding
  // a permanent reference.
  final _errorCtrl = StreamController<String>.broadcast();
  Stream<String> get errors => _errorCtrl.stream;

  /// Call this once when the user is confirmed signed-in (e.g. TodayViewScreen).
  void init(String uid) {
    _uid = uid;
    _sub?.cancel();
    _sub = _iap.purchaseStream.listen(
      _onPurchaseUpdate,
      onError: (Object e) => _errorCtrl.add('Store unavailable: $e'),
    );
  }

  void dispose() {
    _sub?.cancel();
    _sub = null;
  }

  /// Returns the Play Store product details (price, title) or null if the
  /// store is unavailable or the product has not been created yet.
  Future<ProductDetails?> fetchProduct() async {
    if (!await _iap.isAvailable()) return null;
    final response = await _iap.queryProductDetails({productId});
    if (response.productDetails.isEmpty) return null;
    return response.productDetails.first;
  }

  /// Initiates the Google Play purchase sheet.
  Future<void> buy(ProductDetails product) async {
    await _iap.buyNonConsumable(
      purchaseParam: PurchaseParam(productDetails: product),
    );
  }

  /// Restores a previously completed purchase (e.g. after reinstall).
  Future<void> restore() async {
    await _iap.restorePurchases();
  }

  void _onPurchaseUpdate(List<PurchaseDetails> purchases) async {
    for (final p in purchases) {
      if (p.productID != productId) continue;

      if (p.status == PurchaseStatus.purchased ||
          p.status == PurchaseStatus.restored) {
        // Acknowledge the purchase with Google Play before granting access.
        if (p.pendingCompletePurchase) {
          await _iap.completePurchase(p);
        }
        final uid = _uid;
        if (uid != null && uid.isNotEmpty) {
          await FirestoreService.instance.savePro(uid, isPro: true);
        }
      } else if (p.status == PurchaseStatus.error) {
        _errorCtrl.add(p.error?.message ?? 'Purchase failed. Please try again.');
      }
    }
  }
}

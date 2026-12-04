import 'package:flutter/services.dart';

class BazaarBillingService {
  BazaarBillingService._();

  static const MethodChannel _channel = MethodChannel('alishams.mobile/bazaar');

  static Future<void> connect() async {
    final connected = await _channel.invokeMethod<bool>('connect');
    if (connected != true) {
      throw Exception('اتصال به سرویس پرداخت بازار برقرار نشد.');
    }
  }

  static Future<Map<String, String>> purchase({
    required String productId,
    required String developerPayload,
  }) async {
    final result = await _channel.invokeMapMethod<String, dynamic>(
      'purchaseProduct',
      {'productId': productId, 'developerPayload': developerPayload},
    );
    if (result == null) throw Exception('پاسخ خرید بازار دریافت نشد.');
    return result.map((key, value) => MapEntry(key, value?.toString() ?? ''));
  }

  static Future<List<Map<String, String>>> purchasedProducts() async {
    final raw = await _channel.invokeMethod<List<dynamic>>('queryPurchasedProducts');
    return (raw ?? const [])
        .whereType<Map>()
        .map((item) => item.map(
              (key, value) => MapEntry(key.toString(), value?.toString() ?? ''),
            ))
        .toList();
  }

  static Future<void> consume(String purchaseToken) async {
    await _channel.invokeMethod<bool>(
      'consumeProduct',
      {'purchaseToken': purchaseToken},
    );
  }
}

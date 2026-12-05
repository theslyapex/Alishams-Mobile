package com.fluttergo.alishams_mobile

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import ir.cafebazaar.poolakey.Connection
import ir.cafebazaar.poolakey.Payment
import ir.cafebazaar.poolakey.config.PaymentConfiguration
import ir.cafebazaar.poolakey.config.SecurityCheck
import ir.cafebazaar.poolakey.request.PurchaseRequest

class MainActivity : FlutterFragmentActivity() {
    companion object {
        private const val CHANNEL = "alishams.mobile/bazaar"
        private const val BAZAAR_RSA_PUBLIC_KEY =
            "MIHNMA0GCSqGSIb3DQEBAQUAA4G7ADCBtwKBrwDB4N9n4h2V6VttW2fVBx8VgdXGrS2wSC46Emim4F38+kMxCbOt4Bn60CaokzeDj8LbTY8EvZED/9t8v91HG3oUHWcH+4AnOfsiqv31Dc63HqkVcjS01LlchbYlq6yvjYSiya9CKtXlTdNfIXe8JbtEjiGmPwX/K+hdd4w1kpo/WlGr44Vh29sNkhTEyl2lMWXsdnp3qlduO2fJknp6d24BK8RNs3Oz1HkzKbaPlWsCAwEAAQ=="
    }

    private var payment: Payment? = null
    private var paymentConnection: Connection? = null
    @Volatile private var connected = false
    @Volatile private var connecting = false
    private var connectResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "connect" -> connectToBazaar(result)
                    "purchaseProduct" -> {
                        val productId = call.argument<String>("productId").orEmpty()
                        val payload = call.argument<String>("developerPayload").orEmpty()
                        purchaseProduct(productId, payload, result)
                    }
                    "consumeProduct" -> {
                        val token = call.argument<String>("purchaseToken").orEmpty()
                        consumeProduct(token, result)
                    }
                    "queryPurchasedProducts" -> queryPurchasedProducts(result)
                    else -> result.notImplemented()
                }
            }
    }

    private fun connectToBazaar(result: MethodChannel.Result) {
        if (connected) {
            result.success(true)
            return
        }
        if (connecting) {
            result.error("CONNECTING", "اتصال به بازار در حال انجام است.", null)
            return
        }

        connecting = true
        connectResult = result
        try {
            val currentPayment = payment ?: Payment(
                context = this,
                config = PaymentConfiguration(
                    localSecurityCheck = SecurityCheck.Enable(rsaPublicKey = BAZAAR_RSA_PUBLIC_KEY)
                )
            ).also { payment = it }

            paymentConnection = currentPayment.connect {
                connectionSucceed {
                    connecting = false
                    connected = true
                    connectResult?.success(true)
                    connectResult = null
                }
                connectionFailed { error ->
                    connecting = false
                    connected = false
                    connectResult?.error(
                        "BAZAAR_CONNECTION_FAILED",
                        error.message ?: "اتصال به سرویس پرداخت بازار ناموفق بود.",
                        null
                    )
                    connectResult = null
                }
                disconnected {
                    connecting = false
                    connected = false
                }
            }
        } catch (error: Throwable) {
            connecting = false
            connected = false
            connectResult?.error(
                "BAZAAR_INIT_FAILED",
                error.message ?: "راه‌اندازی پرداخت بازار ناموفق بود.",
                null
            )
            connectResult = null
        }
    }

    private fun purchaseProduct(
        productId: String,
        developerPayload: String,
        result: MethodChannel.Result
    ) {
        val currentPayment = payment
        if (productId.isBlank() || developerPayload.isBlank()) {
            result.error("INVALID_PURCHASE", "اطلاعات خرید کامل نیست.", null)
            return
        }
        if (!connected || currentPayment == null) {
            result.error("BAZAAR_NOT_CONNECTED", "ابتدا اتصال به بازار را برقرار کن.", null)
            return
        }

        try {
            currentPayment.purchaseProduct(
                registry = activityResultRegistry,
                request = PurchaseRequest(
                    productId = productId,
                    payload = developerPayload
                )
            ) {
                purchaseSucceed { info ->
                    result.success(
                        mapOf(
                            "productId" to info.productId,
                            "purchaseToken" to info.purchaseToken,
                            "orderId" to info.orderId,
                            "developerPayload" to info.payload
                        )
                    )
                }
                purchaseCanceled {
                    result.error("PURCHASE_CANCELLED", "خرید توسط کاربر لغو شد.", null)
                }
                purchaseFailed { error ->
                    result.error(
                        "PURCHASE_FAILED",
                        error.message ?: "پرداخت بازار ناموفق بود.",
                        null
                    )
                }
                failedToBeginFlow { error ->
                    result.error(
                        "PURCHASE_FLOW_FAILED",
                        error.message ?: "بازکردن پنجره پرداخت بازار ناموفق بود.",
                        null
                    )
                }
            }
        } catch (error: Throwable) {
            result.error(
                "PURCHASE_START_FAILED",
                error.message ?: "شروع خرید از بازار ناموفق بود.",
                null
            )
        }
    }

    private fun queryPurchasedProducts(result: MethodChannel.Result) {
        val currentPayment = payment
        if (!connected || currentPayment == null) {
            result.error("BAZAAR_NOT_CONNECTED", "اتصال به بازار برقرار نیست.", null)
            return
        }
        try {
            currentPayment.getPurchasedProducts {
                querySucceed { purchases ->
                    result.success(purchases.map { item ->
                        mapOf(
                            "productId" to item.productId,
                            "purchaseToken" to item.purchaseToken,
                            "orderId" to item.orderId,
                            "developerPayload" to item.payload
                        )
                    })
                }
                queryFailed { error ->
                    result.error(
                        "PURCHASE_QUERY_FAILED",
                        error.message ?: "بازیابی خریدهای قبلی از بازار ناموفق بود.",
                        null
                    )
                }
            }
        } catch (error: Throwable) {
            result.error(
                "PURCHASE_QUERY_FAILED",
                error.message ?: "بازیابی خریدهای قبلی از بازار ناموفق بود.",
                null
            )
        }
    }

    private fun consumeProduct(token: String, result: MethodChannel.Result) {
        val currentPayment = payment
        if (token.isBlank()) {
            result.error("INVALID_TOKEN", "توکن خرید خالی است.", null)
            return
        }
        if (!connected || currentPayment == null) {
            result.error("BAZAAR_NOT_CONNECTED", "اتصال به بازار برقرار نیست.", null)
            return
        }

        try {
            currentPayment.consumeProduct(token) {
                consumeSucceed { result.success(true) }
                consumeFailed { error ->
                    result.error(
                        "CONSUME_FAILED",
                        error.message ?: "تکمیل خرید در بازار ناموفق بود.",
                        null
                    )
                }
            }
        } catch (error: Throwable) {
            result.error(
                "CONSUME_FAILED",
                error.message ?: "تکمیل خرید در بازار ناموفق بود.",
                null
            )
        }
    }

    override fun onDestroy() {
        connected = false
        connecting = false
        paymentConnection?.disconnect()
        paymentConnection = null
        payment = null
        super.onDestroy()
    }
}

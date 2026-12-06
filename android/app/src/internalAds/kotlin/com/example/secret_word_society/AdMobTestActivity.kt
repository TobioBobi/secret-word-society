package com.example.secret_word_society

import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import com.google.ads.mediation.admob.AdMobAdapter
import com.google.android.gms.ads.AdError
import com.google.android.gms.ads.AdRequest
import com.google.android.gms.ads.FullScreenContentCallback
import com.google.android.gms.ads.LoadAdError
import com.google.android.gms.ads.MobileAds
import com.google.android.gms.ads.interstitial.InterstitialAd
import com.google.android.gms.ads.interstitial.InterstitialAdLoadCallback
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlin.concurrent.thread

class AdMobTestActivity : MainActivity() {
    private val handler = Handler(Looper.getMainLooper())
    private val retry = Runnable { prepare() }
    private var channel: MethodChannel? = null
    private var foreground = false
    private var initializing = false
    private var initialized = false
    private var loading = false
    private var readyAd: InterstitialAd? = null
    private var loadedAt = 0L
    private var showing: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "secret_word_society/round_interstitial",
        ).also { bridge ->
            bridge.setMethodCallHandler { call, result ->
                when (call.method) {
                    "showIfReady" -> showIfReady(result)
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        handler.removeCallbacks(retry)
        channel?.setMethodCallHandler(null)
        channel = null
        readyAd = null
        showing?.success(null)
        showing = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onResume() {
        super.onResume()
        foreground = true
        prepare()
    }

    override fun onPause() {
        foreground = false
        handler.removeCallbacks(retry)
        super.onPause()
    }

    private fun hasInternet(): Boolean {
        val connectivity = getSystemService(ConnectivityManager::class.java)
        return connectivity.getNetworkCapabilities(connectivity.activeNetwork)
            ?.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED) == true
    }

    private fun currentAd(): InterstitialAd? {
        // Google recommends refreshing preloaded interstitials after one hour.
        if (SystemClock.elapsedRealtime() - loadedAt >= 60 * 60 * 1_000L) {
            readyAd = null
        }
        return readyAd
    }

    private fun prepare() {
        handler.removeCallbacks(retry)
        if (!foreground || channel == null || loading || currentAd() != null) return
        if (!hasInternet()) {
            scheduleRetry()
            return
        }
        if (!initialized) {
            if (initializing) return
            initializing = true
            thread(name = "AdMob initialization") {
                try {
                    MobileAds.initialize(applicationContext) {
                        runOnUiThread {
                            initializing = false
                            initialized = true
                            prepare()
                        }
                    }
                } catch (error: RuntimeException) {
                    Log.w(TAG, "Could not initialize AdMob", error)
                    runOnUiThread {
                        initializing = false
                        scheduleRetry()
                    }
                }
            }
            return
        }

        loading = true
        val extras = Bundle().apply { putString("npa", "1") }
        val request = AdRequest.Builder()
            .addNetworkExtrasBundle(AdMobAdapter::class.java, extras)
            .build()
        try {
            InterstitialAd.load(
                this,
                getString(R.string.round_interstitial_ad_unit_id),
                request,
                object : InterstitialAdLoadCallback() {
                    override fun onAdLoaded(ad: InterstitialAd) {
                        loading = false
                        if (channel == null) return
                        readyAd = ad
                        loadedAt = SystemClock.elapsedRealtime()
                        Log.d(TAG, "Test interstitial ready")
                    }

                    override fun onAdFailedToLoad(error: LoadAdError) {
                        loading = false
                        Log.w(TAG, "Could not load test interstitial: ${error.message}")
                        scheduleRetry()
                    }
                },
            )
        } catch (error: RuntimeException) {
            loading = false
            Log.w(TAG, "Could not request test interstitial", error)
            scheduleRetry()
        }
    }

    private fun scheduleRetry() {
        if (!foreground || channel == null) return
        handler.removeCallbacks(retry)
        handler.postDelayed(retry, 15_000L)
    }

    private fun showIfReady(result: MethodChannel.Result) {
        val ad = currentAd()
        if (ad == null || showing != null || !hasWindowFocus() || !hasInternet()) {
            result.success(null)
            prepare()
            return
        }

        readyAd = null
        showing = result
        fun finish() {
            if (showing !== result) return
            showing = null
            result.success(null)
            prepare()
        }
        ad.fullScreenContentCallback = object : FullScreenContentCallback() {
            override fun onAdDismissedFullScreenContent() = finish()

            override fun onAdFailedToShowFullScreenContent(error: AdError) {
                Log.w(TAG, "Could not show test interstitial: ${error.message}")
                finish()
            }
        }
        try {
            ad.show(this)
        } catch (error: RuntimeException) {
            Log.w(TAG, "Could not open test interstitial", error)
            finish()
        }
    }

    private companion object {
        const val TAG = "RoundInterstitial"
    }
}

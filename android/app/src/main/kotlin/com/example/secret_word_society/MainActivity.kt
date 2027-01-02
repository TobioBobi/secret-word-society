package com.example.secret_word_society

import android.os.Bundle
import android.provider.Settings
import android.util.AtomicFile
import java.io.File
import java.util.UUID
import android.media.AudioManager
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

open class MainActivity : FlutterActivity() {
    private var resumed = false
    private var keepAwake = false
    private lateinit var sessionId: String
    private lateinit var sessionFile: AtomicFile
    private var canRestore = false

    private fun bootCount(): Int = Settings.Global.getInt(contentResolver, Settings.Global.BOOT_COUNT, -1)

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        outState.putString("swsSessionId", sessionId)
        outState.putInt("swsBootCount", bootCount())
    }

    private fun clearSession() {
        sessionFile.delete()
        canRestore = false
    }


    private fun updateKeepScreenOn() {
        if (resumed && keepAwake) {
            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        }
    }

    override fun onResume() {
        super.onResume()
        volumeControlStream = AudioManager.STREAM_MUSIC
        resumed = true
        RoundSignal.setForeground(true)
        updateKeepScreenOn()
    }

    override fun onPause() {
        resumed = false
        RoundSignal.setForeground(false)
        updateKeepScreenOn()
        super.onPause()
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        RoundSignal.setForeground(resumed && hasFocus)
        updateKeepScreenOn()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger,
            "secret_word_society/session").setMethodCallHandler { call, result ->
            when (call.method) {
                "load" -> {
                    if (!canRestore) {
                        result.success(null)
                    } else {
                        try {
                            if (File(noBackupFilesDir, "active-session.new").exists() ||
                                File(noBackupFilesDir, "active-session.bak").exists()) {
                                throw IllegalStateException("Interrupted session write")
                            }
                            val content = sessionFile.readFully().toString(Charsets.UTF_8)
                            val prefix = "$sessionId\n"
                            if (!content.startsWith(prefix)) throw IllegalStateException("Session mismatch")
                            canRestore = false
                            result.success(content.removePrefix(prefix))
                        } catch (_: Exception) {
                            clearSession()
                            result.error("session_restore", "Session could not be restored", null)
                        }
                    }
                }
                "save" -> {
                    try {
                        val output = sessionFile.startWrite()
                        try {
                            output.write(("$sessionId\n" + (call.arguments as String)).toByteArray(Charsets.UTF_8))
                            sessionFile.finishWrite(output)
                            result.success(null)
                        } catch (error: Exception) {
                            sessionFile.failWrite(output)
                            throw error
                        }
                    } catch (_: Exception) {
                        clearSession()
                        result.error("session_save", "Session could not be saved", null)
                    }
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger,
            "secret_word_society/round_signal").setMethodCallHandler { call, result ->
            when (call.method) {
                "keepAwake" -> {
                    keepAwake = call.argument<Boolean>("active") == true
                    updateKeepScreenOn()
                    result.success(null)
                }
                "arm" -> {
                    RoundSignal.arm(applicationContext, call.argument<String>("token")!!,
                        call.argument<Number>("deadlineMillis")!!.toLong())
                    updateKeepScreenOn()
                    result.success(null)
                }
                "finish" -> {
                    RoundSignal.finish(applicationContext, call.argument<String>("token"),
                        call.argument<Boolean>("audible") == true && hasWindowFocus())
                    updateKeepScreenOn()
                    result.success(null)
                }
                "cancel" -> {
                    RoundSignal.cancel()
                    updateKeepScreenOn()
                    result.success(null)
                }
                "prepareReveal" -> {
                    RoundSignal.prepareReveal(call.argument<String>("token")!!)
                    updateKeepScreenOn()
                    result.success(null)
                }
                "reveal" -> {
                    RoundSignal.reveal(applicationContext, call.argument<String>("token"),
                        call.argument<String>("winner"),
                        call.argument<Boolean>("audible") == true && hasWindowFocus()) {
                        updateKeepScreenOn()
                    }
                    updateKeepScreenOn()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        if (isFinishing) {
            RoundSignal.cancel()
            clearSession()
        }
        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        super.onDestroy()
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        sessionFile = AtomicFile(File(noBackupFilesDir, "active-session"))
        val previousId = savedInstanceState?.getString("swsSessionId")
        val boot = bootCount()
        canRestore = previousId != null && boot >= 0 && savedInstanceState?.getInt("swsBootCount", -1) == boot
        sessionId = if (canRestore) previousId!! else UUID.randomUUID().toString()
        if (!canRestore) {
            RoundSignal.cancel()
            clearSession()
        }
        // CameraX creates CAP<number>.jpg in this app's private cache. A killed
        // process cannot run Dart finally blocks; remove only our photo files
        // before a fresh session starts; leave unrelated cache entries intact.
        cacheDir.listFiles()?.forEach { file ->
            if (file.name.matches(Regex("CAP[0-9]+\\.jpg")) && file.isFile) {
                file.delete()
            } else if (file.name.startsWith("sws-photo-") && file.isDirectory) {
                val input = java.io.File(file, "face.jpg")
                input.delete()
                file.delete()
            }
        }
        super.onCreate(savedInstanceState)
    }
}

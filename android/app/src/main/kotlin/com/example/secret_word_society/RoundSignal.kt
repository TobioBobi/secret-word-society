package com.example.secret_word_society

import android.app.NotificationManager
import android.content.Context
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.os.SystemClock
import android.os.Handler
import android.os.Looper
import android.util.Log

/** Best-effort deadline while the process can run; no extra permissions. */
object RoundSignal {
    private var token: String? = null
    private var deadline = 0L
    private var consumed = false
    private var revealToken: String? = null
    private var player: MediaPlayer? = null
    private var foreground = false
    private val handler = Handler(Looper.getMainLooper())
    private var pending: Runnable? = null
    private const val TAG = "RoundSignal"

    fun setForeground(visible: Boolean) {
        if (visible && !foreground && token != null && SystemClock.elapsedRealtime() >= deadline && !consumed) {
            // Android may have suspended our process. Never replay a missed signal.
            consumed = true
            pending?.let(handler::removeCallbacks)
            pending = null
        }
        foreground = visible
    }

    fun arm(context: Context, roundToken: String, deadlineMillis: Long) {
        cancel()
        token = roundToken
        val delay = deadlineMillis - System.currentTimeMillis()
        deadline = SystemClock.elapsedRealtime() + delay
        if (delay <= 0) return
        consumed = false
        val task = Runnable { playTimer(context, roundToken) }
        pending = task
        handler.postDelayed(task, delay)
    }

    fun cancel() {
        pending?.let(handler::removeCallbacks)
        pending = null
        token = null
        revealToken = null
        consumed = true
        player?.release()
        player = null
    }

    private fun playTimer(context: Context, roundToken: String) {
        if (token != roundToken || consumed) return
        consumed = true
        pending?.let(handler::removeCallbacks)
        pending = null
        if (SystemClock.elapsedRealtime() - deadline > 2000) {
            Log.i(TAG, "expired")
            return
        }
        play(context, R.raw.round_end, "timer") {}
    }

    fun finish(context: Context, roundToken: String?, audible: Boolean) {
        if (roundToken == null || token != roundToken || consumed) return
        if (audible && foreground) {
            playTimer(context, roundToken)
        }
    }

    fun prepareReveal(roundToken: String) {
        cancel()
        revealToken = roundToken
    }

    fun reveal(context: Context, roundToken: String?, winner: String?, audible: Boolean,
               onPlaybackEnded: () -> Unit) {
        if (roundToken == null || revealToken != roundToken) return
        revealToken = null // Muted or interrupted reveals are consumed as well.
        if (!audible || !foreground) return
        val resource = when (winner) {
            "group" -> R.raw.group_win
            "imposter" -> R.raw.imposter_win
            else -> return
        }
        play(context, resource, winner, onPlaybackEnded)
    }

    private fun play(context: Context, resource: Int, kind: String, onPlaybackEnded: () -> Unit) {
        val audio = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
        val notifications = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (audio.ringerMode != AudioManager.RINGER_MODE_NORMAL ||
            audio.getStreamVolume(AudioManager.STREAM_MUSIC) == 0 ||
            notifications.currentInterruptionFilter != NotificationManager.INTERRUPTION_FILTER_ALL) {
            Log.i(TAG, "suppressed")
            return
        }
        try {
            val sound = MediaPlayer()
            player = sound
            sound.setAudioAttributes(AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_MEDIA)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build())
            context.resources.openRawResourceFd(resource).use { asset ->
                sound.setDataSource(asset.fileDescriptor, asset.startOffset, asset.length)
            }
            sound.setOnCompletionListener {
                release(it)
                Log.i(TAG, "completed:$kind")
                onPlaybackEnded()
            }
            sound.setOnErrorListener { media, _, _ ->
                release(media)
                onPlaybackEnded()
                true
            }
            sound.prepare()
            sound.start()
            Log.i(TAG, "played:$kind")
        } catch (_: Exception) {
            player?.let { release(it) }
            Log.w(TAG, "audio_unavailable")
        }
    }

    private fun release(sound: MediaPlayer) {
        if (player === sound) player = null
        sound.release()
    }
}

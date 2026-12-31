package com.perioxia.perioxia_crm

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.Ringtone
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.VibrationEffect
import android.os.Vibrator
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

private const val MICROPHONE_REQUEST = 4101

class MainActivity : FlutterActivity() {
    private var microphoneResult: MethodChannel.Result? = null
    private var ringtone: Ringtone? = null
    private val handler = Handler(Looper.getMainLooper())

    private val keepRinging = object : Runnable {
        override fun run() {
            val tone = ringtone ?: return
            if (!tone.isPlaying) tone.play()
            handler.postDelayed(this, 1000)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "perioxia/call")
            .setMethodCallHandler { call, result -> handle(call, result) }
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                // Answers once the user has; the softphone's web view cannot ask itself.
                "requestMicrophone" -> {
                    requestMicrophone(result)
                    return
                }
                "startRinging" -> startRinging()
                "stopRinging" -> stopRinging()
                "startCall" -> startCall(
                    call.argument<String>("title").orEmpty(),
                    call.argument<String>("text").orEmpty(),
                )
                "endCall" -> startService(
                    Intent(this, CallService::class.java).setAction(CallService.STOP),
                )
                "openSettings" -> startActivity(
                    Intent(
                        Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                        Uri.fromParts("package", packageName, null),
                    ),
                )
                else -> {
                    result.notImplemented()
                    return
                }
            }
            result.success(null)
        } catch (error: RuntimeException) {
            result.error(error.javaClass.simpleName, error.message, null)
        }
    }

    private fun granted(permission: String) =
        Build.VERSION.SDK_INT < 23 ||
            checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED

    private fun requestMicrophone(result: MethodChannel.Result) {
        if (granted(Manifest.permission.RECORD_AUDIO)) {
            result.success(true)
            return
        }
        if (microphoneResult != null) {
            result.error("busy", "The microphone permission is already being asked.", null)
            return
        }
        microphoneResult = result
        // The call still works if notifications are refused; only the microphone matters.
        val permissions = mutableListOf(Manifest.permission.RECORD_AUDIO)
        if (Build.VERSION.SDK_INT >= 33) permissions.add(Manifest.permission.POST_NOTIFICATIONS)
        requestPermissions(permissions.toTypedArray(), MICROPHONE_REQUEST)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != MICROPHONE_REQUEST) return
        microphoneResult?.success(granted(Manifest.permission.RECORD_AUDIO))
        microphoneResult = null
    }

    private fun startCall(title: String, text: String) {
        // Lets the call use a Bluetooth headset.
        if (Build.VERSION.SDK_INT >= 31 &&
            checkSelfPermission(Manifest.permission.BLUETOOTH_CONNECT) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            requestPermissions(arrayOf(Manifest.permission.BLUETOOTH_CONNECT), 0)
        }
        val service = Intent(this, CallService::class.java)
            .putExtra(CallService.TITLE, title)
            .putExtra(CallService.TEXT, text)
        if (Build.VERSION.SDK_INT >= 26) startForegroundService(service) else startService(service)
    }

    /** The phone's own ringtone; silent and vibrate modes are respected. */
    private fun startRinging() {
        stopRinging()
        val audio = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        if (audio.ringerMode == AudioManager.RINGER_MODE_SILENT) return
        vibrate()
        val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE) ?: return
        ringtone = RingtoneManager.getRingtone(this, uri)?.apply {
            audioAttributes = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_NOTIFICATION_RINGTONE)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
        }
        handler.post(keepRinging)
    }

    private fun stopRinging() {
        handler.removeCallbacks(keepRinging)
        ringtone?.stop()
        ringtone = null
        vibrator().cancel()
    }

    @Suppress("DEPRECATION")
    private fun vibrator() = getSystemService(Context.VIBRATOR_SERVICE) as Vibrator

    @Suppress("DEPRECATION")
    private fun vibrate() {
        val pattern = longArrayOf(0, 800, 1200)
        if (Build.VERSION.SDK_INT >= 26) {
            vibrator().vibrate(VibrationEffect.createWaveform(pattern, 0))
        } else {
            vibrator().vibrate(pattern, 0)
        }
    }

    override fun onDestroy() {
        stopRinging()
        stopService(Intent(this, CallService::class.java))
        super.onDestroy()
    }
}

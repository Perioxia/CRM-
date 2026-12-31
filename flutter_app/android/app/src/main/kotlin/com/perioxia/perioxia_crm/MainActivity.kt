package com.perioxia.perioxia_crm

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

private const val MICROPHONE_REQUEST = 4101

class MainActivity : FlutterActivity() {
    private var microphoneResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "perioxia/softphone")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "requestMicrophone" -> requestMicrophone(result)
                    "startCallService" -> {
                        startCallService(call.arguments<Map<String, String>>()!!)
                        result.success(null)
                    }
                    "stopCallService" -> {
                        stopService(Intent(this, CallService::class.java))
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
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

    // Only called while the activity is in front, so a plain start is allowed, and
    // a call that ends at once cannot miss the startForegroundService deadline.
    private fun startCallService(words: Map<String, String>) {
        val intent = Intent(this, CallService::class.java)
        words.forEach { (key, value) -> intent.putExtra(key, value) }
        startService(intent)
    }
}

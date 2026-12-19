package dev.prism.lumen

import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/// Canal das ferramentas de sono do sistema: detecção de sono do Google e
/// modo Hora de dormir (Android 15+). Não lê Health Connect nem Samsung
/// Health; sono medido continua pela ponte de saúde.
class SleepSignalsBridge(
    private val activity: MainActivity,
) : MethodChannel.MethodCallHandler {
    fun register(messenger: BinaryMessenger) {
        val created = MethodChannel(messenger, CHANNEL)
        created.setMethodCallHandler(this)
        channel = created
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "status" -> result.success(status())
            "takeInbox" -> result.success(
                mapOf("signals" to SleepSignalStore.take(activity)),
            )
            "setSleepDetection" -> setSleepDetection(
                call.argument<Boolean>("enabled") == true,
                result,
            )
            "configureBedtimeMode" -> {
                if (Build.VERSION.SDK_INT < 35) {
                    result.success("failed")
                    return
                }
                result.success(
                    BedtimeMode.configure(
                        activity,
                        call.argument<Boolean>("enabled") == true,
                        call.argument<String>("sleepTime"),
                        call.argument<String>("wakeTime"),
                        call.argument<String>("name") ?: "Lumen",
                    ),
                )
            }
            "openPolicyAccess" -> result.success(openPolicyAccess())
            else -> result.notImplemented()
        }
    }

    private fun status(): Map<String, Any> {
        val prefs = SleepSignalStore.prefs(activity)
        val modes = Build.VERSION.SDK_INT >= 35
        return mapOf(
            "platform" to "android",
            "sleepDetectionAvailable" to SleepDetection.isAvailable(activity),
            "sleepDetectionPermission" to SleepDetection.hasPermission(activity),
            "sleepDetectionEnabled" to
                prefs.getBoolean(SleepSignalStore.DETECTION_ENABLED, false),
            "bedtimeModeSupported" to modes,
            "bedtimeModeAccess" to (modes && BedtimeMode.hasAccess(activity)),
            "bedtimeModeEnabled" to (modes && BedtimeMode.isEnabled(activity)),
        )
    }

    private fun setSleepDetection(enabled: Boolean, result: MethodChannel.Result) {
        val prefs = SleepSignalStore.prefs(activity)
        if (!enabled) {
            SleepDetection.unsubscribe(activity)
            prefs.edit().putBoolean(SleepSignalStore.DETECTION_ENABLED, false).commit()
            result.success(true)
            return
        }
        activity.requestActivityRecognition { granted ->
            if (!granted) {
                result.success(false)
                return@requestActivityRecognition
            }
            SleepDetection.subscribe(activity) { ok ->
                prefs.edit().putBoolean(SleepSignalStore.DETECTION_ENABLED, ok).commit()
                result.success(ok)
            }
        }
    }

    private fun openPolicyAccess(): Boolean {
        return try {
            activity.startActivity(
                Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            )
            true
        } catch (_: Exception) {
            false
        }
    }

    companion object {
        const val CHANNEL = "dev.prism.lumen/sleep_signals"

        @Volatile
        private var channel: MethodChannel? = null

        /// Sinal novo com o app aberto: o Dart busca a caixa de entrada.
        fun notifyDart() {
            Handler(Looper.getMainLooper()).post {
                channel?.invokeMethod("signalsChanged", null)
            }
        }
    }
}

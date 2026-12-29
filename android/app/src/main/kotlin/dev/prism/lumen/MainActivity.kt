package dev.prism.lumen

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.activity.result.contract.ActivityResultContracts
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private var pendingCalendarResult: MethodChannel.Result? = null

    private val calendarPermissionLauncher = registerForActivityResult(
        ActivityResultContracts.RequestMultiplePermissions(),
    ) { grants ->
        val ok = grants[Manifest.permission.READ_CALENDAR] == true &&
            grants[Manifest.permission.WRITE_CALENDAR] == true
        pendingCalendarResult?.success(ok)
        pendingCalendarResult = null
    }

    private var pendingActivityRecognition: ((Boolean) -> Unit)? = null

    private val activityRecognitionLauncher = registerForActivityResult(
        ActivityResultContracts.RequestPermission(),
    ) { granted ->
        pendingActivityRecognition?.invoke(granted)
        pendingActivityRecognition = null
    }

    /// Permissão "Atividade física" para a detecção de sono (Android 10+;
    /// abaixo disso ela vem na instalação).
    fun requestActivityRecognition(onResult: (Boolean) -> Unit) {
        if (SleepDetection.hasPermission(this)) {
            onResult(true)
            return
        }
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q ||
            pendingActivityRecognition != null
        ) {
            onResult(false)
            return
        }
        pendingActivityRecognition = onResult
        activityRecognitionLauncher.launch(Manifest.permission.ACTIVITY_RECOGNITION)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        CalendarBridge(this) { result ->
            val read = ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.READ_CALENDAR,
            ) == PackageManager.PERMISSION_GRANTED
            val write = ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.WRITE_CALENDAR,
            ) == PackageManager.PERMISSION_GRANTED
            if (read && write) {
                result.success(true)
            } else if (pendingCalendarResult != null) {
                result.success(false)
            } else {
                pendingCalendarResult = result
                calendarPermissionLauncher.launch(
                    arrayOf(
                        Manifest.permission.READ_CALENDAR,
                        Manifest.permission.WRITE_CALENDAR,
                    ),
                )
            }
        }.register(flutterEngine.dartExecutor.binaryMessenger)
        SystemSettingsBridge(this).register(flutterEngine.dartExecutor.binaryMessenger)
        SamsungHealthBridge(this).register(flutterEngine.dartExecutor.binaryMessenger)
        SleepSignalsBridge(this).register(flutterEngine.dartExecutor.binaryMessenger)
        ExitWidgetBridge(this).register(flutterEngine.dartExecutor.binaryMessenger)
        ExitWidgetBridge.handle(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        ExitWidgetBridge.handle(intent)
    }
}

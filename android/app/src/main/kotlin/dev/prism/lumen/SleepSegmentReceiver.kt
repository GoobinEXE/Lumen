package dev.prism.lumen

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import com.google.android.gms.location.SleepSegmentEvent

/// Recebe os trechos de sono do Play Services e, depois de um reinício ou de
/// uma atualização do app, refaz o pedido de detecção e os horários do modo
/// Hora de dormir.
class SleepSegmentReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED -> {
                if (Build.VERSION.SDK_INT >= 35) BedtimeMode.scheduleAlarms(context)
                val prefs = SleepSignalStore.prefs(context)
                if (!prefs.getBoolean(SleepSignalStore.DETECTION_ENABLED, false)) return
                val pending = goAsync()
                SleepDetection.subscribe(context) { pending.finish() }
                return
            }
        }
        if (!SleepSegmentEvent.hasEvents(intent)) return
        for (event in SleepSegmentEvent.extractEvents(intent)) {
            if (event.status != SleepSegmentEvent.STATUS_SUCCESSFUL) continue
            SleepSignalStore.appendSegment(
                context,
                "androidSleepDetection",
                event.startTimeMillis,
                event.endTimeMillis,
            )
        }
    }
}

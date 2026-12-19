package dev.prism.lumen

import android.Manifest
import android.annotation.SuppressLint
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.content.ContextCompat
import com.google.android.gms.common.ConnectionResult
import com.google.android.gms.common.GoogleApiAvailability
import com.google.android.gms.location.ActivityRecognition
import com.google.android.gms.location.SleepSegmentRequest

/// Detecção de sono do Google Play Services (Sleep API). O Play Services
/// entrega trechos de sono ao [SleepSegmentReceiver], também com o app
/// fechado. O pedido some quando o aparelho reinicia; o receiver refaz.
object SleepDetection {
    const val ACTION_SLEEP = "dev.prism.lumen.SLEEP_SEGMENTS"
    private const val REQUEST_CODE = 7101

    fun isAvailable(context: Context): Boolean =
        GoogleApiAvailability.getInstance()
            .isGooglePlayServicesAvailable(context) == ConnectionResult.SUCCESS

    fun hasPermission(context: Context): Boolean {
        val permission = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            Manifest.permission.ACTIVITY_RECOGNITION
        } else {
            "com.google.android.gms.permission.ACTIVITY_RECOGNITION"
        }
        return ContextCompat.checkSelfPermission(context, permission) ==
            PackageManager.PERMISSION_GRANTED
    }

    private fun pendingIntent(context: Context): PendingIntent {
        val intent = Intent(context, SleepSegmentReceiver::class.java)
            .setAction(ACTION_SLEEP)
        // O Play Services preenche os eventos no intent: precisa ser mutável.
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                PendingIntent.FLAG_MUTABLE
            } else {
                0
            }
        return PendingIntent.getBroadcast(context, REQUEST_CODE, intent, flags)
    }

    @SuppressLint("MissingPermission")
    fun subscribe(context: Context, onDone: (Boolean) -> Unit) {
        if (!hasPermission(context) || !isAvailable(context)) {
            onDone(false)
            return
        }
        try {
            ActivityRecognition.getClient(context)
                .requestSleepSegmentUpdates(
                    pendingIntent(context),
                    SleepSegmentRequest(SleepSegmentRequest.SEGMENT_EVENTS_ONLY),
                )
                .addOnSuccessListener { onDone(true) }
                .addOnFailureListener { onDone(false) }
        } catch (_: Exception) {
            onDone(false)
        }
    }

    @SuppressLint("MissingPermission")
    fun unsubscribe(context: Context) {
        try {
            ActivityRecognition.getClient(context)
                .removeSleepSegmentUpdates(pendingIntent(context))
        } catch (_: Exception) {
        }
    }
}

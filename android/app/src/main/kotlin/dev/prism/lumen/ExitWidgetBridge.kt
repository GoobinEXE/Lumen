package dev.prism.lumen

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/// Canal do app com o widget "Cadê minhas coisas?". O Dart manda o estado
/// pronto e confirma os toques que já aplicou (ver [ExitWidgetStore]).
class ExitWidgetBridge(private val context: Context) : MethodChannel.MethodCallHandler {
    fun register(messenger: BinaryMessenger) {
        val created = MethodChannel(messenger, CHANNEL)
        created.setMethodCallHandler(this)
        channel = created
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "status" -> result.success(
                mapOf(
                    "platform" to "android",
                    "canPin" to (manager()?.isRequestPinAppWidgetSupported == true),
                ),
            )
            "readInbox" -> {
                result.success(
                    mapOf(
                        "taps" to ExitWidgetStore.pendingTaps(context),
                        "openDay" to opensDay,
                    ),
                )
                opensDay = false
            }
            "update" -> {
                val snapshot = call.argument<String>("snapshot")
                val saved = snapshot != null &&
                    ExitWidgetStore.save(context, snapshot, call.argument<Int>("ack") ?: 0)
                if (saved) ExitWidgetProvider.updateAll(context)
                result.success(saved)
            }
            "requestPin" -> result.success(requestPin())
            else -> result.notImplemented()
        }
    }

    private fun manager(): AppWidgetManager? = AppWidgetManager.getInstance(context)

    private fun requestPin(): Boolean {
        val manager = manager() ?: return false
        if (!manager.isRequestPinAppWidgetSupported) return false
        val preview = ExitWidgetRenderer(context, ExitWidgetStore.model(context)).draw(250, 150)
        return try {
            manager.requestPinAppWidget(
                ExitWidgetProvider.component(context),
                Bundle().apply {
                    putParcelable(AppWidgetManager.EXTRA_APPWIDGET_PREVIEW, preview)
                },
                null,
            )
        } catch (_: IllegalStateException) {
            // O pedido só vale com o app na frente.
            false
        }
    }

    companion object {
        const val CHANNEL = "dev.prism.lumen/widgets"
        const val ACTION_OPEN_DAY = "dev.prism.lumen.OPEN_DAY"

        @Volatile
        private var channel: MethodChannel? = null

        @Volatile
        private var opensDay = false

        /// Toque com o app aberto: o Dart busca a fila.
        fun notifyDart() {
            Handler(Looper.getMainLooper()).post {
                channel?.invokeMethod("exitWidgetChanged", null)
            }
        }

        /// Toque fora dos itens. Reabrir pelos recentes repete o intent antigo
        /// e não conta como toque.
        fun handle(intent: Intent?) {
            if (intent?.action != ACTION_OPEN_DAY) return
            intent.action = Intent.ACTION_MAIN
            if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return
            opensDay = true
            notifyDart()
        }
    }
}

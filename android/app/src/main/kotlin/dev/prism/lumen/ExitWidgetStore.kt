package dev.prism.lumen

import android.content.Context
import android.content.SharedPreferences
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar

/// Um item como o widget mostra.
data class ExitWidgetItem(
    val id: String,
    val label: String,
    val checked: Boolean,
    val changedAt: Long,
)

/// O que o widget mostra num instante. [resetAt] é quando as marcações deixam
/// de valer.
data class ExitWidgetModel(
    val title: String,
    val counts: List<String>,
    val checkedLabel: String,
    val uncheckedLabel: String,
    val items: List<ExitWidgetItem>,
    val resetAt: Long,
) {
    val checkedCount: Int get() = items.count { it.checked }
    val allChecked: Boolean get() = items.isNotEmpty() && checkedCount == items.size
    val countText: String
        get() = counts.getOrNull(checkedCount) ?: "$checkedCount/${items.size}"
}

/// Memória do widget "Cadê minhas coisas?", fora do SharedPreferences do
/// Flutter (que tem cache próprio). O Dart grava o estado e até que toque já
/// aplicou (`ack`); o widget guarda a fila de toques. O que se vê é o estado
/// mais os toques ainda não confirmados. Mesma regra do ExitWidgetStore.swift.
object ExitWidgetStore {
    private const val PREFS = "lumen_exit_widget"
    private const val SNAPSHOT = "snapshot"
    private const val ACK = "ack"
    private const val TAPS = "taps"
    private const val LAST_SEQ = "lastSeq"
    private const val MAX_TAPS = 200
    private const val DEFAULT_CUTOFF_MINUTES = 5 * 60

    private val lock = Any()

    private fun prefs(context: Context): SharedPreferences =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun save(context: Context, snapshot: String, ack: Int): Boolean {
        try {
            JSONObject(snapshot).getJSONArray("items")
        } catch (_: Exception) {
            return false
        }
        synchronized(lock) {
            val prefs = prefs(context)
            val confirmed = maxOf(ack, prefs.getInt(ACK, 0))
            val kept = JSONArray()
            for (tap in readTaps(prefs)) if (tap.getInt("seq") > confirmed) kept.put(tap)
            return prefs.edit()
                .putString(SNAPSHOT, snapshot)
                .putInt(ACK, confirmed)
                .putString(TAPS, kept.toString())
                .commit()
        }
    }

    /// Toques que o Dart ainda não confirmou, em ordem.
    fun pendingTaps(context: Context): List<Map<String, Any>> = synchronized(lock) {
        pending(prefs(context)).map { tap ->
            mapOf(
                "seq" to tap.getInt("seq"),
                "item" to tap.getString("item"),
                "checked" to tap.getBoolean("checked"),
                "at" to tap.getLong("at"),
            )
        }
    }

    /// Inverte o que a pessoa está vendo e guarda o resultado com a hora.
    fun toggle(context: Context, id: String, now: Long = System.currentTimeMillis()) {
        synchronized(lock) {
            val item = model(context, now).items.firstOrNull { it.id == id } ?: return
            val prefs = prefs(context)
            val pending = pending(prefs)
            val seq = maxOf(
                prefs.getInt(LAST_SEQ, 0),
                prefs.getInt(ACK, 0),
                pending.lastOrNull()?.getInt("seq") ?: 0,
            ) + 1
            val taps = JSONArray()
            pending.takeLast(MAX_TAPS - 1).forEach { taps.put(it) }
            taps.put(
                JSONObject()
                    .put("seq", seq)
                    .put("item", id)
                    .put("checked", !item.checked)
                    // Se o relógio voltou, a hora continua depois da última mudança.
                    .put("at", maxOf(now, item.changedAt + 1)),
            )
            prefs.edit().putInt(LAST_SEQ, seq).putString(TAPS, taps.toString()).commit()
        }
    }

    fun model(context: Context, now: Long = System.currentTimeMillis()): ExitWidgetModel =
        synchronized(lock) {
            val prefs = prefs(context)
            val base = readSnapshot(prefs) ?: fallback(context)
            val resetAt = base.optLong("resetAt")
            val sameDay = now < resetAt
            val start: Long
            val end: Long
            if (sameDay) {
                start = base.optLong("dayStart")
                end = resetAt
            } else {
                val window = cutoffWindow(
                    now,
                    base.optInt("cutoffMinutes", DEFAULT_CUTOFF_MINUTES),
                )
                start = maxOf(window.first, resetAt)
                end = window.second
            }
            val raw = base.getJSONArray("items")
            val items = (0 until raw.length()).map { index ->
                val item = raw.getJSONObject(index)
                ExitWidgetItem(
                    id = item.getString("id"),
                    label = item.getString("label"),
                    checked = sameDay && item.optBoolean("checked"),
                    changedAt = if (sameDay) item.optLong("changedAt") else 0,
                )
            }.toMutableList()
            for (tap in pending(prefs)) {
                val at = tap.getLong("at")
                val index = items.indexOfFirst { it.id == tap.getString("item") }
                if (index < 0 || at < start || at >= end || at <= items[index].changedAt) continue
                items[index] = items[index].copy(
                    checked = tap.getBoolean("checked"),
                    changedAt = at,
                )
            }
            val counts = base.getJSONArray("counts")
            ExitWidgetModel(
                title = base.getString("title"),
                counts = (0 until counts.length()).map { counts.getString(it) },
                checkedLabel = base.getString("checkedLabel"),
                uncheckedLabel = base.getString("uncheckedLabel"),
                items = items,
                resetAt = end,
            )
        }

    private fun pending(prefs: SharedPreferences): List<JSONObject> {
        val ack = prefs.getInt(ACK, 0)
        return readTaps(prefs).filter { it.getInt("seq") > ack }.sortedBy { it.getInt("seq") }
    }

    private fun readTaps(prefs: SharedPreferences): List<JSONObject> {
        val array = try {
            JSONArray(prefs.getString(TAPS, "[]"))
        } catch (_: Exception) {
            return emptyList()
        }
        return (0 until array.length()).mapNotNull { array.optJSONObject(it) }
    }

    private fun readSnapshot(prefs: SharedPreferences): JSONObject? = try {
        prefs.getString(SNAPSHOT, null)?.let { JSONObject(it) }
    } catch (_: Exception) {
        null
    }

    /// Dia de relógio em volta de [now], de um corte ao outro.
    private fun cutoffWindow(now: Long, minutes: Int): Pair<Long, Long> {
        fun cutoff(dayOffset: Int): Long = Calendar.getInstance().apply {
            timeInMillis = now
            add(Calendar.DAY_OF_MONTH, dayOffset)
            set(Calendar.HOUR_OF_DAY, minutes / 60)
            set(Calendar.MINUTE, minutes % 60)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }.timeInMillis
        val today = cutoff(0)
        return if (now < today) cutoff(-1) to today else today to cutoff(1)
    }

    /// Textos do próprio aparelho, para o widget adicionado antes de o app
    /// abrir. Mesma ordem do app.
    private fun fallback(context: Context): JSONObject {
        val labels = listOf(
            "keys" to R.string.exit_widget_keys,
            "wallet" to R.string.exit_widget_wallet,
            "phone" to R.string.exit_widget_phone,
            "headphones" to R.string.exit_widget_headphones,
            "medication" to R.string.exit_widget_medication,
            "glasses" to R.string.exit_widget_glasses,
        )
        val items = JSONArray()
        for ((id, label) in labels) {
            items.put(JSONObject().put("id", id).put("label", context.getString(label)))
        }
        val counts = JSONArray()
        for (count in labels.indices) {
            counts.put(context.getString(R.string.exit_widget_count, count, labels.size))
        }
        counts.put(context.getString(R.string.exit_widget_all_set))
        return JSONObject()
            .put("title", context.getString(R.string.exit_widget_title))
            .put("counts", counts)
            .put("checkedLabel", context.getString(R.string.exit_widget_checked))
            .put("uncheckedLabel", context.getString(R.string.exit_widget_unchecked))
            .put("items", items)
    }
}

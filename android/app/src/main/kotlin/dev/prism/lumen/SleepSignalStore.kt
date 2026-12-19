package dev.prism.lumen

import android.content.Context
import android.content.SharedPreferences
import org.json.JSONArray
import org.json.JSONObject

/// Caixa de entrada dos sinais de sono que chegam com o app fechado (detecção
/// de sono do Google). O Dart busca e esvazia pelo canal
/// `dev.prism.lumen/sleep_signals`. Também guarda o que precisa sobreviver a
/// um reinício do aparelho (detecção ligada, modo Hora de dormir).
object SleepSignalStore {
    private const val PREFS = "lumen_sleep_signals"
    private const val INBOX = "inbox"
    private const val MAX_SIGNALS = 100

    const val DETECTION_ENABLED = "detectionEnabled"
    const val BEDTIME_ENABLED = "bedtimeEnabled"
    const val SLEEP_TIME = "sleepTime"
    const val WAKE_TIME = "wakeTime"
    const val RULE_ID = "ruleId"
    const val MODE_NAME = "modeName"

    private val lock = Any()

    fun prefs(context: Context): SharedPreferences =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun appendSegment(context: Context, source: String, start: Long, end: Long) {
        synchronized(lock) {
            val prefs = prefs(context)
            val current = try {
                JSONArray(prefs.getString(INBOX, "[]"))
            } catch (_: Exception) {
                JSONArray()
            }
            current.put(
                JSONObject()
                    .put("source", source)
                    .put("kind", "segment")
                    .put("start", start)
                    .put("end", end),
            )
            val kept = JSONArray()
            val from = maxOf(0, current.length() - MAX_SIGNALS)
            for (i in from until current.length()) kept.put(current.get(i))
            prefs.edit().putString(INBOX, kept.toString()).commit()
        }
        SleepSignalsBridge.notifyDart()
    }

    fun take(context: Context): List<Map<String, Any>> {
        synchronized(lock) {
            val prefs = prefs(context)
            val raw = prefs.getString(INBOX, null) ?: return emptyList()
            prefs.edit().remove(INBOX).commit()
            val list = try {
                JSONArray(raw)
            } catch (_: Exception) {
                return emptyList()
            }
            val result = mutableListOf<Map<String, Any>>()
            for (i in 0 until list.length()) {
                val item = list.optJSONObject(i) ?: continue
                val map = mutableMapOf<String, Any>()
                for (key in item.keys()) map[key] = item.get(key)
                result.add(map)
            }
            return result
        }
    }
}

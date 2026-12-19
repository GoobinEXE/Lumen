package dev.prism.lumen

import android.app.AlarmManager
import android.app.AutomaticZenRule
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.service.notification.Condition
import android.service.notification.ZenDeviceEffects
import android.service.notification.ZenPolicy
import androidx.annotation.RequiresApi
import java.util.Calendar

/// Modo "Hora de dormir" do Lumen (API de Modos, Android 15+). O tipo
/// "hora de dormir" do sistema é reservado ao Bem-estar digital, então o
/// Lumen cria um modo de horário próprio: liga na hora de dormir do Perfil e
/// desliga na hora de acordar, com Não perturbe, tons de cinza, papel de
/// parede escurecido e tema escuro. Pede o acesso "Não perturbe".
@RequiresApi(35)
object BedtimeMode {
    private const val ACTION_START = "dev.prism.lumen.BEDTIME_START"
    private const val ACTION_END = "dev.prism.lumen.BEDTIME_END"
    private const val START_CODE = 7201
    private const val END_CODE = 7202
    private val conditionId: Uri = Uri.parse("condition://dev.prism.lumen/bedtime")

    private fun notifications(context: Context): NotificationManager =
        context.getSystemService(NotificationManager::class.java)

    fun hasAccess(context: Context): Boolean =
        notifications(context).isNotificationPolicyAccessGranted

    fun isEnabled(context: Context): Boolean {
        val prefs = SleepSignalStore.prefs(context)
        if (!prefs.getBoolean(SleepSignalStore.BEDTIME_ENABLED, false)) return false
        val id = prefs.getString(SleepSignalStore.RULE_ID, null) ?: return false
        return try {
            notifications(context).getAutomaticZenRule(id) != null
        } catch (_: Exception) {
            false
        }
    }

    /// Cria, atualiza ou tira o modo. Devolve o nome de `BedtimeModeResult`
    /// do Dart.
    fun configure(
        context: Context,
        enabled: Boolean,
        sleepTime: String?,
        wakeTime: String?,
        name: String,
    ): String {
        if (!enabled) {
            disable(context)
            return "disabled"
        }
        if (parse(sleepTime) == null || parse(wakeTime) == null) return "needsTimes"
        if (!hasAccess(context)) return "needsAccess"
        return try {
            val prefs = SleepSignalStore.prefs(context)
            val manager = notifications(context)
            val rule = buildRule(context, name, sleepTime!!, wakeTime!!)
            val stored = prefs.getString(SleepSignalStore.RULE_ID, null)
            val id = if (stored != null && manager.getAutomaticZenRule(stored) != null) {
                manager.updateAutomaticZenRule(stored, rule)
                stored
            } else {
                manager.addAutomaticZenRule(rule)
            }
            prefs.edit()
                .putBoolean(SleepSignalStore.BEDTIME_ENABLED, true)
                .putString(SleepSignalStore.SLEEP_TIME, sleepTime)
                .putString(SleepSignalStore.WAKE_TIME, wakeTime)
                .putString(SleepSignalStore.RULE_ID, id)
                .putString(SleepSignalStore.MODE_NAME, name)
                .commit()
            // Ligado dentro da janela (dormir 23:00, agora 23:30): já ativa.
            val now = System.currentTimeMillis()
            setActive(context, next(wakeTime, now)!! < next(sleepTime, now)!!)
            scheduleAlarms(context)
            "enabled"
        } catch (_: Exception) {
            "failed"
        }
    }

    private fun buildRule(
        context: Context,
        name: String,
        sleepTime: String,
        wakeTime: String,
    ): AutomaticZenRule {
        val effects = ZenDeviceEffects.Builder()
            .setShouldDisplayGrayscale(true)
            .setShouldDimWallpaper(true)
            .setShouldUseNightMode(true)
            .build()
        // Alarme passa (despertador e remédio no nível Alarme); chamada só
        // de favoritos e de quem liga duas vezes.
        val policy = ZenPolicy.Builder()
            .allowAlarms(true)
            .allowCalls(ZenPolicy.PEOPLE_TYPE_STARRED)
            .allowRepeatCallers(true)
            .allowMessages(ZenPolicy.PEOPLE_TYPE_NONE)
            .allowConversations(ZenPolicy.CONVERSATION_SENDERS_NONE)
            .allowMedia(true)
            .allowSystem(false)
            .allowReminders(false)
            .allowEvents(false)
            .build()
        return AutomaticZenRule.Builder(name, conditionId)
            .setType(AutomaticZenRule.TYPE_SCHEDULE_TIME)
            .setConfigurationActivity(ComponentName(context, MainActivity::class.java))
            .setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_PRIORITY)
            .setZenPolicy(policy)
            .setDeviceEffects(effects)
            .setTriggerDescription("$sleepTime – $wakeTime")
            .setManualInvocationAllowed(true)
            .setEnabled(true)
            .build()
    }

    private fun disable(context: Context) {
        val prefs = SleepSignalStore.prefs(context)
        val id = prefs.getString(SleepSignalStore.RULE_ID, null)
        if (id != null) {
            try {
                notifications(context).removeAutomaticZenRule(id)
            } catch (_: Exception) {
            }
        }
        cancelAlarms(context)
        prefs.edit()
            .putBoolean(SleepSignalStore.BEDTIME_ENABLED, false)
            .remove(SleepSignalStore.RULE_ID)
            .commit()
    }

    fun setActive(context: Context, active: Boolean) {
        val prefs = SleepSignalStore.prefs(context)
        val id = prefs.getString(SleepSignalStore.RULE_ID, null) ?: return
        if (!hasAccess(context)) return
        val name = prefs.getString(SleepSignalStore.MODE_NAME, null) ?: "Lumen"
        try {
            notifications(context).setAutomaticZenRuleState(
                id,
                Condition(
                    conditionId,
                    name,
                    if (active) Condition.STATE_TRUE else Condition.STATE_FALSE,
                    Condition.SOURCE_SCHEDULE,
                ),
            )
        } catch (_: Exception) {
        }
    }

    /// Agenda o próximo liga e o próximo desliga. Roda ao configurar, a
    /// cada alarme e depois de reiniciar o aparelho.
    fun scheduleAlarms(context: Context) {
        val prefs = SleepSignalStore.prefs(context)
        if (!isEnabled(context)) {
            cancelAlarms(context)
            return
        }
        val sleep = prefs.getString(SleepSignalStore.SLEEP_TIME, null)
        val wake = prefs.getString(SleepSignalStore.WAKE_TIME, null)
        val now = System.currentTimeMillis()
        schedule(context, ACTION_START, START_CODE, next(sleep, now) ?: return)
        schedule(context, ACTION_END, END_CODE, next(wake, now) ?: return)
    }

    private fun alarmIntent(context: Context, action: String, code: Int): PendingIntent =
        PendingIntent.getBroadcast(
            context,
            code,
            Intent(context, BedtimeModeReceiver::class.java).setAction(action),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

    private fun schedule(context: Context, action: String, code: Int, at: Long) {
        val alarms = context.getSystemService(AlarmManager::class.java)
        val intent = alarmIntent(context, action, code)
        if (alarms.canScheduleExactAlarms()) {
            alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, intent)
        } else {
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, intent)
        }
    }

    private fun cancelAlarms(context: Context) {
        val alarms = context.getSystemService(AlarmManager::class.java)
        alarms.cancel(alarmIntent(context, ACTION_START, START_CODE))
        alarms.cancel(alarmIntent(context, ACTION_END, END_CODE))
    }

    fun handle(context: Context, action: String?) {
        when (action) {
            ACTION_START -> setActive(context, true)
            ACTION_END -> setActive(context, false)
            else -> return
        }
        scheduleAlarms(context)
    }

    private fun parse(hhmm: String?): Pair<Int, Int>? {
        val match = Regex("^([01]\\d|2[0-3]):([0-5]\\d)$").find(hhmm ?: return null)
            ?: return null
        return match.groupValues[1].toInt() to match.groupValues[2].toInt()
    }

    /// Próxima vez que o relógio marca [hhmm] depois de [now].
    private fun next(hhmm: String?, now: Long): Long? {
        val (hour, minute) = parse(hhmm) ?: return null
        val calendar = Calendar.getInstance().apply {
            timeInMillis = now
            set(Calendar.HOUR_OF_DAY, hour)
            set(Calendar.MINUTE, minute)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        if (calendar.timeInMillis <= now) calendar.add(Calendar.DAY_OF_YEAR, 1)
        return calendar.timeInMillis
    }
}

/// Alarmes de liga e desliga do modo Hora de dormir.
class BedtimeModeReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (android.os.Build.VERSION.SDK_INT < 35) return
        BedtimeMode.handle(context, intent.action)
    }
}

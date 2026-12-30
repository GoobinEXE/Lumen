package dev.prism.lumen

import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.util.Log
import com.samsung.android.sdk.health.data.HealthDataService
import com.samsung.android.sdk.health.data.HealthDataStore
import com.samsung.android.sdk.health.data.data.HealthDataPoint
import com.samsung.android.sdk.health.data.data.UserDataPoint
import com.samsung.android.sdk.health.data.error.ErrorCode
import com.samsung.android.sdk.health.data.error.HealthDataException
import com.samsung.android.sdk.health.data.error.ResolvablePlatformException
import com.samsung.android.sdk.health.data.permission.AccessType
import com.samsung.android.sdk.health.data.permission.Permission
import com.samsung.android.sdk.health.data.request.DataType
import com.samsung.android.sdk.health.data.request.DataTypes
import com.samsung.android.sdk.health.data.request.LocalDateFilter
import com.samsung.android.sdk.health.data.request.LocalDateGroup
import com.samsung.android.sdk.health.data.request.LocalDateGroupUnit
import com.samsung.android.sdk.health.data.request.LocalTimeFilter
import com.samsung.android.sdk.health.data.request.LocalTimeGroup
import com.samsung.android.sdk.health.data.request.LocalTimeGroupUnit
import com.samsung.android.sdk.health.data.request.Ordering
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.ZoneId
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import kotlinx.coroutines.withTimeoutOrNull

/**
 * Ponte Samsung Health (Samsung Health Data SDK 1.1.0, AAR em `libs/`).
 *
 * Só leitura: sono com estágios, passos, exercício e perfil. Gravar no
 * Samsung Health exige a parceria da Samsung, então água e atenção plena
 * seguem pelo Health Connect (fallback do facade em Dart).
 *
 * Sem parceria aprovada, a leitura só funciona com o developer mode do
 * Samsung Health ligado no aparelho de teste.
 */
class SamsungHealthBridge(
    private val activity: MainActivity,
) : MethodChannel.MethodCallHandler {

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    private var lastStatus = STATUS_UNKNOWN
    private var lastErrorCode: Int? = null
    private var lastErrorMessage: String? = null
    private var lastResolvable: ResolvablePlatformException? = null
    private var lastConnectMs: Long? = null

    fun register(messenger: BinaryMessenger) {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "isAvailable" -> result.success(isSamsungHealthInstalled())
            "isSdkLinked" -> result.success(isSdkLinked())
            "status" -> result.success(lastStatus)
            "resolveError" -> result.success(resolveOrOpen())
            "diagnostics" -> result.success(diagnostics())
            "connect" -> launch(result) {
                connect(
                    timeoutMs = call.argument<Number>("timeoutMs")?.toLong()
                        ?: CONNECT_TIMEOUT_MS,
                    force = call.argument<Boolean>("force") ?: false,
                )
            }
            "requestPermissions" -> launch(result) { requestPermissions() }
            "hasPermissions" -> launch(result) { hasPermissions() }
            "readSleep" -> launch(result) { readSleep(call.argument<Int>("days") ?: 7) }
            "readRecovery" -> launch(result) { readRecovery(call.argument<Int>("days") ?: 14) }
            "readDemographics" -> launch(result) { readDemographics() }
            // Escrita pede a parceria Samsung; o Dart grava no Health Connect.
            "writeWater" -> result.success(false)
            "writeMindfulnessExercise" -> result.success(false)
            else -> result.notImplemented()
        }
    }

    private fun launch(result: MethodChannel.Result, block: suspend () -> Any?) {
        scope.launch {
            val value = try {
                // Leitura que trava vira resposta vazia; o Dart cai no Health Connect.
                withTimeoutOrNull(CALL_TIMEOUT_MS) { block() }
            } catch (e: Exception) {
                Log.w(TAG, "Samsung Health falhou", e)
                null
            }
            result.success(value)
        }
    }

    // ---- disponibilidade -------------------------------------------------

    private fun isSamsungHealthInstalled(): Boolean = packageVersion(SAMSUNG_HEALTH_PACKAGE) != null

    /** Versão instalada do pacote, ou null quando o sistema não o mostra. */
    private fun packageVersion(name: String): String? {
        return try {
            val info = activity.packageManager.getPackageInfo(name, 0)
            val code = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                info.longVersionCode
            } else {
                @Suppress("DEPRECATION")
                info.versionCode.toLong()
            }
            "${info.versionName ?: "?"} ($code)"
        } catch (_: PackageManager.NameNotFoundException) {
            null
        } catch (_: Exception) {
            null
        }
    }

    private fun isSdkLinked(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return false
        return try {
            Class.forName("com.samsung.android.sdk.health.data.HealthDataService")
            true
        } catch (_: ClassNotFoundException) {
            false
        }
    }

    /**
     * Store do SDK. Depois de um connect que deu certo, ele vale mesmo quando
     * o sistema esconde o pacote (Samsung Health instalado por fora da loja
     * num celular de outra marca): quem decide se o app existe é o SDK.
     */
    private fun store(): HealthDataStore? {
        if (!isSdkLinked()) return null
        if (!isSamsungHealthInstalled() && lastStatus != STATUS_READY) return null
        return HealthDataService.getStore(activity.applicationContext)
    }

    /**
     * Testa a conexão com uma consulta de permissão, sem abrir nada na tela.
     *
     * [force]: a pessoa escolheu o Samsung Health. Tenta o SDK mesmo quando o
     * pacote não aparece para o sistema; o próprio SDK diz se o app falta.
     * [timeoutMs]: a primeira conexão acorda o Samsung Health, e em celulares
     * que seguram apps em segundo plano isso passa de alguns segundos.
     */
    private suspend fun connect(timeoutMs: Long, force: Boolean): Boolean {
        clearError()
        if (!isSdkLinked()) {
            lastStatus = STATUS_UNSUPPORTED
            return false
        }
        if (!force && !isSamsungHealthInstalled()) {
            lastStatus = STATUS_NOT_INSTALLED
            return false
        }
        val started = System.currentTimeMillis()
        return try {
            val store = HealthDataService.getStore(activity.applicationContext)
            val granted = withTimeoutOrNull(timeoutMs) {
                store.getGrantedPermissions(READ_PERMISSIONS)
            }
            lastConnectMs = System.currentTimeMillis() - started
            if (granted == null) {
                lastStatus = STATUS_TIMEOUT
                return false
            }
            lastStatus = STATUS_READY
            true
        } catch (e: HealthDataException) {
            lastConnectMs = System.currentTimeMillis() - started
            remember(e)
            Log.i(TAG, "connect: ${e.errorCode} ${e.errorMessage}")
            false
        } catch (e: Exception) {
            // Erro fora do SDK (serviço morto, binder recusado) não pode
            // sumir: vira status para a tela e para o diagnóstico.
            lastConnectMs = System.currentTimeMillis() - started
            lastStatus = STATUS_ERROR
            lastErrorMessage = "${e.javaClass.simpleName}: ${e.message}"
            Log.w(TAG, "connect", e)
            false
        }
    }

    private fun clearError() {
        lastErrorCode = null
        lastErrorMessage = null
        lastResolvable = null
    }

    private fun remember(e: HealthDataException) {
        lastStatus = statusFor(e)
        lastErrorCode = e.errorCode
        lastErrorMessage = e.errorMessage
        lastResolvable = e as? ResolvablePlatformException
    }

    private suspend fun requestPermissions(): Boolean {
        val store = store() ?: return false
        return try {
            var granted = store.getGrantedPermissions(READ_PERMISSIONS)
            if (!granted.containsAll(READ_PERMISSIONS)) {
                granted = store.requestPermissions(READ_PERMISSIONS, activity)
            }
            lastStatus = STATUS_READY
            granted.isNotEmpty()
        } catch (e: HealthDataException) {
            remember(e)
            if (e is ResolvablePlatformException && e.hasResolution) {
                e.resolve(activity)
            }
            false
        }
    }

    private suspend fun hasPermissions(): Boolean {
        val store = store() ?: return false
        return try {
            store.getGrantedPermissions(READ_PERMISSIONS).isNotEmpty()
        } catch (_: HealthDataException) {
            false
        }
    }

    private fun statusFor(e: HealthDataException): String = when {
        e is ResolvablePlatformException -> when (e.errorCode) {
            ErrorCode.ERR_OLD_VERSION_PLATFORM -> STATUS_OLD_VERSION
            ErrorCode.ERR_PLATFORM_NOT_INITIALIZED -> STATUS_NOT_INITIALIZED
            ErrorCode.ERR_PLATFORM_DISABLED -> STATUS_DISABLED
            ErrorCode.ERR_PLATFORM_NOT_INSTALLED -> STATUS_NOT_INSTALLED
            else -> STATUS_ERROR
        }
        e.errorCode == ErrorCode.ERR_INVALID_CALLER ||
            e.errorCode == ErrorCode.ERR_ACCESS_CONTROL ||
            e.errorCode == ErrorCode.ERR_INVALID_PLATFORM_SIGNATURE -> STATUS_NOT_AUTHORIZED
        else -> STATUS_ERROR
    }

    // ---- leitura ---------------------------------------------------------

    /**
     * Sessões de sono cruas (início, fim, duração e estágios em epoch ms).
     * A montagem da noite por dia de despertar fica no Dart
     * (`SamsungSleepMapper`), onde tem teste.
     */
    private suspend fun readSleep(days: Int): List<Map<String, Any?>> {
        val store = store() ?: return emptyList()
        val end = LocalDateTime.now()
        val start = end.toLocalDate().minusDays(days.toLong()).atStartOfDay()
        val request = DataTypes.SLEEP.readDataRequestBuilder
            .setLocalTimeFilter(LocalTimeFilter.of(start, end))
            .setOrdering(Ordering.DESC)
            .build()
        return store.readData(request).dataList.mapNotNull { sleepPoint(it) }
    }

    private fun sleepPoint(point: HealthDataPoint): Map<String, Any?>? {
        val endTime = point.endTime ?: return null
        val sessions = point.getValue(DataType.SleepType.SESSIONS) ?: emptyList()
        val stages = sessions.flatMap { session ->
            (session.stages ?: emptyList()).map { stage ->
                mapOf(
                    "startMs" to stage.startTime.toEpochMilli(),
                    "endMs" to stage.endTime.toEpochMilli(),
                    "stage" to stage.stage.name,
                )
            }
        }
        return mapOf(
            "startMs" to point.startTime.toEpochMilli(),
            "endMs" to endTime.toEpochMilli(),
            "durationMinutes" to point.getValue(DataType.SleepType.DURATION)?.toMinutes(),
            "stages" to stages,
        )
    }

    /**
     * Passos e minutos de exercício por dia. FC de repouso e HRV não existem
     * no Samsung Health Data SDK; o facade completa pelo Health Connect.
     */
    private suspend fun readRecovery(days: Int): List<Map<String, Any?>> {
        val store = store() ?: return emptyList()
        val today = LocalDate.now()
        val first = today.minusDays(days.toLong() - 1)

        val steps = mutableMapOf<LocalDate, Long>()
        val stepsRequest = DataType.StepsType.TOTAL.requestBuilder
            .setLocalTimeFilterWithGroup(
                LocalTimeFilter.of(first.atStartOfDay(), LocalDateTime.now()),
                LocalTimeGroup.of(LocalTimeGroupUnit.DAILY, 1),
            )
            .setOrdering(Ordering.ASC)
            .build()
        for (item in store.aggregateData(stepsRequest).dataList) {
            val value = item.value ?: continue
            steps[LocalDateTime.ofInstant(item.startTime, ZoneId.systemDefault()).toLocalDate()] = value
        }

        val exercise = mutableMapOf<LocalDate, Double>()
        val exerciseRequest = DataType.ExerciseType.TOTAL_DURATION.requestBuilder
            .setLocalDateFilterWithGroup(
                LocalDateFilter.of(first, today),
                LocalDateGroup.of(LocalDateGroupUnit.DAILY, 1),
            )
            .setOrdering(Ordering.ASC)
            .build()
        for (item in store.aggregateData(exerciseRequest).dataList) {
            val value = item.value ?: continue
            exercise[LocalDateTime.ofInstant(item.startTime, ZoneId.systemDefault()).toLocalDate()] = value.toMinutes().toDouble()
        }

        return (steps.keys + exercise.keys)
            .sortedDescending()
            .map { day ->
                mapOf(
                    "date" to day.atStartOfDay().toString(),
                    "steps" to steps[day]?.toInt(),
                    "exerciseMinutes" to exercise[day],
                )
            }
    }

    private suspend fun readDemographics(): Map<String, Any?>? {
        val store = store() ?: return null
        val request = DataTypes.USER_PROFILE.readDataRequestBuilder.build()
        val profile: UserDataPoint = store.readData(request).dataList.firstOrNull() ?: return null
        val sex = when (profile.getValue(DataType.UserProfileDataType.GENDER)) {
            DataType.UserProfileDataType.Gender.GENDER_MALE -> "male"
            DataType.UserProfileDataType.Gender.GENDER_FEMALE -> "female"
            else -> null
        }
        return mapOf(
            "birthDate" to profile.getValue(DataType.UserProfileDataType.DATE_OF_BIRTH),
            "heightCm" to profile.getValue(DataType.UserProfileDataType.HEIGHT)?.toDouble(),
            "weightKg" to profile.getValue(DataType.UserProfileDataType.WEIGHT)?.toDouble(),
            "biologicalSex" to sex,
        )
    }

    // ---- abrir o app -----------------------------------------------------

    /**
     * Resolve o último erro do SDK (atualizar, terminar a configuração,
     * reativar) quando ele oferece saída; senão abre o Samsung Health.
     */
    private fun resolveOrOpen(): Boolean {
        val pending = lastResolvable
        if (pending != null && pending.hasResolution) {
            return try {
                pending.resolve(activity)
                true
            } catch (e: Exception) {
                Log.w(TAG, "resolve", e)
                openSamsungHealthOrStore()
            }
        }
        return openSamsungHealthOrStore()
    }

    /** Dados técnicos da última tentativa, para a pessoa copiar e mandar. */
    private fun diagnostics(): Map<String, Any?> = mapOf(
        "manufacturer" to Build.MANUFACTURER,
        "model" to Build.MODEL,
        "androidSdk" to Build.VERSION.SDK_INT,
        "samsungHealthVersion" to packageVersion(SAMSUNG_HEALTH_PACKAGE),
        "healthPlatformVersion" to packageVersion(SAMSUNG_HEALTH_PLATFORM_PACKAGE),
        "sdkLinked" to isSdkLinked(),
        "status" to lastStatus,
        "errorCode" to lastErrorCode,
        "errorMessage" to lastErrorMessage,
        "lastConnectMs" to lastConnectMs,
    )

    private fun openSamsungHealthOrStore(): Boolean {
        return try {
            if (isSamsungHealthInstalled()) {
                val launch = activity.packageManager
                    .getLaunchIntentForPackage(SAMSUNG_HEALTH_PACKAGE)
                if (launch != null) {
                    activity.startActivity(launch)
                    return true
                }
            }
            val market = Intent(
                Intent.ACTION_VIEW,
                Uri.parse("market://details?id=$SAMSUNG_HEALTH_PACKAGE"),
            ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            activity.startActivity(market)
            true
        } catch (_: Exception) {
            try {
                val web = Intent(
                    Intent.ACTION_VIEW,
                    Uri.parse(
                        "https://play.google.com/store/apps/details?id=$SAMSUNG_HEALTH_PACKAGE",
                    ),
                ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                activity.startActivity(web)
                true
            } catch (_: Exception) {
                false
            }
        }
    }

    companion object {
        const val CHANNEL = "dev.prism.lumen/samsung_health_bridge"
        const val SAMSUNG_HEALTH_PACKAGE = "com.sec.android.app.shealth"
        // Serviço de dados que vem junto em aparelhos Samsung; só diagnóstico.
        const val SAMSUNG_HEALTH_PLATFORM_PACKAGE = "com.samsung.android.service.health"
        private const val TAG = "SamsungHealthBridge"

        const val STATUS_UNKNOWN = "unknown"
        const val STATUS_READY = "ready"
        const val STATUS_NOT_INSTALLED = "notInstalled"
        const val STATUS_UNSUPPORTED = "unsupported"
        const val STATUS_OLD_VERSION = "oldVersion"
        const val STATUS_NOT_INITIALIZED = "notInitialized"
        const val STATUS_DISABLED = "disabled"
        const val STATUS_NOT_AUTHORIZED = "notAuthorized"
        const val STATUS_ERROR = "error"
        const val STATUS_TIMEOUT = "timeout"

        private const val CONNECT_TIMEOUT_MS = 4_000L
        // Pedido de permissão espera a pessoa responder na tela do Samsung.
        private const val CALL_TIMEOUT_MS = 120_000L

        // Lazy: só toca nas classes do SDK quando a ponte for usada (Android 10+).
        private val READ_PERMISSIONS: Set<Permission> by lazy {
            readPermissions()
        }

        private fun readPermissions(): Set<Permission> = setOf(
            Permission.of(DataTypes.SLEEP, AccessType.READ),
            Permission.of(DataTypes.STEPS, AccessType.READ),
            Permission.of(DataTypes.EXERCISE, AccessType.READ),
            Permission.of(DataTypes.USER_PROFILE, AccessType.READ),
        )
    }
}

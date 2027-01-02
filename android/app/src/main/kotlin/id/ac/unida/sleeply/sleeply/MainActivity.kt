package id.ac.unida.sleeply.sleeply

import android.app.Activity
import android.app.KeyguardManager
import android.app.admin.DevicePolicyManager
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.lang.ref.WeakReference

class MainActivity : FlutterActivity() {
    private val channelName = "id.ac.unida.sleeply/device_admin"
    private val requestCodeEnableAdmin = 4109
    private val requestCodeOverlayPermission = 4110

    private val mainHandler = Handler(Looper.getMainLooper())

    private var pendingAdminResult: MethodChannel.Result? = null
    private var pendingOverlayResult: MethodChannel.Result? = null
    private var methodChannel: MethodChannel? = null
    private var pendingSleepLockTrigger: HashMap<String, Any?>? = null
    private var pendingWakeAlarmTrigger: HashMap<String, Any?>? = null
    private var pendingWakeSummaryTrigger: HashMap<String, Any?>? = null
    private var sleepLockActive = false
    private var userPresentReceiverRegistered = false

    private val userPresentReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action != Intent.ACTION_USER_PRESENT) return
            handleUserPresentWhileAlive()
        }
    }

    private val powerManager: PowerManager
        get() = getSystemService(Context.POWER_SERVICE) as PowerManager

    private val devicePolicyManager: DevicePolicyManager
        get() = getSystemService(Context.DEVICE_POLICY_SERVICE) as DevicePolicyManager

    private val adminComponent: ComponentName
        get() = ComponentName(this, SleeplyDeviceAdminReceiver::class.java)

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        activeInstance = WeakReference(this)
        isActivityForeground = true
        sleepLockActive = SleepLockGuardService.isSleepLockActive(this)
        if (sleepLockActive) {
            // Pada cold start / pemulihan sesi, tampilkan kembali sleep lock
            // di atas keyguard tanpa memicu dialog screen pinning sistem.
            applyLockScreenFlags(true)
        }
        registerUserPresentReceiver()
        handleLaunchIntent(intent)
    }

    private fun registerUserPresentReceiver() {
        if (userPresentReceiverRegistered) return
        try {
            val filter = IntentFilter(Intent.ACTION_USER_PRESENT)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                registerReceiver(userPresentReceiver, filter, Context.RECEIVER_EXPORTED)
            } else {
                @Suppress("DEPRECATION")
                registerReceiver(userPresentReceiver, filter)
            }
            userPresentReceiverRegistered = true
        } catch (_: Exception) {
            userPresentReceiverRegistered = false
        }
    }

    private fun unregisterUserPresentReceiver() {
        if (!userPresentReceiverRegistered) return
        userPresentReceiverRegistered = false
        try {
            unregisterReceiver(userPresentReceiver)
        } catch (_: Exception) {
            // Sudah tidak terdaftar.
        }
    }

    /**
     * Dipanggil saat HP benar-benar dibuka kuncinya (ACTION_USER_PRESENT)
     * ketika MainActivity masih hidup. Menandai waktu unlock dan meneruskan
     * trigger ringkasan ke Flutter tanpa memutar alarm/lockscreen lagi.
     */
    private fun handleUserPresentWhileAlive() {
        if (!SleepLockGuardService.hasPendingSleep(this)) return
        val now = System.currentTimeMillis()
        SleepLockGuardService.markUserPresentIfPending(this, now)
        val trigger = buildWakeSummaryTrigger(now)
        pendingWakeSummaryTrigger = trigger
        methodChannel?.invokeMethod("wakeSummaryTriggered", trigger)
    }

    private fun buildWakeSummaryTrigger(nowMs: Long): HashMap<String, Any?> {
        val snapshot = SleepLockGuardService.getPendingSnapshot(this)
        val trigger = HashMap<String, Any?>()
        if (snapshot != null) {
            trigger.putAll(snapshot)
        }
        val presentRaw =
            (snapshot?.get("userPresentAtMs") as? Number)?.toLong() ?: 0L
        val presentAt = if (presentRaw > 0L) presentRaw else nowMs
        if (presentRaw <= 0L) {
            SleepLockGuardService.markUserPresentIfPending(this, presentAt)
        }
        trigger["source"] = "native_user_present"
        trigger["route"] = SleepLockAlarmScheduler.ROUTE_WAKE_SUMMARY
        trigger["triggeredAtMs"] = nowMs
        trigger["userPresentAtMs"] = presentAt
        return trigger
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleLaunchIntent(intent)
    }

    /**
     * Mendeteksi intent yang membuka aplikasi dari alarm tidur/penjaga Sleep
     * Lock atau alarm bangun native, menyimpannya sebagai pending trigger
     * untuk Flutter, lalu memberitahukan Flutter bila channel sudah siap.
     */
    private fun handleLaunchIntent(intent: Intent?) {
        val target = intent ?: return
        val action = target.action
        val route = target.getStringExtra(SleepLockGuardService.EXTRA_ROUTE)

        // Pengguna membuka HP (ACTION_USER_PRESENT) setelah jam bangun:
        // jangan tampilkan alarm/lockscreen lagi; langsung Dashboard untuk
        // mencatat waktu selesai tidur.
        val wakeSummary =
            action == SleepLockGuardService.ACTION_SHOW_WAKE_SUMMARY ||
                action == SleepLockAlarmScheduler.ACTION_SHOW_WAKE_SUMMARY ||
                route == SleepLockAlarmScheduler.ROUTE_WAKE_SUMMARY ||
                route == SleepLockGuardService.ROUTE_WAKE_SUMMARY
        if (wakeSummary) {
            val now = System.currentTimeMillis()
            sleepLockActive = false
            applyLockScreenFlags(false)
            disableKioskLockInternal()
            SleepLockGuardService.persistActive(this, false)
            SleepLockGuardService.stop(this)
            SleepLockGuardService.clearSleepAlertNotification(this)
            SleepLockGuardService.clearWakeAlertNotification(this)

            val trigger = buildWakeSummaryTrigger(now)
            pendingWakeSummaryTrigger = trigger

            target.action = Intent.ACTION_MAIN
            target.removeExtra(SleepLockGuardService.EXTRA_ROUTE)
            target.removeExtra(SleepLockAlarmScheduler.EXTRA_OPEN_SLEEP_LOCK)

            val channel = methodChannel
            if (channel != null) {
                channel.invokeMethod("wakeSummaryTriggered", trigger)
            }
            return
        }

        // Alarm bangun tiba dari AlarmManager native: lepas status Sleep Lock,
        // hentikan guard service, dan matikan kiosk lock, lalu tampilkan
        // WakeAlarmScreen penuh di depan layar HP.
        val wakeFromAlarm =
            action == SleepLockAlarmScheduler.ACTION_WAKE_ALARM ||
                route == SleepLockAlarmScheduler.ROUTE_WAKE_ALARM
        if (wakeFromAlarm) {
            val now = System.currentTimeMillis()
            val snapshot =
                SleepLockGuardService.promoteSessionToPending(this, now)
            sleepLockActive = false
            applyLockScreenFlags(false)
            disableKioskLockInternal()
            SleepLockGuardService.persistActive(this, false)
            SleepLockGuardService.stop(this)
            SleepLockGuardService.clearSleepAlertNotification(this)

            // Tanpa sesi aktif/pending (alarm basi): jangan kirim trigger
            // alarm sehingga Flutter tidak menampilkan layar alarm palsu.
            if (snapshot == null) {
                SleepLockGuardService.clearWakeAlertNotification(this)
                target.action = Intent.ACTION_MAIN
                target.removeExtra(SleepLockGuardService.EXTRA_ROUTE)
                target.removeExtra(SleepLockAlarmScheduler.EXTRA_OPEN_SLEEP_LOCK)
                return
            }

            // Layar alarm penuh mengambil alih layar (menyala + tampil di
            // atas keyguard) sampai pengguna menyelesaikan geseran
            // "Slide to Unlock"; saat itu Flutter memanggil
            // setSleepLockActive(false) yang membersihkan kembali flag layar.
            applyLockScreenFlags(true)

            val trigger = HashMap<String, Any?>()
            trigger.putAll(snapshot)
            trigger["source"] = "native_wake_alarm"
            trigger["route"] = SleepLockAlarmScheduler.ROUTE_WAKE_ALARM
            trigger["scheduleId"] = target.getStringExtra(
                SleepLockAlarmScheduler.EXTRA_SCHEDULE_ID
            ) ?: trigger["scheduleId"]
            trigger["title"] = target.getStringExtra(
                SleepLockAlarmScheduler.EXTRA_SCHEDULE_TITLE
            )
            trigger["triggeredAtMs"] = now
            pendingWakeAlarmTrigger = trigger

            target.action = Intent.ACTION_MAIN
            target.removeExtra(SleepLockGuardService.EXTRA_ROUTE)
            target.removeExtra(SleepLockAlarmScheduler.EXTRA_OPEN_SLEEP_LOCK)

            val channel = methodChannel
            if (channel != null) {
                channel.invokeMethod("wakeAlarmTriggered", trigger)
            }
            return
        }

        val openFromAlarm = action == SleepLockGuardService.ACTION_SHOW_SLEEP_LOCK ||
            target.getBooleanExtra(SleepLockAlarmScheduler.EXTRA_OPEN_SLEEP_LOCK, false) ||
            route == SleepLockGuardService.ROUTE_SLEEP_LOCK
        if (!openFromAlarm) return

        // Izinkan Sleep Lock tampil di atas keyguard, nyalakan layar, dan
        // jaga layar tetap menyala selama Sleep Lock aktif.
        sleepLockActive = true
        applyLockScreenFlags(true)

        val trigger = hashMapOf<String, Any?>(
            "source" to "native_alarm",
            "route" to SleepLockGuardService.ROUTE_SLEEP_LOCK,
            "scheduleId" to target.getStringExtra(
                SleepLockAlarmScheduler.EXTRA_SCHEDULE_ID
            ),
            "title" to target.getStringExtra(
                SleepLockAlarmScheduler.EXTRA_SCHEDULE_TITLE
            ),
            "triggeredAtMs" to System.currentTimeMillis()
        )
        pendingSleepLockTrigger = trigger

        // Tandai intent sudah diproses agar recreation tidak memicu ulang.
        target.action = Intent.ACTION_MAIN
        target.removeExtra(SleepLockAlarmScheduler.EXTRA_OPEN_SLEEP_LOCK)
        target.removeExtra(SleepLockGuardService.EXTRA_ROUTE)

        val channel = methodChannel
        if (channel != null) {
            channel.invokeMethod("sleepLockTriggered", trigger)
        }
    }

    private fun readSchedulesArgument(call: io.flutter.plugin.common.MethodCall): List<Map<String, Any?>> {
        val rawList = call.argument<List<*>>("schedules") ?: return emptyList()
        return rawList.mapNotNull { item ->
            val map = item as? Map<*, *> ?: return@mapNotNull null
            val converted = HashMap<String, Any?>()
            for ((key, value) in map) {
                converted[key?.toString() ?: continue] = value
            }
            converted
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            channelName
        )
        methodChannel = channel
        channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "isAdminActive" -> {
                        result.success(devicePolicyManager.isAdminActive(adminComponent))
                    }
                    "requestAdminPermission" -> {
                        if (devicePolicyManager.isAdminActive(adminComponent)) {
                            result.success(true)
                        } else {
                            pendingAdminResult = result
                            isGuardSuspended = true
                            val intent = Intent(DevicePolicyManager.ACTION_ADD_DEVICE_ADMIN).apply {
                                putExtra(DevicePolicyManager.EXTRA_DEVICE_ADMIN, adminComponent)
                                putExtra(
                                    DevicePolicyManager.EXTRA_ADD_EXPLANATION,
                                    "Sleeply memerlukan izin Device Administrator untuk menampilkan layar Sleep Lock saat jadwal tidur dimulai."
                                )
                            }
                            startActivityForResult(intent, requestCodeEnableAdmin)
                        }
                    }
                    "removeAdminPermission" -> {
                        if (devicePolicyManager.isAdminActive(adminComponent)) {
                            devicePolicyManager.removeActiveAdmin(adminComponent)
                        }
                        result.success(true)
                    }
                    "setSleepLockActive" -> {
                        val active = call.argument<Boolean>("active") ?: false
                        applySleepLockState(active)
                        result.success(true)
                    }
                    "enableKioskLock" -> {
                        result.success(enableKioskLockInternal())
                    }
                    "disableKioskLock" -> {
                        disableKioskLockInternal()
                        result.success(true)
                    }
                    "scheduleWakeAlarm" -> {
                        try {
                            val triggerAtMs =
                                call.argument<Number>("triggerAtMs")?.toLong()
                            if (triggerAtMs != null) {
                                val startTimeMs =
                                    call.argument<Number>("startTimeMs")?.toLong()
                                        ?: triggerAtMs
                                SleepLockGuardService.saveSessionInfo(
                                    this,
                                    startTimeMs = startTimeMs,
                                    bedtime = call.argument<String>("bedtime"),
                                    waketime = call.argument<String>("waketime"),
                                    wakeTargetMs = triggerAtMs,
                                    scheduleId = call.argument<String>("scheduleId")
                                )
                                SleepLockAlarmScheduler.scheduleWakeAlarm(
                                    this,
                                    triggerAtMs,
                                    call.argument<String>("scheduleId"),
                                    call.argument<String>("scheduleTitle")
                                )
                            }
                            result.success(true)
                        } catch (e: Exception) {
                            result.error(
                                "SCHEDULE_WAKE_FAILED",
                                e.message ?: "Gagal menjadwalkan alarm bangun",
                                null
                            )
                        }
                    }
                    "cancelWakeAlarm" -> {
                        SleepLockAlarmScheduler.cancelWakeAlarm(this)
                        result.success(true)
                    }
                    "clearWakeAlarmNotification" -> {
                        SleepLockGuardService.clearWakeAlertNotification(this)
                        result.success(true)
                    }
                    "consumeWakeAlarmTrigger" -> {
                        val trigger = pendingWakeAlarmTrigger
                        pendingWakeAlarmTrigger = null
                        result.success(trigger)
                    }
                    "clearPendingWakeAlarmTrigger" -> {
                        pendingWakeAlarmTrigger = null
                        result.success(true)
                    }
                    "consumeWakeSummaryTrigger" -> {
                        val trigger = pendingWakeSummaryTrigger
                        pendingWakeSummaryTrigger = null
                        result.success(trigger)
                    }
                    "clearPendingWakeSummaryTrigger" -> {
                        pendingWakeSummaryTrigger = null
                        result.success(true)
                    }
                    "savePendingSleep" -> {
                        try {
                            val startTimeMs =
                                call.argument<Number>("startTimeMs")?.toLong()
                            if (startTimeMs != null && startTimeMs > 0L) {
                                SleepLockGuardService.savePendingInfo(
                                    this,
                                    startTimeMs = startTimeMs,
                                    bedtime = call.argument<String>("bedtime"),
                                    waketime = call.argument<String>("waketime"),
                                    wakeTargetMs =
                                        call.argument<Number>("wakeTargetMs")?.toLong()
                                            ?: startTimeMs,
                                    scheduleId = call.argument<String>("scheduleId")
                                )
                            }
                            result.success(true)
                        } catch (e: Exception) {
                            result.error(
                                "SAVE_PENDING_SLEEP_FAILED",
                                e.message ?: "Gagal menyimpan sesi tidur pending",
                                null
                            )
                        }
                    }
                    "clearPendingSleep" -> {
                        SleepLockGuardService.clearPendingSleep(this)
                        result.success(true)
                    }
                    "getPendingSleepSnapshot" -> {
                        result.success(SleepLockGuardService.getPendingSnapshot(this))
                    }
                    "isDeviceLocked" -> {
                        val keyguard =
                            getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
                        result.success(keyguard?.isKeyguardLocked ?: false)
                    }
                    "isOverlayPermissionGranted", "canDrawOverlays" -> {
                        result.success(canDrawOverlays())
                    }
                    "requestOverlayPermission" -> {
                        requestOverlayPermission(result)
                    }
                    "syncSleepSchedules" -> {
                        try {
                            SleepLockAlarmScheduler.syncSchedules(
                                this,
                                readSchedulesArgument(call),
                                reminderMinutes =
                                    call.argument<Number>("reminderMinutes")
                                        ?.toInt() ?: 15,
                                notificationsEnabled =
                                    call.argument<Boolean>("notificationsEnabled")
                                        ?: true,
                                uid = call.argument<String>("uid")
                            )
                            result.success(true)
                        } catch (e: Exception) {
                            result.error(
                                "SYNC_ALARM_FAILED",
                                e.message ?: "Gagal menyinkronkan alarm tidur",
                                null
                            )
                        }
                    }
                    "consumeBedtimeReminderLogs" -> {
                        result.success(
                            SleepLockGuardService.consumeBedtimeReminderLogs(this)
                        )
                    }
                    "consumeSleepLockTrigger" -> {
                        val trigger = pendingSleepLockTrigger
                        pendingSleepLockTrigger = null
                        result.success(trigger)
                    }
                    "clearPendingSleepLockTrigger" -> {
                        pendingSleepLockTrigger = null
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun applySleepLockState(active: Boolean) {
        sleepLockActive = active
        applyLockScreenFlags(active)
        if (active) {
            SleepLockGuardService.persistActive(this, true)
            SleepLockGuardService.start(this)
        } else {
            SleepLockGuardService.persistActive(this, false)
            SleepLockGuardService.stop(this)
        }
    }

    /**
     * Sengaja tidak memanggil startLockTask()/stopLockTask() agar dialog
     * sistem "App is pinned" tidak muncul. Penguncian ketat dijaga oleh
     * PopScope(canPop: false), SystemUiMode.immersiveSticky,
     * SleepLockGuardService, dan penarikan MainActivity kembali ke depan
     * lewat izin SYSTEM_ALERT_WINDOW (termasuk dari onWindowFocusChanged).
     */
    private fun enableKioskLockInternal(): Boolean = sleepLockActive

    private fun disableKioskLockInternal() {
        // Tidak ada mode screen pinning yang perlu dilepas.
    }

    /**
     * Menampilkan activity di atas keyguard, menyalakan layar, dan menahan
     * layar tetap menyala selama Sleep Lock ("Sleep Well") aktif.
     */
    @Suppress("DEPRECATION")
    private fun applyLockScreenFlags(show: Boolean) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(show)
            setTurnScreenOn(show)
        } else if (show) {
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
            )
        } else {
            window.clearFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
            )
        }
        if (show) {
            window.addFlags(
                WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON or
                    WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or
                    WindowManager.LayoutParams.FLAG_DISMISS_KEYGUARD
            )
        } else {
            window.clearFlags(
                WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON or
                    WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or
                    WindowManager.LayoutParams.FLAG_DISMISS_KEYGUARD
            )
        }
    }

    private fun canDrawOverlays(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            Settings.canDrawOverlays(this)
        } else {
            true
        }
    }

    private fun requestOverlayPermission(result: MethodChannel.Result) {
        if (canDrawOverlays()) {
            result.success(true)
            return
        }
        pendingOverlayResult = result
        isGuardSuspended = true
        try {
            val intent = Intent(
                Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                Uri.parse("package:$packageName")
            )
            startActivityForResult(intent, requestCodeOverlayPermission)
        } catch (_: Exception) {
            isGuardSuspended = false
            pendingOverlayResult = null
            result.success(false)
        }
    }

    /**
     * Saat pengguna menekan Home / berpindah aplikasi selama Sleep Lock aktif,
     * tarik kembali MainActivity (SleepLockScreen) ke depan tanpa jeda.
     */
    private fun reassertSleepLock() {
        if (!sleepLockActive || isGuardSuspended || isFinishing) return
        if (!powerManager.isInteractive) return
        SleepLockGuardService.bringSleepLockToFront(
            this,
            ignoreDebounce = true
        )
    }

    override fun onResume() {
        super.onResume()
        isActivityForeground = true
        if (sleepLockActive) {
            applyLockScreenFlags(true)
            SleepLockGuardService.start(this)
        }
        if (pendingOverlayResult != null) {
            val pending = pendingOverlayResult
            mainHandler.postDelayed({
                if (pendingOverlayResult === pending) {
                    pendingOverlayResult = null
                    isGuardSuspended = false
                    pending?.success(canDrawOverlays())
                }
            }, 350L)
        }
    }

    override fun onPause() {
        isActivityForeground = false
        super.onPause()
        reassertSleepLock()
    }

    override fun onStop() {
        isActivityForeground = false
        super.onStop()
        reassertSleepLock()
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        reassertSleepLock()
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (!hasFocus && sleepLockActive && !isGuardSuspended) {
            reassertSleepLock()
        }
    }

    override fun onDestroy() {
        if (activeInstance?.get() === this) {
            activeInstance = null
        }
        isActivityForeground = false
        unregisterUserPresentReceiver()
        methodChannel?.setMethodCallHandler(null)
        methodChannel = null
        super.onDestroy()
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        when (requestCode) {
            requestCodeEnableAdmin -> {
                isGuardSuspended = false
                val active = resultCode == Activity.RESULT_OK &&
                    devicePolicyManager.isAdminActive(adminComponent)
                pendingAdminResult?.success(active)
                pendingAdminResult = null
            }
            requestCodeOverlayPermission -> {
                isGuardSuspended = false
                val granted = canDrawOverlays()
                pendingOverlayResult?.success(granted)
                pendingOverlayResult = null
                if (sleepLockActive && granted) reassertSleepLock()
            }
        }
    }

    private fun dispatchBedtimeReminderLogged(data: Map<String, Any?>) {
        val channel = methodChannel ?: return
        channel.invokeMethod("bedtimeReminderLogged", data)
    }

    companion object {
        /**
         * Status untuk loop pemantau SleepLockGuardService (~300ms) dan
         * flag untuk menahan guard sementara layar izin sistem terbuka.
         */
        @Volatile
        var isActivityForeground = false

        @Volatile
        var isGuardSuspended = false

        private var activeInstance: WeakReference<MainActivity>? = null

        fun hasRunningActivity(): Boolean = activeInstance?.get() != null

        /**
         * Meneruskan log pengingat tidur yang baru berbunyi ke Flutter agar
         * langsung tercatat di NotificationLogProvider tanpa menunggu aplikasi
         * dibuka ulang.
         */
        fun dispatchBedtimeReminderLogged(data: Map<String, Any?>) {
            val activity = activeInstance?.get() ?: return
            activity.runOnUiThread {
                activity.dispatchBedtimeReminderLogged(data)
            }
        }
    }
}

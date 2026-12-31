package id.ac.unida.sleeply.sleeply

import android.app.Activity
import android.app.ActivityManager
import android.app.admin.DevicePolicyManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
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
    private var sleepLockActive = false
    private var kioskActive = false

    private val activityManager: ActivityManager
        get() = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager

    private val powerManager: PowerManager
        get() = getSystemService(Context.POWER_SERVICE) as PowerManager

    private val activityManager: ActivityManager
        get() = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager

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
            applyLockScreenFlags(true)
            // Pada cold start / pemulihan sesi, minta lock task di onResume.
            wasStopped = true
            lockTaskPromptShown = false
        }
        handleLaunchIntent(intent)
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

        // Alarm bangun tiba dari AlarmManager native: lepaskan Sleep Lock,
        // kiosk, dan layar kunci, lalu minta Flutter menampilkan Dashboard.
        val wakeFromAlarm =
            action == SleepLockAlarmScheduler.ACTION_WAKE_ALARM ||
                route == SleepLockAlarmScheduler.ROUTE_WAKE_ALARM
        if (wakeFromAlarm) {
            sleepLockActive = false
            applyLockScreenFlags(false)
            disableKioskLockInternal()
            SleepLockGuardService.persistActive(this, false)
            SleepLockGuardService.stop(this)

            val trigger = hashMapOf<String, Any?>(
                "source" to "native_wake_alarm",
                "route" to SleepLockAlarmScheduler.ROUTE_WAKE_ALARM,
                "scheduleId" to target.getStringExtra(
                    SleepLockAlarmScheduler.EXTRA_SCHEDULE_ID
                ),
                "title" to target.getStringExtra(
                    SleepLockAlarmScheduler.EXTRA_SCHEDULE_TITLE
                ),
                "triggeredAtMs" to System.currentTimeMillis()
            )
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
                    "consumeWakeAlarmTrigger" -> {
                        val trigger = pendingWakeAlarmTrigger
                        pendingWakeAlarmTrigger = null
                        result.success(trigger)
                    }
                    "clearPendingWakeAlarmTrigger" -> {
                        pendingWakeAlarmTrigger = null
                        result.success(true)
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
                                readSchedulesArgument(call)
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
            lockTaskPromptShown = false
            enterLockTaskMode()
        } else {
            SleepLockGuardService.persistActive(this, false)
            exitLockTaskMode()
            SleepLockGuardService.stop(this)
        }
    }

    /**
     * Mode kiosk (startLockTask) hanya diaktifkan selama Sleep Lock aktif.
     * Bila aplikasi berstatus Device Admin (bukan Device Owner), Android
     * memakai screen pinning; kegagalan tetap ditangani oleh guard service.
     */
    private fun enableKioskLockInternal(): Boolean {
        if (!sleepLockActive) return false
        return try {
            if (devicePolicyManager.isAdminActive(adminComponent)) {
                try {
                    devicePolicyManager.setLockTaskPackages(
                        adminComponent,
                        arrayOf(packageName)
                    )
                } catch (_: Exception) {
                    // Bukan Device Owner: lanjutkan ke startLockTask biasa.
                }
            }
            if (activityManager.lockTaskModeState ==
                ActivityManager.LOCK_TASK_MODE_NONE
            ) {
                startLockTask()
            }
            kioskActive = true
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun disableKioskLockInternal() {
        try {
            stopLockTask()
        } catch (_: Exception) {
            // Activity memang tidak sedang berada dalam mode lock task.
        }
        kioskActive = false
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
    private fun reassertSleepLockNow() {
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
            if (wasStopped) {
                enterLockTaskMode()
            }
        }
        wasStopped = false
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
        isActivityInForeground = false
        super.onPause()
        isActivityForeground = false
        reassertSleepLockNow()
    }

    override fun onStop() {
        wasStopped = true
        isActivityInForeground = false
        super.onStop()
        reassertSleepLockNow()
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        if (sleepLockActive) {
            wasStopped = true
            // Izinkan lock task diminta ulang setelah user mencoba keluar.
            lockTaskPromptShown = false
        }
        reassertSleepLockNow()
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (!hasFocus && sleepLockActive && !isGuardSuspended) {
            reassertSleepLockNow()
        }
    }

    override fun onDestroy() {
        if (activeInstance?.get() === this) {
            activeInstance = null
        }
        isActivityForeground = false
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
                if (sleepLockActive) enterLockTaskMode()
            }
            requestCodeOverlayPermission -> {
                isGuardSuspended = false
                val granted = canDrawOverlays()
                pendingOverlayResult?.success(granted)
                pendingOverlayResult = null
                if (sleepLockActive) enterLockTaskMode()
            }
        }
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

        /** Dipanggil receiver alarm bangun untuk mematikan kiosk dari luar. */
        fun stopKioskFromAnywhere() {
            val activity = activeInstance?.get() ?: return
            activity.runOnUiThread {
                activity.disableKioskLockInternal()
            }
        }
    }
}

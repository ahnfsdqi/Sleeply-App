package id.ac.unida.sleeply.sleeply

import android.app.Activity
import android.app.KeyguardManager
import android.app.admin.DevicePolicyManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "id.ac.unida.sleeply/device_admin"
    private val requestCodeEnableAdmin = 4109
    private val requestCodeOverlayPermission = 4110

    private val mainHandler = Handler(Looper.getMainLooper())

    private var pendingAdminResult: MethodChannel.Result? = null
    private var pendingOverlayResult: MethodChannel.Result? = null
    private var methodChannel: MethodChannel? = null
    private var pendingSleepLockTrigger: HashMap<String, Any?>? = null
    private var sleepLockActive = false
    private var guardSuspended = false
    private var isActivityResumed = false
    private var guardSuppressedUntil = 0L

    private val devicePolicyManager: DevicePolicyManager
        get() = getSystemService(Context.DEVICE_POLICY_SERVICE) as DevicePolicyManager

    private val adminComponent: ComponentName
        get() = ComponentName(this, SleeplyDeviceAdminReceiver::class.java)

    private val keyguardManager: KeyguardManager
        get() = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager

    private val reassertLockRunnable = Runnable {
        if (!shouldReassertLock()) return@Runnable
        SleepLockGuardService.bringSleepLockToFront(
            this,
            ignoreDebounce = true
        )
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        sleepLockActive = SleepLockGuardService.isSleepLockActive(this)
        if (sleepLockActive) {
            applyLockScreenFlags(true)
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
     * Lock, menyimpannya sebagai pending trigger untuk Flutter, lalu
     * memberitahukan Flutter bila channel sudah siap.
     */
    private fun handleLaunchIntent(intent: Intent?) {
        val target = intent ?: return
        val action = target.action
        val openFromAlarm = action == SleepLockGuardService.ACTION_SHOW_SLEEP_LOCK ||
            target.getBooleanExtra(SleepLockAlarmScheduler.EXTRA_OPEN_SLEEP_LOCK, false)
        if (!openFromAlarm) return

        // Izinkan Sleep Well tampil di atas keyguard dan nyalakan layar.
        applyLockScreenFlags(true)

        val trigger = hashMapOf<String, Any?>(
            "source" to "native_alarm",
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
                            guardSuspended = true
                            val intent = Intent(DevicePolicyManager.ACTION_ADD_DEVICE_ADMIN).apply {
                                putExtra(DevicePolicyManager.EXTRA_DEVICE_ADMIN, adminComponent)
                                putExtra(
                                    DevicePolicyManager.EXTRA_ADD_EXPLANATION,
                                    "Sleeply memerlukan izin Device Administrator untuk mengunci layar otomatis (lockNow) saat jadwal tidur dimulai."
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
                    "lockNow" -> {
                        if (devicePolicyManager.isAdminActive(adminComponent)) {
                            // Beri jeda agar onPause akibat layar terkunci tidak
                            // langsung memunculkan ulang activity sebelum keyguard aktif.
                            guardSuppressedUntil = SystemClock.elapsedRealtime() + 1500L
                            devicePolicyManager.lockNow()
                            result.success(true)
                        } else {
                            result.success(false)
                        }
                    }
                    "setSleepLockActive" -> {
                        val active = call.argument<Boolean>("active") ?: false
                        applySleepLockState(active)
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
        guardSuppressedUntil = 0L
        applyLockScreenFlags(active)
        if (active) {
            SleepLockGuardService.persistActive(this, true)
            SleepLockGuardService.start(this)
        } else {
            mainHandler.removeCallbacks(reassertLockRunnable)
            SleepLockGuardService.persistActive(this, false)
            SleepLockGuardService.stop(this)
        }
    }

    /** Menampilkan activity di atas keyguard dan menyalakan layar saat Sleep Lock. */
    private fun applyLockScreenFlags(show: Boolean) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(show)
            setTurnScreenOn(show)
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
        guardSuspended = true
        try {
            val intent = Intent(
                Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                Uri.parse("package:$packageName")
            )
            startActivityForResult(intent, requestCodeOverlayPermission)
        } catch (_: Exception) {
            guardSuspended = false
            pendingOverlayResult = null
            result.success(false)
        }
    }

    private fun shouldReassertLock(): Boolean {
        if (!sleepLockActive || guardSuspended || isFinishing) return false
        if (isActivityResumed) return false
        if (SystemClock.elapsedRealtime() < guardSuppressedUntil) return false
        return !keyguardManager.isKeyguardLocked
    }

    private fun scheduleReassertLock() {
        if (!sleepLockActive || guardSuspended || isFinishing) return
        mainHandler.removeCallbacks(reassertLockRunnable)
        mainHandler.postDelayed(reassertLockRunnable, 160L)
    }

    override fun onResume() {
        super.onResume()
        isActivityResumed = true
        mainHandler.removeCallbacks(reassertLockRunnable)
        if (sleepLockActive) {
            SleepLockGuardService.start(this)
        }
        if (pendingOverlayResult != null) {
            val pending = pendingOverlayResult
            mainHandler.postDelayed({
                if (pendingOverlayResult === pending) {
                    pendingOverlayResult = null
                    guardSuspended = false
                    pending?.success(canDrawOverlays())
                }
            }, 350L)
        }
    }

    override fun onPause() {
        isActivityResumed = false
        super.onPause()
        if (!sleepLockActive || guardSuspended || isFinishing) return
        if (!keyguardManager.isKeyguardLocked) {
            scheduleReassertLock()
        }
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        if (sleepLockActive && !guardSuspended && !isFinishing &&
            !keyguardManager.isKeyguardLocked
        ) {
            scheduleReassertLock()
        }
    }

    override fun onDestroy() {
        methodChannel?.setMethodCallHandler(null)
        methodChannel = null
        mainHandler.removeCallbacks(reassertLockRunnable)
        super.onDestroy()
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        when (requestCode) {
            requestCodeEnableAdmin -> {
                guardSuspended = false
                val active = resultCode == Activity.RESULT_OK &&
                    devicePolicyManager.isAdminActive(adminComponent)
                pendingAdminResult?.success(active)
                pendingAdminResult = null
            }
            requestCodeOverlayPermission -> {
                guardSuspended = false
                val granted = canDrawOverlays()
                pendingOverlayResult?.success(granted)
                pendingOverlayResult = null
            }
        }
    }
}

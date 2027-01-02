package id.ac.unida.sleeply.sleeply

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.provider.Settings
import org.json.JSONArray
import org.json.JSONObject

/**
 * Foreground service yang aktif hanya selama sesi Sleep Lock berjalan.
 * Tugasnya: mendengarkan ACTION_USER_PRESENT / ACTION_SCREEN_ON, memantau
 * layar setiap ~150ms, dan membawa kembali SleepLockScreen ke foreground
 * (< 250ms) saat pengguna menekan Home/Recent Apps atau berpindah aplikasi.
 */
class SleepLockGuardService : Service() {
    private var lockEventReceiver: BroadcastReceiver? = null
    private val monitorHandler = Handler(Looper.getMainLooper())

    private val monitorRunnable = object : Runnable {
        override fun run() {
            if (!isSleepLockActive(this@SleepLockGuardService)) {
                stopMonitor()
                stopSelf()
                return
            }
            // Hanya tarik kembali bila activity utama tidak sedang di depan,
            // bukan sedang membuka layar izin sistem (admin/overlay), dan
            // layar benar-benar menyala (jangan bangunkan layar saat tidur).
            val powerManager =
                getSystemService(Context.POWER_SERVICE) as? PowerManager
            val screenInteractive = powerManager?.isInteractive ?: true
            if (!MainActivity.isActivityForeground &&
                !MainActivity.isGuardSuspended &&
                screenInteractive
            ) {
                bringSleepLockToFront(
                    applicationContext,
                    ignoreDebounce = false
                )
            }
            monitorHandler.postDelayed(this, MONITOR_INTERVAL_MS)
        }
    }

    override fun onCreate() {
        super.onCreate()
        createNotificationChannels(this)
        registerLockEventReceiver()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        startForeground(NOTIFICATION_ID, buildOngoingNotification(this))
        if (!isSleepLockActive(this)) {
            stopMonitor()
            stopSelf()
            return START_NOT_STICKY
        }
        startMonitor()
        return START_STICKY
    }

    private fun startMonitor() {
        monitorHandler.removeCallbacks(monitorRunnable)
        monitorHandler.postDelayed(monitorRunnable, MONITOR_INTERVAL_MS)
    }

    private fun stopMonitor() {
        monitorHandler.removeCallbacks(monitorRunnable)
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onTaskRemoved(rootIntent: Intent?) {
        super.onTaskRemoved(rootIntent)
        if (isSleepLockActive(this)) {
            bringSleepLockToFront(
                applicationContext,
                ignoreDebounce = true
            )
        }
    }

    override fun onDestroy() {
        stopMonitor()
        unregisterLockEventReceiver()
        super.onDestroy()
    }

    private fun registerLockEventReceiver() {
        if (lockEventReceiver != null) return
        val receiver = SleepLockEventReceiver()
        val filter = IntentFilter().apply {
            addAction(Intent.ACTION_USER_PRESENT)
            addAction(Intent.ACTION_SCREEN_ON)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(receiver, filter, Context.RECEIVER_EXPORTED)
        } else {
            @Suppress("DEPRECATION")
            registerReceiver(receiver, filter)
        }
        lockEventReceiver = receiver
    }

    private fun unregisterLockEventReceiver() {
        val receiver = lockEventReceiver ?: return
        lockEventReceiver = null
        try {
            unregisterReceiver(receiver)
        } catch (_: IllegalArgumentException) {
            // Sudah tidak terdaftar.
        }
    }

    companion object {
        const val PREFS_NAME = "sleeply_lock_state"
        const val KEY_ACTIVE = "sleep_lock_active"
        const val ACTION_SHOW_SLEEP_LOCK =
            "id.ac.unida.sleeply.sleeply.action.SHOW_SLEEP_LOCK"
        const val ACTION_SHOW_WAKE_SUMMARY =
            "id.ac.unida.sleeply.sleeply.action.SHOW_WAKE_SUMMARY"
        const val EXTRA_ROUTE = "sleep_lock_route"
        const val ROUTE_SLEEP_LOCK = "sleep_lock"
        const val ROUTE_WAKE_SUMMARY = "wake_summary"

        // Sesi tidur yang sedang berjalan (sebelum jam bangun).
        private const val KEY_SESSION_START = "session_start_time"
        private const val KEY_SESSION_BEDTIME = "session_bedtime"
        private const val KEY_SESSION_WAKETIME = "session_waketime"
        private const val KEY_SESSION_WAKE_TARGET = "session_wake_target_ms"
        private const val KEY_SESSION_SCHEDULE_ID = "session_schedule_id"

        // Sesi tidur pending: jam bangun sudah tiba, tetapi waktu selesai
        // tidur baru dicatat saat pengguna membuka HP (ACTION_USER_PRESENT).
        const val KEY_PENDING_START = "pending_sleep_start_time"
        private const val KEY_PENDING_BEDTIME = "pending_sleep_bedtime"
        private const val KEY_PENDING_WAKETIME = "pending_sleep_waketime"
        private const val KEY_PENDING_WAKE_TARGET = "pending_sleep_wake_target_ms"
        private const val KEY_PENDING_SCHEDULE_ID = "pending_sleep_schedule_id"
        private const val KEY_PENDING_USER_PRESENT = "pending_sleep_user_present_ms"
        private const val KEY_PENDING_REMINDER_LOGS =
            "pending_bedtime_reminder_logs"

        private const val ACTION_START =
            "id.ac.unida.sleeply.sleeply.action.START_LOCK_GUARD"
        private const val CHANNEL_ID = "sleeply_lock_guard"
        private const val ALERT_CHANNEL_ID = "sleeply_lock_guard_alert"
        private const val WAKE_ALARM_CHANNEL_ID = "sleeply_wake_alarm_alert"
        const val BEDTIME_REMINDER_CHANNEL_ID = "sleeply_bedtime_reminder_v2"
        private const val NOTIFICATION_ID = 8501
        private const val FULLSCREEN_NOTIFICATION_ID = 8502
        private const val WAKE_NOTIFICATION_ID = 8503
        private const val REMINDER_NOTIFICATION_ID = 8504
        private const val BRING_DEBOUNCE_MS = 100L
        private const val MONITOR_INTERVAL_MS = 150L

        @Volatile
        private var lastBringAt = 0L

        private fun prefs(context: Context) = context
            .getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

        fun isSleepLockActive(context: Context): Boolean {
            return prefs(context).getBoolean(KEY_ACTIVE, false)
        }

        fun persistActive(context: Context, active: Boolean) {
            prefs(context)
                .edit()
                .putBoolean(KEY_ACTIVE, active)
                .apply()
        }

        /**
         * Menyimpan data sesi tidur baru. Seluruh pending lama (termasuk
         * `pending_sleep_start_time` dari jadwal sebelumnya) dibersihkan agar
         * jam mulai tidak menyisakan sesi lama.
         */
        fun saveSessionInfo(
            context: Context,
            startTimeMs: Long,
            bedtime: String?,
            waketime: String?,
            wakeTargetMs: Long,
            scheduleId: String?
        ) {
            prefs(context).edit()
                .putLong(KEY_SESSION_START, startTimeMs)
                .putString(KEY_SESSION_BEDTIME, bedtime)
                .putString(KEY_SESSION_WAKETIME, waketime)
                .putLong(KEY_SESSION_WAKE_TARGET, wakeTargetMs)
                .putString(KEY_SESSION_SCHEDULE_ID, scheduleId)
                .remove(KEY_PENDING_START)
                .remove(KEY_PENDING_BEDTIME)
                .remove(KEY_PENDING_WAKETIME)
                .remove(KEY_PENDING_WAKE_TARGET)
                .remove("pending_sleep_wake_limit_ms")
                .remove(KEY_PENDING_SCHEDULE_ID)
                .remove(KEY_PENDING_USER_PRESENT)
                .apply()
        }

        /**
         * Menyimpan sesi pending yang menunggu pengguna membuka HP. Waktu
         * `user_present` dipertahankan bila pending yang sama sudah ada.
         */
        fun savePendingInfo(
            context: Context,
            startTimeMs: Long,
            bedtime: String?,
            waketime: String?,
            wakeTargetMs: Long,
            scheduleId: String?
        ) {
            val p = prefs(context)
            val existingStart = p.getLong(KEY_PENDING_START, 0L)
            val existingUserPresent = if (existingStart == startTimeMs) {
                p.getLong(KEY_PENDING_USER_PRESENT, 0L)
            } else {
                0L
            }
            p.edit()
                .putLong(KEY_PENDING_START, startTimeMs)
                .putString(KEY_PENDING_BEDTIME, bedtime)
                .putString(KEY_PENDING_WAKETIME, waketime)
                .putLong(KEY_PENDING_WAKE_TARGET, wakeTargetMs)
                .putString(KEY_PENDING_SCHEDULE_ID, scheduleId)
                .putLong(KEY_PENDING_USER_PRESENT, existingUserPresent)
                .remove(KEY_SESSION_START)
                .remove(KEY_SESSION_BEDTIME)
                .remove(KEY_SESSION_WAKETIME)
                .remove(KEY_SESSION_WAKE_TARGET)
                .remove(KEY_SESSION_SCHEDULE_ID)
                .apply()
        }

        /** Membersihkan sisa sesi/pending sebelum jadwal tidur baru dimulai. */
        fun clearTrackingState(context: Context) {
            prefs(context).edit()
                .remove(KEY_SESSION_START)
                .remove(KEY_SESSION_BEDTIME)
                .remove(KEY_SESSION_WAKETIME)
                .remove(KEY_SESSION_WAKE_TARGET)
                .remove(KEY_SESSION_SCHEDULE_ID)
                .remove(KEY_PENDING_START)
                .remove(KEY_PENDING_BEDTIME)
                .remove(KEY_PENDING_WAKETIME)
                .remove(KEY_PENDING_WAKE_TARGET)
                .remove("pending_sleep_wake_limit_ms")
                .remove(KEY_PENDING_SCHEDULE_ID)
                .remove(KEY_PENDING_USER_PRESENT)
                .apply()
        }

        /** Menghapus sesi pending (setelah dicatat sebagai riwayat tidur). */
        fun clearPendingSleep(context: Context) {
            clearTrackingState(context)
        }

        fun hasPendingSleep(context: Context): Boolean {
            return prefs(context).getLong(KEY_PENDING_START, 0L) > 0L
        }

        /**
         * Memindahkan sesi aktif menjadi pending (jam bangun sudah tiba).
         * Mengembalikan snapshot pending terbaru.
         */
        fun promoteSessionToPending(
            context: Context,
            nowMs: Long = System.currentTimeMillis()
        ): HashMap<String, Any?>? {
            val p = prefs(context)
            if (p.getLong(KEY_PENDING_START, 0L) > 0L) {
                return snapshotFromPrefs(p)
            }
            val sessionStart = p.getLong(KEY_SESSION_START, 0L)
            if (sessionStart <= 0L) return null
            val target = p.getLong(KEY_SESSION_WAKE_TARGET, 0L)
                .let { if (it > 0L) it else nowMs }
            p.edit()
                .putLong(KEY_PENDING_START, sessionStart)
                .putString(KEY_PENDING_BEDTIME, p.getString(KEY_SESSION_BEDTIME, null))
                .putString(KEY_PENDING_WAKETIME, p.getString(KEY_SESSION_WAKETIME, null))
                .putLong(KEY_PENDING_WAKE_TARGET, target)
                .putString(KEY_PENDING_SCHEDULE_ID, p.getString(KEY_SESSION_SCHEDULE_ID, null))
                .putLong(KEY_PENDING_USER_PRESENT, 0L)
                .remove(KEY_SESSION_START)
                .remove(KEY_SESSION_BEDTIME)
                .remove(KEY_SESSION_WAKETIME)
                .remove(KEY_SESSION_WAKE_TARGET)
                .remove(KEY_SESSION_SCHEDULE_ID)
                .apply()
            return snapshotFromPrefs(p)
        }

        private fun snapshotFromPrefs(
            p: android.content.SharedPreferences
        ): HashMap<String, Any?>? {
            val pendingStart = p.getLong(KEY_PENDING_START, 0L)
            if (pendingStart > 0L) {
                return hashMapOf(
                    "active" to false,
                    "startTimeMs" to pendingStart,
                    "bedtime" to p.getString(KEY_PENDING_BEDTIME, null),
                    "waketime" to p.getString(KEY_PENDING_WAKETIME, null),
                    "wakeTargetMs" to p.getLong(KEY_PENDING_WAKE_TARGET, 0L),
                    "scheduleId" to p.getString(KEY_PENDING_SCHEDULE_ID, null),
                    "userPresentAtMs" to p.getLong(KEY_PENDING_USER_PRESENT, 0L)
                )
            }
            val sessionStart = p.getLong(KEY_SESSION_START, 0L)
            if (sessionStart > 0L) {
                return hashMapOf(
                    "active" to true,
                    "startTimeMs" to sessionStart,
                    "bedtime" to p.getString(KEY_SESSION_BEDTIME, null),
                    "waketime" to p.getString(KEY_SESSION_WAKETIME, null),
                    "wakeTargetMs" to p.getLong(KEY_SESSION_WAKE_TARGET, 0L),
                    "scheduleId" to p.getString(KEY_SESSION_SCHEDULE_ID, null),
                    "userPresentAtMs" to 0L
                )
            }
            return null
        }

        /** Snapshot sesi aktif atau pending untuk Flutter / pemulihan cold start. */
        fun getPendingSnapshot(context: Context): HashMap<String, Any?>? {
            return snapshotFromPrefs(prefs(context))
        }

        /** Menandai waktu pertama kali HP dibuka (unlock) setelah jam bangun. */
        fun markUserPresentIfPending(context: Context, atMs: Long): Boolean {
            val p = prefs(context)
            if (p.getLong(KEY_PENDING_START, 0L) <= 0L) return false
            if (p.getLong(KEY_PENDING_USER_PRESENT, 0L) > 0L) return false
            p.edit().putLong(KEY_PENDING_USER_PRESENT, atMs).apply()
            return true
        }

        fun start(context: Context) {
            val intent = Intent(context, SleepLockGuardService::class.java).apply {
                action = ACTION_START
            }
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    context.startForegroundService(intent)
                } else {
                    context.startService(intent)
                }
            } catch (_: Exception) {
                // Android 12+ dapat menolak start FGS dari background; event
                // receiver tetap menjadi cadangan saat layar dibuka kembali.
            }
        }

        fun stop(context: Context) {
            try {
                context.stopService(Intent(context, SleepLockGuardService::class.java))
            } catch (_: Exception) {
                // Abaikan bila service belum berjalan.
            }
        }

        /**
         * Menampilkan notifikasi kanal IMPORTANCE_HIGH dengan full-screen intent
         * agar Sleep Well dapat muncul otomatis saat alarm tidur berbunyi.
         */
        fun showFullScreenAlert(
            context: Context,
            scheduleId: String? = null,
            scheduleTitle: String? = null
        ) {
            try {
                val manager =
                    context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                createNotificationChannels(context)
                manager.notify(
                    FULLSCREEN_NOTIFICATION_ID,
                    buildFullScreenNotification(context, scheduleId, scheduleTitle)
                )
            } catch (_: Exception) {
                // Jangan pernah mengganggu alur layar kunci.
            }
        }

        /**
         * Notifikasi full-screen untuk alarm bangun yang tiba dari
         * AlarmManager native.
         */
        fun showWakeAlarmAlert(
            context: Context,
            scheduleId: String? = null,
            scheduleTitle: String? = null
        ) {
            try {
                val manager =
                    context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                createNotificationChannels(context)
                // Pastikan hanya ada satu notifikasi alarm bangun yang aktif
                // (tidak menumpuk dengan notifikasi Sleep Lock sebelumnya).
                manager.cancel(FULLSCREEN_NOTIFICATION_ID)
                manager.notify(
                    WAKE_NOTIFICATION_ID,
                    buildWakeAlarmNotification(context, scheduleId, scheduleTitle)
                )
            } catch (_: Exception) {
                // Abaikan; MainActivity tetap ditarik ke depan di bawah.
            }
        }

        fun clearSleepAlertNotification(context: Context) {
            try {
                val manager =
                    context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                manager.cancel(FULLSCREEN_NOTIFICATION_ID)
            } catch (_: Exception) {
                // Abaikan.
            }
        }

        fun clearWakeAlertNotification(context: Context) {
            try {
                val manager =
                    context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                manager.cancel(WAKE_NOTIFICATION_ID)
            } catch (_: Exception) {
                // Abaikan.
            }
        }

        fun bedtimeReminderMessage(
            reminderMinutes: Int,
            bedtime: String
        ): String {
            return "Pengingat Tidur • Sleep Lock akan aktif dalam " +
                "$reminderMinutes menit ($bedtime)"
        }

        /**
         * Menampilkan notifikasi pengingat sebelum Sleep Lock pada kanal
         * IMPORTANCE_HIGH (suara + getar) tepat ketika alarm pengingat tiba.
         */
        fun showBedtimeReminderAlert(
            context: Context,
            scheduleId: String? = null,
            scheduleTitle: String? = null,
            reminderMinutes: Int = 15,
            bedtime: String = "--:--"
        ): String {
            val message = bedtimeReminderMessage(reminderMinutes, bedtime)
            try {
                val manager =
                    context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                createNotificationChannels(context)
                val openIntent =
                    SleepLockAlarmScheduler.createOpenAppActivityIntent(context)
                val flags = PendingIntent.FLAG_UPDATE_CURRENT or
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        PendingIntent.FLAG_IMMUTABLE
                    } else {
                        0
                    }
                val contentIntent = PendingIntent.getActivity(
                    context,
                    102,
                    openIntent,
                    flags
                )
                val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    Notification.Builder(context, BEDTIME_REMINDER_CHANNEL_ID)
                } else {
                    @Suppress("DEPRECATION")
                    Notification.Builder(context)
                }
                val bigText = Notification.BigTextStyle().bigText(message)
                builder
                    .setSmallIcon(R.mipmap.ic_launcher)
                    .setContentTitle("Pengingat Tidur Sleeply")
                    .setContentText(message)
                    .setStyle(bigText)
                    .setTicker(message)
                    .setContentIntent(contentIntent)
                    .setAutoCancel(true)
                    .setCategory(Notification.CATEGORY_REMINDER)
                    .setPriority(Notification.PRIORITY_HIGH)
                    .setDefaults(
                        Notification.DEFAULT_SOUND or
                            Notification.DEFAULT_VIBRATE or
                            Notification.DEFAULT_LIGHTS
                    )
                if (!scheduleTitle.isNullOrEmpty()) {
                    builder.setSubText(scheduleTitle)
                }
                manager.notify(REMINDER_NOTIFICATION_ID, builder.build())
            } catch (_: Exception) {
                // Jangan pernah menggagalkan alur pengingat karena notifikasi.
            }
            return message
        }

        /**
         * Menyimpan log pengingat yang berbunyi (termasuk saat aplikasi mati)
         * ke penyimpanan native agar dapat diambil Flutter dan dicatat ke
         * NotificationLogProvider.
         */
        fun recordBedtimeReminderLog(
            context: Context,
            scheduleId: String?,
            reminderMinutes: Int,
            bedtime: String,
            message: String,
            timestampMs: Long
        ): HashMap<String, Any?> {
            val data = hashMapOf<String, Any?>(
                "scheduleId" to scheduleId,
                "reminderMinutes" to reminderMinutes,
                "bedtime" to bedtime,
                "message" to message,
                "timestampMs" to timestampMs
            )
            try {
                val p = prefs(context)
                val existing = p.getString(KEY_PENDING_REMINDER_LOGS, null)
                val array = if (existing.isNullOrBlank()) {
                    JSONArray()
                } else {
                    try {
                        JSONArray(existing)
                    } catch (_: Exception) {
                        JSONArray()
                    }
                }
                array.put(
                    JSONObject().apply {
                        put("scheduleId", scheduleId)
                        put("reminderMinutes", reminderMinutes)
                        put("bedtime", bedtime)
                        put("message", message)
                        put("timestampMs", timestampMs)
                    }
                )
                p.edit()
                    .putString(KEY_PENDING_REMINDER_LOGS, array.toString())
                    .apply()
            } catch (_: Exception) {
                // Abaikan kegagalan penyimpanan; event live tetap dikirim.
            }
            return data
        }

        fun consumeBedtimeReminderLogs(
            context: Context
        ): List<HashMap<String, Any?>> {
            val result = mutableListOf<HashMap<String, Any?>>()
            val p = prefs(context)
            val raw = p.getString(KEY_PENDING_REMINDER_LOGS, null)
            if (!raw.isNullOrBlank()) {
                try {
                    val array = JSONArray(raw)
                    for (index in 0 until array.length()) {
                        val item = array.optJSONObject(index) ?: continue
                        result.add(
                            hashMapOf(
                                "scheduleId" to
                                    if (item.isNull("scheduleId")) {
                                        null
                                    } else {
                                        item.optString("scheduleId")
                                    },
                                "reminderMinutes" to
                                    item.optInt("reminderMinutes", 15),
                                "bedtime" to
                                    item.optString("bedtime", "--:--"),
                                "message" to item.optString("message", ""),
                                "timestampMs" to
                                    item.optLong(
                                        "timestampMs",
                                        System.currentTimeMillis()
                                    )
                            )
                        )
                    }
                } catch (_: Exception) {
                    // Data rusak diabaikan.
                }
            }
            if (raw != null) {
                p.edit().remove(KEY_PENDING_REMINDER_LOGS).apply()
            }
            return result
        }

        /**
         * Membawa MainActivity ke depan dengan route alarm bangun agar Flutter
         * keluar dari SleepLockScreen dan menampilkan WakeAlarmScreen penuh.
         */
        fun bringWakeAlarmToFront(
            context: Context,
            scheduleId: String? = null,
            scheduleTitle: String? = null
        ) {
            val intent = SleepLockAlarmScheduler.createWakeAlarmActivityIntent(
                context.applicationContext,
                scheduleId,
                scheduleTitle
            )
            try {
                context.applicationContext.startActivity(intent)
            } catch (_: Exception) {
                // Notifikasi full-screen di atas tetap menjadi cadangan.
            }
        }

        /**
         * Membawa MainActivity ke Dashboard dengan banner ringkasan setelah
         * pengguna membuka HP (ACTION_USER_PRESENT), tanpa layar alarm maupun
         * Sleep Lock.
         */
        fun bringWakeSummaryToFront(context: Context) {
            val intent = SleepLockAlarmScheduler.createWakeSummaryActivityIntent(
                context.applicationContext
            )
            try {
                context.applicationContext.startActivity(intent)
            } catch (_: Exception) {
                // Bila OS menolak start dari background, ringkasan tetap
                // ditampilkan saat pengguna membuka aplikasi secara manual.
            }
        }

        /**
         * Membawa MainActivity (yang menampilkan SleepLockScreen) ke depan.
         * Bila izin overlay belum ada, kirim juga notifikasi full-screen intent
         * sebagai jalur cadangan agar Android tetap mengizinkan activity tampil.
         */
        fun bringSleepLockToFront(
            context: Context,
            ignoreDebounce: Boolean = false,
            scheduleId: String? = null,
            scheduleTitle: String? = null
        ) {
            if (!isSleepLockActive(context)) return

            val now = SystemClock.elapsedRealtime()
            synchronized(this) {
                if (!ignoreDebounce && now - lastBringAt < BRING_DEBOUNCE_MS) {
                    return
                }
                lastBringAt = now
            }

            val intent = buildSleepLockIntent(context, scheduleId, scheduleTitle)

            try {
                context.startActivity(intent)
            } catch (_: Exception) {
                // Cadangan di bawah tetap dijalankan.
            }

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M &&
                !Settings.canDrawOverlays(context)
            ) {
                postFullScreenFallback(context, scheduleId, scheduleTitle)
            }
        }

        private fun postFullScreenFallback(
            context: Context,
            scheduleId: String? = null,
            scheduleTitle: String? = null
        ) {
            showFullScreenAlert(context, scheduleId, scheduleTitle)
        }

        private fun createNotificationChannels(context: Context) {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
            val manager =
                context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

            val ongoing = NotificationChannel(
                CHANNEL_ID,
                "Penjaga Sleep Lock",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Menjaga layar Sleep Well tetap aktif selama sesi tidur."
                setShowBadge(false)
            }
            val alert = NotificationChannel(
                ALERT_CHANNEL_ID,
                "Sleep Lock Aktif",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Menampilkan kembali layar Sleep Well setelah HP dibuka."
            }
            val reminder = NotificationChannel(
                BEDTIME_REMINDER_CHANNEL_ID,
                "Pengingat Tidur Sleeply",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description =
                    "Pengingat otomatis sebelum jadwal tidur dimulai."
                enableVibration(true)
                vibrationPattern = longArrayOf(0, 400, 200, 400)
                enableLights(true)
                setShowBadge(true)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            }
            val wakeAlarm = NotificationChannel(
                WAKE_ALARM_CHANNEL_ID,
                "Alarm Bangun Sleeply",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description =
                    "Menampilkan layar alarm bangun penuh saat jadwal bangun tiba."
                enableVibration(true)
                vibrationPattern = longArrayOf(0, 500, 300, 500)
                enableLights(true)
                setShowBadge(true)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            }
            manager.createNotificationChannel(ongoing)
            manager.createNotificationChannel(alert)
            manager.createNotificationChannel(reminder)
            manager.createNotificationChannel(wakeAlarm)
        }

        private fun buildSleepLockIntent(
            context: Context,
            scheduleId: String? = null,
            scheduleTitle: String? = null
        ): Intent {
            return Intent(context, MainActivity::class.java).apply {
                action = ACTION_SHOW_SLEEP_LOCK
                addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP
                )
                putExtra(SleepLockAlarmScheduler.EXTRA_OPEN_SLEEP_LOCK, true)
                putExtra(EXTRA_ROUTE, ROUTE_SLEEP_LOCK)
                if (!scheduleId.isNullOrEmpty()) {
                    putExtra(SleepLockAlarmScheduler.EXTRA_SCHEDULE_ID, scheduleId)
                }
                if (!scheduleTitle.isNullOrEmpty()) {
                    putExtra(SleepLockAlarmScheduler.EXTRA_SCHEDULE_TITLE, scheduleTitle)
                }
            }
        }

        private fun contentPendingIntent(
            context: Context,
            scheduleId: String? = null,
            scheduleTitle: String? = null
        ): PendingIntent {
            val intent = buildSleepLockIntent(context, scheduleId, scheduleTitle)
            val flags = PendingIntent.FLAG_UPDATE_CURRENT or
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    PendingIntent.FLAG_IMMUTABLE
                } else {
                    0
                }
            return PendingIntent.getActivity(context, 100, intent, flags)
        }

        private fun buildOngoingNotification(context: Context): Notification {
            val pendingIntent = contentPendingIntent(context)
            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(context, CHANNEL_ID)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(context)
            }
            return builder
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle("Sleep Lock Aktif")
                .setContentText("Layar kunci Sleeply sedang menjaga sesi tidurmu.")
                .setContentIntent(pendingIntent)
                .setOngoing(true)
                .setCategory(Notification.CATEGORY_SERVICE)
                .build()
        }

        private fun buildFullScreenNotification(
            context: Context,
            scheduleId: String? = null,
            scheduleTitle: String? = null
        ): Notification {
            val pendingIntent = contentPendingIntent(context, scheduleId, scheduleTitle)
            val builder = alertNotificationBuilder(context)
            builder
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle("Sleep Lock Aktif")
                .setContentText("Ketuk untuk kembali ke Sleep Lock aktif.")
                .setContentIntent(pendingIntent)
                .setAutoCancel(true)
                .setCategory(Notification.CATEGORY_ALARM)
                .setPriority(Notification.PRIORITY_MAX)
                .setVisibility(Notification.VISIBILITY_PUBLIC)
                .setFullScreenIntent(pendingIntent, true)
            return builder.build()
        }

        private fun buildWakeAlarmNotification(
            context: Context,
            scheduleId: String? = null,
            scheduleTitle: String? = null
        ): Notification {
            val intent = SleepLockAlarmScheduler.createWakeAlarmActivityIntent(
                context,
                scheduleId,
                scheduleTitle
            )
            val flags = PendingIntent.FLAG_UPDATE_CURRENT or
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    PendingIntent.FLAG_IMMUTABLE
                } else {
                    0
                }
            val pendingIntent = PendingIntent.getActivity(context, 101, intent, flags)
            val builder = wakeAlarmNotificationBuilder(context)
            builder
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle("Alarm Bangun Sleeply")
                .setContentText("Ketuk untuk membuka layar alarm dan mematikannya.")
                .setContentIntent(pendingIntent)
                .setAutoCancel(true)
                .setCategory(Notification.CATEGORY_ALARM)
                .setPriority(Notification.PRIORITY_MAX)
                .setVisibility(Notification.VISIBILITY_PUBLIC)
                .setFullScreenIntent(pendingIntent, true)
            return builder.build()
        }

        private fun alertNotificationBuilder(context: Context): Notification.Builder {
            return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(context, ALERT_CHANNEL_ID)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(context)
            }
        }

        private fun wakeAlarmNotificationBuilder(
            context: Context
        ): Notification.Builder {
            return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(context, WAKE_ALARM_CHANNEL_ID)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(context)
                    .setPriority(Notification.PRIORITY_MAX)
            }
        }
    }
}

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

/**
 * Foreground service yang aktif hanya selama sesi Sleep Lock berjalan.
 * Tugasnya: mendengarkan ACTION_USER_PRESENT / ACTION_SCREEN_ON dan membawa
 * kembali SleepLockScreen ("Sleep Well") ke foreground setelah HP dibuka.
 */
class SleepLockGuardService : Service() {
    private var lockEventReceiver: BroadcastReceiver? = null
    private val watchdogHandler = Handler(Looper.getMainLooper())

    /**
     * Watchdog periodik: bila Sleep Lock aktif, layar menyala, dan
     * MainActivity tidak berada di foreground (mis. user menekan Home /
     * Recent Apps), segera tarik kembali SleepLockScreen ke depan.
     */
    private val watchdogRunnable = object : Runnable {
        override fun run() {
            if (isSleepLockActive(this@SleepLockGuardService)) {
                val canReassert = !MainActivity.isActivityInForeground &&
                    !MainActivity.isGuardSuspended
                if (canReassert) {
                    val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager
                    if (pm?.isInteractive == true) {
                        bringSleepLockToFront(
                            applicationContext,
                            ignoreDebounce = true
                        )
                    }
                }
            }
            watchdogHandler.postDelayed(this, WATCHDOG_INTERVAL_MS)
        }
    }

    override fun onCreate() {
        super.onCreate()
        createNotificationChannels(this)
        registerLockEventReceiver()
        watchdogHandler.postDelayed(watchdogRunnable, WATCHDOG_INTERVAL_MS)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        startForeground(NOTIFICATION_ID, buildOngoingNotification(this))
        if (!isSleepLockActive(this)) {
            stopSelf()
            return START_NOT_STICKY
        }
        return START_STICKY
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
        watchdogHandler.removeCallbacks(watchdogRunnable)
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
        const val EXTRA_ROUTE = "sleep_lock_route"
        const val ROUTE_SLEEP_LOCK = "sleep_lock"

        private const val ACTION_START =
            "id.ac.unida.sleeply.sleeply.action.START_LOCK_GUARD"
        private const val CHANNEL_ID = "sleeply_lock_guard"
        private const val ALERT_CHANNEL_ID = "sleeply_lock_guard_alert"
        private const val NOTIFICATION_ID = 8501
        private const val FULLSCREEN_NOTIFICATION_ID = 8502
        private const val BRING_DEBOUNCE_MS = 350L
        private const val WATCHDOG_INTERVAL_MS = 1000L

        @Volatile
        private var lastBringAt = 0L

        fun isSleepLockActive(context: Context): Boolean {
            return context
                .getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .getBoolean(KEY_ACTIVE, false)
        }

        fun persistActive(context: Context, active: Boolean) {
            context
                .getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putBoolean(KEY_ACTIVE, active)
                .apply()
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
            manager.createNotificationChannel(ongoing)
            manager.createNotificationChannel(alert)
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
                .setContentTitle("Sleep Well aktif")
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
            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(context, ALERT_CHANNEL_ID)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(context)
            }
            builder
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle("Sleep Well")
                .setContentText("Ketuk untuk kembali ke Sleep Lock aktif.")
                .setContentIntent(pendingIntent)
                .setAutoCancel(true)
                .setCategory(Notification.CATEGORY_ALARM)
                .setPriority(Notification.PRIORITY_MAX)
                .setFullScreenIntent(pendingIntent, true)
            return builder.build()
        }
    }
}

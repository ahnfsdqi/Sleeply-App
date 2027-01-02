package id.ac.unida.sleeply.sleeply

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar

/**
 * Menyimpan salinan jadwal tidur aktif di SharedPreferences dan menjadwalkan
 * AlarmManager pada jam tidur masing-masing jadwal, sehingga Sleep Lock tetap
 * terpicu walau aplikasi sedang ditutup atau berada di latar belakang.
 */
object SleepLockAlarmScheduler {
    const val ACTION_BEDTIME_ALARM =
        "id.ac.unida.sleeply.sleeply.action.BEDTIME_ALARM"
    const val ACTION_BEDTIME_REMINDER =
        "id.ac.unida.sleeply.sleeply.action.BEDTIME_REMINDER"
    const val ACTION_WAKE_ALARM =
        "id.ac.unida.sleeply.sleeply.action.WAKE_ALARM"
    const val ROUTE_WAKE_ALARM = "wake_alarm"
    const val ROUTE_WAKE_SUMMARY = "wake_summary"
    const val ACTION_SHOW_WAKE_SUMMARY =
        "id.ac.unida.sleeply.sleeply.action.SHOW_WAKE_SUMMARY"
    const val EXTRA_SCHEDULE_ID = "schedule_id"
    const val EXTRA_SCHEDULE_TITLE = "schedule_title"
    const val EXTRA_OPEN_SLEEP_LOCK = "open_sleep_lock"
    const val EXTRA_REMINDER_MINUTES = "reminder_minutes"
    const val EXTRA_BEDTIME = "bedtime"

    private const val PREFS_NAME = "sleeply_alarm_schedules"
    private const val KEY_SCHEDULES = "schedules_json"
    private const val KEY_REMINDER_MINUTES = "reminder_minutes"
    private const val KEY_NOTIFICATIONS_ENABLED = "notifications_enabled"
    private const val KEY_UID = "uid"
    private const val REQUEST_CODE_ALARM_BASE = 5100
    private const val REQUEST_CODE_SHOW_BASE = 7100
    private const val REQUEST_CODE_REMINDER_BASE = 5600
    private const val REQUEST_CODE_REMINDER_SHOW_BASE = 8600
    private const val REQUEST_CODE_WAKE_ALARM = 6100
    private const val REQUEST_CODE_WAKE_SHOW = 8100

    data class ScheduleSpec(
        val id: String,
        val label: String,
        val bedtime: String,
        val days: List<String>,
        val active: Boolean
    )

    fun syncSchedules(
        context: Context,
        rawSchedules: List<Map<String, Any?>>,
        reminderMinutes: Int = 15,
        notificationsEnabled: Boolean = true,
        uid: String? = null
    ) {
        val appContext = context.applicationContext
        val specs = rawSchedules.mapNotNull { map ->
            val id = (map["id"] as? String)?.trim().orEmpty()
            val bedtime = (map["bedtime"] as? String)?.trim().orEmpty()
            if (id.isEmpty() || bedtime.isEmpty()) return@mapNotNull null
            val rawDays = map["days"] as? List<*> ?: emptyList<Any?>()
            val days = rawDays.mapNotNull { item -> item?.toString() }
            ScheduleSpec(
                id = id,
                label = (map["label"] as? String)?.trim().orEmpty()
                    .ifEmpty { "Jadwal Tidur" },
                bedtime = bedtime,
                days = days,
                active = (map["active"] as? Boolean) ?: false
            )
        }

        val previous = readSchedules(appContext)
        cancelAlarms(appContext, previous)
        saveSchedules(appContext, specs)
        saveSettings(
            appContext,
            reminderMinutes = reminderMinutes.coerceIn(0, 240),
            notificationsEnabled = notificationsEnabled,
            uid = uid
        )
        scheduleAll(appContext, specs)
    }

    fun rescheduleAll(context: Context) {
        val appContext = context.applicationContext
        val specs = readSchedules(appContext)
        cancelAlarms(appContext, specs)
        scheduleAll(appContext, specs)
    }

    private fun saveSettings(
        context: Context,
        reminderMinutes: Int,
        notificationsEnabled: Boolean,
        uid: String?
    ) {
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putInt(KEY_REMINDER_MINUTES, reminderMinutes)
            .putBoolean(KEY_NOTIFICATIONS_ENABLED, notificationsEnabled)
            .putString(KEY_UID, uid)
            .apply()
    }

    private fun reminderMinutes(context: Context): Int {
        return context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getInt(KEY_REMINDER_MINUTES, 15)
            .coerceIn(0, 240)
    }

    private fun notificationsEnabled(context: Context): Boolean {
        return context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getBoolean(KEY_NOTIFICATIONS_ENABLED, true)
    }

    fun currentUid(context: Context): String? {
        return context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getString(KEY_UID, null)
    }

    fun readStoredReminderMinutes(context: Context): Int {
        return reminderMinutes(context)
    }

    fun readStoredBedtime(context: Context, scheduleId: String?): String {
        if (scheduleId.isNullOrEmpty()) return "--:--"
        val spec = readSchedules(context).firstOrNull { it.id == scheduleId }
        return spec?.bedtime ?: "--:--"
    }

    private fun saveSchedules(context: Context, specs: List<ScheduleSpec>) {
        val array = JSONArray()
        for (spec in specs) {
            val item = JSONObject().apply {
                put("id", spec.id)
                put("label", spec.label)
                put("bedtime", spec.bedtime)
                put("days", JSONArray(spec.days))
                put("active", spec.active)
            }
            array.put(item)
        }
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_SCHEDULES, array.toString())
            .apply()
    }

    private fun readSchedules(context: Context): List<ScheduleSpec> {
        val raw = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getString(KEY_SCHEDULES, null)
            ?: return emptyList()
        if (raw.isBlank()) return emptyList()
        return try {
            val array = JSONArray(raw)
            val result = mutableListOf<ScheduleSpec>()
            for (index in 0 until array.length()) {
                val item = array.optJSONObject(index) ?: continue
                val id = item.optString("id").trim()
                val bedtime = item.optString("bedtime").trim()
                if (id.isEmpty() || bedtime.isEmpty()) continue
                val daysArray = item.optJSONArray("days") ?: JSONArray()
                val days = mutableListOf<String>()
                for (dayIndex in 0 until daysArray.length()) {
                    val value = daysArray.optString(dayIndex).trim()
                    if (value.isNotEmpty()) days.add(value)
                }
                result.add(
                    ScheduleSpec(
                        id = id,
                        label = item.optString("label", "Jadwal Tidur"),
                        bedtime = bedtime,
                        days = days,
                        active = item.optBoolean("active", false)
                    )
                )
            }
            result
        } catch (_: Exception) {
            emptyList()
        }
    }

    private fun scheduleAll(context: Context, specs: List<ScheduleSpec>) {
        val alarmManager =
            context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val now = System.currentTimeMillis()
        val reminderMins = reminderMinutes(context)
        val allowReminder = notificationsEnabled(context) && reminderMins > 0
        for (spec in specs) {
            if (!spec.active) continue
            val triggerAt = nextTriggerAt(spec, now)
            if (triggerAt != null) {
                val operation = alarmPendingIntent(context, spec)
                scheduleAlarm(alarmManager, context, spec, triggerAt, operation)
            }
            if (allowReminder) {
                val reminderAt = nextReminderTriggerAt(spec, now, reminderMins)
                if (reminderAt != null) {
                    val reminderOperation = reminderPendingIntent(
                        context,
                        spec,
                        reminderMins
                    )
                    val reminderShow = reminderShowPendingIntent(context, spec)
                    scheduleWithAlarmClock(
                        alarmManager,
                        reminderAt,
                        reminderOperation,
                        reminderShow
                    )
                }
            }
        }
    }

    /**
     * Menghitung waktu pengingat tepat `waktu_tidur - reminderMinutes` detik
     * ke-00 pada hari aktif berikutnya.
     */
    internal fun nextReminderTriggerAt(
        spec: ScheduleSpec,
        now: Long,
        reminderMinutes: Int
    ): Long? {
        if (reminderMinutes <= 0) return null
        val parts = spec.bedtime.split(":")
        if (parts.size != 2) return null
        val hour = parts[0].trim().toIntOrNull() ?: return null
        val minute = parts[1].trim().toIntOrNull() ?: return null
        if (hour !in 0..23 || minute !in 0..59) return null

        val activeDays = activeDayLabels(spec.days)
        val leadMs = reminderMinutes * 60_000L

        // 0..8: bila `now` tepat sama dengan waktu pengingat hari ini, offset
        // 0..7 tidak menghasilkan trigger > now untuk jadwal mingguan; offset
        // 8 menemukan kemunculan minggu berikutnya pada hari yang sama.
        for (offset in 0..8) {
            val bedtimeCalendar = Calendar.getInstance().apply {
                timeInMillis = now
                add(Calendar.DAY_OF_YEAR, offset)
                set(Calendar.HOUR_OF_DAY, hour)
                set(Calendar.MINUTE, minute)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }
            // Label hari mengikuti hari waktu tidur (bukan hari kalender
            // pengingat, yang bisa jatuh sehari sebelumnya untuk jadwal lewat
            // tengah malam).
            val dayLabel = dayLabel(bedtimeCalendar.get(Calendar.DAY_OF_WEEK))
            if (!activeDays.contains(dayLabel)) continue
            val triggerAt = bedtimeCalendar.timeInMillis - leadMs
            if (triggerAt > now) return triggerAt
        }
        return null
    }

    /**
     * Menjadwalkan alarm bangun native memakai setAlarmClock tepat pada
     * detik ke-00 jam bangun target, bahkan ketika aplikasi sudah ditutup.
     */
    fun scheduleWakeAlarm(
        context: Context,
        triggerAtMs: Long,
        scheduleId: String?,
        scheduleTitle: String?
    ) {
        val appContext = context.applicationContext
        val alarmManager =
            appContext.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val now = System.currentTimeMillis()
        // Pastikan akhir Sleep Lock selalu jatuh tepat detik ke-00 bila
        // pemanggil mengirim milidetik di dalam menit yang masih di depan.
        val normalizedTrigger = if (triggerAtMs % 60_000L == 0L) {
            triggerAtMs
        } else {
            val floored = triggerAtMs - (triggerAtMs % 60_000L)
            if (floored > now) floored else triggerAtMs
        }
        if (normalizedTrigger <= now) return
        val operation = wakeAlarmPendingIntent(
            appContext,
            scheduleId,
            scheduleTitle
        )
        val showIntent = wakeShowPendingIntent(
            appContext,
            scheduleId,
            scheduleTitle
        )
        scheduleWithAlarmClock(
            alarmManager,
            normalizedTrigger,
            operation,
            showIntent
        )
    }

    fun cancelWakeAlarm(context: Context) {
        val appContext = context.applicationContext
        val alarmManager =
            appContext.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val operation = wakeAlarmPendingIntent(appContext, null, null)
        try {
            alarmManager.cancel(operation)
        } catch (_: Exception) {
            // Abaikan.
        }
        operation.cancel()
    }

    private fun scheduleAlarm(
        alarmManager: AlarmManager,
        context: Context,
        spec: ScheduleSpec,
        triggerAt: Long,
        operation: PendingIntent
    ) {
        // Selalu utamakan setAlarmClock agar alarm jadwal tidur terpicu tepat
        // pada detik ke-00 dan ditampilkan sebagai alarm aktif di sistem.
        val showIntent = showSleepLockPendingIntent(context, spec)
        scheduleWithAlarmClock(
            alarmManager,
            triggerAt,
            operation,
            showIntent
        )
    }

    private fun scheduleWithAlarmClock(
        alarmManager: AlarmManager,
        triggerAt: Long,
        operation: PendingIntent,
        showIntent: PendingIntent
    ) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
            try {
                alarmManager.setAlarmClock(
                    AlarmManager.AlarmClockInfo(triggerAt, showIntent),
                    operation
                )
                return
            } catch (_: SecurityException) {
                // Izin exact alarm mungkin belum diberikan; coba jalur exact
                // lalu inexact di bawah.
            } catch (_: Exception) {
                // Coba jalur exact/inexact di bawah.
            }
        }

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                alarmManager.setExactAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    triggerAt,
                    operation
                )
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.KITKAT) {
                alarmManager.setExact(
                    AlarmManager.RTC_WAKEUP,
                    triggerAt,
                    operation
                )
            } else {
                alarmManager.set(AlarmManager.RTC_WAKEUP, triggerAt, operation)
            }
        } catch (_: SecurityException) {
            scheduleInexact(alarmManager, triggerAt, operation)
        } catch (_: Exception) {
            scheduleInexact(alarmManager, triggerAt, operation)
        }
    }

    private fun scheduleInexact(
        alarmManager: AlarmManager,
        triggerAt: Long,
        operation: PendingIntent
    ) {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                alarmManager.setAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    triggerAt,
                    operation
                )
            } else {
                alarmManager.set(AlarmManager.RTC_WAKEUP, triggerAt, operation)
            }
        } catch (_: Exception) {
            // Abaikan bila OS menolak seluruh alarm.
        }
    }

    private fun cancelAlarms(context: Context, specs: List<ScheduleSpec>) {
        val alarmManager =
            context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val reminderMins = reminderMinutes(context)
        for (spec in specs) {
            val operation = alarmPendingIntent(context, spec)
            try {
                alarmManager.cancel(operation)
            } catch (_: Exception) {
                // Abaikan.
            }
            operation.cancel()
            // Batalkan juga alarm pengingat (kode request berbeda, jadi
            // harus memakai PendingIntent dengan extra yang sama persis).
            val reminderOperation =
                reminderPendingIntent(context, spec, reminderMins)
            try {
                alarmManager.cancel(reminderOperation)
            } catch (_: Exception) {
                // Abaikan.
            }
            reminderOperation.cancel()
        }
    }

    private fun reminderPendingIntent(
        context: Context,
        spec: ScheduleSpec,
        reminderMinutes: Int
    ): PendingIntent {
        val intent = Intent(context, SleepLockAlarmReceiver::class.java).apply {
            action = ACTION_BEDTIME_REMINDER
            putExtra(EXTRA_SCHEDULE_ID, spec.id)
            putExtra(EXTRA_SCHEDULE_TITLE, spec.label)
            putExtra(EXTRA_BEDTIME, spec.bedtime)
            putExtra(EXTRA_REMINDER_MINUTES, reminderMinutes)
        }
        return PendingIntent.getBroadcast(
            context,
            REQUEST_CODE_REMINDER_BASE + requestCodeFor(spec.id),
            intent,
            pendingIntentFlags()
        )
    }

    private fun reminderShowPendingIntent(
        context: Context,
        spec: ScheduleSpec
    ): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP
            )
            putExtra(EXTRA_SCHEDULE_ID, spec.id)
            putExtra(EXTRA_SCHEDULE_TITLE, spec.label)
        }
        return PendingIntent.getActivity(
            context,
            REQUEST_CODE_REMINDER_SHOW_BASE + requestCodeFor(spec.id),
            intent,
            pendingIntentFlags()
        )
    }

    fun createOpenAppActivityIntent(context: Context): Intent {
        return Intent(context, MainActivity::class.java).apply {
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP
            )
        }
    }

    private fun requestCodeFor(scheduleId: String): Int {
        return (scheduleId.hashCode() and 0x7FFFFFF) % 100000
    }

    private fun pendingIntentFlags(): Int {
        return PendingIntent.FLAG_UPDATE_CURRENT or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                PendingIntent.FLAG_IMMUTABLE
            } else {
                0
            }
    }

    private fun alarmPendingIntent(
        context: Context,
        spec: ScheduleSpec
    ): PendingIntent {
        val intent = Intent(context, SleepLockAlarmReceiver::class.java).apply {
            action = ACTION_BEDTIME_ALARM
            putExtra(EXTRA_SCHEDULE_ID, spec.id)
            putExtra(EXTRA_SCHEDULE_TITLE, spec.label)
        }
        return PendingIntent.getBroadcast(
            context,
            REQUEST_CODE_ALARM_BASE + requestCodeFor(spec.id),
            intent,
            pendingIntentFlags()
        )
    }

    private fun showSleepLockPendingIntent(
        context: Context,
        spec: ScheduleSpec
    ): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            action = SleepLockGuardService.ACTION_SHOW_SLEEP_LOCK
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP
            )
            putExtra(EXTRA_OPEN_SLEEP_LOCK, true)
            putExtra(SleepLockGuardService.EXTRA_ROUTE, SleepLockGuardService.ROUTE_SLEEP_LOCK)
            putExtra(EXTRA_SCHEDULE_ID, spec.id)
            putExtra(EXTRA_SCHEDULE_TITLE, spec.label)
        }
        return PendingIntent.getActivity(
            context,
            REQUEST_CODE_SHOW_BASE + requestCodeFor(spec.id),
            intent,
            pendingIntentFlags()
        )
    }

    fun createWakeAlarmActivityIntent(
        context: Context,
        scheduleId: String?,
        scheduleTitle: String?
    ): Intent {
        return Intent(context, MainActivity::class.java).apply {
            action = ACTION_WAKE_ALARM
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP
            )
            putExtra(SleepLockGuardService.EXTRA_ROUTE, ROUTE_WAKE_ALARM)
            putExtra(EXTRA_SCHEDULE_ID, scheduleId)
            putExtra(EXTRA_SCHEDULE_TITLE, scheduleTitle)
        }
    }

    fun createWakeSummaryActivityIntent(context: Context): Intent {
        return Intent(context, MainActivity::class.java).apply {
            action = ACTION_SHOW_WAKE_SUMMARY
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP
            )
            putExtra(SleepLockGuardService.EXTRA_ROUTE, ROUTE_WAKE_SUMMARY)
        }
    }

    private fun wakeAlarmPendingIntent(
        context: Context,
        scheduleId: String?,
        scheduleTitle: String?
    ): PendingIntent {
        val intent = Intent(context, SleepLockAlarmReceiver::class.java).apply {
            action = ACTION_WAKE_ALARM
            putExtra(EXTRA_SCHEDULE_ID, scheduleId)
            putExtra(EXTRA_SCHEDULE_TITLE, scheduleTitle)
        }
        return PendingIntent.getBroadcast(
            context,
            REQUEST_CODE_WAKE_ALARM,
            intent,
            pendingIntentFlags()
        )
    }

    private fun wakeShowPendingIntent(
        context: Context,
        scheduleId: String?,
        scheduleTitle: String?
    ): PendingIntent {
        val intent = createWakeAlarmActivityIntent(
            context,
            scheduleId,
            scheduleTitle
        )
        return PendingIntent.getActivity(
            context,
            REQUEST_CODE_WAKE_SHOW,
            intent,
            pendingIntentFlags()
        )
    }

    internal fun nextTriggerAt(spec: ScheduleSpec, now: Long): Long? {
        val parts = spec.bedtime.split(":")
        if (parts.size != 2) return null
        val hour = parts[0].trim().toIntOrNull() ?: return null
        val minute = parts[1].trim().toIntOrNull() ?: return null
        if (hour !in 0..23 || minute !in 0..59) return null

        // Bila daftar hari kosong, perlakukan sebagai setiap hari.
        val activeDays = activeDayLabels(spec.days)

        for (offset in 0..7) {
            val candidate = Calendar.getInstance().apply {
                timeInMillis = now
                add(Calendar.DAY_OF_YEAR, offset)
                set(Calendar.HOUR_OF_DAY, hour)
                set(Calendar.MINUTE, minute)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }
            // Hari ini hanya dipakai bila jam mulai benar-benar masih di masa
            // depan. Jam yang sudah lewat dilewati ke hari aktif berikutnya
            // agar tidak memicu Sleep Lock secara tiba-tiba saat jadwal disimpan.
            if (candidate.timeInMillis <= now) continue
            val dayLabel = dayLabel(candidate.get(Calendar.DAY_OF_WEEK))
            if (activeDays.contains(dayLabel)) {
                return candidate.timeInMillis
            }
        }
        return null
    }

    private val allDayLabels = setOf(
        "Sen", "Sel", "Rab", "Kam", "Jum", "Sab", "Min"
    )

    private fun activeDayLabels(days: List<String>): Set<String> {
        val normalized = days
            .map { it.trim() }
            .filter { it.isNotEmpty() }
        if (normalized.isEmpty()) return allDayLabels
        return normalized.mapNotNull { normalizeDayLabel(it) }.toSet()
    }

    private fun normalizeDayLabel(raw: String): String? {
        return when (raw.trim().lowercase()) {
            "sen", "senin" -> "Sen"
            "sel", "selasa" -> "Sel"
            "rab", "rabu" -> "Rab"
            "kam", "kamis" -> "Kam"
            "jum", "jumat", "jum'at" -> "Jum"
            "sab", "sabtu" -> "Sab"
            "min", "minggu" -> "Min"
            else -> null
        }
    }

    private fun dayLabel(calendarDay: Int): String {
        return when (calendarDay) {
            Calendar.MONDAY -> "Sen"
            Calendar.TUESDAY -> "Sel"
            Calendar.WEDNESDAY -> "Rab"
            Calendar.THURSDAY -> "Kam"
            Calendar.FRIDAY -> "Jum"
            Calendar.SATURDAY -> "Sab"
            else -> "Min"
        }
    }
}

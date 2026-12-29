package id.ac.unida.sleeply.sleeply

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Menerima alarm jam tidur dari AlarmManager (serta boot/update aplikasi).
 * Saat alarm berbunyi: aktifkan status Sleep Lock native, jalankan foreground
 * guard service, buka MainActivity langsung ke SleepLockScreen, lalu jadwalkan
 * alarm berikutnya agar rantai jadwal tetap berjalan tanpa membuka aplikasi.
 */
class SleepLockAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action ?: return
        when (action) {
            SleepLockAlarmScheduler.ACTION_BEDTIME_ALARM -> {
                val scheduleId =
                    intent.getStringExtra(SleepLockAlarmScheduler.EXTRA_SCHEDULE_ID)
                val scheduleTitle =
                    intent.getStringExtra(SleepLockAlarmScheduler.EXTRA_SCHEDULE_TITLE)

                // Persistensi ini dibaca oleh SleepLockGuardService dan
                // MainActivity walau proses Flutter belum berjalan.
                SleepLockGuardService.persistActive(context, true)
                SleepLockGuardService.start(context)
                SleepLockGuardService.bringSleepLockToFront(
                    context,
                    ignoreDebounce = true,
                    scheduleId = scheduleId,
                    scheduleTitle = scheduleTitle
                )

                // Siapkan alarm untuk jadwal berikutnya.
                SleepLockAlarmScheduler.rescheduleAll(context)
            }

            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            "android.intent.action.QUICKBOOT_POWERON",
            "com.htc.intent.action.QUICKBOOT_POWERON" -> {
                SleepLockAlarmScheduler.rescheduleAll(context)
            }
        }
    }
}

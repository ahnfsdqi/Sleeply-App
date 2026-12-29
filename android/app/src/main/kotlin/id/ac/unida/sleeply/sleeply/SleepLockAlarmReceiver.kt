package id.ac.unida.sleeply.sleeply

import android.app.admin.DevicePolicyManager
import android.content.BroadcastReceiver
import android.content.ComponentName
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

                // 1) Kunci layar fisik lebih dulu bila Device Admin aktif.
                lockDeviceIfAdmin(context)

                // 2) Tandai sesi aktif & jalankan penjaga Sleep Lock dengan
                // notifikasi IMPORTANCE_HIGH + full-screen intent.
                SleepLockGuardService.persistActive(context, true)
                SleepLockGuardService.start(context)
                SleepLockGuardService.showFullScreenAlert(
                    context,
                    scheduleId = scheduleId,
                    scheduleTitle = scheduleTitle
                )

                // 3) Buka MainActivity (SleepLockScreen / "Sleep Well")
                // dengan showWhenLocked + turnScreenOn.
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

    private fun lockDeviceIfAdmin(context: Context) {
        val dpm = context.getSystemService(Context.DEVICE_POLICY_SERVICE)
            as? DevicePolicyManager ?: return
        val component = ComponentName(context, SleeplyDeviceAdminReceiver::class.java)
        if (!dpm.isAdminActive(component)) return
        try {
            dpm.lockNow()
        } catch (_: SecurityException) {
            // Izin Device Admin dicabut di tengah proses; lanjutkan alur alarm.
        } catch (_: Exception) {
            // Jangan ganggu penjadwalan bila lockNow gagal.
        }
    }
}

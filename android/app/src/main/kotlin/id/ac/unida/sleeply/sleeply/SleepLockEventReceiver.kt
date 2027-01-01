package id.ac.unida.sleeply.sleeply

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Menerima event layar menyala / HP selesai dibuka kuncinya. Bila sesi
 * Sleep Lock sedang aktif, layar "Sleep Well" langsung dibawa ke depan.
 */
class SleepLockEventReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action ?: return
        if (action == Intent.ACTION_USER_PRESENT) {
            if (SleepLockGuardService.isSleepLockActive(context)) {
                SleepLockGuardService.bringSleepLockToFront(
                    context,
                    ignoreDebounce = true
                )
                return
            }
            // HP dibuka setelah jam bangun: catat waktu unlock dan tampilkan
            // ringkasan Dashboard (tanpa alarm/lockscreen). Bila MainActivity
            // masih hidup, receiver dinamis di dalamnya yang menangani lebih
            // dulu agar tidak terjadi pemrosesan ganda.
            if (SleepLockGuardService.hasPendingSleep(context)) {
                val now = System.currentTimeMillis()
                SleepLockGuardService.markUserPresentIfPending(context, now)
                if (!MainActivity.hasRunningActivity()) {
                    SleepLockGuardService.bringWakeSummaryToFront(context)
                }
            }
            return
        }
        if (action == Intent.ACTION_SCREEN_ON &&
            SleepLockGuardService.isSleepLockActive(context)
        ) {
            SleepLockGuardService.bringSleepLockToFront(
                context,
                ignoreDebounce = true
            )
        }
    }
}

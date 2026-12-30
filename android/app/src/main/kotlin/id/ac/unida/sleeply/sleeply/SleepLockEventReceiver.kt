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
        if (action != Intent.ACTION_USER_PRESENT && action != Intent.ACTION_SCREEN_ON) {
            return
        }
        if (SleepLockGuardService.isSleepLockActive(context)) {
            SleepLockGuardService.bringSleepLockToFront(
                context,
                ignoreDebounce = true
            )
        }
    }
}

package com.motherindia.foodshop.mother_india_mobile

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInstaller
import android.os.Build
import android.util.Log

/**
 * Receives the result of a PackageInstaller session. When the session requires
 * user confirmation, Android sends STATUS_PENDING_USER_ACTION with the system
 * installer's confirmation intent; that intent must be launched or no install
 * UI appears. The remaining statuses are logged so a failed commit can be
 * diagnosed from logcat.
 */
class UpdateInstallReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val status = intent.getIntExtra(
            PackageInstaller.EXTRA_STATUS,
            PackageInstaller.STATUS_FAILURE,
        )
        val message = intent.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE)
        Log.i("AppUpdate", "Install session finished: status=$status message=$message")
        if (status != PackageInstaller.STATUS_PENDING_USER_ACTION) return
        val confirmation = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(Intent.EXTRA_INTENT, Intent::class.java)
        } else {
            @Suppress("DEPRECATION")
            intent.getParcelableExtra<Intent>(Intent.EXTRA_INTENT)
        }
        if (confirmation == null) {
            Log.w("AppUpdate", "Install confirmation intent missing")
            return
        }
        confirmation.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        try {
            context.startActivity(confirmation)
            Log.i("AppUpdate", "Install confirmation opened")
        } catch (error: Exception) {
            Log.e("AppUpdate", "Could not open install confirmation", error)
        }
    }
}

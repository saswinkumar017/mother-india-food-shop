package com.motherindia.foodshop.mother_india_mobile

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInstaller
import android.util.Log

/**
 * Receives the result of a PackageInstaller session. The system installer UI
 * already tells the owner what happened; this receiver records the status so a
 * failed commit can be diagnosed from logcat.
 */
class UpdateInstallReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val status = intent.getIntExtra(
            PackageInstaller.EXTRA_STATUS,
            PackageInstaller.STATUS_FAILURE,
        )
        val message = intent.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE)
        Log.i("AppUpdate", "Install session finished: status=$status message=$message")
    }
}

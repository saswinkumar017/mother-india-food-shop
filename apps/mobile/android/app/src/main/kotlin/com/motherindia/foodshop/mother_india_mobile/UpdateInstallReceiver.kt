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
        val sessionId = intent.getIntExtra(UpdateInstallResults.EXTRA_SESSION_ID, -1)
            .takeIf { it >= 0 }
        Log.i("AppUpdate", "Install session finished: status=$status message=$message session=$sessionId")
        when (status) {
            PackageInstaller.STATUS_PENDING_USER_ACTION -> openConfirmation(context, intent, sessionId)
            PackageInstaller.STATUS_SUCCESS -> {
                UpdateInstallResults.report(sessionId, InstallOutcome.Installed)
            }
            else -> {
                UpdateInstallResults.report(
                    sessionId,
                    UpdateInstallResults.failureFor(status, message),
                )
            }
        }
    }

    private fun openConfirmation(context: Context, intent: Intent, sessionId: Int?) {
        val confirmation = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(Intent.EXTRA_INTENT, Intent::class.java)
        } else {
            @Suppress("DEPRECATION")
            intent.getParcelableExtra<Intent>(Intent.EXTRA_INTENT)
        }
        if (confirmation == null) {
            Log.w("AppUpdate", "Install confirmation intent missing")
            UpdateInstallResults.report(
                sessionId,
                InstallOutcome.Failed("install_failed", "Android did not provide an install confirmation."),
            )
            return
        }
        confirmation.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        try {
            context.startActivity(confirmation)
            Log.i("AppUpdate", "Install confirmation opened")
            UpdateInstallResults.report(sessionId, InstallOutcome.PromptOpened)
        } catch (error: Exception) {
            Log.e("AppUpdate", "Could not open install confirmation", error)
            UpdateInstallResults.report(
                sessionId,
                InstallOutcome.Failed("install_failed", "Could not open the Android install prompt."),
            )
        }
    }
}

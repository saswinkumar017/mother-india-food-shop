package com.motherindia.foodshop.mother_india_mobile

import android.content.pm.PackageInstaller
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodChannel

/** Result reported by [UpdateInstallReceiver] for one PackageInstaller session. */
internal sealed interface InstallOutcome {
    data object PromptOpened : InstallOutcome
    data object Installed : InstallOutcome
    data class Failed(val code: String, val message: String) : InstallOutcome
}

/**
 * Bridges the asynchronous PackageInstaller status broadcast back to the Dart
 * `installApk` call. Waiting for the receiver's first status lets the app
 * distinguish "system confirmation opened" from a failed, blocked or timed-out
 * install instead of always reporting success immediately after commit.
 */
internal object UpdateInstallResults {
    const val EXTRA_SESSION_ID = "com.motherindia.foodshop.EXTRA_INSTALL_SESSION_ID"
    private const val WAIT_TIMEOUT_MS = 20_000L
    private const val RECENT_TTL_MS = 60_000L

    private val main = Handler(Looper.getMainLooper())

    private class Waiter(val sessionId: Int, val result: MethodChannel.Result) {
        var settled = false
        var timeout: Runnable? = null
    }

    private var waiter: Waiter? = null
    private val recent = LinkedHashMap<Int, Pair<InstallOutcome, Long>>()

    /** Waits on the main thread for the receiver's status for [sessionId]. */
    fun await(sessionId: Int, result: MethodChannel.Result) {
        if (Looper.myLooper() != Looper.getMainLooper()) {
            main.post { await(sessionId, result) }
            return
        }
        takeRecent(sessionId)?.let { outcome ->
            complete(result, outcome)
            return
        }
        val current = waiter
        if (current != null && !current.settled) {
            result.error(
                "install_in_progress",
                "Another update is already waiting for the Android installer.",
                null,
            )
            return
        }
        val pending = Waiter(sessionId, result)
        waiter = pending
        val timeout = Runnable {
            if (pending.settled) return@Runnable
            pending.settled = true
            if (waiter === pending) waiter = null
            result.error("install_prompt_timeout", "Android did not answer the install request.", null)
        }
        pending.timeout = timeout
        main.postDelayed(timeout, WAIT_TIMEOUT_MS)
    }

    /** Called by [UpdateInstallReceiver] when a session reports status. */
    fun report(sessionId: Int?, outcome: InstallOutcome) {
        main.post {
            val pending = waiter
            val matches = pending != null &&
                !pending.settled &&
                (sessionId == null || pending.sessionId == sessionId)
            if (matches) {
                pending.settled = true
                pending.timeout?.let { main.removeCallbacks(it) }
                waiter = null
                complete(pending.result, outcome)
                return@post
            }
            if (sessionId != null) remember(sessionId, outcome)
        }
    }

    fun failureFor(status: Int, message: String?): InstallOutcome.Failed {
        val detail = message?.trim().orEmpty()
        val fallback = "Android could not install the update"
        val text = if (detail.isEmpty()) fallback else "$fallback: $detail"
        return when (status) {
            PackageInstaller.STATUS_FAILURE_BLOCKED ->
                InstallOutcome.Failed("install_blocked", text)
            PackageInstaller.STATUS_FAILURE_ABORTED ->
                InstallOutcome.Failed("install_aborted", "Install was cancelled.")
            PackageInstaller.STATUS_FAILURE_INVALID ->
                InstallOutcome.Failed("install_invalid", "The downloaded update is damaged.")
            PackageInstaller.STATUS_FAILURE_CONFLICT ->
                InstallOutcome.Failed("install_conflict", "Another update is already being installed.")
            PackageInstaller.STATUS_FAILURE_STORAGE ->
                InstallOutcome.Failed("install_storage", "Not enough storage to install the update.")
            PackageInstaller.STATUS_FAILURE_INCOMPATIBLE ->
                InstallOutcome.Failed("install_incompatible", "This update is not compatible with this phone.")
            PackageInstaller.STATUS_FAILURE_TIMEOUT ->
                InstallOutcome.Failed("install_timeout", "The Android installer timed out.")
            else -> InstallOutcome.Failed("install_failed", text)
        }
    }

    private fun complete(result: MethodChannel.Result, outcome: InstallOutcome) {
        when (outcome) {
            InstallOutcome.PromptOpened -> result.success(true)
            InstallOutcome.Installed -> result.success(true)
            is InstallOutcome.Failed -> result.error(outcome.code, outcome.message, null)
        }
    }

    private fun remember(sessionId: Int, outcome: InstallOutcome) {
        val now = System.currentTimeMillis()
        recent.entries.removeAll { now - it.value.second > RECENT_TTL_MS }
        recent[sessionId] = outcome to now
    }

    private fun takeRecent(sessionId: Int): InstallOutcome? {
        val now = System.currentTimeMillis()
        recent.entries.removeAll { now - it.value.second > RECENT_TTL_MS }
        return recent.remove(sessionId)?.first
    }
}

package com.motherindia.foodshop.mother_india_mobile

import android.app.PendingIntent
import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.Intent
import android.content.pm.PackageInstaller
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.util.Log
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    companion object {
        private const val UPDATE_CHANNEL = "com.motherindia.foodshop/app_update"
        private const val INSTALL_COMMIT_ACTION = "com.motherindia.foodshop.INSTALL_COMMIT"
        private const val TAG = "AppUpdate"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, UPDATE_CHANNEL)
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "getVersion" -> {
                            val info = packageManager.getPackageInfo(packageName, 0)
                            val code = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                                info.longVersionCode.toInt()
                            } else {
                                @Suppress("DEPRECATION")
                                info.versionCode
                            }
                            result.success(
                                mapOf(
                                    "versionName" to (info.versionName ?: ""),
                                    "versionCode" to code,
                                ),
                            )
                        }
                        "canInstallPackages" -> {
                            val allowed = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                packageManager.canRequestPackageInstalls()
                            } else {
                                true
                            }
                            result.success(allowed)
                        }
                        "openInstallPermissionSettings" -> {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                val specific = Intent(
                                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                    Uri.parse("package:$packageName"),
                                )
                                try {
                                    startActivity(specific)
                                } catch (_: ActivityNotFoundException) {
                                    // Some OEM skins hide the per-app switch; fall
                                    // back to the app details screen so the owner
                                    // can still reach the permission toggle.
                                    val details = Intent(
                                        Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                        Uri.parse("package:$packageName"),
                                    )
                                    try {
                                        startActivity(details)
                                    } catch (_: ActivityNotFoundException) {
                                        result.error("no_settings", "Install permission settings unavailable", null)
                                        return@setMethodCallHandler
                                    }
                                }
                            }
                            result.success(true)
                        }
                        "getUpdateDirectory" -> {
                            val dir = File(cacheDir, "updates")
                            if (!dir.exists()) dir.mkdirs()
                            result.success(dir.absolutePath)
                        }
                        "installApk" -> {
                            val path = call.argument<String>("path")
                            if (path.isNullOrBlank()) {
                                result.error("bad_path", "Missing APK path", null)
                                return@setMethodCallHandler
                            }
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                                !packageManager.canRequestPackageInstalls()
                            ) {
                                result.error("install_permission", "Allow installs from Mother India first", null)
                                return@setMethodCallHandler
                            }
                            val updatesDir = File(cacheDir, "updates").canonicalFile
                            val apk = File(path).canonicalFile
                            if (!apk.exists() || !apk.isFile || apk.length() == 0L) {
                                result.error("missing_apk", "APK file not found", null)
                                return@setMethodCallHandler
                            }
                            if (apk.parentFile?.canonicalPath != updatesDir.path) {
                                result.error("bad_path", "APK must be inside the update cache", null)
                                return@setMethodCallHandler
                            }
                            startPackageInstaller(apk, result)
                        }
                        else -> result.notImplemented()
                    }
                } catch (error: Exception) {
                    result.error("update_error", error.message, null)
                }
            }
    }

    /**
     * Commits a full-install PackageInstaller session. Android replaces the
     * existing app in place, so the Firebase session, orders and preferences
     * are preserved. Copying the APK runs off the main thread because a release
     * build is tens of megabytes.
     */
    private fun startPackageInstaller(apk: File, result: MethodChannel.Result) {
        Thread {
            var committed = false
            var sessionId = -1
            try {
                val installer = packageManager.packageInstaller
                val params = PackageInstaller.SessionParams(
                    PackageInstaller.SessionParams.MODE_FULL_INSTALL,
                ).apply {
                    setAppPackageName(packageName)
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        setRequireUserAction(PackageInstaller.SessionParams.USER_ACTION_REQUIRED)
                    }
                }
                sessionId = installer.createSession(params)
                val session = installer.openSession(sessionId)
                try {
                    session.openWrite("base.apk", 0, apk.length()).use { out ->
                        apk.inputStream().use { input -> input.copyTo(out) }
                        session.fsync(out)
                    }
                    val statusIntent = Intent(this, UpdateInstallReceiver::class.java).apply {
                        action = INSTALL_COMMIT_ACTION
                        putExtra(UpdateInstallResults.EXTRA_SESSION_ID, sessionId)
                    }
                    val pendingFlags = PendingIntent.FLAG_UPDATE_CURRENT or
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            PendingIntent.FLAG_MUTABLE
                        } else {
                            0
                        }
                    val pending = PendingIntent.getBroadcast(this, sessionId, statusIntent, pendingFlags)
                    session.commit(pending.intentSender)
                    committed = true
                    Log.i(TAG, "PackageInstaller session $sessionId committed")
                } finally {
                    // A close failure after commit must not launch a second
                    // installer for the same APK.
                    try {
                        session.close()
                    } catch (closeError: Exception) {
                        Log.w(TAG, "Closing install session failed", closeError)
                    }
                }
            } catch (error: Exception) {
                if (committed) {
                    // The commit already happened. Resolve below from the
                    // receiver's status or the waiter timeout, never fall back
                    // to a second installer.
                    Log.w(TAG, "Post-commit cleanup failed", error)
                } else {
                    Log.e(TAG, "PackageInstaller session failed; using the installer intent", error)
                    runOnUiThread {
                        try {
                            launchInstallerIntent(apk)
                            result.success(true)
                        } catch (fallback: Exception) {
                            Log.e(TAG, "Installer intent failed", fallback)
                            result.error("install_failed", fallback.message ?: error.message, null)
                        }
                    }
                    return@Thread
                }
            }
            if (committed && sessionId >= 0) {
                // Resolve only after UpdateInstallReceiver reports whether the
                // system confirmation actually opened or failed.
                runOnUiThread { UpdateInstallResults.await(sessionId, result) }
            }
        }.start()
    }

    /**
     * Fallback for OEM skins that reject PackageInstaller sessions. Prefers the
     * system package installer over an "Open with" chooser when several apps
     * claim APK files.
     */
    private fun launchInstallerIntent(apk: File) {
        val uri = FileProvider.getUriForFile(
            this,
            "$packageName.fileprovider",
            apk,
        )
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "application/vnd.android.package-archive")
            // ClipData keeps the read grant on OEM package installers that
            // ignore the grant flag alone.
            clipData = ClipData.newRawUri("update", uri)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        val candidates = packageManager.queryIntentActivities(intent, 0)
        val systemInstaller = candidates.firstOrNull {
            it.activityInfo.packageName.contains("packageinstaller", ignoreCase = true)
        }
        if (systemInstaller != null) {
            intent.setPackage(systemInstaller.activityInfo.packageName)
        }
        startActivity(intent)
    }
}

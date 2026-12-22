package com.motherindia.foodshop.mother_india_mobile

import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    companion object {
        private const val UPDATE_CHANNEL = "com.motherindia.foodshop/app_update"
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
                            val uri = FileProvider.getUriForFile(
                                this,
                                "$packageName.fileprovider",
                                apk,
                            )
                            val intent = Intent(Intent.ACTION_VIEW).apply {
                                setDataAndType(uri, "application/vnd.android.package-archive")
                                // ClipData keeps the read grant on OEM package
                                // installers that ignore the grant flag alone.
                                clipData = ClipData.newRawUri("update", uri)
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            try {
                                startActivity(intent)
                            } catch (_: ActivityNotFoundException) {
                                result.error("no_installer", "No package installer found", null)
                                return@setMethodCallHandler
                            }
                            result.success(true)
                        }
                        else -> result.notImplemented()
                    }
                } catch (error: Exception) {
                    result.error("update_error", error.message, null)
                }
            }
    }
}

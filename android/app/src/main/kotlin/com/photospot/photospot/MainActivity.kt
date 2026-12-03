package com.photospot.photospot

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Hosts the Flutter UI and exposes the two Android capabilities Flutter cannot
 * reach on its own: handing a downloaded APK to the package installer, and
 * reading the original (unredacted) bytes of a picked photo so EXIF GPS is not
 * zeroed by the system Photo Picker.
 */
class MainActivity : FlutterActivity() {

    private var methodChannel: MethodChannel? = null
    private var photoChannel: MethodChannel? = null
    private var pendingPhotoResult: MethodChannel.Result? = null
    private var pendingPickAfterPermission = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        photoChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "photospot/photo_location"
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "pickOriginalImage" -> pickOriginalImage(result)
                    else -> result.notImplemented()
                }
            }
        }

        methodChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "photospot/updates"
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "canInstallPackages" -> result.success(canInstallPackages())
                    "openInstallSettings" -> {
                        openInstallSettings()
                        result.success(null)
                    }
                    "installApk" -> {
                        val path = call.argument<String>("path")
                        if (path.isNullOrEmpty()) {
                            result.error("bad-arguments", "Missing APK path", null)
                            return@setMethodCallHandler
                        }
                        if (!canInstallPackages()) {
                            openInstallSettings()
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        try {
                            installApk(File(path))
                            result.success(true)
                        } catch (error: Exception) {
                            result.error("install-failed", error.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun onResume() {
        super.onResume()
        methodChannel?.invokeMethod("installPermissionChanged", canInstallPackages())
    }

    override fun onDestroy() {
        methodChannel?.setMethodCallHandler(null)
        methodChannel = null
        photoChannel?.setMethodCallHandler(null)
        photoChannel = null
        pendingPhotoResult = null
        super.onDestroy()
    }

    // -----------------------------------------------------------------------
    // Photo location (original EXIF bytes)
    // -----------------------------------------------------------------------

    /**
     * Opens the system picker and returns the original file bytes so the Dart
     * EXIF parser can read GPS. `ACCESS_MEDIA_LOCATION` is requested first;
     * with it granted, `MediaStore.setRequireOriginal` bypasses the redacted
     * preview the Photo Picker would otherwise hand back.
     */
    private fun pickOriginalImage(result: MethodChannel.Result) {
        if (pendingPhotoResult != null) {
            result.error("busy", "A photo pick is already in progress", null)
            return
        }
        pendingPhotoResult = result
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
            ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.ACCESS_MEDIA_LOCATION
            ) != PackageManager.PERMISSION_GRANTED
        ) {
            pendingPickAfterPermission = true
            ActivityCompat.requestPermissions(
                this,
                arrayOf(Manifest.permission.ACCESS_MEDIA_LOCATION),
                MEDIA_LOCATION_REQUEST
            )
            return
        }
        launchImagePicker()
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == MEDIA_LOCATION_REQUEST && pendingPickAfterPermission) {
            pendingPickAfterPermission = false
            // Whether or not the permission was granted, let the user pick: a
            // denial simply means the bytes arrive redacted and the Dart side
            // falls back to "no GPS in this photo".
            launchImagePicker()
        }
    }

    private fun launchImagePicker() {
        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            Intent(MediaStore.ACTION_PICK_IMAGES)
        } else {
            Intent(Intent.ACTION_GET_CONTENT).apply { type = "image/*" }
        }
        val target = intent.resolveActivity(packageManager)
        if (target == null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            // Some devices ship without the modular Photo Picker.
            launchActivityForResult(
                Intent(Intent.ACTION_GET_CONTENT).apply { type = "image/*" },
                PICK_IMAGE_REQUEST
            )
            return
        }
        if (target == null) {
            finishPendingPhotoPick(null, "No photo picker is available on this device")
            return
        }
        launchActivityForResult(intent, PICK_IMAGE_REQUEST)
    }

    private fun launchActivityForResult(intent: Intent, requestCode: Int) {
        try {
            startActivityForResult(intent, requestCode)
        } catch (error: Exception) {
            finishPendingPhotoPick(null, error.message ?: "Could not open the picker")
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != PICK_IMAGE_REQUEST) return
        val result = pendingPhotoResult ?: return
        pendingPhotoResult = null
        if (resultCode != Activity.RESULT_OK) {
            result.success(null)
            return
        }
        val uri = data?.data
        if (uri == null) {
            result.success(null)
            return
        }
        try {
            result.success(readOriginalBytes(uri))
        } catch (error: Exception) {
            result.error("read-failed", error.message ?: "Could not read photo", null)
        }
    }

    private fun finishPendingPhotoPick(bytes: ByteArray?, error: String) {
        val result = pendingPhotoResult ?: return
        pendingPhotoResult = null
        if (bytes == null && error.isNotEmpty()) {
            result.error("picker-unavailable", error, null)
        } else {
            result.success(bytes)
        }
    }

    /**
     * Reads [uri] asking MediaStore for the unredacted original when the
     * runtime permission allows it. Falls back to the plain stream otherwise.
     */
    private fun readOriginalBytes(uri: Uri): ByteArray {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
            ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.ACCESS_MEDIA_LOCATION
            ) == PackageManager.PERMISSION_GRANTED
        ) {
            try {
                MediaStore.setRequireOriginal(uri)
            } catch (_: Exception) {
                // Not a MediaStore URI (a documents provider, say): the plain
                // stream still carries EXIF.
            }
        }
        return contentResolver.openInputStream(uri)?.use { it.readBytes() }
            ?: throw IllegalStateException("The picked photo could not be opened")
    }

    private companion object {
        const val PICK_IMAGE_REQUEST = 4821
        const val MEDIA_LOCATION_REQUEST = 4822
    }

    /** True when this app is allowed to prompt for package installs. */
    private fun canInstallPackages(): Boolean =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            packageManager.canRequestPackageInstalls()
        } else {
            true
        }

    /** Opens the system screen where the user allows installs for this app. */
    private fun openInstallSettings() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val intent = Intent(
                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                Uri.parse("package:$packageName")
            ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            if (intent.resolveActivity(packageManager) != null) {
                startActivity(intent)
            } else {
                val fallback = Intent(
                    Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                    Uri.parse("package:$packageName")
                ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                startActivity(fallback)
            }
        }
    }

    /**
     * Launches the system installer for [apk]. The file is shared through the
     * manifest-declared FileProvider because file:// URIs are rejected on
     * Android 7+.
     */
    private fun installApk(apk: File) {
        require(apk.exists()) { "The downloaded update is missing" }

        val uri = FileProvider.getUriForFile(
            this,
            "$packageName.fileprovider",
            apk
        )
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        startActivity(intent)
    }
}
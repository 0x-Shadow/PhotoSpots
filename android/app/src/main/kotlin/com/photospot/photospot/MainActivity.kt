package com.photospot.photospot

import android.Manifest
import android.app.Activity
import android.content.ContentUris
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
 * Hosts the Flutter UI and exposes the Android capabilities Flutter cannot
 * reach on its own: handing a downloaded APK to the package installer, and
 * reading the original (unredacted) bytes of picked photos so EXIF GPS is not
 * zeroed by the system Photo Picker.
 */
class MainActivity : FlutterActivity() {

    private var methodChannel: MethodChannel? = null
    private var photoChannel: MethodChannel? = null
    private var pendingPhotoResult: MethodChannel.Result? = null
    private var pendingPickAfterPermission = false
    private var pendingPickIsMulti = false
    private var pendingReminder: (() -> Unit)? = null
    private var deniedReminder: (() -> Unit)? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "photospot/light_reminders")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "schedule" -> {
                        val id = call.argument<String>("id")
                        val title = call.argument<String>("title")
                        val time = call.argument<Number>("time")?.toLong()
                        if (id == null || title == null || time == null || time <= System.currentTimeMillis()) {
                            result.success(false)
                        } else {
                            val schedule = {
                                LightReminder.schedule(this, id, title, time)
                                result.success(true)
                            }
                            if (Build.VERSION.SDK_INT >= 33 &&
                                ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                                if (pendingReminder != null) {
                                    result.success(false)
                                } else {
                                    pendingReminder = schedule
                                    deniedReminder = { result.success(false) }
                                    ActivityCompat.requestPermissions(this, arrayOf(Manifest.permission.POST_NOTIFICATIONS), 7821)
                                }
                            } else schedule()
                        }
                    }
                    "cancel" -> {
                        call.arguments?.let { LightReminder.cancel(this, it as String) }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "photospot/light_widget")
            .setMethodCallHandler { call, result ->
                if (call.method == "update") {
                    val snapshot = call.arguments as? String
                    if (snapshot != null) {
                        LightWidget.refresh(this, snapshot)
                        result.success(null)
                    } else {
                        result.error("invalid", "Missing widget snapshot", null)
                    }
                } else {
                    result.notImplemented()
                }
            }

        photoChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "photospot/photo_location"
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "pickOriginalImage" -> pickOriginalImage(result, false)
                    "pickOriginalImages" -> pickOriginalImage(result, true)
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

    /** Runtime permissions needed to read the original (unredacted) media. */
    private fun missingMediaPermissions(): List<String> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return emptyList()
        val wanted = mutableListOf(Manifest.permission.ACCESS_MEDIA_LOCATION)
        // The Android 13+ Photo Picker returns a redacted copy; the original
        // lives in MediaStore, which needs the image read permission.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            wanted.add(Manifest.permission.READ_MEDIA_IMAGES)
        }
        return wanted.filter {
            ContextCompat.checkSelfPermission(this, it) != PackageManager.PERMISSION_GRANTED
        }
    }

    private fun pickOriginalImage(result: MethodChannel.Result, multi: Boolean) {
        if (pendingPhotoResult != null) {
            result.error("busy", "A photo pick is already in progress", null)
            return
        }
        pendingPhotoResult = result
        pendingPickIsMulti = multi
        val missing = missingMediaPermissions()
        if (missing.isNotEmpty()) {
            pendingPickAfterPermission = true
            ActivityCompat.requestPermissions(
                this,
                missing.toTypedArray(),
                MEDIA_LOCATION_REQUEST
            )
            return
        }
        launchImagePicker(multi)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 7821) {
            if (grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED) pendingReminder?.invoke()
            else deniedReminder?.invoke()
            pendingReminder = null
            deniedReminder = null
        }
        if (requestCode == MEDIA_LOCATION_REQUEST && pendingPickAfterPermission) {
            pendingPickAfterPermission = false
            // A denied permission is not fatal: the picker still opens and the
            // photo still uploads, it just arrives without EXIF GPS.
            launchImagePicker(pendingPickIsMulti)
        }
    }

    private fun launchImagePicker(multi: Boolean) {
        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            Intent(MediaStore.ACTION_PICK_IMAGES).apply {
                if (multi) {
                    putExtra(MediaStore.EXTRA_PICK_IMAGES_MAX, 20)
                }
            }
        } else {
            Intent(Intent.ACTION_GET_CONTENT).apply {
                type = "image/*"
                if (multi) putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
            }
        }
        val target = intent.resolveActivity(packageManager)
        if (target == null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            launchActivityForResult(
                Intent(Intent.ACTION_GET_CONTENT).apply {
                    type = "image/*"
                    if (multi) putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
                },
                PICK_IMAGE_REQUEST
            )
            return
        }
        if (target == null) {
            finishPendingPhotoPick(null, "No photo picker is available on this device", true)
            return
        }
        launchActivityForResult(intent, PICK_IMAGE_REQUEST)
    }

    private fun launchActivityForResult(intent: Intent, requestCode: Int) {
        try {
            startActivityForResult(intent, requestCode)
        } catch (error: Exception) {
            finishPendingPhotoPick(null, error.message ?: "Could not open the picker", true)
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != PICK_IMAGE_REQUEST) return
        val result = pendingPhotoResult ?: return
        val multi = pendingPickIsMulti
        pendingPhotoResult = null
        if (resultCode != Activity.RESULT_OK) {
            result.success(null)
            return
        }
        val uris = mutableListOf<Uri>()
        data?.clipData?.let { clip ->
            for (i in 0 until clip.itemCount) {
                clip.getItemAt(i).uri?.let { uris.add(it) }
            }
        }
        if (uris.isEmpty()) data?.data?.let { uris.add(it) }
        if (uris.isEmpty()) {
            result.success(null)
            return
        }
        try {
            if (multi) {
                val photos = uris.map { readOriginalPhoto(it) }
                result.success(photos)
            } else {
                result.success(readOriginalPhoto(uris.first()))
            }
        } catch (error: Exception) {
            result.error("read-failed", error.message ?: "Could not read photo", null)
        }
    }

    private fun finishPendingPhotoPick(bytes: ByteArray?, error: String, multi: Boolean) {
        val result = pendingPhotoResult ?: return
        pendingPhotoResult = null
        if (bytes == null && error.isNotEmpty()) {
            result.error("picker-unavailable", error, null)
        } else {
            result.success(bytes)
        }
    }

    /**
     * The Android 13+ Photo Picker hands back `content://media/picker/...` URIs
     * whose stream is a redacted copy with the GPS tags zeroed. The id at the
     * end of that URI is the MediaStore `_ID`, so the original row can be
     * opened with `setRequireOriginal` while the media read permission is held.
     */
    private fun originalMediaUri(uri: Uri): Uri? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return null
        if (uri.scheme != "content") return null
        if (!uri.pathSegments.contains("picker")) return null
        val id = uri.lastPathSegment?.toLongOrNull() ?: return null
        val candidate = ContentUris.withAppendedId(
            MediaStore.Images.Media.getContentUri(MediaStore.VOLUME_EXTERNAL),
            id
        )
        // The item may have been deleted between picking and reading.
        val exists = contentResolver.query(
            candidate,
            arrayOf(MediaStore.Images.Media._ID),
            null,
            null,
            null
        )?.use { cursor -> cursor.moveToFirst() } ?: false
        return if (exists) candidate else null
    }

    /**
     * One picked photo: the original bytes plus the GPS MediaStore has for it.
     *
     * The coordinates are a fallback only. EXIF is the better source and is
     * read in Dart; MediaStore still knows the location of a file whose EXIF
     * block the picker redacted, which is the common case on Android 13+ when
     * the user grants this app access to the original media.
     */
    private fun readOriginalPhoto(uri: Uri): Map<String, Any?> {
        val bytes = readOriginalBytes(uri)
        val location = mediaLocation(originalMediaUri(uri) ?: uri)
        return mapOf(
            "bytes" to bytes,
            "lat" to location?.first,
            "lng" to location?.second
        )
    }

    /**
     * `LATITUDE`/`LONGITUDE` for a MediaStore image. Both are null unless the
     * app holds `ACCESS_MEDIA_LOCATION`, which is exactly the guard we want:
     * without it Android reports the values as redacted (null) rather than
     * handing over the real position.
     */
    private fun mediaLocation(uri: Uri): Pair<Double, Double>? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return null
        if (uri.scheme != "content") return null
        return try {
            contentResolver.query(
                uri,
                arrayOf(
                    MediaStore.Images.Media.LATITUDE,
                    MediaStore.Images.Media.LONGITUDE
                ),
                null,
                null,
                null
            )?.use { cursor ->
                if (!cursor.moveToFirst() || cursor.isNull(0) || cursor.isNull(1)) {
                    null
                } else {
                    cursor.getDouble(0) to cursor.getDouble(1)
                }
            }
        } catch (_: Exception) {
            // Some providers reject the projection; EXIF still gets a chance.
            null
        }
    }

    private fun readOriginalBytes(uri: Uri): ByteArray {
        val mediaUri = originalMediaUri(uri)
        val source = mediaUri ?: uri
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
            ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.ACCESS_MEDIA_LOCATION
            ) == PackageManager.PERMISSION_GRANTED
        ) {
            try {
                MediaStore.setRequireOriginal(source)
            } catch (_: Exception) {
                // Not a MediaStore row, or the permission was revoked: the
                // regular (possibly redacted) stream is still readable.
            }
        }
        return contentResolver.openInputStream(source)?.use { it.readBytes() }
            ?: throw IllegalStateException("The picked photo could not be opened")
    }

    private companion object {
        const val PICK_IMAGE_REQUEST = 4821
        const val MEDIA_LOCATION_REQUEST = 4822
    }

    private fun canInstallPackages(): Boolean =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            packageManager.canRequestPackageInstalls()
        } else {
            true
        }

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

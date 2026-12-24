package com.demixr.demixr_app

import android.Manifest
import android.content.ContentUris
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream

class MainActivity : AudioServiceActivity() {
    companion object {
        private const val CHANNEL = "com.demixr.demixr_app/device_audio"
        private const val PERMISSION_REQUEST_CODE = 4201
        private val SUPPORTED_EXTENSIONS = setOf("mp3", "wav", "flac", "m4a", "ogg", "opus")
    }

    private var pendingScanResult: MethodChannel.Result? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "scanAudioFiles" -> handleScanAudioFiles(result)
                    "resolveAudioPath" -> {
                        val path = call.argument<String>("path")
                        val uriString = call.argument<String>("uri")
                        val displayName = call.argument<String>("displayName") ?: "track.audio"
                        handleResolveAudioPath(path, uriString, displayName, result)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun requiredAudioPermission(): String {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            Manifest.permission.READ_MEDIA_AUDIO
        } else {
            Manifest.permission.READ_EXTERNAL_STORAGE
        }
    }

    private fun handleScanAudioFiles(result: MethodChannel.Result) {
        val permission = requiredAudioPermission()
        if (ContextCompat.checkSelfPermission(this, permission) == PackageManager.PERMISSION_GRANTED) {
            queryAudioFiles(result)
            return
        }

        if (pendingScanResult != null) {
            result.error("REQUEST_IN_PROGRESS", "A permission request is already in progress.", null)
            return
        }

        pendingScanResult = result
        ActivityCompat.requestPermissions(this, arrayOf(permission), PERMISSION_REQUEST_CODE)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != PERMISSION_REQUEST_CODE) return

        val result = pendingScanResult ?: return
        pendingScanResult = null

        val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
        if (granted) {
            queryAudioFiles(result)
        } else {
            result.error(
                "PERMISSION_DENIED",
                "Audio permission is required to scan songs on your device.",
                null
            )
        }
    }

    private fun queryAudioFiles(result: MethodChannel.Result) {
        Thread {
            try {
                val tracks = mutableListOf<Map<String, Any?>>()
                val collection = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    MediaStore.Audio.Media.getContentUri(MediaStore.VOLUME_EXTERNAL)
                } else {
                    MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
                }

                val projection = arrayOf(
                    MediaStore.Audio.Media._ID,
                    MediaStore.Audio.Media.TITLE,
                    MediaStore.Audio.Media.ARTIST,
                    MediaStore.Audio.Media.ALBUM,
                    MediaStore.Audio.Media.DURATION,
                    MediaStore.Audio.Media.DATA,
                    MediaStore.Audio.Media.DISPLAY_NAME
                )

                val sortOrder = "${MediaStore.Audio.Media.TITLE} COLLATE NOCASE ASC"

                contentResolver.query(collection, projection, null, null, sortOrder)?.use { cursor ->
                    val idCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media._ID)
                    val titleCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.TITLE)
                    val artistCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.ARTIST)
                    val albumCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM)
                    val durationCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DURATION)
                    val dataCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DATA)
                    val displayNameCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DISPLAY_NAME)

                    while (cursor.moveToNext()) {
                        val id = cursor.getLong(idCol)
                        val displayName = cursor.getString(displayNameCol) ?: ""
                        val path = cursor.getString(dataCol) ?: ""
                        val extSource = if (displayName.isNotEmpty()) displayName else path
                        val ext = extSource.substringAfterLast('.', "").lowercase()
                        if (ext !in SUPPORTED_EXTENSIONS) continue

                        val durationMs = cursor.getLong(durationCol)
                        if (durationMs <= 0L) continue

                        val contentUri = ContentUris.withAppendedId(
                            MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
                            id
                        )

                        val rawArtist = cursor.getString(artistCol)
                        val artist = if (rawArtist.isNullOrBlank() || rawArtist == "<unknown>") {
                            "Unknown artist"
                        } else {
                            rawArtist
                        }

                        tracks.add(
                            mapOf(
                                "id" to id,
                                "title" to (cursor.getString(titleCol) ?: displayName),
                                "artist" to artist,
                                "album" to (cursor.getString(albumCol) ?: ""),
                                "durationMs" to durationMs,
                                "path" to path,
                                "displayName" to displayName,
                                "uri" to contentUri.toString()
                            )
                        )
                    }
                }

                mainHandler.post { result.success(tracks) }
            } catch (e: Exception) {
                mainHandler.post {
                    result.error("SCAN_FAILED", e.message ?: "Failed to scan device audio.", null)
                }
            }
        }.start()
    }

    private fun handleResolveAudioPath(
        path: String?,
        uriString: String?,
        displayName: String,
        result: MethodChannel.Result
    ) {
        Thread {
            try {
                if (!path.isNullOrBlank()) {
                    val file = File(path)
                    if (file.exists() && file.canRead()) {
                        mainHandler.post { result.success(path) }
                        return@Thread
                    }
                }

                if (uriString.isNullOrBlank()) {
                    mainHandler.post {
                        result.error("UNREADABLE_FILE", "Could not access the selected audio file.", null)
                    }
                    return@Thread
                }

                val targetDir = File(cacheDir, "device_audio").apply { mkdirs() }
                val safeName = displayName.replace(Regex("[^a-zA-Z0-9._-]"), "_")
                val targetFile = File(targetDir, safeName)

                contentResolver.openInputStream(Uri.parse(uriString))?.use { input ->
                    FileOutputStream(targetFile).use { output ->
                        input.copyTo(output)
                    }
                } ?: throw IllegalStateException("Unable to open audio stream.")

                mainHandler.post { result.success(targetFile.absolutePath) }
            } catch (e: Exception) {
                mainHandler.post {
                    result.error("RESOLVE_FAILED", e.message ?: "Failed to read audio file.", null)
                }
            }
        }.start()
    }
}

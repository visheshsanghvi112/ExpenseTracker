package com.expensetracker.expense_tracker

import android.Manifest
import android.content.ClipData
import android.content.ContentValues
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.provider.Telephony
import androidx.annotation.NonNull
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.util.ArrayList
import java.util.HashMap
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.expensetracker/sms_native"
    private val executor: ExecutorService = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun onDestroy() {
        executor.shutdownNow()
        super.onDestroy()
    }

    override fun configureFlutterEngine(@NonNull flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getSmsCount" -> {
                    val sinceTimestamp = call.argument<Number>("sinceTimestamp")?.toLong()
                    executor.execute {
                        try {
                            if (!hasSmsPermission()) {
                                mainHandler.post {
                                    result.error("PERMISSION_DENIED", "READ_SMS permission not granted", null)
                                }
                                return@execute
                            }
                            val count = querySmsCount(sinceTimestamp)
                            mainHandler.post {
                                result.success(count)
                            }
                        } catch (e: SecurityException) {
                            mainHandler.post {
                                result.error("PERMISSION_DENIED", e.message, null)
                            }
                        } catch (e: Exception) {
                            mainHandler.post {
                                result.error("SMS_QUERY_ERROR", e.message, null)
                            }
                        }
                    }
                }
                "getSmsBatch" -> {
                    val afterId = call.argument<Number>("afterId")?.toLong() ?: -1L
                    val batchSize = (call.argument<Number>("batchSize")?.toInt() ?: 1500).coerceIn(1, 5000)
                    val sinceTimestamp = call.argument<Number>("sinceTimestamp")?.toLong()
                    executor.execute {
                        try {
                            if (!hasSmsPermission()) {
                                mainHandler.post {
                                    result.error("PERMISSION_DENIED", "READ_SMS permission not granted", null)
                                }
                                return@execute
                            }
                            val batch = querySmsBatch(afterId, batchSize, sinceTimestamp)
                            mainHandler.post {
                                result.success(batch)
                            }
                        } catch (e: SecurityException) {
                            mainHandler.post {
                                result.error("PERMISSION_DENIED", e.message, null)
                            }
                        } catch (e: Exception) {
                            mainHandler.post {
                                result.error("SMS_QUERY_ERROR", e.message, null)
                            }
                        }
                    }
                }
                "getCacheDir" -> {
                    result.success(applicationContext.cacheDir.absolutePath)
                }
                "saveExportToDownloads" -> {
                    val sourcePath = call.argument<String>("sourcePath")
                    val fileName = call.argument<String>("fileName") ?: "spendtrace_sms_dump.json"
                    val mimeType = call.argument<String>("mimeType") ?: "application/json"
                    if (sourcePath.isNullOrBlank()) {
                        result.error("INVALID_ARGS", "sourcePath is required", null)
                        return@setMethodCallHandler
                    }
                    executor.execute {
                        try {
                            val saved = saveFileToDownloads(File(sourcePath), fileName, mimeType)
                            mainHandler.post { result.success(saved) }
                        } catch (e: Exception) {
                            mainHandler.post { result.error("EXPORT_ERROR", e.message, null) }
                        }
                    }
                }
                "shareExportFile" -> {
                    val sourcePath = call.argument<String>("sourcePath")
                    val mimeType = call.argument<String>("mimeType") ?: "application/json"
                    val title = call.argument<String>("title") ?: "Share SMS Export"
                    if (sourcePath.isNullOrBlank()) {
                        result.error("INVALID_ARGS", "sourcePath is required", null)
                        return@setMethodCallHandler
                    }
                    try {
                        val file = File(sourcePath)
                        val authority = "${applicationContext.packageName}.fileprovider"
                        val contentUri = FileProvider.getUriForFile(this, authority, file)
                        val shareIntent = Intent(Intent.ACTION_SEND).apply {
                            type = mimeType
                            putExtra(Intent.EXTRA_STREAM, contentUri)
                            putExtra(Intent.EXTRA_SUBJECT, file.name)
                            clipData = ClipData.newRawUri(file.name, contentUri)
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        }
                        val chooser = Intent.createChooser(shareIntent, title)
                        chooser.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        startActivity(chooser)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("SHARE_ERROR", e.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun hasSmsPermission(): Boolean {
        return ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.READ_SMS
        ) == PackageManager.PERMISSION_GRANTED
    }

    private fun querySmsCount(sinceTimestamp: Long?): Int {
        val uri: Uri = Telephony.Sms.Inbox.CONTENT_URI
        val projection = arrayOf(Telephony.Sms._ID)
        var selection: String? = null
        var selectionArgs: Array<String>? = null
        if (sinceTimestamp != null && sinceTimestamp > 0) {
            selection = "${Telephony.Sms.DATE} >= ?"
            selectionArgs = arrayOf(sinceTimestamp.toString())
        }
        val cursor = contentResolver.query(uri, projection, selection, selectionArgs, null) ?: return 0
        cursor.use { return it.count }
    }

    private fun querySmsBatch(afterId: Long, batchSize: Int, sinceTimestamp: Long?): Map<String, Any> {
        val items = ArrayList<Map<String, Any>>()
        val uri: Uri = Telephony.Sms.Inbox.CONTENT_URI
        val projection = arrayOf(
            Telephony.Sms._ID,
            Telephony.Sms.ADDRESS,
            Telephony.Sms.BODY,
            Telephony.Sms.DATE
        )

        val selectionParts = ArrayList<String>()
        val args = ArrayList<String>()
        selectionParts.add("${Telephony.Sms._ID} > ?")
        args.add(afterId.toString())

        if (sinceTimestamp != null && sinceTimestamp > 0) {
            selectionParts.add("${Telephony.Sms.DATE} >= ?")
            args.add(sinceTimestamp.toString())
        }

        val selection = selectionParts.joinToString(" AND ")
        val selectionArgs = args.toTypedArray()
        val sortOrder = "${Telephony.Sms._ID} ASC"

        var lastId = afterId
        var hasMore = false

        val cursor = contentResolver.query(uri, projection, selection, selectionArgs, sortOrder)
        cursor?.use { c ->
            val idIdx = c.getColumnIndex(Telephony.Sms._ID)
            val addressIdx = c.getColumnIndex(Telephony.Sms.ADDRESS)
            val bodyIdx = c.getColumnIndex(Telephony.Sms.BODY)
            val dateIdx = c.getColumnIndex(Telephony.Sms.DATE)

            var count = 0
            while (c.moveToNext()) {
                if (count >= batchSize) {
                    hasMore = true
                    break
                }
                val id = if (idIdx != -1 && !c.isNull(idIdx)) c.getLong(idIdx) else lastId + 1
                val address = if (addressIdx != -1 && !c.isNull(addressIdx)) c.getString(addressIdx) ?: "" else ""
                val body = if (bodyIdx != -1 && !c.isNull(bodyIdx)) c.getString(bodyIdx) ?: "" else ""
                val date = if (dateIdx != -1 && !c.isNull(dateIdx)) c.getLong(dateIdx) else 0L

                val map = HashMap<String, Any>()
                map["id"] = id
                map["address"] = address
                map["body"] = body
                map["date"] = date
                items.add(map)
                lastId = id
                count++
            }
        }

        val response = HashMap<String, Any>()
        response["items"] = items
        response["lastId"] = lastId
        response["hasMore"] = hasMore
        return response
    }

    private fun saveFileToDownloads(sourceFile: File, fileName: String, mimeType: String): Map<String, String> {
        if (!sourceFile.exists()) {
            throw IllegalStateException("Source export file does not exist")
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val values = ContentValues().apply {
                put(MediaStore.Downloads.DISPLAY_NAME, fileName)
                put(MediaStore.Downloads.MIME_TYPE, mimeType)
                put(MediaStore.Downloads.RELATIVE_PATH, "${Environment.DIRECTORY_DOWNLOADS}/SpendTrace")
                put(MediaStore.Downloads.IS_PENDING, 1)
            }
            val resolver = contentResolver
            val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                ?: throw IllegalStateException("Failed to create MediaStore download entry")
            try {
                resolver.openOutputStream(uri)?.use { out ->
                    FileInputStream(sourceFile).use { input ->
                        input.copyTo(out)
                    }
                } ?: throw IllegalStateException("Failed to open download output stream")
                values.clear()
                values.put(MediaStore.Downloads.IS_PENDING, 0)
                resolver.update(uri, values, null, null)
                return mapOf(
                    "uri" to uri.toString(),
                    "displayPath" to "Downloads/SpendTrace/$fileName"
                )
            } catch (e: Exception) {
                resolver.delete(uri, null, null)
                throw e
            }
        }

        try {
            val targetDir = File(
                Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS),
                "SpendTrace"
            )
            if (targetDir.exists() || targetDir.mkdirs()) {
                val destFile = File(targetDir, fileName)
                FileInputStream(sourceFile).use { input ->
                    FileOutputStream(destFile).use { out ->
                        input.copyTo(out)
                    }
                }
                return mapOf(
                    "uri" to destFile.absolutePath,
                    "displayPath" to destFile.absolutePath
                )
            }
        } catch (_: Exception) {
            // Fall back to app-scoped external Downloads directory when legacy public write is denied.
        }

        val fallbackDir = getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS) ?: applicationContext.filesDir
        val destFile = File(fallbackDir, fileName)
        FileInputStream(sourceFile).use { input ->
            FileOutputStream(destFile).use { out ->
                input.copyTo(out)
            }
        }
        return mapOf(
            "uri" to destFile.absolutePath,
            "displayPath" to destFile.absolutePath
        )
    }
}

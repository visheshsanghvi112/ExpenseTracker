package com.expensetracker.expense_tracker

import android.content.ContentValues
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.provider.Telephony
import androidx.annotation.NonNull
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File
import java.io.FileOutputStream
import java.util.ArrayList
import java.util.HashMap

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.expensetracker/sms_native"

    override fun configureFlutterEngine(@NonNull flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getAllInboxSms" -> {
                    val limit = call.argument<Int>("limit") ?: 50000
                    CoroutineScope(Dispatchers.IO).launch {
                        try {
                            val smsList = queryAllSms(limit, null)
                            withContext(Dispatchers.Main) {
                                result.success(smsList)
                            }
                        } catch (e: Exception) {
                            withContext(Dispatchers.Main) {
                                result.error("SMS_QUERY_ERROR", e.message, null)
                            }
                        }
                    }
                }
                "getSmsSince" -> {
                    val sinceTimestamp = call.argument<Long>("sinceTimestamp") ?: 0L
                    val limit = call.argument<Int>("limit") ?: 50000
                    CoroutineScope(Dispatchers.IO).launch {
                        try {
                            val smsList = queryAllSms(limit, sinceTimestamp)
                            withContext(Dispatchers.Main) {
                                result.success(smsList)
                            }
                        } catch (e: Exception) {
                            withContext(Dispatchers.Main) {
                                result.error("SMS_QUERY_ERROR", e.message, null)
                            }
                        }
                    }
                }
                "saveFileToDownloads" -> {
                    val fileName = call.argument<String>("fileName") ?: "spendtrace_sms_dataset.json"
                    val content = call.argument<String>("content") ?: ""
                    val mimeType = call.argument<String>("mimeType") ?: "application/json"
                    CoroutineScope(Dispatchers.IO).launch {
                        try {
                            val savedPath = saveToDownloads(fileName, content, mimeType)
                            withContext(Dispatchers.Main) {
                                result.success(savedPath)
                            }
                        } catch (e: Exception) {
                            withContext(Dispatchers.Main) {
                                result.error("SAVE_FILE_ERROR", e.message, null)
                            }
                        }
                    }
                }
                "shareFile" -> {
                    val fileName = call.argument<String>("fileName") ?: "spendtrace_sms_dataset.json"
                    val content = call.argument<String>("content") ?: ""
                    val mimeType = call.argument<String>("mimeType") ?: "application/json"
                    CoroutineScope(Dispatchers.IO).launch {
                        try {
                            shareTextOrFile(fileName, content, mimeType)
                            withContext(Dispatchers.Main) {
                                result.success(true)
                            }
                        } catch (e: Exception) {
                            withContext(Dispatchers.Main) {
                                result.error("SHARE_ERROR", e.message, null)
                            }
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun queryAllSms(limit: Int, sinceTimestamp: Long?): List<Map<String, Any>> {
        val list = ArrayList<Map<String, Any>>()
        val uri: Uri = Telephony.Sms.Inbox.CONTENT_URI
        val projection = arrayOf(
            Telephony.Sms.ADDRESS,
            Telephony.Sms.BODY,
            Telephony.Sms.DATE
        )

        var selection: String? = null
        var selectionArgs: Array<String>? = null

        if (sinceTimestamp != null && sinceTimestamp > 0) {
            selection = "${Telephony.Sms.DATE} > ?"
            selectionArgs = arrayOf(sinceTimestamp.toString())
        }

        val sortOrder = "${Telephony.Sms.DATE} DESC"

        val cursor = contentResolver.query(
            uri,
            projection,
            selection,
            selectionArgs,
            sortOrder
        ) ?: return list

        cursor.use { c ->
            val addressIdx = c.getColumnIndex(Telephony.Sms.ADDRESS)
            val bodyIdx = c.getColumnIndex(Telephony.Sms.BODY)
            val dateIdx = c.getColumnIndex(Telephony.Sms.DATE)

            var count = 0
            while (c.moveToNext() && count < limit) {
                val address = if (addressIdx != -1) c.getString(addressIdx) ?: "" else ""
                val body = if (bodyIdx != -1) c.getString(bodyIdx) ?: "" else ""
                val date = if (dateIdx != -1) c.getLong(dateIdx) else 0L

                val map = HashMap<String, Any>()
                map["address"] = address
                map["body"] = body
                map["date"] = date
                list.add(map)
                count++
            }
        }
        return list
    }

    private fun saveToDownloads(fileName: String, content: String, mimeType: String): String {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val contentValues = ContentValues().apply {
                put(MediaStore.Downloads.DISPLAY_NAME, fileName)
                put(MediaStore.Downloads.MIME_TYPE, mimeType)
                put(MediaStore.Downloads.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS)
                put(MediaStore.Downloads.IS_PENDING, 1)
            }
            val resolver = applicationContext.contentResolver
            val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, contentValues)
                ?: throw Exception("Could not create file in Downloads folder")
            resolver.openOutputStream(uri)?.use { os ->
                os.write(content.toByteArray(Charsets.UTF_8))
                os.flush()
            }
            contentValues.clear()
            contentValues.put(MediaStore.Downloads.IS_PENDING, 0)
            resolver.update(uri, contentValues, null, null)
            "Download/$fileName"
        } else {
            val downloadsDir = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS)
            if (!downloadsDir.exists()) {
                downloadsDir.mkdirs()
            }
            val file = File(downloadsDir, fileName)
            FileOutputStream(file).use { os ->
                os.write(content.toByteArray(Charsets.UTF_8))
                os.flush()
            }
            file.absolutePath
        }
    }

    private fun shareTextOrFile(fileName: String, content: String, mimeType: String) {
        val cacheFile = File(cacheDir, fileName)
        FileOutputStream(cacheFile).use { os ->
            os.write(content.toByteArray(Charsets.UTF_8))
            os.flush()
        }
        val uri: Uri = try {
            FileProvider.getUriForFile(this, "${applicationContext.packageName}.fileprovider", cacheFile)
        } catch (e: Exception) {
            Uri.fromFile(cacheFile)
        }
        val intent = Intent(Intent.ACTION_SEND).apply {
            type = mimeType
            putExtra(Intent.EXTRA_STREAM, uri)
            putExtra(Intent.EXTRA_TEXT, content)
            putExtra(Intent.EXTRA_SUBJECT, fileName)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        val chooser = Intent.createChooser(intent, "Share SMS Dataset").apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        startActivity(chooser)
    }
}

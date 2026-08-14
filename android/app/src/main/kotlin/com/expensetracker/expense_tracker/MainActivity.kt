package com.expensetracker.expense_tracker

import android.net.Uri
import android.provider.Telephony
import androidx.annotation.NonNull
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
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
}

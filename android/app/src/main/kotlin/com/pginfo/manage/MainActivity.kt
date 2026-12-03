package com.pginfo.onlinee

import android.app.Activity
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import androidx.core.content.ContextCompat
import androidx.core.os.BundleCompat
import androidx.activity.result.IntentSenderRequest
import androidx.activity.result.contract.ActivityResultContracts
import com.google.android.gms.auth.api.identity.GetPhoneNumberHintIntentRequest
import com.google.android.gms.auth.api.identity.Identity
import com.google.android.gms.auth.api.phone.SmsRetriever
import com.google.android.gms.common.api.ApiException
import com.google.android.gms.common.api.CommonStatusCodes
import com.google.android.gms.common.api.Status
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private var smsChannel: MethodChannel? = null
    private var smsReceiver: BroadcastReceiver? = null
    private var smsListenerId: Int? = null
    private val verificationCode = Regex("""^<#> Dear User, aiBus login verification code is ([0-9]{4})\.""")
    private var phoneNumberChannel: MethodChannel? = null
    private var phoneNumberResult: MethodChannel.Result? = null

    private val phoneNumberPicker =
        registerForActivityResult(ActivityResultContracts.StartIntentSenderForResult()) { result ->
            val data = result.data
            val number = if (result.resultCode == Activity.RESULT_OK && data != null) {
                try {
                    Identity.getSignInClient(this).getPhoneNumberFromIntent(data)
                } catch (_: ApiException) {
                    null
                }
            } else {
                null
            }
            finishPhoneNumberRequest(number)
        }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        smsChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.pginfo.onlinee/sms_retriever",
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                val id = call.arguments as? Int
                if (id == null) {
                    result.error("INVALID_LISTENER", "Missing SMS listener ID.", null)
                } else when (call.method) {
                    "start" -> startSmsListener(id, result)
                    "stop" -> {
                        if (smsListenerId == id) stopSmsListener()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
        phoneNumberChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.pginfo.onlinee/phone_number_hint",
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                if (call.method == "requestPhoneNumber") {
                    requestPhoneNumber(result)
                } else {
                    result.notImplemented()
                }
            }
        }
    }

    private fun startSmsListener(id: Int, result: MethodChannel.Result) {
        stopSmsListener()
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) {
                if (intent.action != SmsRetriever.SMS_RETRIEVED_ACTION ||
                    smsListenerId != id || smsReceiver !== this) return
                val extras = intent.extras ?: return
                val status = BundleCompat.getParcelable(extras, SmsRetriever.EXTRA_STATUS, Status::class.java)
                if (status?.statusCode == CommonStatusCodes.SUCCESS) {
                    val message = extras.getString(SmsRetriever.EXTRA_SMS_MESSAGE).orEmpty()
                    val code = verificationCode.find(message)?.groupValues?.get(1)
                    stopSmsListener()
                    if (code != null) smsChannel?.invokeMethod("code", mapOf("id" to id, "code" to code))
                } else if (status?.statusCode == CommonStatusCodes.TIMEOUT) {
                    stopSmsListener()
                }
            }
        }

        try {
            ContextCompat.registerReceiver(
                this, receiver, IntentFilter(SmsRetriever.SMS_RETRIEVED_ACTION),
                SmsRetriever.SEND_PERMISSION, null, ContextCompat.RECEIVER_EXPORTED,
            )
            smsReceiver = receiver
            smsListenerId = id
            SmsRetriever.getClient(this).startSmsRetriever()
                .addOnSuccessListener { result.success(null) }
                .addOnFailureListener {
                    if (smsListenerId == id) stopSmsListener()
                    result.error("SMS_RETRIEVER_UNAVAILABLE", "SMS autofill is unavailable.", null)
                }
        } catch (_: SecurityException) {
            stopSmsListener()
            result.error("SMS_RETRIEVER_UNAVAILABLE", "SMS autofill is unavailable.", null)
        }
    }

    private fun stopSmsListener() {
        smsReceiver?.let { unregisterReceiver(it) }
        smsReceiver = null
        smsListenerId = null
    }

    private fun requestPhoneNumber(result: MethodChannel.Result) {
        if (phoneNumberResult != null) {
            result.success(null)
            return
        }
        phoneNumberResult = result
        val request = GetPhoneNumberHintIntentRequest.builder().build()
        Identity.getSignInClient(this).getPhoneNumberHintIntent(request)
            .addOnSuccessListener { pendingIntent ->
                if (phoneNumberResult !== result) return@addOnSuccessListener
                try {
                    phoneNumberPicker.launch(IntentSenderRequest.Builder(pendingIntent).build())
                } catch (_: IllegalStateException) {
                    finishPhoneNumberRequest(null)
                }
            }
            .addOnFailureListener {
                if (phoneNumberResult === result) finishPhoneNumberRequest(null)
            }
    }

    private fun finishPhoneNumberRequest(number: String?) {
        val result = phoneNumberResult
        phoneNumberResult = null
        result?.success(number)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        stopSmsListener()
        smsChannel?.setMethodCallHandler(null)
        smsChannel = null
        finishPhoneNumberRequest(null)
        phoneNumberChannel?.setMethodCallHandler(null)
        phoneNumberChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}

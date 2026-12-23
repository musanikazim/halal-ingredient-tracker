package io.github.musanikazim.halal_ingredient_checker

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.RecognitionListener
import android.speech.RecognitionSupport
import android.speech.RecognitionSupportCallback
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import androidx.annotation.RequiresApi
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

/** The phone's own speech recognition. All calls arrive on the main thread. */
class SpeechInput(private val activity: Activity) : MethodChannel.MethodCallHandler {
    private val main = Handler(Looper.getMainLooper())
    private var recognizer: SpeechRecognizer? = null
    private var pending: MethodChannel.Result? = null
    private var afterPermission: ((Boolean) -> Unit)? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val language = call.argument<String>("language") ?: ""
        when (call.method) {
            "support" -> withMicrophone(result) { support(language, result) }
            "listen" -> withMicrophone(result) {
                listen(language, call.argument<Boolean>("offline") != false, result)
            }
            "download" -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) download(language)
                result.success(null)
            }
            "stop" -> {
                recognizer?.stopListening()
                result.success(null)
            }
            "cancel" -> {
                finish { it.error(NOTHING, null, null) }
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    fun onPermission(requestCode: Int, grants: IntArray) {
        if (requestCode != PERMISSION_REQUEST) return
        val next = afterPermission
        afterPermission = null
        next?.invoke(grants.firstOrNull() == PackageManager.PERMISSION_GRANTED)
    }

    fun close() = finish { it.error(NOTHING, null, null) }

    private fun withMicrophone(result: MethodChannel.Result, action: () -> Unit) {
        val permission = Manifest.permission.RECORD_AUDIO
        if (activity.checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED) {
            action()
            return
        }
        if (afterPermission != null) {
            result.error("failed", "Already asking", null)
            return
        }
        afterPermission = { granted ->
            if (granted) action() else result.error("denied", null, null)
        }
        activity.requestPermissions(arrayOf(permission), PERMISSION_REQUEST)
    }

    private fun support(language: String, result: MethodChannel.Result) {
        val service =
            if (SpeechRecognizer.isRecognitionAvailable(activity)) "service" else "none"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            SpeechRecognizer.isOnDeviceRecognitionAvailable(activity)
        ) {
            offlineSupport(language) { result.success(it ?: service) }
        } else {
            // Older phones cannot promise that the sound stays on the phone.
            result.success(service)
        }
    }

    /** Answers "offline", "download" or null. */
    @RequiresApi(Build.VERSION_CODES.TIRAMISU)
    private fun offlineSupport(language: String, answer: (String?) -> Unit) {
        val checker = SpeechRecognizer.createOnDeviceSpeechRecognizer(activity)
        var answered = false
        fun once(value: String?) {
            if (answered) return
            answered = true
            checker.destroy()
            answer(value)
        }
        val wanted = Locale.forLanguageTag(language).language
        fun List<String>.hasLanguage() =
            any { Locale.forLanguageTag(it.replace('_', '-')).language == wanted }
        checker.checkRecognitionSupport(
            request(language, true),
            activity.mainExecutor,
            object : RecognitionSupportCallback {
                override fun onSupportResult(support: RecognitionSupport) = once(
                    when {
                        support.installedOnDeviceLanguages.hasLanguage() -> "offline"
                        support.supportedOnDeviceLanguages.hasLanguage() ||
                            support.pendingOnDeviceLanguages.hasLanguage() -> "download"
                        else -> null
                    }
                )

                override fun onError(error: Int) = once(null)
            },
        )
        // Some speech services never answer.
        main.postDelayed({ once(null) }, SUPPORT_TIMEOUT)
    }

    @RequiresApi(Build.VERSION_CODES.TIRAMISU)
    private fun download(language: String) {
        val loader = SpeechRecognizer.createOnDeviceSpeechRecognizer(activity)
        loader.triggerModelDownload(request(language, true))
        main.postDelayed({ loader.destroy() }, SUPPORT_TIMEOUT)
    }

    private fun listen(language: String, offline: Boolean, result: MethodChannel.Result) {
        finish { it.error(NOTHING, null, null) }
        val created = when {
            !offline -> SpeechRecognizer.createSpeechRecognizer(activity)
            // Only this recognizer promises that the sound stays on the phone.
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.S ->
                SpeechRecognizer.createOnDeviceSpeechRecognizer(activity)
            else -> {
                result.error("language", null, null)
                return
            }
        }
        pending = result
        recognizer = created
        created.setRecognitionListener(object : RecognitionListener {
            override fun onResults(results: Bundle?) {
                if (recognizer !== created) return
                val guesses =
                    results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION).orEmpty()
                        .filter { it.isNotBlank() }
                finish {
                    if (guesses.isEmpty()) it.error(NOTHING, null, null) else it.success(guesses)
                }
            }

            override fun onError(error: Int) {
                if (recognizer !== created) return
                finish { it.error(code(error), "Speech error $error", null) }
            }

            override fun onReadyForSpeech(params: Bundle?) = Unit
            override fun onBeginningOfSpeech() = Unit
            override fun onRmsChanged(rmsdB: Float) = Unit
            override fun onBufferReceived(buffer: ByteArray?) = Unit
            override fun onEndOfSpeech() = Unit
            override fun onPartialResults(partialResults: Bundle?) = Unit
            override fun onEvent(eventType: Int, params: Bundle?) = Unit
        })
        created.startListening(request(language, offline))
    }

    /** Ends listening and answers the call that is waiting, if any. */
    private fun finish(answer: (MethodChannel.Result) -> Unit) {
        val waiting = pending
        val old = recognizer
        pending = null
        recognizer = null
        old?.destroy()
        if (waiting != null) answer(waiting)
    }

    private fun code(error: Int) = when (error) {
        SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> "denied"
        SpeechRecognizer.ERROR_NO_MATCH, SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> NOTHING
        SpeechRecognizer.ERROR_NETWORK, SpeechRecognizer.ERROR_NETWORK_TIMEOUT,
        SpeechRecognizer.ERROR_SERVER, SpeechRecognizer.ERROR_SERVER_DISCONNECTED -> "network"
        SpeechRecognizer.ERROR_LANGUAGE_NOT_SUPPORTED,
        SpeechRecognizer.ERROR_LANGUAGE_UNAVAILABLE -> "language"
        else -> "failed"
    }

    private fun request(language: String, offline: Boolean) =
        Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(
                RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                RecognizerIntent.LANGUAGE_MODEL_FREE_FORM,
            )
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, language)
            putExtra(RecognizerIntent.EXTRA_CALLING_PACKAGE, activity.packageName)
            putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 5)
            if (offline) putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)
        }

    private companion object {
        const val NOTHING = "nothingHeard"
        const val PERMISSION_REQUEST = 7301
        const val SUPPORT_TIMEOUT = 4000L
    }
}

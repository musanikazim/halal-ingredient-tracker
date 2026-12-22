package io.github.musanikazim.halal_ingredient_checker

import android.net.Uri
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "halal_ingredient_checker/ocr")
            .setMethodCallHandler { call, result ->
                val path = call.argument<String>("path")
                when {
                    call.method != "recognize" -> result.notImplemented()
                    path == null -> result.error("bad_args", "path is required", null)
                    else -> recognize(path, result)
                }
            }
    }

    /** Reads text with the model bundled in the app. Works without a network. */
    private fun recognize(path: String, result: MethodChannel.Result) {
        val image = try {
            InputImage.fromFilePath(this, Uri.fromFile(File(path)))
        } catch (e: IOException) {
            result.error("unreadable_image", e.message, null)
            return
        }
        val recognizer = TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)
        recognizer.process(image)
            .addOnSuccessListener { text -> result.success(text.text) }
            .addOnFailureListener { e -> result.error("ocr_failed", e.message, null) }
            .addOnCompleteListener { recognizer.close() }
    }
}

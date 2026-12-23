package io.github.musanikazim.halal_ingredient_checker

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.media.ExifInterface
import com.google.android.gms.tasks.Tasks
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.Text
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.IOException
import java.util.concurrent.ExecutionException
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val worker = Executors.newSingleThreadExecutor()
    private val speech = SpeechInput(this)

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "halal_ingredient_checker/ocr")
            .setMethodCallHandler { call, result ->
                val path = call.argument<String>("path")
                when {
                    call.method != "recognize" -> result.notImplemented()
                    path == null -> result.error("bad_args", "path is required", null)
                    else -> worker.execute { recognize(path, result) }
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "halal_ingredient_checker/speech")
            .setMethodCallHandler(speech)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int, permissions: Array<out String>, grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        speech.onPermission(requestCode, grantResults)
    }

    override fun onDestroy() {
        speech.close()
        worker.shutdown()
        super.onDestroy()
    }

    /** Reads text with the model bundled in the app. Works without a network. */
    private fun recognize(path: String, result: MethodChannel.Result) {
        var readings: List<Map<String, Any>>? = null
        var code = "ocr_failed"
        var message: String? = null
        try {
            readings = read(upright(path))
        } catch (e: IOException) {
            code = "unreadable_image"
            message = e.message
        } catch (e: ExecutionException) {
            message = e.message
        } catch (e: OutOfMemoryError) {
            message = e.message
        }
        runOnUiThread {
            if (readings != null) result.success(readings) else result.error(code, message, null)
        }
    }

    /**
     * Reads the photo at full size and again at a smaller size. Small print needs the first. Grain
     * and the pattern of a screen spoil the first and vanish in the second.
     */
    private fun read(photo: Bitmap): List<Map<String, Any>> {
        val recognizer = TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)
        try {
            val scale = SMALL_SIDE / maxOf(photo.width, photo.height)
            return listOf(1f, scale).filter { it <= 1f }.distinct().map { factor ->
                val bitmap = if (factor == 1f) photo else Bitmap.createScaledBitmap(
                    photo, (photo.width * factor).toInt(), (photo.height * factor).toInt(), true
                )
                val text = Tasks.await(recognizer.process(InputImage.fromBitmap(bitmap, 0)))
                describe(photo, text, factor)
            }
        } finally {
            recognizer.close()
        }
    }

    /** Every line with its corners in the full photo. The order of the lines means nothing. */
    private fun describe(photo: Bitmap, text: Text, factor: Float) = mapOf(
        "width" to photo.width,
        "height" to photo.height,
        "lines" to text.textBlocks.flatMap { it.lines }.mapNotNull { line ->
            line.cornerPoints?.let { corners ->
                mapOf(
                    "text" to line.text,
                    "corners" to corners.flatMap {
                        listOf((it.x / factor).toDouble(), (it.y / factor).toDouble())
                    },
                )
            }
        },
    )

    /** Opens the photo and turns it the way it was taken. */
    private fun upright(path: String): Bitmap {
        val size = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(path, size)
        val options = BitmapFactory.Options().apply {
            inSampleSize = if (maxOf(size.outWidth, size.outHeight) > LARGEST_SIDE) 2 else 1
        }
        val photo = BitmapFactory.decodeFile(path, options)
            ?: throw IOException("The photo could not be opened")
        val degrees = when (
            ExifInterface(path).getAttributeInt(ExifInterface.TAG_ORIENTATION, 0)
        ) {
            ExifInterface.ORIENTATION_ROTATE_90 -> 90f
            ExifInterface.ORIENTATION_ROTATE_180 -> 180f
            ExifInterface.ORIENTATION_ROTATE_270 -> 270f
            else -> return photo
        }
        val turn = Matrix().apply { postRotate(degrees) }
        return Bitmap.createBitmap(photo, 0, 0, photo.width, photo.height, turn, true)
    }

    private companion object {
        const val SMALL_SIDE = 1920f
        const val LARGEST_SIDE = 4800
    }
}

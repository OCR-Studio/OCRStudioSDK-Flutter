package ai.ocrstudio.ocrstudiosdk_flutter_example

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import com.gemalto.jp2.JP2Decoder
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream

class MainActivity : FlutterActivity() {

    private val IMAGE_CHANNEL = "image_channel"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            IMAGE_CHANNEL
        ).setMethodCallHandler { call, result ->
            if (call.method == "decodeImage") {
                val jp2Bytes = call.argument<ByteArray>("jp2ImageData")
                if (jp2Bytes == null) {
                    result.error("INVALID_ARGUMENT", "jp2ImageData is null", null)
                    return@setMethodCallHandler
                }
                try {
                    val bitmap = decodeJp2(jp2Bytes)
                    val out = ByteArrayOutputStream()
                    bitmap.compress(Bitmap.CompressFormat.JPEG, 90, out)
                    result.success(out.toByteArray())
                } catch (e: Exception) {
                    result.error("DECODE_FAILED", e.message, null)
                }
            } else {
                result.notImplemented()
            }
        }
    }
    private fun decodeJp2(data: ByteArray): Bitmap {
        return try {
            val stream = ByteArrayInputStream(data)
            JP2Decoder(stream).decode()
        } catch (_: Exception) {
            BitmapFactory.decodeByteArray(data, 0, data.size)
                ?: throw IllegalArgumentException("Unable to decode image")
        }
    }
}

package com.example.creasetally

import android.graphics.BitmapFactory
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.segmentation.Segmentation
import com.google.mlkit.vision.segmentation.selfie.SelfieSegmenterOptions
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.nio.ByteOrder
import kotlin.math.roundToInt

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "creasetally/portrait")
            .setMethodCallHandler { call, result ->
                val bytes = call.arguments as? ByteArray
                when {
                    call.method != "personMask" -> result.notImplemented()
                    bytes == null -> result.error("input", "Missing portrait", null)
                    else -> segment(bytes, result)
                }
            }
    }

    private fun segment(bytes: ByteArray, result: MethodChannel.Result) {
        val bitmap = BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
        if (bitmap == null) {
            result.error("input", "Unreadable portrait", null)
            return
        }
        val options = SelfieSegmenterOptions.Builder()
            .setDetectorMode(SelfieSegmenterOptions.SINGLE_IMAGE_MODE)
            .build()
        val segmenter = Segmentation.getClient(options)
        try {
            segmenter.process(InputImage.fromBitmap(bitmap, 0)).addOnCompleteListener { task ->
                try {
                    val mask = task.result
                    val confidence = mask.buffer.order(ByteOrder.nativeOrder()).asFloatBuffer()
                    val alpha = ByteArray(mask.width * mask.height) {
                        (confidence.get() * 255).roundToInt().coerceIn(0, 255).toByte()
                    }
                    result.success(mapOf("alpha" to alpha, "width" to mask.width, "height" to mask.height))
                } catch (failure: Exception) {
                    result.error("segmentation", failure.localizedMessage, null)
                } finally {
                    segmenter.close()
                    bitmap.recycle()
                }
            }
        } catch (failure: Exception) {
            segmenter.close()
            bitmap.recycle()
            result.error("segmentation", failure.localizedMessage, null)
        }
    }
}

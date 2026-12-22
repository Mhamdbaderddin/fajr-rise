package com.fajrrise.fajr_rise.alarm

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Color
import android.os.Build
import android.os.Bundle
import android.view.Gravity
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.view.ViewGroup.LayoutParams.WRAP_CONTENT
import android.widget.FrameLayout
import android.widget.TextView
import androidx.activity.ComponentActivity
import androidx.activity.result.contract.ActivityResultContracts
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageProxy
import androidx.camera.core.Preview
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.view.PreviewView
import androidx.core.content.ContextCompat
import com.google.zxing.BarcodeFormat
import com.google.zxing.BinaryBitmap
import com.google.zxing.DecodeHintType
import com.google.zxing.MultiFormatReader
import com.google.zxing.NotFoundException
import com.google.zxing.PlanarYUVLuminanceSource
import com.google.zxing.common.HybridBinarizer
import java.util.concurrent.Executors

/** Reads one QR code entirely on the phone and returns its text. */
class ScanActivity : ComponentActivity() {
    private val worker = Executors.newSingleThreadExecutor()
    private lateinit var preview: PreviewView
    private lateinit var hint: TextView
    private var done = false

    private val askCamera =
        registerForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
            if (granted) startCamera() else showNoCamera()
        }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) setShowWhenLocked(true)
        preview = PreviewView(this)
        hint = TextView(this).apply {
            text = intent.getStringExtra(HINT).orEmpty()
            setTextColor(Color.WHITE)
            setBackgroundColor(Color.argb(170, 10, 20, 40))
            textSize = 18f
            gravity = Gravity.CENTER
            setPadding(32, 48, 32, 96)
        }
        setContentView(FrameLayout(this).apply {
            setBackgroundColor(Color.BLACK)
            addView(preview, FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT))
            addView(hint, FrameLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT, Gravity.BOTTOM))
        })
        val granted = ContextCompat.checkSelfPermission(this, Manifest.permission.CAMERA)
        if (granted == PackageManager.PERMISSION_GRANTED) startCamera()
        else askCamera.launch(Manifest.permission.CAMERA)
    }

    private fun showNoCamera() {
        hint.text = intent.getStringExtra(NO_CAMERA).orEmpty()
    }

    private fun startCamera() {
        val future = ProcessCameraProvider.getInstance(this)
        future.addListener({
            try {
                val view = Preview.Builder().build()
                    .also { it.setSurfaceProvider(preview.surfaceProvider) }
                val analysis = ImageAnalysis.Builder()
                    .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                    .build()
                    .also { it.setAnalyzer(worker, ::analyze) }
                future.get().run {
                    unbindAll()
                    bindToLifecycle(
                        this@ScanActivity, CameraSelector.DEFAULT_BACK_CAMERA, view, analysis
                    )
                }
            } catch (e: Exception) {
                showNoCamera()
            }
        }, ContextCompat.getMainExecutor(this))
    }

    private fun analyze(image: ImageProxy) = image.use {
        val text = QrDecoder.decode(it) ?: return@use
        runOnUiThread {
            if (!done) {
                done = true
                setResult(RESULT_OK, Intent().putExtra(TEXT, text))
                finish()
            }
        }
    }

    override fun onDestroy() {
        worker.shutdown()
        super.onDestroy()
    }

    companion object {
        const val TEXT = "text"
        const val HINT = "hint"
        const val NO_CAMERA = "noCamera"
    }
}

private object QrDecoder {
    private val hints = mapOf(
        DecodeHintType.POSSIBLE_FORMATS to listOf(BarcodeFormat.QR_CODE),
        DecodeHintType.TRY_HARDER to true,
    )

    fun decode(image: ImageProxy): String? {
        // The first plane is the brightness, which is all a QR code needs.
        val plane = image.planes[0]
        val bytes = ByteArray(plane.buffer.remaining()).also { plane.buffer.get(it) }
        val stride = plane.rowStride
        // The last row may be shorter than the stride.
        val padded = if (bytes.size >= stride * image.height) bytes
        else bytes.copyOf(stride * image.height)
        val source = PlanarYUVLuminanceSource(
            padded, stride, image.height, 0, 0, image.width, image.height, false
        )
        return try {
            MultiFormatReader().decode(BinaryBitmap(HybridBinarizer(source)), hints).text
        } catch (e: NotFoundException) {
            null
        }
    }
}

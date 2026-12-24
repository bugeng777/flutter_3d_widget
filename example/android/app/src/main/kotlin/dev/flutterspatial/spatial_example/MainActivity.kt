package dev.flutterspatial.spatial_example

import android.os.Build
import android.view.Display
import android.view.Surface
import android.view.SurfaceHolder
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.android.FlutterSurfaceView
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity(), SurfaceHolder.Callback {
    private var refreshChannel: MethodChannel? = null
    private var holder: SurfaceHolder? = null
    private var requestedHz = 0f
    private var active = false

    @Suppress("DEPRECATION")
    private fun currentDisplay(): Display? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) display else windowManager.defaultDisplay

    // All presets ask for the panel's peak. Only the Dart samplers are capped.
    // The active mode and the system's current render rate are readouts only.
    private fun requestPeak(screen: Display?) {
        val hz = if (active) screen?.supportedModes?.maxOfOrNull { it.refreshRate } ?: 0f else 0f
        if (hz == requestedHz) return
        requestedHz = hz
        window.attributes = window.attributes.apply {
            preferredDisplayModeId = 0 // A nonzero mode ID overrides preferredRefreshRate.
            preferredRefreshRate = hz
        }
        holder?.surface?.let { applySurfaceRate(it) }
    }

    private fun applySurfaceRate(surface: Surface) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R || !surface.isValid) return
        val compatibility = if (Build.VERSION.SDK_INT >= 36 && requestedHz > 0f)
            Surface.FRAME_RATE_COMPATIBILITY_AT_LEAST else Surface.FRAME_RATE_COMPATIBILITY_DEFAULT
        surface.setFrameRate(requestedHz, compatibility)
    }

    override fun onFlutterSurfaceViewCreated(flutterSurfaceView: FlutterSurfaceView) {
        super.onFlutterSurfaceViewCreated(flutterSurfaceView)
        holder?.removeCallback(this)
        holder = flutterSurfaceView.holder
        flutterSurfaceView.holder.addCallback(this)
    }

    override fun surfaceCreated(holder: SurfaceHolder) = applySurfaceRate(holder.surface)
    override fun surfaceChanged(holder: SurfaceHolder, format: Int, width: Int, height: Int) =
        applySurfaceRate(holder.surface)
    override fun surfaceDestroyed(holder: SurfaceHolder) = Unit

    override fun onResume() {
        super.onResume()
        active = true
        requestPeak(currentDisplay())
    }

    override fun onPause() {
        active = false
        requestPeak(null)
        super.onPause()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        refreshChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger, "dev.flutterspatial.relay/display"
        ).apply {
            setMethodCallHandler { call, result ->
                if (call.method == "rates") {
                    val screen = currentDisplay()
                    // Re-evaluate if moved to another display, without re-voting every second.
                    requestPeak(screen)
                    result.success(listOf(screen?.refreshRate?.toDouble(), requestedHz.toDouble()))
                } else result.notImplemented()
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        holder?.removeCallback(this)
        holder = null
        refreshChannel?.setMethodCallHandler(null)
        refreshChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}

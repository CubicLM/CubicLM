package com.cubiclm.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.Bitmap
import android.graphics.PixelFormat
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.media.ImageReader
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.util.Log
import androidx.core.app.NotificationCompat
import java.io.File
import java.io.FileOutputStream

/**
 * CubicApp on-device preview capture.
 *
 * Started by MainActivity after the user grants MediaProjection
 * consent. Launches the target app, waits for it to settle, grabs
 * one frame into cacheDir/preview_capture.png, then brings
 * CubicLM back to the front. A foreground service (type
 * mediaProjection) is required on Android 14+ for capture while
 * CubicLM is backgrounded.
 */
class ScreenCaptureService : Service() {
    private var projection: MediaProjection? = null
    private var virtualDisplay: VirtualDisplay? = null
    private var imageReader: ImageReader? = null
    private var finished = false
    private val handler = Handler(Looper.getMainLooper())

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        finished = false
        val resultCode = intent?.getIntExtra(EXTRA_RESULT_CODE, 0) ?: 0
        @Suppress("DEPRECATION")
        val data = intent?.getParcelableExtra<Intent>(EXTRA_DATA)
        val packageId = intent?.getStringExtra(EXTRA_PACKAGE) ?: ""
        startForegroundWithNotification()
        if (resultCode != android.app.Activity.RESULT_OK || data == null) {
            finishCapture()
            return START_NOT_STICKY
        }
        val proj = try {
            val mpm = getSystemService(MEDIA_PROJECTION_SERVICE)
                as MediaProjectionManager
            mpm.getMediaProjection(resultCode, data)
        } catch (e: Exception) {
            Log.w(TAG, "getMediaProjection failed", e)
            finishCapture()
            return START_NOT_STICKY
        }
        projection = proj
        val mediaProjection = proj ?: run {
            finishCapture()
            return START_NOT_STICKY
        }
        try {
            mediaProjection.registerCallback(
                object : MediaProjection.Callback() {
                    override fun onStop() {
                        cleanup()
                    }
                },
                handler,
            )
        } catch (_: Exception) {
        }
        // Bring the target app to the foreground, then capture
        // once it has had a moment to draw its first frames.
        try {
            val launch = packageManager.getLaunchIntentForPackage(packageId)
            if (launch != null) {
                launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                startActivity(launch)
            }
        } catch (e: Exception) {
            Log.w(TAG, "target launch failed", e)
        }
        handler.postDelayed({ captureFrame() }, 2800)
        return START_STICKY
    }

    private fun startForegroundWithNotification() {
        val channelId = "cubiclm_preview_capture"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
            nm.createNotificationChannel(
                NotificationChannel(
                    channelId,
                    "Preview capture",
                    NotificationManager.IMPORTANCE_LOW,
                ),
            )
        }
        val notif: Notification = NotificationCompat.Builder(this, channelId)
            .setContentTitle("Capturing app preview")
            .setContentText("CubicApp Builder is photographing the launched app")
            .setSmallIcon(android.R.drawable.ic_menu_camera)
            .setOngoing(true)
            .build()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                NOTIF_ID,
                notif,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION,
            )
        } else {
            startForeground(NOTIF_ID, notif)
        }
    }

    private fun captureFrame() {
        val proj = projection
        if (proj == null) {
            finishCapture()
            return
        }
        try {
            val metrics = resources.displayMetrics
            val w = metrics.widthPixels
            val h = metrics.heightPixels
            val reader = ImageReader.newInstance(w, h, PixelFormat.RGBA_8888, 2)
            imageReader = reader
            reader.setOnImageAvailableListener({ r ->
                if (finished) return@setOnImageAvailableListener
                val image = try {
                    r.acquireLatestImage()
                } catch (e: Exception) {
                    null
                }
                if (image == null) return@setOnImageAvailableListener
                try {
                    val plane = image.planes[0]
                    val buffer = plane.buffer
                    val pixelStride = plane.pixelStride
                    val rowStride = plane.rowStride
                    val rowPadding = rowStride - pixelStride * w
                    val paddedWidth = w + rowPadding / pixelStride
                    val bitmap = Bitmap.createBitmap(
                        paddedWidth,
                        h,
                        Bitmap.Config.ARGB_8888,
                    )
                    bitmap.copyPixelsFromBuffer(buffer)
                    val cropped = if (rowPadding > 0) {
                        Bitmap.createBitmap(bitmap, 0, 0, w, h)
                    } else {
                        bitmap
                    }
                    val outFile = File(cacheDir, "preview_capture.png")
                    FileOutputStream(outFile).use { out ->
                        cropped.compress(Bitmap.CompressFormat.PNG, 100, out)
                    }
                    finishCapture()
                } catch (e: Exception) {
                    Log.w(TAG, "capture encode failed", e)
                    finishCapture()
                } finally {
                    try {
                        image.close()
                    } catch (_: Exception) {
                    }
                }
            }, handler)
            virtualDisplay = proj.createVirtualDisplay(
                "cubiclm-preview",
                w,
                h,
                metrics.densityDpi,
                DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR,
                reader.surface,
                null,
                handler,
            )
            // No frame within 6s: finish without a shot rather
            // than leaving the service (and projection) hanging.
            handler.postDelayed({ finishCapture() }, 6000)
        } catch (e: Exception) {
            Log.w(TAG, "capture failed", e)
            finishCapture()
        }
    }

    private fun finishCapture() {
        if (finished) return
        finished = true
        cleanup()
        // Bring CubicLM back to the front so the user lands on
        // the Preview tab with the fresh screenshot.
        try {
            val back = Intent(this, MainActivity::class.java)
            back.addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP,
            )
            startActivity(back)
        } catch (_: Exception) {
        }
        try {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } catch (_: Exception) {
        }
        stopSelf()
    }

    private fun cleanup() {
        try {
            virtualDisplay?.release()
        } catch (_: Exception) {
        }
        virtualDisplay = null
        try {
            imageReader?.close()
        } catch (_: Exception) {
        }
        imageReader = null
        try {
            projection?.stop()
        } catch (_: Exception) {
        }
        projection = null
    }

    override fun onDestroy() {
        cleanup()
        super.onDestroy()
    }

    companion object {
        const val EXTRA_RESULT_CODE = "resultCode"
        const val EXTRA_DATA = "data"
        const val EXTRA_PACKAGE = "packageId"
        private const val TAG = "CubicPreview"
        private const val NOTIF_ID = 9107
    }
}

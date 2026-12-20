package com.songhieu.flutter_litert_lm

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder

/**
 * Foreground service keeping long LiteRT loads/generations alive while the
 * app is backgrounded (mirrors llama_flutter_android's InferenceService).
 * Started and stopped by [FlutterLitertLmPlugin] around native work via a
 * work counter, so overlapping operations share one service instance.
 */
class LiteRtInferenceService : Service() {
    private val notificationId = 2
    private val channelId = "LiteRtInferenceChannel"

    override fun onCreate() {
        super.onCreate()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                channelId,
                "AI Model Inference",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Foreground service for AI model inference"
                setSound(null, null)
            }
            getSystemService(NotificationManager::class.java)
                ?.createNotificationChannel(channel)
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val builder: Notification.Builder =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(this, channelId)
            } else {
                @Suppress("DEPRECATION") Notification.Builder(this)
            }
        val notification = builder
            .setSmallIcon(android.R.drawable.ic_dialog_info)
            .setContentTitle("AI Model Inference Running")
            .setContentText("Processing requests using local model")
            .setPriority(Notification.PRIORITY_LOW)
            .setOngoing(true)
            .setSound(null)
            .build()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(
                notificationId,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC
            )
        } else {
            startForeground(notificationId, notification)
        }
        return START_STICKY
    }

    override fun onBind(intent: Intent?): IBinder? = null
}

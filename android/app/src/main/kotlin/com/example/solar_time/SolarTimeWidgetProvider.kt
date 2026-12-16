// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

package com.example.solar_time

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Build
import android.util.Log
import android.view.View
import android.widget.RemoteViews
import androidx.work.Data
import androidx.work.ExistingWorkPolicy
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.WorkManager
import es.antonborri.home_widget.HomeWidgetBackgroundWorker
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import io.flutter.FlutterInjector
import java.io.File

/**
 * Shared update logic for 2x2 and 4x2 solar-time widgets.
 * Displays PNGs rendered on the Dart side via home_widget.
 *
 * Flicker policy: never push the placeholder RemoteViews when a previous image
 * path exists — keep the last good launcher frame until a new bitmap decodes.
 * Background Dart refresh is nudged only for bootstrap (no image yet) or by
 * [SolarTimeWidgetAlarmReceiver]; not on every onUpdate (avoids APPEND loops
 * when Dart's updateWidget re-enters this method).
 *
 * Minute tick: [SolarTimeWidgetScheduler] uses RTC_WAKEUP at the next whole
 * minute (setExactAndAllowWhileIdle when allowed) so Doze does not stall the
 * widget for hours. Receiver always reschedules the following minute.
 *
 * Background Dart path: do **not** use [es.antonborri.home_widget.HomeWidgetBackgroundIntent]
 * from the alarm — that enqueues [HomeWidgetBackgroundWorker] with
 * [ExistingWorkPolicy.APPEND]. A single FAILED worker permanently poisons the
 * unique chain (`home_widget_background`), so later ticks never run Dart and the
 * bitmap stays stuck while AlarmManager keeps firing. We enqueue the same worker
 * with [ExistingWorkPolicy.REPLACE] instead.
 */
abstract class SolarTimeWidgetBaseProvider : HomeWidgetProvider() {
    abstract val imageKey: String
    abstract val layoutId: Int

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        SolarTimeWidgetScheduler.ensureScheduled(context)

        var needsBootstrap = false
        for (widgetId in appWidgetIds) {
            val imagePath = widgetData.getString(imageKey, null)
            val applied = applyBitmapOrSkip(context, appWidgetManager, widgetId, imagePath)
            if (!applied && imagePath.isNullOrBlank()) {
                needsBootstrap = true
            }
            Log.d(
                SolarHomeWidgetLog.TAG,
                "onUpdate provider=${javaClass.simpleName} id=$widgetId " +
                    "path=${imagePath?.substringAfterLast('/')} applied=$applied",
            )
        }

        // Cold start / first place only — periodic ticks come from AlarmReceiver.
        if (needsBootstrap) {
            SolarHomeWidgetRefresh.enqueueDartRefresh(context, "solartime://widget/update")
        }
    }

    /**
     * @return true if a new RemoteViews was applied (bitmap or first-run placeholder).
     * false if we skipped to preserve the last good frame.
     */
    private fun applyBitmapOrSkip(
        context: Context,
        appWidgetManager: AppWidgetManager,
        widgetId: Int,
        imagePath: String?,
    ): Boolean {
        val pendingIntent = HomeWidgetLaunchIntent.getActivity(
            context,
            MainActivity::class.java,
            Uri.parse("solartime://open"),
        )

        if (!imagePath.isNullOrBlank()) {
            val file = File(imagePath)
            if (file.exists()) {
                val bitmap = BitmapFactory.decodeFile(file.absolutePath)
                if (bitmap != null) {
                    val views = RemoteViews(context.packageName, layoutId).apply {
                        setOnClickPendingIntent(R.id.widget_root, pendingIntent)
                        setImageViewBitmap(R.id.widget_image, bitmap)
                        setViewVisibility(R.id.widget_image, View.VISIBLE)
                        setViewVisibility(R.id.widget_placeholder, View.GONE)
                    }
                    appWidgetManager.updateAppWidget(widgetId, views)
                    return true
                }
            }
            // Path known but file missing / decode failed (e.g. mid-write race).
            // Do not flash placeholder — leave last RemoteViews on the launcher.
            Log.w(
                SolarHomeWidgetLog.TAG,
                "applyBitmapOrSkip keep-last id=$widgetId path=$imagePath exists=${file.exists()}",
            )
            return false
        }

        // Never rendered: show placeholder and request bootstrap.
        val views = RemoteViews(context.packageName, layoutId).apply {
            setOnClickPendingIntent(R.id.widget_root, pendingIntent)
            setViewVisibility(R.id.widget_image, View.GONE)
            setViewVisibility(R.id.widget_placeholder, View.VISIBLE)
        }
        appWidgetManager.updateAppWidget(widgetId, views)
        return false
    }

    override fun onEnabled(context: Context) {
        SolarTimeWidgetScheduler.ensureScheduled(context)
        SolarHomeWidgetRefresh.enqueueDartRefresh(context, "solartime://widget/update")
    }

    override fun onDisabled(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        val smallIds = manager.getAppWidgetIds(
            ComponentName(context, SolarTimeWidgetSmallProvider::class.java),
        )
        val digitalIds = manager.getAppWidgetIds(
            ComponentName(context, SolarTimeWidgetDigitalSmallProvider::class.java),
        )
        val wideIds = manager.getAppWidgetIds(
            ComponentName(context, SolarTimeWidgetWideProvider::class.java),
        )
        if (smallIds.isEmpty() && digitalIds.isEmpty() && wideIds.isEmpty()) {
            SolarTimeWidgetScheduler.cancel(context)
        }
    }
}

class SolarTimeWidgetSmallProvider : SolarTimeWidgetBaseProvider() {
    override val imageKey: String = "widget_image_2x2"
    override val layoutId: Int = R.layout.solar_time_widget
}

class SolarTimeWidgetDigitalSmallProvider : SolarTimeWidgetBaseProvider() {
    override val imageKey: String = "widget_image_2x2_digital"
    override val layoutId: Int = R.layout.solar_time_widget
}

class SolarTimeWidgetWideProvider : SolarTimeWidgetBaseProvider() {
    override val imageKey: String = "widget_image_4x2"
    override val layoutId: Int = R.layout.solar_time_widget
}

/** Fires at each wall-clock minute boundary to request a Dart-side bitmap refresh. */
class SolarTimeWidgetAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        Log.i(SolarHomeWidgetLog.TAG, "WIDGET_TICK received action=${intent?.action}")
        SolarHomeWidgetRefresh.enqueueDartRefresh(context, "solartime://widget/tick")
        // Always chain the next whole-minute alarm (Doze-safe path).
        SolarTimeWidgetScheduler.ensureScheduled(context)
    }
}

internal object SolarHomeWidgetLog {
    const val TAG = "SolarHomeWidget"
}

/**
 * Reliable Dart background refresh for widget ticks.
 *
 * Must use [ExistingWorkPolicy.REPLACE] for unique work name
 * `home_widget_background`. The stock [es.antonborri.home_widget.HomeWidgetBackgroundIntent]
 * path uses APPEND; one FAILED [HomeWidgetBackgroundWorker] then blocks every later
 * tick (AlarmManager still fires, bitmap never updates).
 */
internal object SolarHomeWidgetRefresh {
    private const val UNIQUE_WORK_NAME = "home_widget_background"
    private const val URI_DATA_KEY = "uri_data"

    fun enqueueDartRefresh(context: Context, uri: String) {
        val appContext = context.applicationContext
        try {
            val flutterLoader = FlutterInjector.instance().flutterLoader()
            flutterLoader.startInitialization(appContext)
            flutterLoader.ensureInitializationComplete(appContext, null)
        } catch (e: Exception) {
            Log.w(SolarHomeWidgetLog.TAG, "FlutterLoader init: $e")
        }
        try {
            val data = Data.Builder().putString(URI_DATA_KEY, uri).build()
            val request = OneTimeWorkRequestBuilder<HomeWidgetBackgroundWorker>()
                .setInputData(data)
                .build()
            WorkManager.getInstance(appContext).enqueueUniqueWork(
                UNIQUE_WORK_NAME,
                ExistingWorkPolicy.REPLACE,
                request,
            )
            Log.i(SolarHomeWidgetLog.TAG, "Enqueued Dart refresh REPLACE uri=$uri")
        } catch (e: Exception) {
            Log.e(SolarHomeWidgetLog.TAG, "Enqueue Dart refresh failed uri=$uri: $e")
        }
    }
}

/**
 * Schedules the next widget tick at the upcoming wall-clock minute (xx:xx:00)
 * via [AlarmManager.RTC_WAKEUP] + [AlarmManager.setExactAndAllowWhileIdle]
 * when the platform allows exact alarms; otherwise falls back to
 * [AlarmManager.setAndAllowWhileIdle] still aligned to that RTC instant.
 *
 * ELAPSED_REALTIME +60s was unreliable under Doze (widget stuck until app open).
 */
object SolarTimeWidgetScheduler {
    private const val REQUEST_CODE = 7142
    const val ACTION = "com.example.solar_time.WIDGET_TICK"

    fun ensureScheduled(context: Context) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pending = pendingIntent(context)
        val now = System.currentTimeMillis()
        // Next whole minute boundary (wall clock).
        val nextMinute = ((now / 60_000L) + 1L) * 60_000L
        try {
            scheduleAt(alarmManager, nextMinute, pending)
        } catch (_: Exception) {
            // OEM / exact-alarm restrictions — updatePeriodMillis still applies.
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    alarmManager.setAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP,
                        nextMinute,
                        pending,
                    )
                } else {
                    @Suppress("DEPRECATION")
                    alarmManager.set(AlarmManager.RTC_WAKEUP, nextMinute, pending)
                }
            } catch (_: Exception) {
            }
        }
    }

    private fun scheduleAt(
        alarmManager: AlarmManager,
        triggerAtMillis: Long,
        pending: PendingIntent,
    ) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val canExact = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                alarmManager.canScheduleExactAlarms()
            } else {
                true
            }
            if (canExact) {
                alarmManager.setExactAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    triggerAtMillis,
                    pending,
                )
            } else {
                // Still RTC-aligned; may batch under Doze without exact permission.
                alarmManager.setAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    triggerAtMillis,
                    pending,
                )
            }
        } else {
            @Suppress("DEPRECATION")
            alarmManager.setExact(AlarmManager.RTC_WAKEUP, triggerAtMillis, pending)
        }
    }

    fun cancel(context: Context) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        alarmManager.cancel(pendingIntent(context))
    }

    private fun pendingIntent(context: Context): PendingIntent {
        val intent = Intent(context, SolarTimeWidgetAlarmReceiver::class.java).apply {
            action = ACTION
        }
        var flags = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            flags = flags or PendingIntent.FLAG_IMMUTABLE
        }
        return PendingIntent.getBroadcast(context, REQUEST_CODE, intent, flags)
    }
}

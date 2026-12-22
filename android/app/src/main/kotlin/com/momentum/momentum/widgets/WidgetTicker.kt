package com.momentum.momentum.widgets

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.glance.appwidget.updateAll
import es.antonborri.home_widget.HomeWidgetPlugin
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch

/** Re-draws every Momentum widget and plans the next re-draw. */
suspend fun refreshAllWidgets(context: Context) {
    TodayWidget().updateAll(context)
    NextUpWidget().updateAll(context)
    ScoreWidget().updateAll(context)
    scheduleNextTick(context)
}

/**
 * Widgets only re-draw when told to. Wake them when something changes by the
 * clock alone: a task's time comes, its "now" window ends, or the day resets.
 */
fun scheduleNextTick(context: Context) {
    val prefs = HomeWidgetPlugin.getData(context)
    val data = readWidgetData(prefs)
    val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
    val pi = PendingIntent.getBroadcast(
        context, 7301,
        Intent(context, WidgetTickReceiver::class.java),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )
    val now = System.currentTimeMillis()
    val at = data?.let { nextChange(it, now) }
    if (at == null) {
        am.cancel(pi)
        return
    }
    // A few seconds late is fine; it keeps the re-draw just past the boundary.
    val trigger = at + 5_000L
    val canExact = Build.VERSION.SDK_INT < Build.VERSION_CODES.S || am.canScheduleExactAlarms()
    if (canExact) {
        am.setExactAndAllowWhileIdle(AlarmManager.RTC, trigger, pi)
    } else {
        am.setAndAllowWhileIdle(AlarmManager.RTC, trigger, pi)
    }
}

class WidgetTickReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val pending = goAsync()
        CoroutineScope(Dispatchers.Default).launch {
            try {
                refreshAllWidgets(context)
            } finally {
                pending.finish()
            }
        }
    }
}

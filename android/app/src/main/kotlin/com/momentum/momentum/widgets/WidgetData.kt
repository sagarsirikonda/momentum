package com.momentum.momentum.widgets

import android.content.SharedPreferences
import org.json.JSONArray
import org.json.JSONObject

/**
 * Snapshot written by the Flutter app (lib/core/services/home_widget_service.dart,
 * key "momentum_widget_data"). The widgets only display it; all logic lives
 * in the app.
 */
data class WTask(val id: String, val title: String, val done: Boolean, val time: String?)
data class WRoutine(val id: String, val name: String, val time: String?, val logged: Boolean)
data class WUpcoming(val id: String, val day: String, val title: String, val more: Int)
data class WCarried(val id: String, val title: String, val days: Int)

data class WidgetData(
    val signedIn: Boolean,
    val validUntil: Long,
    val dayLabel: String,
    val today: List<WTask>,
    val routines: List<WRoutine>,
    val upcoming: List<WUpcoming>,
    val carried: List<WCarried>,
) {
    val pending: List<WTask> get() = today.filter { !it.done }
}

/** What a widget should show before (or instead of) the data itself. */
sealed class WidgetState {
    /** App never opened since the widget was added (or data unreadable). */
    data object NoData : WidgetState()
    data object SignedOut : WidgetState()
    /** The daily reset time has passed; the list is yesterday's. */
    data object Stale : WidgetState()
    data class Ready(val data: WidgetData) : WidgetState()
}

private const val DATA_KEY = "momentum_widget_data"

fun readWidgetState(prefs: SharedPreferences, now: Long = System.currentTimeMillis()): WidgetState {
    val raw = prefs.getString(DATA_KEY, null) ?: return WidgetState.NoData
    val data = try {
        parse(JSONObject(raw))
    } catch (e: Exception) {
        return WidgetState.NoData
    }
    if (!data.signedIn) return WidgetState.SignedOut
    if (now >= data.validUntil) return WidgetState.Stale
    return WidgetState.Ready(data)
}

private fun JSONObject.str(key: String): String? =
    if (!has(key) || isNull(key)) null else getString(key)

private inline fun <T> JSONArray?.mapObjects(f: (JSONObject) -> T): List<T> {
    if (this == null) return emptyList()
    return (0 until length()).map { f(getJSONObject(it)) }
}

private fun parse(o: JSONObject) = WidgetData(
    signedIn = o.optBoolean("signedIn", false),
    validUntil = o.optLong("validUntil", 0L),
    dayLabel = o.optString("dayLabel", ""),
    today = o.optJSONArray("today").mapObjects {
        WTask(it.getString("id"), it.getString("title"), it.optBoolean("done"), it.str("time"))
    },
    routines = o.optJSONArray("routines").mapObjects {
        WRoutine(it.getString("id"), it.getString("name"), it.str("time"), it.optBoolean("logged"))
    },
    upcoming = o.optJSONArray("upcoming").mapObjects {
        WUpcoming(it.getString("id"), it.getString("day"), it.getString("title"), it.optInt("more"))
    },
    carried = o.optJSONArray("carried").mapObjects {
        WCarried(it.getString("id"), it.getString("title"), it.optInt("days", 1))
    },
)

/** momentum:// links handled by HomeWidgetLinks in the Flutter app. */
object WidgetLinks {
    const val OPEN = "momentum://open"
    const val ADD = "momentum://add"
    const val RECOVERY = "momentum://recovery"
    fun task(id: String) = "momentum://task/$id"
    fun routine(id: String) = "momentum://routine/$id"
    fun carried(id: String) = "momentum://carried/$id"
}

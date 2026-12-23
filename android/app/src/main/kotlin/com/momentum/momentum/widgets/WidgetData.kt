package com.momentum.momentum.widgets

import android.content.SharedPreferences
import org.json.JSONArray
import org.json.JSONObject
import kotlin.math.roundToInt

/**
 * Snapshot written by the Flutter app (lib/core/services/home_widget_service.dart,
 * key "momentum_widget_data"). The widgets work out the time-dependent parts
 * (Next up, missed times) here, so they stay right between app opens.
 */
data class WTask(
    val id: String,
    val title: String,
    val done: Boolean,
    /** The task's time (epoch ms, whole minute), or null when untimed. */
    val at: Long?,
    val time: String?,
    val effort: String,
    val weight: Int,
)

data class WRoutine(
    val id: String,
    val name: String,
    val color: Int,
    val logged: Boolean,
    /** "7h 12m" when logged today, else its planned start ("18:30") or "". */
    val label: String,
)

data class WScore(
    val routines: Int,
    val recovery: Int,
    val streakIfActive: Int,
    val streakIfNot: Int,
    val paused: Boolean,
)

data class WidgetData(
    val signedIn: Boolean,
    val validUntil: Long,
    val tasks: List<WTask>,
    val carried: Int,
    val routines: List<WRoutine>,
    val score: WScore,
) {
    val pending: List<WTask> get() = tasks.filter { !it.done }

    /** Today counts for the streak once 70% of today's tasks are done. */
    private val activeToday: Boolean
        get() = tasks.isNotEmpty() && tasks.count { it.done } / tasks.size.toDouble() >= 0.7

    val streak: Int get() = if (activeToday) score.streakIfActive else score.streakIfNot

    /** Today's score, the same formula as the app's scoreProvider. */
    val todayScore: Int
        get() {
            val total = tasks.sumOf { it.weight }
            val earned = tasks.filter { it.done }.sumOf { it.weight }
            val tasksPts = if (total > 0) (earned * 50.0 / total).roundToInt() else 0
            val activity = tasksPts + score.routines
            val consistency =
                if (activity > 0) (streak.coerceIn(0, 7) / 7.0 * 10).roundToInt() else 0
            return activity + consistency + score.recovery
        }

    val hasAnythingToScore: Boolean get() = tasks.isNotEmpty() || routines.isNotEmpty()
}

/** A task counts as "now" for this long after its time, then as missed. */
const val GRACE_MS = 15 * 60 * 1000L

fun isMissed(t: WTask, now: Long): Boolean =
    !t.done && t.at != null && t.at <= now - GRACE_MS

/** What the Next up widget shows at [now]. */
data class NextUp(
    /** The tasks sharing the shown time (empty: nothing timed left). */
    val group: List<WTask>,
    val at: Long?,
    val isNow: Boolean,
    val late: Boolean,
    /** Older missed tasks, not counting [group]. */
    val missed: Int,
)

/**
 * The upcoming task is primary. A task stays "now" for [GRACE_MS] after its
 * time; after that it's missed and folds into the "N missed earlier" line.
 * Only when nothing timed is coming up does the latest missed time keep the card.
 */
fun nextUp(data: WidgetData, now: Long): NextUp {
    val timed = data.pending.filter { it.at != null }
    val dueNow = timed.filter { it.at!! <= now && it.at > now - GRACE_MS }
    val future = timed.filter { it.at!! > now }
    val past = timed.filter { it.at!! <= now - GRACE_MS }
    val at = dueNow.maxOfOrNull { it.at!! }
        ?: future.minOfOrNull { it.at!! }
        ?: past.maxOfOrNull { it.at!! }
    val group = if (at == null) emptyList() else timed.filter { it.at == at }
    val late = at != null && at <= now - GRACE_MS
    return NextUp(
        group = group,
        at = at,
        isNow = at != null && at <= now && !late,
        late = late,
        missed = past.count { it.at != at },
    )
}

/** When something on a widget next changes by itself: a task time, a task's
 * "now" window ending, or the daily reset. */
fun nextChange(data: WidgetData, now: Long): Long? {
    val moments = buildList {
        data.pending.mapNotNull { it.at }.forEach { add(it); add(it + GRACE_MS) }
        add(data.validUntil)
    }
    return moments.filter { it > now }.minOrNull()
}

/** What a widget should show before (or instead of) the data itself. */
sealed class WidgetState {
    /** App never opened since the widget was added (or data unreadable). */
    data object NoData : WidgetState()
    data object SignedOut : WidgetState()
    /** The daily reset has passed; the data is yesterday's. */
    data object Stale : WidgetState()
    data class Ready(val data: WidgetData) : WidgetState()
}

const val DATA_KEY = "momentum_widget_data"

fun readWidgetData(prefs: SharedPreferences): WidgetData? {
    val raw = prefs.getString(DATA_KEY, null) ?: return null
    return try {
        parse(JSONObject(raw))
    } catch (e: Exception) {
        null
    }
}

fun readWidgetState(prefs: SharedPreferences, now: Long = System.currentTimeMillis()): WidgetState {
    val data = readWidgetData(prefs) ?: return WidgetState.NoData
    if (!data.signedIn) return WidgetState.SignedOut
    if (now >= data.validUntil) return WidgetState.Stale
    return WidgetState.Ready(data)
}

/**
 * Marks a task done (or not done) in the stored snapshot, so the widgets show
 * it at once. The app applies the real change (score, streak, sync) itself and
 * then writes a fresh snapshot.
 */
fun setDoneLocally(prefs: SharedPreferences, taskId: String, done: Boolean): Boolean {
    val raw = prefs.getString(DATA_KEY, null) ?: return false
    return try {
        val o = JSONObject(raw)
        val tasks = o.optJSONArray("tasks") ?: return false
        var changed = false
        for (i in 0 until tasks.length()) {
            val t = tasks.getJSONObject(i)
            if (t.getString("id") == taskId && t.optBoolean("done") != done) {
                t.put("done", done)
                changed = true
            }
        }
        if (changed) prefs.edit().putString(DATA_KEY, o.toString()).commit()
        changed
    } catch (e: Exception) {
        false
    }
}

private fun JSONObject.str(key: String): String? =
    if (!has(key) || isNull(key)) null else getString(key)

private inline fun <T> JSONArray?.mapObjects(f: (JSONObject) -> T): List<T> {
    if (this == null) return emptyList()
    return (0 until length()).map { f(getJSONObject(it)) }
}

private fun parse(o: JSONObject): WidgetData {
    val s = o.optJSONObject("score") ?: JSONObject()
    return WidgetData(
        signedIn = o.optBoolean("signedIn", false),
        validUntil = o.optLong("validUntil", 0L),
        tasks = o.optJSONArray("tasks").mapObjects {
            WTask(
                id = it.getString("id"),
                title = it.getString("title"),
                done = it.optBoolean("done"),
                at = if (it.isNull("at") || !it.has("at")) null else it.getLong("at"),
                time = it.str("time"),
                effort = it.optString("effort", ""),
                weight = it.optInt("w", 1),
            )
        },
        carried = o.optInt("carried", 0),
        routines = o.optJSONArray("routines").mapObjects {
            WRoutine(
                id = it.getString("id"),
                name = it.getString("name"),
                color = it.optLong("color", 0xFF8FB3FF).toInt(),
                logged = it.optBoolean("logged"),
                label = it.optString("label", ""),
            )
        },
        score = WScore(
            routines = s.optInt("routines", 0),
            recovery = s.optInt("recovery", 0),
            streakIfActive = s.optInt("streakIfActive", 0),
            streakIfNot = s.optInt("streakIfNot", 0),
            paused = s.optBoolean("paused", false),
        ),
    )
}

/** momentum:// links handled by HomeWidgetLinks in the Flutter app. */
object WidgetLinks {
    const val OPEN = "momentum://open"
    const val ADD = "momentum://add"
    fun task(id: String) = "momentum://task/$id"
    fun routine(id: String) = "momentum://routine/$id"
    fun done(id: String) = "momentum://done/$id"
    fun undo(id: String) = "momentum://undo/$id"
}

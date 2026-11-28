package com.momentum.momentum.widgets

import android.content.Context
import androidx.compose.runtime.Composable
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.glance.GlanceId
import androidx.glance.GlanceModifier
import androidx.glance.action.clickable
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.lazy.LazyColumn
import androidx.glance.appwidget.lazy.items
import androidx.glance.appwidget.provideContent
import androidx.glance.currentState
import androidx.glance.layout.Alignment
import androidx.glance.layout.Column
import androidx.glance.layout.Row
import androidx.glance.layout.Spacer
import androidx.glance.layout.fillMaxSize
import androidx.glance.layout.fillMaxWidth
import androidx.glance.layout.height
import androidx.glance.layout.padding
import androidx.glance.layout.width
import androidx.glance.text.Text
import es.antonborri.home_widget.HomeWidgetGlanceState
import es.antonborri.home_widget.HomeWidgetGlanceStateDefinition
import es.antonborri.home_widget.HomeWidgetGlanceWidgetReceiver

// ── Quick add (4×1) ──────────────────────────────────────────────────────────

/** Slim bar: one tap opens "Add task" with the keyboard up. Needs no data. */
class QuickAddWidget : GlanceAppWidget() {
    override val stateDefinition = HomeWidgetGlanceStateDefinition()

    override suspend fun provideGlance(context: Context, id: GlanceId) {
        provideContent {
            WidgetFrame(radius = 28.dp) {
                Row(
                    modifier = GlanceModifier.fillMaxSize()
                        .padding(start = 18.dp, end = 8.dp)
                        .clickable(openApp(context, WidgetLinks.ADD)),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Text("M", style = wText(WColors.accent, 16.sp))
                    Spacer(GlanceModifier.width(12.dp))
                    Text(
                        "Add a task for today",
                        modifier = GlanceModifier.defaultWeight(),
                        style = wText(WColors.textSecondary, 14.sp),
                        maxLines = 1,
                    )
                    PlusButton(context)
                }
            }
        }
    }
}

class QuickAddWidgetReceiver : HomeWidgetGlanceWidgetReceiver<QuickAddWidget>() {
    override val glanceAppWidget = QuickAddWidget()
}

// ── Next up (2×2) ────────────────────────────────────────────────────────────

/** The next pending task today (earliest reminder first) and how many more. */
class NextUpWidget : GlanceAppWidget() {
    override val stateDefinition = HomeWidgetGlanceStateDefinition()

    override suspend fun provideGlance(context: Context, id: GlanceId) {
        provideContent { Content(context) }
    }

    @Composable
    private fun Content(context: Context) {
        val state = readWidgetState(currentState<HomeWidgetGlanceState>().preferences)
        WidgetFrame {
            if (state !is WidgetState.Ready) {
                StateMessage(context, state, compact = true)
                return@WidgetFrame
            }
            val pending = state.data.pending
            val next = pending.firstOrNull()
            Column(
                modifier = GlanceModifier.fillMaxSize().padding(14.dp).clickable(
                    openApp(context, if (next != null) WidgetLinks.task(next.id) else WidgetLinks.ADD),
                ),
            ) {
                Text("Next up", style = wText(WColors.textMuted, 11.sp))
                Spacer(GlanceModifier.height(6.dp))
                Text(
                    next?.title ?: "All clear",
                    modifier = GlanceModifier.defaultWeight(),
                    style = wText(if (next != null) WColors.textPrimary else WColors.textSecondary, 17.sp),
                    maxLines = 3,
                )
                Row(modifier = GlanceModifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    Text(
                        when {
                            next == null -> "Tap to add a task"
                            next.time != null -> next.time
                            else -> "Today"
                        },
                        modifier = GlanceModifier.defaultWeight(),
                        style = wText(if (next?.time != null) WColors.accent else WColors.textMuted, 12.sp),
                        maxLines = 1,
                    )
                    if (pending.size > 1) {
                        Text("+${pending.size - 1} more", style = wText(WColors.textMuted, 11.sp))
                    }
                }
            }
        }
    }
}

class NextUpWidgetReceiver : HomeWidgetGlanceWidgetReceiver<NextUpWidget>() {
    override val glanceAppWidget = NextUpWidget()
}

// ── Upcoming (4×2) ───────────────────────────────────────────────────────────

/** Today plus the next scheduled days, one line per day. */
class UpcomingWidget : GlanceAppWidget() {
    override val stateDefinition = HomeWidgetGlanceStateDefinition()

    override suspend fun provideGlance(context: Context, id: GlanceId) {
        provideContent { Content(context) }
    }

    @Composable
    private fun Content(context: Context) {
        val state = readWidgetState(currentState<HomeWidgetGlanceState>().preferences)
        WidgetFrame {
            if (state !is WidgetState.Ready) {
                StateMessage(context, state)
                return@WidgetFrame
            }
            val items = state.data.upcoming
            Column(modifier = GlanceModifier.fillMaxSize().padding(horizontal = 16.dp, vertical = 12.dp)) {
                Row(
                    modifier = GlanceModifier.fillMaxWidth().clickable(openApp(context, WidgetLinks.OPEN)),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Text("Coming up", modifier = GlanceModifier.defaultWeight(), style = wText(WColors.textPrimary, 16.sp))
                    PlusButton(context)
                }
                Spacer(GlanceModifier.height(6.dp))
                if (items.isEmpty()) {
                    Hairline()
                    Text(
                        "Nothing scheduled. Tap + to plan a task.",
                        style = wText(WColors.textMuted, 12.sp),
                        modifier = GlanceModifier.padding(vertical = 8.dp),
                    )
                } else {
                    LazyColumn(modifier = GlanceModifier.fillMaxSize()) {
                        items(items, itemId = { (it.day + it.id).hashCode().toLong() }) { item ->
                            Column(GlanceModifier.fillMaxWidth()) {
                                Hairline()
                                Row(
                                    modifier = GlanceModifier.fillMaxWidth().padding(vertical = 7.dp)
                                        .clickable(openApp(context, WidgetLinks.task(item.id))),
                                    verticalAlignment = Alignment.CenterVertically,
                                ) {
                                    Text(
                                        item.day,
                                        modifier = GlanceModifier.width(70.dp),
                                        style = wText(
                                            if (item.day == "Today") WColors.accent else WColors.textMuted,
                                            11.sp,
                                        ),
                                        maxLines = 1,
                                    )
                                    Text(
                                        item.title,
                                        modifier = GlanceModifier.defaultWeight(),
                                        style = wText(WColors.textPrimary, 13.sp),
                                        maxLines = 1,
                                    )
                                    if (item.more > 0) {
                                        Spacer(GlanceModifier.width(8.dp))
                                        Text("+${item.more}", style = wText(WColors.textMuted, 11.sp))
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

class UpcomingWidgetReceiver : HomeWidgetGlanceWidgetReceiver<UpcomingWidget>() {
    override val glanceAppWidget = UpcomingWidget()
}

// ── Carried over (2×2) ───────────────────────────────────────────────────────

/** Tasks waiting from earlier days; the closest to expiring is named. */
class CarriedWidget : GlanceAppWidget() {
    override val stateDefinition = HomeWidgetGlanceStateDefinition()

    override suspend fun provideGlance(context: Context, id: GlanceId) {
        provideContent { Content(context) }
    }

    @Composable
    private fun Content(context: Context) {
        val state = readWidgetState(currentState<HomeWidgetGlanceState>().preferences)
        WidgetFrame {
            if (state !is WidgetState.Ready) {
                StateMessage(context, state, compact = true)
                return@WidgetFrame
            }
            val carried = state.data.carried
            val first = carried.firstOrNull()
            Column(
                modifier = GlanceModifier.fillMaxSize().padding(14.dp).clickable(
                    openApp(context, if (carried.isEmpty()) WidgetLinks.OPEN else WidgetLinks.RECOVERY),
                ),
            ) {
                Text("Carried over", style = wText(WColors.textMuted, 11.sp))
                Spacer(GlanceModifier.height(4.dp))
                Row(verticalAlignment = Alignment.Bottom) {
                    Text("${carried.size}", style = wText(WColors.textPrimary, 30.sp))
                    Spacer(GlanceModifier.width(6.dp))
                    Text(
                        when (carried.size) {
                            0 -> "all caught up"
                            1 -> "task waiting"
                            else -> "tasks waiting"
                        },
                        style = wText(WColors.textSecondary, 11.sp),
                        modifier = GlanceModifier.padding(bottom = 5.dp),
                    )
                }
                Column(modifier = GlanceModifier.defaultWeight().padding(top = 6.dp)) {
                    if (first != null) {
                        Text(first.title, style = wText(WColors.textPrimary, 12.sp), maxLines = 1)
                        Text(
                            "day ${first.days.coerceAtMost(3)} of 3",
                            style = wText(if (first.days >= 2) WColors.warning else WColors.textMuted, 11.sp),
                        )
                    }
                }
                if (carried.isNotEmpty()) {
                    Text("Review →", style = wText(WColors.accent, 12.sp))
                }
            }
        }
    }
}

class CarriedWidgetReceiver : HomeWidgetGlanceWidgetReceiver<CarriedWidget>() {
    override val glanceAppWidget = CarriedWidget()
}

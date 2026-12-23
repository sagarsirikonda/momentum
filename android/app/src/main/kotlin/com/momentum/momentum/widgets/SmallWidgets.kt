package com.momentum.momentum.widgets

import android.content.Context
import androidx.compose.runtime.Composable
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.glance.GlanceId
import androidx.glance.GlanceModifier
import androidx.glance.Image
import androidx.glance.ImageProvider
import androidx.glance.LocalSize
import androidx.glance.action.clickable
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.SizeMode
import androidx.glance.appwidget.cornerRadius
import androidx.glance.appwidget.provideContent
import androidx.glance.background
import androidx.glance.currentState
import androidx.glance.layout.Alignment
import androidx.glance.layout.Box
import androidx.glance.layout.Column
import androidx.glance.layout.Row
import androidx.glance.layout.Spacer
import androidx.glance.layout.fillMaxSize
import androidx.glance.layout.fillMaxWidth
import androidx.glance.layout.height
import androidx.glance.layout.padding
import androidx.glance.layout.size
import androidx.glance.layout.width
import androidx.glance.text.FontWeight
import androidx.glance.text.Text
import androidx.glance.text.TextAlign
import es.antonborri.home_widget.HomeWidgetGlanceState
import es.antonborri.home_widget.HomeWidgetGlanceStateDefinition
import es.antonborri.home_widget.HomeWidgetGlanceWidgetReceiver
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

// ── Next up ───────────────────────────────────────────────────────────────────

/**
 * "Next up": the next timed task with Done. Several tasks at the same time
 * become a short list; missed ones fold into one quiet "N missed earlier" line.
 * 2×2, 4×2 (room for every task at that time) or 4×1 (one line).
 */
class NextUpWidget : GlanceAppWidget() {
    override val stateDefinition = HomeWidgetGlanceStateDefinition()
    override val sizeMode = SizeMode.Exact

    override suspend fun provideGlance(context: Context, id: GlanceId) {
        scheduleNextTick(context)
        provideContent { Content(context) }
    }

    @Composable
    private fun Content(context: Context) {
        val prefs = currentState<HomeWidgetGlanceState>().preferences
        val state = readWidgetState(prefs)
        val size = LocalSize.current
        val oneLine = size.height < 100.dp
        val wide = size.width >= 250.dp

        WidgetFrame {
            if (state !is WidgetState.Ready) {
                StateMessage(context, state, compact = !wide)
                return@WidgetFrame
            }
            val next = nextUp(state.data, System.currentTimeMillis())
            when {
                oneLine -> OneLine(context, next)
                wide -> Wide(context, next)
                else -> Square(context, next)
            }
        }
    }
}

private fun hm(at: Long): String =
    SimpleDateFormat("h:mm a", Locale.getDefault()).format(Date(at)).lowercase(Locale.getDefault())

private fun header(n: NextUp): String {
    val at = n.at ?: return "Next up"
    val time = hm(at)
    val count = n.group.size
    return when {
        n.late -> "Was due $time" + if (count > 1) " · $count tasks" else ""
        n.isNow -> "Now · $time" + if (count > 1) " · $count tasks" else ""
        count > 1 -> "At $time · $count tasks"
        else -> "Next up · $time"
    }
}

private fun missedLabel(n: NextUp) = "${n.missed} missed earlier"

private fun headerColor(n: NextUp) = if (n.late) WColors.warning else WColors.textMuted

@Composable
private fun Square(context: Context, n: NextUp) {
    Column(
        modifier = GlanceModifier.fillMaxSize().padding(horizontal = 14.dp, vertical = 12.dp),
    ) {
        Text(
            header(n), style = wText(headerColor(n), 12.sp), maxLines = 1,
            modifier = GlanceModifier.clickable(openApp(context, WidgetLinks.OPEN)),
        )
        when (n.group.size) {
            0 -> {
                Spacer(GlanceModifier.height(10.dp))
                Text("Nothing else timed today", style = wText(WColors.textSecondary, 14.sp), maxLines = 2)
                Spacer(GlanceModifier.defaultWeight())
                if (n.missed > 0) MissedLine(context, n)
            }
            1 -> {
                val t = n.group.first()
                Spacer(GlanceModifier.height(8.dp))
                Text(
                    t.title, style = wText(WColors.textPrimary, 16.sp, FontWeight.Bold), maxLines = 2,
                    modifier = GlanceModifier.clickable(openApp(context, WidgetLinks.task(t.id))),
                )
                Spacer(GlanceModifier.height(2.dp))
                Text(t.effort, style = wText(WColors.textSecondary, 12.sp), maxLines = 1)
                Spacer(GlanceModifier.defaultWeight())
                if (n.missed > 0) {
                    MissedLine(context, n)
                    Spacer(GlanceModifier.height(6.dp))
                }
                DoneButton(t.id, GlanceModifier.fillMaxWidth())
            }
            else -> {
                Spacer(GlanceModifier.height(4.dp))
                n.group.take(3).forEach { t -> ListRow(context, t, withButton = false) }
                Spacer(GlanceModifier.defaultWeight())
                if (n.group.size > 3) {
                    Text(
                        "+${n.group.size - 3} more", style = wText(WColors.accentText, 12.sp),
                        modifier = GlanceModifier.clickable(openApp(context, WidgetLinks.OPEN)),
                    )
                }
                if (n.missed > 0) MissedLine(context, n)
            }
        }
    }
}

@Composable
private fun Wide(context: Context, n: NextUp) {
    Column(
        modifier = GlanceModifier.fillMaxSize().padding(horizontal = 16.dp, vertical = 12.dp),
    ) {
        Text(
            header(n), style = wText(headerColor(n), 12.sp), maxLines = 1,
            modifier = GlanceModifier.clickable(openApp(context, WidgetLinks.OPEN)),
        )
        Spacer(GlanceModifier.height(6.dp))
        if (n.group.isEmpty()) {
            Text("Nothing else timed today", style = wText(WColors.textSecondary, 14.sp))
        } else {
            n.group.take(4).forEach { t -> ListRow(context, t, withButton = true, single = n.group.size == 1) }
            if (n.group.size > 4) {
                Text(
                    "+${n.group.size - 4} more", style = wText(WColors.accentText, 12.sp),
                    modifier = GlanceModifier.clickable(openApp(context, WidgetLinks.OPEN)),
                )
            }
        }
        Spacer(GlanceModifier.defaultWeight())
        if (n.missed > 0) MissedLine(context, n)
    }
}

@Composable
private fun OneLine(context: Context, n: NextUp) {
    Row(
        modifier = GlanceModifier.fillMaxSize().padding(start = 16.dp, end = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        val first = n.group.firstOrNull()
        Column(
            modifier = GlanceModifier.defaultWeight()
                .clickable(openApp(context, if (first != null) WidgetLinks.task(first.id) else WidgetLinks.OPEN)),
        ) {
            Text(
                first?.title ?: "Nothing else timed today",
                style = wText(WColors.textPrimary, 14.sp, FontWeight.Bold), maxLines = 1,
            )
            val sub = buildString {
                if (first == null) append("You're clear for now") else {
                    append(header(n).substringBefore(" · ${n.group.size} tasks"))
                    if (n.group.size > 1) {
                        append(" · +${n.group.size - 1}")
                        append(if (n.group.size == 2) " other" else " others")
                    }
                }
                if (n.missed > 0) append(" · ${n.missed} missed")
            }
            Text(sub, style = wText(headerColor(n), 12.sp), maxLines = 1)
        }
        Spacer(GlanceModifier.width(8.dp))
        when {
            n.group.size == 1 -> DoneButton(n.group.first().id)
            n.group.size > 1 -> Box(
                modifier = GlanceModifier.cornerRadius(12.dp).background(WColors.button)
                    .padding(horizontal = 14.dp, vertical = 9.dp)
                    .clickable(openApp(context, WidgetLinks.OPEN)),
            ) {
                Text("Open", style = wText(WColors.accentText, 13.sp, FontWeight.Medium))
            }
        }
    }
}

@Composable
private fun ListRow(context: Context, t: WTask, withButton: Boolean, single: Boolean = false) {
    Row(
        modifier = GlanceModifier.fillMaxWidth().padding(vertical = 3.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        if (!withButton) {
            Box(modifier = GlanceModifier.padding(end = 8.dp).clickable(completeTask(t.id))) {
                CheckCircle(false)
            }
        }
        Text(
            t.title,
            style = wText(WColors.textPrimary, if (withButton) 14.sp else 13.sp,
                if (single) FontWeight.Bold else FontWeight.Normal),
            maxLines = 1,
            modifier = GlanceModifier.defaultWeight().clickable(openApp(context, WidgetLinks.task(t.id))),
        )
        if (withButton) {
            if (single) {
                Text(t.effort, style = wText(WColors.textMuted, 12.sp), maxLines = 1)
            }
            Spacer(GlanceModifier.width(8.dp))
            DoneButton(t.id, compact = true)
        }
    }
}

@Composable
private fun MissedLine(context: Context, n: NextUp) {
    Text(
        missedLabel(n), style = wText(WColors.warning, 12.sp), maxLines = 1,
        modifier = GlanceModifier.clickable(openApp(context, WidgetLinks.OPEN)),
    )
}

class NextUpWidgetReceiver : HomeWidgetGlanceWidgetReceiver<NextUpWidget>() {
    override val glanceAppWidget = NextUpWidget()
}

// ── Score ─────────────────────────────────────────────────────────────────────

/** Today's score ring and the streak. */
class ScoreWidget : GlanceAppWidget() {
    override val stateDefinition = HomeWidgetGlanceStateDefinition()
    override val sizeMode = SizeMode.Exact

    override suspend fun provideGlance(context: Context, id: GlanceId) {
        provideContent { Content(context) }
    }

    @Composable
    private fun Content(context: Context) {
        val prefs = currentState<HomeWidgetGlanceState>().preferences
        val state = readWidgetState(prefs)

        WidgetFrame {
            if (state !is WidgetState.Ready) {
                StateMessage(context, state, compact = true)
                return@WidgetFrame
            }
            val data = state.data
            val ring = if (LocalSize.current.height < 130.dp) 64 else 84
            Column(
                modifier = GlanceModifier.fillMaxSize().clickable(openApp(context, WidgetLinks.OPEN)),
                verticalAlignment = Alignment.CenterVertically,
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                Box(modifier = GlanceModifier.size(ring.dp), contentAlignment = Alignment.Center) {
                    Image(
                        provider = ImageProvider(ringBitmap(ring, if (ring > 70) 7f else 6f, data.todayScore)),
                        contentDescription = "Today's score ${data.todayScore}",
                        modifier = GlanceModifier.size(ring.dp),
                    )
                    Column(horizontalAlignment = Alignment.CenterHorizontally) {
                        Text(
                            "${data.todayScore}",
                            style = wText(WColors.textPrimary, if (ring > 70) 24.sp else 20.sp, FontWeight.Bold,
                                align = TextAlign.Center),
                        )
                        Text("score", style = wText(WColors.textMuted, 10.sp, align = TextAlign.Center))
                    }
                }
                Spacer(GlanceModifier.height(8.dp))
                val streak = data.streak
                Text(
                    when {
                        data.score.paused -> "Streak paused"
                        streak == 1 -> "1-day streak"
                        streak > 1 -> "$streak-day streak"
                        else -> "No streak yet"
                    },
                    style = wText(if (data.score.paused) WColors.warning else WColors.textSecondary, 12.sp,
                        align = TextAlign.Center),
                    maxLines = 1,
                )
            }
        }
    }
}

class ScoreWidgetReceiver : HomeWidgetGlanceWidgetReceiver<ScoreWidget>() {
    override val glanceAppWidget = ScoreWidget()
}

// ── Quick add ─────────────────────────────────────────────────────────────────

/**
 * One tap opens New task (Add to today is on by default). Home screen cells
 * are often taller than wide, so the button is a centred square, not a fill.
 */
class QuickAddWidget : GlanceAppWidget() {
    override val stateDefinition = HomeWidgetGlanceStateDefinition()
    override val sizeMode = SizeMode.Exact

    override suspend fun provideGlance(context: Context, id: GlanceId) {
        provideContent {
            val side = minOf(LocalSize.current.width, LocalSize.current.height)
            Box(modifier = GlanceModifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                Box(
                    modifier = GlanceModifier.size(side).cornerRadius(22.dp).background(WColors.accent)
                        .clickable(openApp(context, WidgetLinks.ADD)),
                    contentAlignment = Alignment.Center,
                ) {
                    Text(
                        "+",
                        style = wText(WColors.onAccent, 30.sp, FontWeight.Bold, align = TextAlign.Center),
                    )
                }
            }
        }
    }
}

class QuickAddWidgetReceiver : HomeWidgetGlanceWidgetReceiver<QuickAddWidget>() {
    override val glanceAppWidget = QuickAddWidget()
}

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
import androidx.glance.appwidget.lazy.LazyColumn
import androidx.glance.appwidget.lazy.items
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

/**
 * "Today": today's tasks with tick circles, the score ring, tasks waiting
 * from earlier and "+ Add task". Made taller, it also lists today's routines.
 */
class TodayWidget : GlanceAppWidget() {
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
        val tall = LocalSize.current.height >= 220.dp
        val now = System.currentTimeMillis()

        WidgetFrame {
            if (state !is WidgetState.Ready) {
                StateMessage(context, state)
                return@WidgetFrame
            }
            val data = state.data
            val left = data.pending.size
            val showRoutines = tall && data.routines.isNotEmpty()

            Column(modifier = GlanceModifier.fillMaxSize().padding(horizontal = 16.dp, vertical = 12.dp)) {
                // Header
                Row(
                    modifier = GlanceModifier.fillMaxWidth().clickable(openApp(context, WidgetLinks.OPEN)),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Column(modifier = GlanceModifier.defaultWeight()) {
                        Text("Today", style = wText(WColors.textPrimary, 15.sp, FontWeight.Bold))
                        val tasksPart = when {
                            data.tasks.isEmpty() -> null
                            left == 0 -> "All done for today"
                            left == 1 -> "1 task left"
                            else -> "$left tasks left"
                        }
                        val routinesPart = if (showRoutines) {
                            "${data.routines.count { it.logged }} of ${data.routines.size} routines logged"
                        } else null
                        val sub = listOfNotNull(tasksPart, routinesPart).joinToString(" · ")
                        if (sub.isNotEmpty()) {
                            Text(sub, style = wText(WColors.textMuted, 12.sp), maxLines = 1)
                        }
                    }
                    if (data.tasks.isNotEmpty()) {
                        Spacer(GlanceModifier.width(8.dp))
                        Box(modifier = GlanceModifier.size(40.dp), contentAlignment = Alignment.Center) {
                            Image(
                                provider = ImageProvider(ringBitmap(40, 4f, data.todayScore)),
                                contentDescription = "Today's score ${data.todayScore}",
                                modifier = GlanceModifier.size(40.dp),
                            )
                            Text(
                                "${data.todayScore}",
                                style = wText(WColors.textPrimary, 12.sp, FontWeight.Bold, align = TextAlign.Center),
                            )
                        }
                    }
                }

                if (data.tasks.isEmpty() && !showRoutines) {
                    Spacer(GlanceModifier.height(6.dp))
                    Text("Nothing planned yet.", style = wText(WColors.textSecondary, 13.sp))
                    Spacer(GlanceModifier.height(6.dp))
                    Text(
                        "+ Add a task",
                        style = wText(WColors.accentText, 12.sp, FontWeight.Medium),
                        modifier = GlanceModifier.clickable(openApp(context, WidgetLinks.ADD)),
                    )
                    return@Column
                }

                Spacer(GlanceModifier.height(4.dp))
                val rows = buildList<Item> {
                    data.tasks.forEach { add(Item.Task(it)) }
                    if (showRoutines) {
                        add(Item.Section("Routines"))
                        data.routines.forEach { add(Item.Routine(it)) }
                    }
                }
                LazyColumn(modifier = GlanceModifier.defaultWeight().fillMaxWidth()) {
                    items(rows, itemId = { it.key }) { row ->
                        when (row) {
                            is Item.Section -> SectionLabel(row.label)
                            is Item.Task -> TaskRow(context, row.task, isMissed(row.task, now))
                            is Item.Routine -> RoutineRow(context, row.routine)
                        }
                    }
                }

                // Footer
                Row(
                    modifier = GlanceModifier.fillMaxWidth().padding(top = 4.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    if (data.carried > 0) {
                        Text(
                            "${data.carried} waiting from earlier",
                            style = wText(WColors.warning, 12.sp),
                            maxLines = 1,
                            modifier = GlanceModifier.clickable(openApp(context, WidgetLinks.OPEN)),
                        )
                    }
                    Spacer(GlanceModifier.defaultWeight())
                    Text(
                        "+ Add task",
                        style = wText(WColors.accentText, 12.sp, FontWeight.Medium),
                        modifier = GlanceModifier.clickable(openApp(context, WidgetLinks.ADD)),
                    )
                }
            }
        }
    }

    private sealed class Item(val key: Long) {
        class Section(val label: String) : Item(("s" + label).hashCode().toLong())
        class Task(val task: WTask) : Item(("t" + task.id).hashCode().toLong())
        class Routine(val routine: WRoutine) : Item(("r" + routine.id).hashCode().toLong())
    }
}

@Composable
private fun SectionLabel(label: String) {
    Column(GlanceModifier.fillMaxWidth().padding(top = 8.dp, bottom = 2.dp)) {
        Spacer(GlanceModifier.fillMaxWidth().height(1.dp).background(WColors.border))
        Spacer(GlanceModifier.height(8.dp))
        Text(label, style = wText(WColors.textMuted, 12.sp))
    }
}

@Composable
private fun TaskRow(context: Context, task: WTask, missed: Boolean) {
    Row(
        modifier = GlanceModifier.fillMaxWidth(),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        // The circle is the tick target; padding makes it easy to hit.
        Box(
            modifier = GlanceModifier.padding(top = 6.dp, bottom = 6.dp, end = 10.dp)
                .clickable(if (task.done) openApp(context, WidgetLinks.OPEN) else completeTask(task.id)),
        ) {
            CheckCircle(task.done)
        }
        Row(
            modifier = GlanceModifier.defaultWeight().padding(vertical = 6.dp)
                .clickable(openApp(context, WidgetLinks.task(task.id))),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(
                task.title,
                modifier = GlanceModifier.defaultWeight(),
                style = wText(
                    if (task.done) WColors.textMuted else WColors.textPrimary,
                    14.sp,
                    strike = task.done,
                ),
                maxLines = 1,
            )
            if (task.time != null) {
                Spacer(GlanceModifier.width(8.dp))
                Text(
                    task.time,
                    style = wText(if (missed) WColors.warning else WColors.textMuted, 12.sp),
                    maxLines = 1,
                )
            }
        }
    }
}

@Composable
private fun RoutineRow(context: Context, routine: WRoutine) {
    Row(
        modifier = GlanceModifier.fillMaxWidth().padding(vertical = 5.dp)
            .clickable(openApp(context, WidgetLinks.routine(routine.id))),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        ColorDot(routine.color)
        Spacer(GlanceModifier.width(10.dp))
        Text(
            routine.name,
            modifier = GlanceModifier.defaultWeight(),
            style = wText(if (routine.logged) WColors.textPrimary else WColors.textSecondary, 13.sp),
            maxLines = 1,
        )
        if (routine.label.isNotEmpty()) {
            Spacer(GlanceModifier.width(8.dp))
            Text(
                routine.label,
                style = wText(if (routine.logged) WColors.textPrimary else WColors.textMuted, 12.sp),
                maxLines = 1,
            )
        }
    }
}

class TodayWidgetReceiver : HomeWidgetGlanceWidgetReceiver<TodayWidget>() {
    override val glanceAppWidget = TodayWidget()
}

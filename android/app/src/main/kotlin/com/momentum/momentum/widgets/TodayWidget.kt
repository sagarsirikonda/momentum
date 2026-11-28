package com.momentum.momentum.widgets

import android.content.Context
import androidx.compose.runtime.Composable
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.glance.GlanceId
import androidx.glance.GlanceModifier
import androidx.glance.LocalSize
import androidx.glance.action.clickable
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.SizeMode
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

/**
 * "Today" — today's tasks (pending first, done faded at the end).
 * Resized taller (about 3+ rows) it also lists today's routines.
 */
class TodayWidget : GlanceAppWidget() {
    override val stateDefinition = HomeWidgetGlanceStateDefinition()
    override val sizeMode = SizeMode.Exact

    override suspend fun provideGlance(context: Context, id: GlanceId) {
        provideContent { Content(context) }
    }

    @Composable
    private fun Content(context: Context) {
        val prefs = currentState<HomeWidgetGlanceState>().preferences
        val state = readWidgetState(prefs)
        val showRoutines = LocalSize.current.height >= 190.dp

        WidgetFrame {
            if (state !is WidgetState.Ready) {
                StateMessage(context, state)
                return@WidgetFrame
            }
            val data = state.data
            val left = data.pending.size

            Column(modifier = GlanceModifier.fillMaxSize().padding(horizontal = 16.dp, vertical = 12.dp)) {
                // Header
                Row(
                    modifier = GlanceModifier.fillMaxWidth()
                        .clickable(openApp(context, WidgetLinks.OPEN)),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Column(modifier = GlanceModifier.defaultWeight()) {
                        Text("Today", style = wText(WColors.textPrimary, 16.sp))
                        Text(
                            when {
                                data.today.isEmpty() -> data.dayLabel
                                left == 0 -> "${data.dayLabel} · all done"
                                else -> "${data.dayLabel} · $left left"
                            },
                            style = wText(WColors.textMuted, 11.sp),
                            maxLines = 1,
                        )
                    }
                    PlusButton(context)
                }
                Spacer(GlanceModifier.height(6.dp))

                val rows = buildList<Item> {
                    if (showRoutines && data.routines.isNotEmpty()) add(Item.Section("Tasks"))
                    if (data.today.isEmpty()) add(Item.Empty("Nothing planned yet. Tap + to add a task."))
                    data.today.forEach { add(Item.Task(it)) }
                    if (showRoutines && data.routines.isNotEmpty()) {
                        add(Item.Section("Routines"))
                        data.routines.forEach { add(Item.Routine(it)) }
                    }
                }

                LazyColumn(modifier = GlanceModifier.fillMaxSize()) {
                    items(rows, itemId = { it.key }) { row ->
                        when (row) {
                            is Item.Section -> SectionLabel(row.label)
                            is Item.Empty -> EmptyLine(row.text)
                            is Item.Task -> TaskRow(context, row.task)
                            is Item.Routine -> RoutineRow(context, row.routine)
                        }
                    }
                }
            }
        }
    }

    private sealed class Item(val key: Long) {
        class Section(val label: String) : Item(("s" + label).hashCode().toLong())
        class Empty(val text: String) : Item(-1L)
        class Task(val task: WTask) : Item(("t" + task.id).hashCode().toLong())
        class Routine(val routine: WRoutine) : Item(("r" + routine.id).hashCode().toLong())
    }
}

@Composable
private fun SectionLabel(label: String) {
    Column(GlanceModifier.fillMaxWidth().padding(top = 8.dp, bottom = 2.dp)) {
        Text(label, style = wText(WColors.textMuted, 11.sp))
    }
}

@Composable
private fun EmptyLine(text: String) {
    Column(GlanceModifier.fillMaxWidth()) {
        Hairline()
        Text(text, style = wText(WColors.textMuted, 12.sp), modifier = GlanceModifier.padding(vertical = 8.dp))
    }
}

@Composable
fun TaskRow(context: Context, task: WTask) {
    Column(GlanceModifier.fillMaxWidth()) {
        Hairline()
        Row(
            modifier = GlanceModifier.fillMaxWidth().padding(vertical = 7.dp)
                .clickable(openApp(context, WidgetLinks.task(task.id))),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            CheckBox(task.done)
            Spacer(GlanceModifier.width(10.dp))
            Text(
                task.title,
                modifier = GlanceModifier.defaultWeight(),
                style = wText(
                    if (task.done) WColors.textMuted else WColors.textPrimary,
                    13.sp,
                    strike = task.done,
                ),
                maxLines = 1,
            )
            if (task.time != null && !task.done) {
                Spacer(GlanceModifier.width(8.dp))
                Tag(task.time)
            }
        }
    }
}

@Composable
private fun RoutineRow(context: Context, routine: WRoutine) {
    Column(GlanceModifier.fillMaxWidth()) {
        Hairline()
        Row(
            modifier = GlanceModifier.fillMaxWidth().padding(vertical = 7.dp)
                .clickable(openApp(context, WidgetLinks.routine(routine.id))),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(
                routine.name,
                modifier = GlanceModifier.defaultWeight(),
                style = wText(WColors.textPrimary, 13.sp),
                maxLines = 1,
            )
            if (routine.time != null) {
                Text(routine.time, style = wText(WColors.textSecondary, 11.sp), maxLines = 1)
                Spacer(GlanceModifier.width(8.dp))
            }
            if (routine.logged) {
                Tag("Logged")
            } else {
                Tag("Log", textColor = WColors.accent, borderColor = WColors.accentDim)
            }
        }
    }
}

class TodayWidgetReceiver : HomeWidgetGlanceWidgetReceiver<TodayWidget>() {
    override val glanceAppWidget = TodayWidget()
}

package com.momentum.momentum.widgets

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.net.Uri
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.glance.GlanceId
import androidx.glance.GlanceModifier
import androidx.glance.Image
import androidx.glance.ImageProvider
import androidx.glance.action.Action
import androidx.glance.action.ActionParameters
import androidx.glance.action.actionParametersOf
import androidx.glance.action.clickable
import androidx.glance.appwidget.action.ActionCallback
import androidx.glance.appwidget.action.actionRunCallback
import androidx.glance.appwidget.cornerRadius
import androidx.glance.background
import androidx.glance.layout.Alignment
import androidx.glance.layout.Box
import androidx.glance.layout.Column
import androidx.glance.layout.Spacer
import androidx.glance.layout.fillMaxSize
import androidx.glance.layout.height
import androidx.glance.layout.padding
import androidx.glance.layout.size
import androidx.glance.text.FontFamily
import androidx.glance.text.FontWeight
import androidx.glance.text.Text
import androidx.glance.text.TextAlign
import androidx.glance.text.TextDecoration
import androidx.glance.text.TextStyle
import androidx.glance.unit.ColorProvider
import com.momentum.momentum.MainActivity
import es.antonborri.home_widget.HomeWidgetBackgroundIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.actionStartActivity

/** Momentum's palette (lib/core/theme/app_colors.dart). */
object WColors {
    val surface = Color(0xFF211F2A)
    val border = Color(0x1ADCD8EE)
    val button = Color(0xFF2C2937)
    val track = Color(0xFF3B3848)
    val textPrimary = Color(0xFFF0EEF5)
    val textSecondary = Color(0xFFAAA6B8)
    val textMuted = Color(0xFF8E8A9E)
    val accent = Color(0xFF568BFF)
    val accentText = Color(0xFF8DB1FF)
    val checkbox = Color(0xFF6E6A7E)
    val warning = Color(0xFFE9BE79)
    val onAccent = Color(0xFF10182A)
}

fun wText(
    color: Color,
    size: TextUnit = 13.sp,
    weight: FontWeight = FontWeight.Normal,
    strike: Boolean = false,
    align: TextAlign = TextAlign.Start,
) = TextStyle(
    color = ColorProvider(color),
    fontSize = size,
    fontWeight = weight,
    fontFamily = FontFamily.SansSerif,
    textAlign = align,
    textDecoration = if (strike) TextDecoration.LineThrough else TextDecoration.None,
)

fun openApp(context: Context, link: String): Action =
    actionStartActivity<MainActivity>(context, Uri.parse(link))

private val TaskIdKey = ActionParameters.Key<String>("taskId")
private val DoneKey = ActionParameters.Key<Boolean>("done")

/** Tick / Done on a widget. */
fun completeTask(id: String): Action =
    actionRunCallback<SetTaskDoneAction>(actionParametersOf(TaskIdKey to id, DoneKey to true))

/** Tapping the tick of a done task on a widget: back to not done. */
fun uncompleteTask(id: String): Action =
    actionRunCallback<SetTaskDoneAction>(actionParametersOf(TaskIdKey to id, DoneKey to false))

/**
 * Shows the change on every widget at once, then hands it to the app in the
 * background (Done also clears the task's reminders, like Done on a reminder).
 * The app applies it through its normal task logic.
 */
class SetTaskDoneAction : ActionCallback {
    override suspend fun onAction(context: Context, glanceId: GlanceId, parameters: ActionParameters) {
        val id = parameters[TaskIdKey] ?: return
        val done = parameters[DoneKey] ?: true
        val prefs = HomeWidgetPlugin.getData(context)
        if (!setDoneLocally(prefs, id, done)) return
        refreshAllWidgets(context)
        val link = if (done) WidgetLinks.done(id) else WidgetLinks.undo(id)
        HomeWidgetBackgroundIntent.getBroadcast(context, Uri.parse(link)).send()
    }
}

/**
 * Rounded card with a 1dp hairline border. Glance has no border modifier,
 * so the border is an outer box in the border colour around the content.
 */
@Composable
fun WidgetFrame(
    modifier: GlanceModifier = GlanceModifier,
    radius: Dp = 24.dp,
    content: @Composable () -> Unit,
) {
    Box(
        modifier = modifier.fillMaxSize().cornerRadius(radius)
            .background(WColors.border).padding(1.dp),
    ) {
        Box(
            modifier = GlanceModifier.fillMaxSize().cornerRadius(radius - 1.dp)
                .background(WColors.surface),
        ) { content() }
    }
}

// ── Drawn pieces (Glance can't draw arcs or rings itself) ─────────────────────

private const val PX_PER_DP = 3f

private fun bitmap(sizeDp: Int, draw: Canvas.(Float) -> Unit): Bitmap {
    val px = (sizeDp * PX_PER_DP).toInt()
    val bmp = Bitmap.createBitmap(px, px, Bitmap.Config.ARGB_8888)
    Canvas(bmp).draw(px.toFloat())
    return bmp
}

/** Score ring: grey track with the accent arc for [score] out of 100. */
fun ringBitmap(sizeDp: Int, strokeDp: Float, score: Int): Bitmap = bitmap(sizeDp) { px ->
    val stroke = strokeDp * PX_PER_DP
    val r = RectF(stroke / 2, stroke / 2, px - stroke / 2, px - stroke / 2)
    val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE
        strokeWidth = stroke
        strokeCap = Paint.Cap.ROUND
    }
    paint.color = WColors.track.toArgb()
    drawArc(r, 0f, 360f, false, paint)
    val sweep = 360f * score.coerceIn(0, 100) / 100f
    if (sweep > 0f) {
        paint.color = WColors.accent.toArgb()
        drawArc(r, -90f, sweep, false, paint)
    }
}

private val emptyCircle by lazy {
    bitmap(18) { px ->
        val stroke = 2f * PX_PER_DP
        drawCircle(px / 2, px / 2, px / 2 - stroke / 2, Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = stroke
            color = WColors.checkbox.toArgb()
        })
    }
}

private val doneCircle by lazy {
    bitmap(18) { px ->
        drawCircle(px / 2, px / 2, px / 2, Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = WColors.accent.toArgb()
        })
        val p = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 2f * PX_PER_DP
            strokeCap = Paint.Cap.ROUND
            strokeJoin = Paint.Join.ROUND
            color = WColors.onAccent.toArgb()
        }
        val path = android.graphics.Path().apply {
            moveTo(px * 0.28f, px * 0.52f)
            lineTo(px * 0.44f, px * 0.67f)
            lineTo(px * 0.73f, px * 0.36f)
        }
        drawPath(path, p)
    }
}

private val dotCache = HashMap<Int, Bitmap>()

private fun dotBitmap(color: Int): Bitmap = dotCache.getOrPut(color) {
    bitmap(10) { px ->
        drawCircle(px / 2, px / 2, px / 2, Paint(Paint.ANTI_ALIAS_FLAG).apply { this.color = color })
    }
}

@Composable
fun CheckCircle(done: Boolean) {
    Image(
        provider = ImageProvider(if (done) doneCircle else emptyCircle),
        contentDescription = null,
        modifier = GlanceModifier.size(18.dp),
    )
}

@Composable
fun ColorDot(color: Int, sizeDp: Dp = 8.dp) {
    Image(
        provider = ImageProvider(dotBitmap(color)),
        contentDescription = null,
        modifier = GlanceModifier.size(sizeDp),
    )
}

/** Accent "Done" button. */
@Composable
fun DoneButton(id: String, modifier: GlanceModifier = GlanceModifier, compact: Boolean = false) {
    Box(
        modifier = modifier.cornerRadius(if (compact) 10.dp else 12.dp).background(WColors.accent)
            .padding(horizontal = if (compact) 10.dp else 14.dp, vertical = if (compact) 6.dp else 9.dp)
            .clickable(completeTask(id)),
        contentAlignment = Alignment.Center,
    ) {
        Text(
            "Done",
            style = wText(WColors.onAccent, if (compact) 12.sp else 13.sp, FontWeight.Bold, align = TextAlign.Center),
        )
    }
}

/**
 * Shown instead of data when the widget can't show a trustworthy list:
 * never opened, signed out, or past the daily reset.
 */
@Composable
fun StateMessage(context: Context, state: WidgetState, compact: Boolean = false) {
    val (title, sub) = when (state) {
        WidgetState.SignedOut -> "Momentum" to "Open Momentum to sign in"
        WidgetState.Stale -> "A new day is ready" to "Open Momentum to start today."
        else -> "Momentum" to "Open Momentum to load your day."
    }
    Column(
        modifier = GlanceModifier.fillMaxSize()
            .padding(horizontal = 16.dp, vertical = 12.dp)
            .clickable(openApp(context, WidgetLinks.OPEN)),
        verticalAlignment = Alignment.CenterVertically,
        horizontalAlignment = if (compact) Alignment.CenterHorizontally else Alignment.Start,
    ) {
        Text(
            title,
            style = wText(
                WColors.textPrimary, if (compact) 14.sp else 15.sp, FontWeight.Medium,
                align = if (compact) TextAlign.Center else TextAlign.Start,
            ),
        )
        Spacer(GlanceModifier.height(4.dp))
        Text(
            sub,
            style = wText(
                WColors.textSecondary, if (compact) 12.sp else 13.sp,
                align = if (compact) TextAlign.Center else TextAlign.Start,
            ),
        )
    }
}

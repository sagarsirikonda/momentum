package com.momentum.momentum.widgets

import android.content.Context
import android.net.Uri
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.glance.GlanceModifier
import androidx.glance.action.Action
import androidx.glance.action.clickable
import androidx.glance.appwidget.cornerRadius
import androidx.glance.background
import androidx.glance.layout.Alignment
import androidx.glance.layout.Box
import androidx.glance.layout.Column
import androidx.glance.layout.Spacer
import androidx.glance.layout.fillMaxSize
import androidx.glance.layout.fillMaxWidth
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
import es.antonborri.home_widget.actionStartActivity

/** Momentum's palette (lib/core/theme/app_colors.dart). */
object WColors {
    val background = Color(0xFF0F1115)
    val surface = Color(0xFF161A22)
    val border = Color(0xFF242B38)
    val borderSubtle = Color(0xFF1C2130)
    val textPrimary = Color(0xFFE6E8EC)
    val textSecondary = Color(0xFF8892A4)
    val textMuted = Color(0xFF4A5568)
    val accent = Color(0xFF6B8AF6)
    val accentDim = Color(0xFF3D5BCC)
    val warning = Color(0xFFD4A84B)
    val white = Color(0xFFFFFFFF)
}

/** Text in the app's serif voice. */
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
    fontFamily = FontFamily.Serif,
    textAlign = align,
    textDecoration = if (strike) TextDecoration.LineThrough else TextDecoration.None,
)

fun openApp(context: Context, link: String): Action =
    actionStartActivity<MainActivity>(context, Uri.parse(link))

/**
 * Rounded dark card with a 1dp hairline border. Glance has no border modifier,
 * so the border is an outer box in the border colour around the content.
 */
@Composable
fun WidgetFrame(
    modifier: GlanceModifier = GlanceModifier,
    radius: Dp = 22.dp,
    content: @Composable () -> Unit,
) {
    Box(
        modifier = modifier
            .fillMaxSize()
            .cornerRadius(radius)
            .background(WColors.border)
            .padding(1.dp),
    ) {
        Box(
            modifier = GlanceModifier
                .fillMaxSize()
                .cornerRadius(radius - 1.dp)
                .background(WColors.background),
        ) { content() }
    }
}

@Composable
fun PlusButton(context: Context, size: Dp = 30.dp) {
    Box(
        modifier = GlanceModifier
            .size(size)
            .cornerRadius(size / 2)
            .background(WColors.accent)
            .clickable(openApp(context, WidgetLinks.ADD)),
        contentAlignment = Alignment.Center,
    ) {
        Text("+", style = wText(WColors.white, 18.sp, align = TextAlign.Center))
    }
}

@Composable
fun CheckBox(done: Boolean) {
    if (done) {
        Box(
            modifier = GlanceModifier.size(16.dp).cornerRadius(3.dp).background(WColors.accentDim),
            contentAlignment = Alignment.Center,
        ) {
            Text("✓", style = wText(WColors.white, 10.sp, align = TextAlign.Center))
        }
    } else {
        Box(
            modifier = GlanceModifier.size(16.dp).cornerRadius(3.dp)
                .background(WColors.textMuted).padding(1.5.dp),
        ) {
            Box(GlanceModifier.fillMaxSize().cornerRadius(2.dp).background(WColors.background)) {}
        }
    }
}

/** Small outlined label, e.g. "6:30 pm", "Log", "Logged". */
@Composable
fun Tag(text: String, textColor: Color = WColors.textSecondary, borderColor: Color = WColors.border) {
    Box(modifier = GlanceModifier.cornerRadius(4.dp).background(borderColor).padding(1.dp)) {
        Box(
            modifier = GlanceModifier.cornerRadius(3.dp).background(WColors.background)
                .padding(horizontal = 5.dp, vertical = 1.dp),
        ) {
            Text(text, style = wText(textColor, 10.sp), maxLines = 1)
        }
    }
}

@Composable
fun Hairline() {
    Spacer(GlanceModifier.fillMaxWidth().height(1.dp).background(WColors.borderSubtle))
}

/**
 * Shown instead of data when the widget can't show a trustworthy list:
 * never synced, signed out, or past the daily reset.
 */
@Composable
fun StateMessage(context: Context, state: WidgetState, compact: Boolean = false) {
    val (title, sub) = when (state) {
        WidgetState.SignedOut -> "Sign in to Momentum" to "Your tasks will show here."
        WidgetState.Stale -> "Open Momentum" to "to start your day."
        else -> "Open Momentum" to "to load your tasks."
    }
    Column(
        modifier = GlanceModifier
            .fillMaxSize()
            .padding(horizontal = 16.dp, vertical = 12.dp)
            .clickable(openApp(context, WidgetLinks.OPEN)),
        verticalAlignment = Alignment.CenterVertically,
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Text(
            title,
            style = wText(WColors.textPrimary, if (compact) 14.sp else 15.sp, align = TextAlign.Center),
        )
        Spacer(GlanceModifier.height(2.dp))
        Text(sub, style = wText(WColors.textMuted, 11.sp, align = TextAlign.Center))
    }
}

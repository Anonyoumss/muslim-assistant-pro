package com.muslimassistant.pro.ui.theme

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Shapes
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp

// Material 3 Expressive tokens — large expressive radii, bold tonal surfaces
private val DarkScheme = darkColorScheme(
    primary = Color(0xFF8B85FF),
    onPrimary = Color(0xFF1B1157),
    primaryContainer = Color(0xFF4F46E5),
    onPrimaryContainer = Color(0xFFE0E7FF),
    secondaryContainer = Color(0xFF1E242B),
    onSecondaryContainer = Color(0xFFF1F5F9),
    surface = Color(0xFF14181D),
    surfaceVariant = Color(0xFF1E242B),
    onSurface = Color(0xFFF1F5F9),
    onSurfaceVariant = Color(0xFFB8C0CC),
    outline = Color(0x29FFFFFF),
    surfaceContainer = Color(0xFF1A1F26),
    surfaceContainerHigh = Color(0xFF232932)
)

private val LightScheme = lightColorScheme(
    primary = Color(0xFF4F46E5),
    onPrimary = Color(0xFFFFFFFF),
    primaryContainer = Color(0xFFE0E7FF),
    onPrimaryContainer = Color(0xFF1E1B4B),
    secondaryContainer = Color(0xFFEDF1F7),
    onSecondaryContainer = Color(0xFF1F2937),
    surface = Color(0xFFF7F9FC),
    surfaceVariant = Color(0xFFEDF1F7),
    onSurface = Color(0xFF1F2937),
    onSurfaceVariant = Color(0xFF5B6472),
    outline = Color(0x1F000000),
    surfaceContainer = Color(0xFFF0F3F8),
    surfaceContainerHigh = Color(0xFFE8ECF3)
)

private val ExpressiveShapes = Shapes(
    extraSmall = RoundedCornerShape(10.dp),
    small = RoundedCornerShape(14.dp),
    medium = RoundedCornerShape(20.dp),
    large = RoundedCornerShape(28.dp),
    extraLarge = RoundedCornerShape(36.dp)
)

@Composable
fun AppTheme(theme: String = "auto", accent: String = "", content: @Composable () -> Unit) {
    val dark = when (theme) {
        "dark" -> true; "light" -> false; else -> isSystemInDarkTheme()
    }
    val scheme = if (dark) DarkScheme else LightScheme
    MaterialTheme(colorScheme = scheme, shapes = ExpressiveShapes, content = content)
}

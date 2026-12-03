package com.arcimage.app.ui.theme

import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color

// ArcImage Material 3 Expressive Brand Palette
// High-chroma, vibrant tonal stops paired with crisp neutral-violet surface containers.

val ArcBrandIndigo = Color(0xFF4338CA)
val ArcBrandViolet = Color(0xFF6D28D9)
val ArcBrandCyan = Color(0xFF0891B2)
val ArcBrandAmber = Color(0xFFF59E0B)

val ArcBrandGradient: Brush
    get() = Brush.linearGradient(listOf(ArcBrandIndigo, ArcBrandViolet, ArcBrandCyan))

val ArcExpressiveHeroGradient: Brush
    get() = Brush.linearGradient(
        listOf(
            Color(0xFF3730A3),
            Color(0xFF6D28D9),
            Color(0xFF0E7490)
        )
    )

// ---------- Expressive Light Scheme ----------
val ArcPrimaryLight = Color(0xFF4338CA)
val ArcOnPrimaryLight = Color(0xFFFFFFFF)
val ArcPrimaryContainerLight = Color(0xFFE0E0FF)
val ArcOnPrimaryContainerLight = Color(0xFF130863)

val ArcSecondaryLight = Color(0xFF00677D)
val ArcOnSecondaryLight = Color(0xFFFFFFFF)
val ArcSecondaryContainerLight = Color(0xFFB8EAFF)
val ArcOnSecondaryContainerLight = Color(0xFF001F27)

val ArcTertiaryLight = Color(0xFF855300)
val ArcOnTertiaryLight = Color(0xFFFFFFFF)
val ArcTertiaryContainerLight = Color(0xFFFFDDB7)
val ArcOnTertiaryContainerLight = Color(0xFF2A1700)

val ArcErrorLight = Color(0xFFBA1A1A)
val ArcOnErrorLight = Color(0xFFFFFFFF)
val ArcErrorContainerLight = Color(0xFFFFDAD6)
val ArcOnErrorContainerLight = Color(0xFF410002)

val ArcBackgroundLight = Color(0xFFFAF8FF)
val ArcOnBackgroundLight = Color(0xFF1A1B22)
val ArcSurfaceLight = Color(0xFFFAF8FF)
val ArcOnSurfaceLight = Color(0xFF1A1B22)
val ArcSurfaceVariantLight = Color(0xFFE3E1EE)
val ArcOnSurfaceVariantLight = Color(0xFF454652)
val ArcOutlineLight = Color(0xFF767683)
val ArcOutlineVariantLight = Color(0xFFC6C5D3)

val ArcSurfaceContainerLowestLight = Color(0xFFFFFFFF)
val ArcSurfaceContainerLowLight = Color(0xFFF4F2FC)
val ArcSurfaceContainerLight = Color(0xFFEEECF7)
val ArcSurfaceContainerHighLight = Color(0xFFE8E6F1)
val ArcSurfaceContainerHighestLight = Color(0xFFE2E0EC)

// ---------- Expressive Dark Scheme ----------
val ArcPrimaryDark = Color(0xFFC1C1FF)
val ArcOnPrimaryDark = Color(0xFF231896)
val ArcPrimaryContainerDark = Color(0xFF3A2FB3)
val ArcOnPrimaryContainerDark = Color(0xFFE0E0FF)

val ArcSecondaryDark = Color(0xFF62D4F4)
val ArcOnSecondaryDark = Color(0xFF003542)
val ArcSecondaryContainerDark = Color(0xFF004E5F)
val ArcOnSecondaryContainerDark = Color(0xFFB8EAFF)

val ArcTertiaryDark = Color(0xFFFFB95C)
val ArcOnTertiaryDark = Color(0xFF462A00)
val ArcTertiaryContainerDark = Color(0xFF653E00)
val ArcOnTertiaryContainerDark = Color(0xFFFFDDB7)

val ArcErrorDark = Color(0xFFFFB4AB)
val ArcOnErrorDark = Color(0xFF690005)
val ArcErrorContainerDark = Color(0xFF93000A)
val ArcOnErrorContainerDark = Color(0xFFFFDAD6)

val ArcBackgroundDark = Color(0xFF101118)
val ArcOnBackgroundDark = Color(0xFFE3E1EC)
val ArcSurfaceDark = Color(0xFF101118)
val ArcOnSurfaceDark = Color(0xFFE3E1EC)
val ArcSurfaceVariantDark = Color(0xFF454652)
val ArcOnSurfaceVariantDark = Color(0xFFC6C5D3)
val ArcOutlineDark = Color(0xFF908F9D)
val ArcOutlineVariantDark = Color(0xFF454652)

val ArcSurfaceContainerLowestDark = Color(0xFF0B0C12)
val ArcSurfaceContainerLowDark = Color(0xFF181921)
val ArcSurfaceContainerDark = Color(0xFF1C1D26)
val ArcSurfaceContainerHighDark = Color(0xFF272831)
val ArcSurfaceContainerHighestDark = Color(0xFF32333D)

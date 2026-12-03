package com.arcimage.app.ui.adaptive

import androidx.compose.material3.adaptive.Posture
import androidx.compose.material3.adaptive.allHorizontalHingeBounds
import androidx.compose.material3.adaptive.allVerticalHingeBounds
import androidx.compose.material3.adaptive.currentWindowAdaptiveInfo
import androidx.compose.material3.adaptive.separatingHorizontalHingeBounds
import androidx.compose.material3.adaptive.separatingVerticalHingeBounds
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.remember
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.window.core.layout.WindowHeightSizeClass
import androidx.window.core.layout.WindowSizeClass
import androidx.window.core.layout.WindowWidthSizeClass

/**
 * High-level device & foldable posture classification driving Material 3 Expressive layouts:
 * - [COMPACT_PHONE]: Outer cover display or standard portrait smartphone (< 600dp width).
 * - [BOOK_POSTURE]: Foldable half-opened or separating along a vertical hinge — split left/right around the crease.
 * - [TABLETOP_POSTURE]: Foldable half-opened horizontally (flex/laptop mode) — visual stage above crease, tactile controls below.
 * - [UNFOLDED_INNER]: Flat unfolded inner foldable screen (Medium width 600–839dp) — dual-pane master/detail with thumb-friendly controls.
 * - [EXPANDED_LARGE]: Large unfolded landscape foldable, tablet, or desktop window (≥ 840dp width) — wide rail + spacious multi-pane workspace.
 */
enum class FoldPosture {
    COMPACT_PHONE,
    BOOK_POSTURE,
    TABLETOP_POSTURE,
    UNFOLDED_INNER,
    EXPANDED_LARGE
}

@Immutable
data class FoldableLayoutState(
    val posture: FoldPosture,
    val widthSizeClass: WindowWidthSizeClass,
    val heightSizeClass: WindowHeightSizeClass,
    val verticalHingeBoundsPx: Rect? = null,
    val horizontalHingeBoundsPx: Rect? = null,
    val hingeGutterWidth: Dp = 16.dp,
    val hingeGutterHeight: Dp = 16.dp
) {
    /** True on phones and cover displays where bottom navigation + bottom sheets shine. */
    val isCompactPhone: Boolean
        get() = posture == FoldPosture.COMPACT_PHONE

    /** True when the foldable is half-open like a book or has a separating/occluding vertical hinge. */
    val isBookPosture: Boolean
        get() = posture == FoldPosture.BOOK_POSTURE

    /** True when the foldable is half-open on a desk (flex / tabletop posture). */
    val isTabletopPosture: Boolean
        get() = posture == FoldPosture.TABLETOP_POSTURE

    /** True whenever two side-by-side panes fit comfortably without cramping. */
    val supportsDualPane: Boolean
        get() = posture == FoldPosture.BOOK_POSTURE ||
            posture == FoldPosture.UNFOLDED_INNER ||
            posture == FoldPosture.EXPANDED_LARGE

    /** Uses a side navigation rail on inner foldable displays, book posture, and expanded screens. */
    val useNavigationRail: Boolean
        get() = !isCompactPhone

    /** Expands the navigation rail labels inline when ≥ 840dp wide and not constrained by a vertical crease. */
    val useExpandedWideRail: Boolean
        get() = posture == FoldPosture.EXPANDED_LARGE && verticalHingeBoundsPx == null
}

/**
 * Pure, unit-testable computation of [FoldableLayoutState] from [WindowSizeClass], [Posture], and pixel density.
 */
fun computeFoldableLayoutState(
    windowSizeClass: WindowSizeClass,
    windowPosture: Posture,
    density: Float = 1f
): FoldableLayoutState {
    val safeDensity = density.coerceAtLeast(0.5f)
    val widthClass = windowSizeClass.windowWidthSizeClass
    val heightClass = windowSizeClass.windowHeightSizeClass

    val verticalHinge = windowPosture.separatingVerticalHingeBounds.firstOrNull()
        ?: windowPosture.hingeList.firstOrNull { it.isVertical && (!it.isFlat || it.isOccluding) }?.bounds
        ?: windowPosture.allVerticalHingeBounds.firstOrNull { it.width > 0f }

    val horizontalHinge = windowPosture.separatingHorizontalHingeBounds.firstOrNull()
        ?: windowPosture.hingeList.firstOrNull { !it.isVertical && (!it.isFlat || it.isOccluding) }?.bounds
        ?: windowPosture.allHorizontalHingeBounds.firstOrNull { it.height > 0f }

    val hasHalfOpenVertical = windowPosture.hingeList.any {
        it.isVertical && (!it.isFlat || it.isSeparating || it.isOccluding)
    }
    val isTabletop = windowPosture.isTabletop || windowPosture.hingeList.any {
        !it.isVertical && (!it.isFlat || it.isSeparating)
    }

    val resolvedPosture = when {
        isTabletop && heightClass != WindowHeightSizeClass.COMPACT -> FoldPosture.TABLETOP_POSTURE
        hasHalfOpenVertical && widthClass != WindowWidthSizeClass.COMPACT -> FoldPosture.BOOK_POSTURE
        widthClass == WindowWidthSizeClass.COMPACT -> FoldPosture.COMPACT_PHONE
        widthClass == WindowWidthSizeClass.MEDIUM -> FoldPosture.UNFOLDED_INNER
        else -> FoldPosture.EXPANDED_LARGE
    }

    val verticalGutterDp = if (verticalHinge != null) {
        ((verticalHinge.width / safeDensity).dp).coerceAtLeast(20.dp)
    } else {
        16.dp
    }
    val horizontalGutterDp = if (horizontalHinge != null) {
        ((horizontalHinge.height / safeDensity).dp).coerceAtLeast(20.dp)
    } else {
        16.dp
    }

    return FoldableLayoutState(
        posture = resolvedPosture,
        widthSizeClass = widthClass,
        heightSizeClass = heightClass,
        verticalHingeBoundsPx = verticalHinge,
        horizontalHingeBoundsPx = horizontalHinge,
        hingeGutterWidth = verticalGutterDp,
        hingeGutterHeight = horizontalGutterDp
    )
}

@Composable
fun rememberFoldableLayoutState(): FoldableLayoutState {
    val adaptiveInfo = currentWindowAdaptiveInfo()
    val density = LocalDensity.current.density
    return remember(adaptiveInfo.windowSizeClass, adaptiveInfo.windowPosture, density) {
        computeFoldableLayoutState(
            windowSizeClass = adaptiveInfo.windowSizeClass,
            windowPosture = adaptiveInfo.windowPosture,
            density = density
        )
    }
}

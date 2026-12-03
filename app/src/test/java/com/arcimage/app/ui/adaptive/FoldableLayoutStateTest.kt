package com.arcimage.app.ui.adaptive

import androidx.compose.material3.adaptive.HingeInfo
import androidx.compose.material3.adaptive.Posture
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.unit.dp
import androidx.window.core.layout.WindowSizeClass
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class FoldableLayoutStateTest {

    @Test
    fun `compact portrait phone selects COMPACT_PHONE with bottom navigation`() {
        val sizeClass = WindowSizeClass.compute(412f, 915f)
        val state = computeFoldableLayoutState(sizeClass, Posture(), density = 2.625f)

        assertEquals(FoldPosture.COMPACT_PHONE, state.posture)
        assertTrue(state.isCompactPhone)
        assertFalse(state.supportsDualPane)
        assertFalse(state.useNavigationRail)
    }

    @Test
    fun `flat unfolded inner foldable selects UNFOLDED_INNER with dual pane and collapsed rail`() {
        val sizeClass = WindowSizeClass.compute(673f, 841f)
        val state = computeFoldableLayoutState(sizeClass, Posture(), density = 2.5f)

        assertEquals(FoldPosture.UNFOLDED_INNER, state.posture)
        assertTrue(state.supportsDualPane)
        assertTrue(state.useNavigationRail)
        assertFalse(state.useExpandedWideRail)
    }

    @Test
    fun `half-opened vertical hinge selects BOOK_POSTURE and computes safe hinge gutter`() {
        val sizeClass = WindowSizeClass.compute(760f, 840f)
        val hingeBounds = Rect(left = 940f, top = 0f, right = 1000f, bottom = 2100f)
        val posture = Posture(
            isTabletop = false,
            hingeList = listOf(
                HingeInfo(
                    bounds = hingeBounds,
                    isFlat = false,
                    isVertical = true,
                    isSeparating = true,
                    isOccluding = true
                )
            )
        )
        val state = computeFoldableLayoutState(sizeClass, posture, density = 2.0f)

        assertEquals(FoldPosture.BOOK_POSTURE, state.posture)
        assertTrue(state.isBookPosture)
        assertTrue(state.supportsDualPane)
        assertEquals(30.dp, state.hingeGutterWidth)
        assertFalse(state.useExpandedWideRail)
    }

    @Test
    fun `half-opened horizontal hinge selects TABLETOP_POSTURE with vertical gutter`() {
        val sizeClass = WindowSizeClass.compute(673f, 780f)
        val hingeBounds = Rect(left = 0f, top = 880f, right = 1800f, bottom = 936f)
        val posture = Posture(
            isTabletop = true,
            hingeList = listOf(
                HingeInfo(
                    bounds = hingeBounds,
                    isFlat = false,
                    isVertical = false,
                    isSeparating = true,
                    isOccluding = false
                )
            )
        )
        val state = computeFoldableLayoutState(sizeClass, posture, density = 2.0f)

        assertEquals(FoldPosture.TABLETOP_POSTURE, state.posture)
        assertTrue(state.isTabletopPosture)
        assertFalse(state.supportsDualPane)
        assertEquals(28.dp, state.hingeGutterHeight)
    }

    @Test
    fun `expanded landscape foldable or tablet selects EXPANDED_LARGE with expanded wide rail`() {
        val sizeClass = WindowSizeClass.compute(1024f, 768f)
        val state = computeFoldableLayoutState(sizeClass, Posture(), density = 2.0f)

        assertEquals(FoldPosture.EXPANDED_LARGE, state.posture)
        assertTrue(state.supportsDualPane)
        assertTrue(state.useExpandedWideRail)
    }
}

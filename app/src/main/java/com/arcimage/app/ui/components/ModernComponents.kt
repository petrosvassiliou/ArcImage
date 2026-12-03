package com.arcimage.app.ui.components

import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.ArrowDropDown
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Description
import androidx.compose.material.icons.rounded.Folder
import androidx.compose.material.icons.rounded.FolderZip
import androidx.compose.material.icons.rounded.Image
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextField
import androidx.compose.material3.TextFieldDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.arcimage.app.data.files.FileKind
import com.arcimage.app.ui.theme.ArcExpressiveHeroGradient
import com.arcimage.app.ui.theme.ArcExpressiveMotion

/*
 * Material 3 Expressive building blocks shared across Files, Archive Manager, and Image Studio:
 * - Connected morphing segmented button group (PillTabs)
 * - Expressive split action button (ExpressiveSplitButton)
 * - Floating toolbar capsule (FloatingActionPill)
 * - Sculpted tonal containers, search bar, kind-tinted squircle tiles & empty states
 */

/**
 * Connected Material 3 Expressive button group:
 * unselected segments feature tight inner corners (8.dp) and full outer corners (26.dp),
 * while the active segment morphs into a full pill (26.dp all around) with spring physics.
 */
@Composable
fun PillTabs(
    options: List<Pair<String, ImageVector>>,
    selectedIndex: Int,
    onSelect: (Int) -> Unit,
    modifier: Modifier = Modifier
) {
    val haptics = LocalHapticFeedback.current
    Surface(
        shape = RoundedCornerShape(30.dp),
        color = MaterialTheme.colorScheme.surfaceContainerHigh,
        modifier = modifier.fillMaxWidth()
    ) {
        Row(
            modifier = Modifier.padding(4.dp),
            horizontalArrangement = Arrangement.spacedBy(4.dp)
        ) {
            options.forEachIndexed { index, (label, icon) ->
                val selected = index == selectedIndex
                val isFirst = index == 0
                val isLast = index == options.lastIndex

                val startRadius by animateDpAsState(
                    targetValue = if (selected || isFirst) 26.dp else 8.dp,
                    animationSpec = ArcExpressiveMotion.fastSpatialSpec(),
                    label = "tabStartRadius"
                )
                val endRadius by animateDpAsState(
                    targetValue = if (selected || isLast) 26.dp else 8.dp,
                    animationSpec = ArcExpressiveMotion.fastSpatialSpec(),
                    label = "tabEndRadius"
                )
                val containerColor by animateColorAsState(
                    targetValue = if (selected) {
                        MaterialTheme.colorScheme.primary
                    } else {
                        MaterialTheme.colorScheme.surfaceContainerLowest.copy(alpha = 0.65f)
                    },
                    animationSpec = ArcExpressiveMotion.fastEffectsSpec(),
                    label = "tabContainerColor"
                )
                val contentColor by animateColorAsState(
                    targetValue = if (selected) {
                        MaterialTheme.colorScheme.onPrimary
                    } else {
                        MaterialTheme.colorScheme.onSurfaceVariant
                    },
                    animationSpec = ArcExpressiveMotion.fastEffectsSpec(),
                    label = "tabContentColor"
                )

                Surface(
                    onClick = {
                        if (!selected) {
                            haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                            onSelect(index)
                        }
                    },
                    shape = RoundedCornerShape(
                        topStart = startRadius,
                        bottomStart = startRadius,
                        topEnd = endRadius,
                        bottomEnd = endRadius
                    ),
                    color = containerColor,
                    contentColor = contentColor,
                    shadowElevation = if (selected) 2.dp else 0.dp,
                    modifier = Modifier.weight(1f)
                ) {
                    Row(
                        modifier = Modifier.padding(horizontal = 14.dp, vertical = 11.dp),
                        horizontalArrangement = Arrangement.Center,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Icon(icon, contentDescription = null, modifier = Modifier.size(18.dp))
                        Spacer(Modifier.width(8.dp))
                        Text(
                            text = label,
                            style = MaterialTheme.typography.labelLarge,
                            fontWeight = if (selected) FontWeight.Bold else FontWeight.SemiBold,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis
                        )
                    }
                }
            }
        }
    }
}

/**
 * Signature Material 3 Expressive Split Button:
 * pairs a leading primary action with a connected trailing icon/menu trigger separated by crisp 4.dp inner corners.
 */
@Composable
fun ExpressiveSplitButton(
    text: String,
    leadingIcon: ImageVector,
    onPrimaryClick: () -> Unit,
    onTrailingClick: () -> Unit,
    trailingIcon: ImageVector = Icons.Rounded.ArrowDropDown,
    trailingContentDescription: String? = null,
    tonal: Boolean = false,
    modifier: Modifier = Modifier
) {
    val haptics = LocalHapticFeedback.current
    val leadShape = RoundedCornerShape(topStart = 24.dp, bottomStart = 24.dp, topEnd = 6.dp, bottomEnd = 6.dp)
    val trailShape = RoundedCornerShape(topStart = 6.dp, bottomStart = 6.dp, topEnd = 24.dp, bottomEnd = 24.dp)

    Row(
        modifier = modifier,
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(2.dp)
    ) {
        if (tonal) {
            FilledTonalButton(
                onClick = {
                    haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                    onPrimaryClick()
                },
                shape = leadShape,
                contentPadding = PaddingValues(start = 16.dp, end = 14.dp, top = 10.dp, bottom = 10.dp),
                modifier = Modifier.height(42.dp)
            ) {
                Icon(leadingIcon, contentDescription = null, modifier = Modifier.size(18.dp))
                Spacer(Modifier.width(8.dp))
                Text(text = text, maxLines = 1, overflow = TextOverflow.Ellipsis)
            }
            FilledTonalButton(
                onClick = {
                    haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                    onTrailingClick()
                },
                shape = trailShape,
                contentPadding = PaddingValues(0.dp),
                modifier = Modifier.size(width = 38.dp, height = 42.dp)
            ) {
                Icon(trailingIcon, contentDescription = trailingContentDescription, modifier = Modifier.size(20.dp))
            }
        } else {
            Button(
                onClick = {
                    haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                    onPrimaryClick()
                },
                shape = leadShape,
                contentPadding = PaddingValues(start = 18.dp, end = 14.dp, top = 10.dp, bottom = 10.dp),
                modifier = Modifier.height(44.dp)
            ) {
                Icon(leadingIcon, contentDescription = null, modifier = Modifier.size(18.dp))
                Spacer(Modifier.width(8.dp))
                Text(text = text, maxLines = 1, overflow = TextOverflow.Ellipsis)
            }
            Button(
                onClick = {
                    haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                    onTrailingClick()
                },
                shape = trailShape,
                contentPadding = PaddingValues(0.dp),
                modifier = Modifier.size(width = 40.dp, height = 44.dp)
            ) {
                Icon(trailingIcon, contentDescription = trailingContentDescription, modifier = Modifier.size(20.dp))
            }
        }
    }
}

/** Native Material 3 Expressive pill search bar with tonal container elevation. */
@Composable
fun PillSearchField(
    query: String,
    onQueryChange: (String) -> Unit,
    placeholder: String,
    clearDescription: String,
    modifier: Modifier = Modifier
) {
    TextField(
        value = query,
        onValueChange = onQueryChange,
        singleLine = true,
        placeholder = {
            Text(
                text = placeholder,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
        },
        leadingIcon = {
            Icon(
                imageVector = Icons.Rounded.Search,
                contentDescription = null,
                tint = MaterialTheme.colorScheme.primary
            )
        },
        trailingIcon = {
            if (query.isNotEmpty()) {
                IconButton(onClick = { onQueryChange("") }) {
                    Icon(Icons.Rounded.Close, contentDescription = clearDescription)
                }
            }
        },
        shape = CircleShape,
        colors = TextFieldDefaults.colors(
            focusedContainerColor = MaterialTheme.colorScheme.surfaceContainerHighest,
            unfocusedContainerColor = MaterialTheme.colorScheme.surfaceContainerLow,
            focusedIndicatorColor = Color.Transparent,
            unfocusedIndicatorColor = Color.Transparent,
            disabledIndicatorColor = Color.Transparent
        ),
        modifier = modifier.fillMaxWidth()
    )
}

/** Sculpted Material 3 Expressive container for file lists, archive trees, and photo grids. */
@Composable
fun RoundedListContainer(
    modifier: Modifier = Modifier,
    content: @Composable () -> Unit
) {
    Surface(
        shape = MaterialTheme.shapes.large,
        color = MaterialTheme.colorScheme.surfaceContainerLowest,
        modifier = modifier
            .fillMaxWidth()
            .border(
                1.dp,
                MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.42f),
                MaterialTheme.shapes.large
            ),
        content = content
    )
}

/** Expressive hero card in brand gradient tones with sculpted squircle icon badge. */
@Composable
fun BrandHeaderCard(
    icon: ImageVector,
    title: String,
    subtitle: String,
    modifier: Modifier = Modifier
) {
    Box(
        modifier = modifier
            .fillMaxWidth()
            .clip(MaterialTheme.shapes.large)
            .background(ArcExpressiveHeroGradient)
            .padding(horizontal = 20.dp, vertical = 18.dp)
    ) {
        Row(
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            Box(
                modifier = Modifier
                    .size(48.dp)
                    .clip(RoundedCornerShape(16.dp))
                    .background(Color.White.copy(alpha = 0.2f)),
                contentAlignment = Alignment.Center
            ) {
                Icon(icon, contentDescription = null, tint = Color.White, modifier = Modifier.size(26.dp))
            }
            Column(modifier = Modifier.weight(1f)) {
                Text(
                    text = title,
                    style = MaterialTheme.typography.titleMedium,
                    color = Color.White,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
                Text(
                    text = subtitle,
                    style = MaterialTheme.typography.bodySmall,
                    color = Color.White.copy(alpha = 0.88f),
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
            }
        }
    }
}

/**
 * Material 3 Expressive Floating Toolbar capsule:
 * elevated tonal primary/surface-highest capsule floating above scrollable content for thumb-first reachability
 * on phones and foldables.
 */
@Composable
fun FloatingActionPill(
    modifier: Modifier = Modifier,
    content: @Composable RowScope.() -> Unit
) {
    Surface(
        shape = CircleShape,
        color = MaterialTheme.colorScheme.surfaceContainerHighest,
        contentColor = MaterialTheme.colorScheme.onSurface,
        tonalElevation = 8.dp,
        shadowElevation = 10.dp,
        border = BorderStroke(1.dp, MaterialTheme.colorScheme.primary.copy(alpha = 0.22f)),
        modifier = modifier.widthIn(max = 640.dp).fillMaxWidth()
    ) {
        Row(
            modifier = Modifier.padding(start = 18.dp, end = 8.dp, top = 8.dp, bottom = 8.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(10.dp),
            content = content
        )
    }
}

fun arcKindIcon(kind: FileKind): ImageVector = when (kind) {
    FileKind.FOLDER -> Icons.Rounded.Folder
    FileKind.ARCHIVE -> Icons.Rounded.FolderZip
    FileKind.IMAGE -> Icons.Rounded.Image
    FileKind.OTHER -> Icons.Rounded.Description
}

@Composable
fun arcKindColors(kind: FileKind): Pair<Color, Color> {
    val scheme = MaterialTheme.colorScheme
    return when (kind) {
        FileKind.FOLDER -> scheme.primaryContainer to scheme.onPrimaryContainer
        FileKind.ARCHIVE -> scheme.tertiaryContainer to scheme.onTertiaryContainer
        FileKind.IMAGE -> scheme.secondaryContainer to scheme.onSecondaryContainer
        FileKind.OTHER -> scheme.surfaceContainerHighest to scheme.onSurfaceVariant
    }
}

/** Kind-tinted squircle tile that morphs toward a circle when selected. */
@Composable
fun FileKindTile(
    kind: FileKind,
    size: Dp = 44.dp,
    selected: Boolean = false
) {
    val (container, content) = arcKindColors(kind)
    val radius by animateDpAsState(
        targetValue = if (selected) (size / 2) else 14.dp,
        animationSpec = ArcExpressiveMotion.fastSpatialSpec(),
        label = "kindTileRadius"
    )
    Box(
        modifier = Modifier
            .size(size)
            .clip(RoundedCornerShape(radius))
            .background(if (selected) MaterialTheme.colorScheme.primary else container),
        contentAlignment = Alignment.Center
    ) {
        Icon(
            imageVector = arcKindIcon(kind),
            contentDescription = null,
            tint = if (selected) MaterialTheme.colorScheme.onPrimary else content,
            modifier = Modifier.size(size * 0.54f)
        )
    }
}

/** Expressive empty state with sculpted hero badge and tactile CTA buttons. */
@Composable
fun ModernEmptyState(
    icon: ImageVector,
    title: String,
    description: String,
    primaryText: String,
    onPrimary: () -> Unit,
    modifier: Modifier = Modifier,
    secondaryText: String? = null,
    onSecondary: (() -> Unit)? = null
) {
    Box(modifier = modifier.fillMaxSize().padding(24.dp), contentAlignment = Alignment.Center) {
        Surface(
            shape = MaterialTheme.shapes.extraLarge,
            color = MaterialTheme.colorScheme.surfaceContainerLow,
            border = BorderStroke(1.dp, MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.35f)),
            modifier = Modifier.widthIn(max = 460.dp)
        ) {
            Column(
                modifier = Modifier.padding(horizontal = 28.dp, vertical = 32.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(14.dp)
            ) {
                Box(
                    modifier = Modifier
                        .size(84.dp)
                        .clip(RoundedCornerShape(26.dp))
                        .background(ArcExpressiveHeroGradient),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(icon, contentDescription = null, tint = Color.White, modifier = Modifier.size(42.dp))
                }
                Text(
                    text = title,
                    style = MaterialTheme.typography.headlineSmall,
                    textAlign = TextAlign.Center
                )
                Text(
                    text = description,
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    textAlign = TextAlign.Center
                )
                Spacer(Modifier.height(4.dp))
                Row(
                    horizontalArrangement = Arrangement.spacedBy(10.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    if (secondaryText != null && onSecondary != null) {
                        OutlinedButton(
                            onClick = onSecondary,
                            shape = CircleShape,
                            contentPadding = PaddingValues(horizontal = 20.dp, vertical = 12.dp)
                        ) {
                            Text(secondaryText)
                        }
                    }
                    Button(
                        onClick = onPrimary,
                        shape = CircleShape,
                        colors = ButtonDefaults.buttonColors(
                            containerColor = MaterialTheme.colorScheme.primary,
                            contentColor = MaterialTheme.colorScheme.onPrimary
                        ),
                        contentPadding = PaddingValues(horizontal = 24.dp, vertical = 12.dp)
                    ) {
                        Text(primaryText)
                    }
                }
            }
        }
    }
}

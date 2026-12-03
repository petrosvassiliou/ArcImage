package com.arcimage.app.ui.components

import android.app.Activity
import android.net.Uri
import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.WindowInsetsSides
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.only
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.automirrored.rounded.MenuOpen
import androidx.compose.material.icons.outlined.Folder
import androidx.compose.material.icons.outlined.FolderZip
import androidx.compose.material.icons.outlined.Keyboard
import androidx.compose.material.icons.outlined.Palette
import androidx.compose.material.icons.outlined.PhotoSizeSelectLarge
import androidx.compose.material.icons.rounded.DevicesFold
import androidx.compose.material.icons.rounded.Folder
import androidx.compose.material.icons.rounded.FolderZip
import androidx.compose.material.icons.rounded.Menu
import androidx.compose.material.icons.rounded.PhotoSizeSelectLarge
import androidx.compose.material.icons.rounded.SystemUpdateAlt
import androidx.compose.material3.FilledTonalIconButton
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.IconButtonDefaults
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationItemIconPosition
import androidx.compose.material3.Scaffold
import androidx.compose.material3.ShortNavigationBar
import androidx.compose.material3.ShortNavigationBarItem
import androidx.compose.material3.ShortNavigationBarItemDefaults
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.material3.WideNavigationRail
import androidx.compose.material3.WideNavigationRailDefaults
import androidx.compose.material3.WideNavigationRailItem
import androidx.compose.material3.WideNavigationRailItemDefaults
import androidx.compose.material3.WideNavigationRailValue
import androidx.compose.material3.rememberWideNavigationRailState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.input.key.KeyEventType
import androidx.compose.ui.input.key.isCtrlPressed
import androidx.compose.ui.input.key.isMetaPressed
import androidx.compose.ui.input.key.key
import androidx.compose.ui.input.key.onKeyEvent
import androidx.compose.ui.input.key.type
import androidx.compose.ui.input.pointer.PointerIcon
import androidx.compose.ui.input.pointer.pointerHoverIcon
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.arcimage.app.R
import com.arcimage.app.data.util.DocumentUriHelper
import com.arcimage.app.model.AppDestination
import com.arcimage.app.model.ArchiveFormat
import com.arcimage.app.model.ImageFormat
import com.arcimage.app.ui.adaptive.FoldPosture
import com.arcimage.app.ui.adaptive.FoldableLayoutState
import com.arcimage.app.ui.adaptive.rememberFoldableLayoutState
import com.arcimage.app.ui.archive.ArchiveManagerScreen
import com.arcimage.app.ui.files.FileBrowserScreen
import com.arcimage.app.ui.image.ImageStudioScreen
import com.arcimage.app.ui.theme.ArcExpressiveMotion
import com.arcimage.app.ui.util.arcHoverable
import com.arcimage.app.ui.util.rememberArcHoverState
import com.arcimage.app.ui.viewmodel.ArchiveViewModel
import com.arcimage.app.ui.viewmodel.FileBrowserViewModel
import com.arcimage.app.ui.viewmodel.ImageStudioViewModel
import com.arcimage.app.ui.viewmodel.MainShellViewModel
import com.arcimage.app.ui.viewmodel.QuickLaunchAction
import com.arcimage.app.ui.viewmodel.ShortcutAction
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.launch

@Composable
fun ArcImageShell(
    shellViewModel: MainShellViewModel,
    archiveViewModel: ArchiveViewModel,
    imageStudioViewModel: ImageStudioViewModel,
    fileBrowserViewModel: FileBrowserViewModel
) {
    val shellState by shellViewModel.uiState.collectAsStateWithLifecycle()
    val fileBrowserState by fileBrowserViewModel.uiState.collectAsStateWithLifecycle()
    val context = LocalContext.current
    val localView = LocalView.current
    val focusManager = LocalFocusManager.current
    val haptics = LocalHapticFeedback.current
    val foldableState = rememberFoldableLayoutState()

    var showThemeMenu by rememberSaveable { mutableStateOf(false) }
    var subScreenBackHandler by remember { mutableStateOf<(() -> Boolean)?>(null) }

    val onBackClick: () -> Unit = {
        haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
        if (subScreenBackHandler?.invoke() == true) {
            // Handled by inner detail pane (e.g., Image Studio single-pane inspector)
        } else if (shellState.activeDestination == AppDestination.FILES) {
            when {
                fileBrowserState.selectedPaths.isNotEmpty() -> fileBrowserViewModel.clearSelection()
                fileBrowserState.canNavigateUp -> fileBrowserViewModel.navigateUp()
                !shellViewModel.navigateBackDestination() -> {
                    (context as? Activity)?.moveTaskToBack(true)
                }
            }
        } else {
            if (!shellViewModel.navigateBackDestination()) {
                (context as? Activity)?.moveTaskToBack(true)
            }
        }
    }

    BackHandler(
        enabled = shellState.activeDestination != AppDestination.FILES ||
            shellState.destinationBackStack.isNotEmpty()
    ) {
        onBackClick()
    }

    val themeButton: @Composable () -> Unit = {
        Box {
            IconButton(onClick = { showThemeMenu = true }) {
                Icon(
                    imageVector = Icons.Outlined.Palette,
                    contentDescription = stringResource(R.string.action_theme)
                )
            }
            ThemeSettingsMenu(
                expanded = showThemeMenu,
                currentTheme = shellState.themePreference,
                useDynamicColor = shellState.useDynamicColor,
                onSelectTheme = { shellViewModel.setThemePreference(it) },
                onToggleDynamicColor = { shellViewModel.setUseDynamicColor(it) },
                onOpenUpdates = { shellViewModel.setUpdateDialogVisible(true) },
                onDismiss = { showThemeMenu = false }
            )
        }
    }

    val shellShortcutModifier = Modifier.onKeyEvent { keyEvent ->
        if (keyEvent.type != KeyEventType.KeyDown || keyEvent.nativeKeyEvent.repeatCount > 0) {
            return@onKeyEvent false
        }
        val ctrlOrMeta = keyEvent.isCtrlPressed || keyEvent.isMetaPressed
        val isEditingText =
            localView.findFocus()?.onCheckIsTextEditor() == true || localView.onCheckIsTextEditor()

        when {
            ctrlOrMeta && keyEvent.key == Key.O -> {
                shellViewModel.dispatchShortcut(ShortcutAction.OPEN)
                true
            }
            !isEditingText && ctrlOrMeta && keyEvent.key == Key.A -> {
                shellViewModel.dispatchShortcut(ShortcutAction.SELECT_ALL)
                true
            }
            !isEditingText && keyEvent.key == Key.Delete -> {
                shellViewModel.dispatchShortcut(ShortcutAction.DELETE_SELECTED)
                true
            }
            !isEditingText && keyEvent.key == Key.Backspace -> {
                val hasSelection = when (shellViewModel.uiState.value.activeDestination) {
                    AppDestination.FILES -> fileBrowserViewModel.uiState.value.selectedPaths.isNotEmpty()
                    AppDestination.ARCHIVE_MANAGER -> {
                        val s = archiveViewModel.uiState.value
                        s.selectedSourceIds.isNotEmpty() || s.selectedEntryPaths.isNotEmpty()
                    }
                    AppDestination.IMAGE_STUDIO -> imageStudioViewModel.uiState.value.selectedIds.isNotEmpty()
                }
                shellViewModel.dispatchShortcut(
                    if (hasSelection) ShortcutAction.DELETE_SELECTED else ShortcutAction.NAVIGATE_UP
                )
                true
            }
            keyEvent.key == Key.Escape -> {
                focusManager.clearFocus()
                shellViewModel.dispatchShortcut(ShortcutAction.ESCAPE)
                true
            }
            else -> false
        }
    }

    Box(modifier = Modifier.fillMaxSize().then(shellShortcutModifier)) {
        if (!foldableState.useNavigationRail) {
            // =====================================================================
            // COMPACT PHONES & COVER DISPLAYS:
            // Native M3 TopAppBar + Material 3 Expressive ShortNavigationBar
            // =====================================================================
            Scaffold(
                containerColor = MaterialTheme.colorScheme.surface,
                topBar = {
                    TopAppBar(
                        colors = TopAppBarDefaults.topAppBarColors(
                            containerColor = MaterialTheme.colorScheme.surface,
                            scrolledContainerColor = MaterialTheme.colorScheme.surfaceContainer
                        ),
                        navigationIcon = {
                            Row(
                                modifier = Modifier.padding(start = 6.dp),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(8.dp)
                            ) {
                                ShellBackButton(onClick = onBackClick)
                                ArcImageLogo(size = 32.dp)
                            }
                        },
                        title = {
                            Column(modifier = Modifier.padding(start = 4.dp)) {
                                Text(
                                    text = stringResource(R.string.app_name),
                                    style = MaterialTheme.typography.titleMedium,
                                    fontWeight = FontWeight.ExtraBold,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis
                                )
                                Text(
                                    text = stringResource(shellState.activeDestination.labelRes),
                                    style = MaterialTheme.typography.labelSmall,
                                    color = MaterialTheme.colorScheme.primary,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis
                                )
                            }
                        },
                        actions = {
                            LanguageFlagDropdown(
                                currentLanguage = shellState.currentLanguage,
                                expanded = shellState.showLanguageDialog,
                                onExpandedChange = { shellViewModel.setLanguageDialogVisible(it) },
                                onSelectLanguage = { shellViewModel.applyAppLanguage(it) }
                            )
                            UpdateStatusButton(
                                hasUpdate = shellState.updateCheckResult?.hasUpdate == true,
                                onClick = { shellViewModel.setUpdateDialogVisible(true) }
                            )
                            themeButton()
                        }
                    )
                },
                bottomBar = {
                    ShortNavigationBar(
                        containerColor = MaterialTheme.colorScheme.surfaceContainer,
                        contentColor = MaterialTheme.colorScheme.onSurface
                    ) {
                        AppDestination.entries.forEach { destination ->
                            val selected = shellState.activeDestination == destination
                            ShortNavigationBarItem(
                                selected = selected,
                                onClick = {
                                    if (!selected) {
                                        haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                        shellViewModel.selectDestination(destination)
                                    }
                                },
                                iconPosition = NavigationItemIconPosition.Top,
                                icon = {
                                    Icon(
                                        imageVector = destinationIcon(destination, selected),
                                        contentDescription = stringResource(destination.labelRes)
                                    )
                                },
                                label = {
                                    Text(
                                        text = stringResource(destination.labelRes),
                                        fontWeight = if (selected) FontWeight.Bold else FontWeight.Medium,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis
                                    )
                                },
                                colors = ShortNavigationBarItemDefaults.colors(
                                    selectedIconColor = MaterialTheme.colorScheme.onSecondaryContainer,
                                    selectedTextColor = MaterialTheme.colorScheme.onSurface,
                                    selectedIndicatorColor = MaterialTheme.colorScheme.secondaryContainer
                                )
                            )
                        }
                    }
                }
            ) { innerPadding ->
                ActiveFeatureWorkspace(
                    destination = shellState.activeDestination,
                    foldableState = foldableState,
                    quickLaunchAction = shellState.quickLaunchRequest,
                    onConsumedQuickLaunch = { shellViewModel.consumeQuickLaunch() },
                    onNavigate = { shellViewModel.selectDestination(it) },
                    onRegisterSubBackHandler = { subScreenBackHandler = it },
                    shortcutEvents = shellViewModel.shortcutEvents,
                    archiveViewModel = archiveViewModel,
                    imageStudioViewModel = imageStudioViewModel,
                    fileBrowserViewModel = fileBrowserViewModel,
                    modifier = Modifier.padding(innerPadding)
                )
            }
        } else {
            // =====================================================================
            // UNFOLDED FOLDABLES, BOOK / TABLETOP POSTURE, TABLETS & DESKTOPS:
            // Material 3 Expressive WideNavigationRail + sculpted workspace canvas
            // =====================================================================
            val scope = rememberCoroutineScope()
            val defaultRailValue = if (foldableState.useExpandedWideRail) {
                WideNavigationRailValue.Expanded
            } else {
                WideNavigationRailValue.Collapsed
            }
            val railState = rememberWideNavigationRailState(initialValue = defaultRailValue)

            LaunchedEffect(foldableState.posture) {
                if (foldableState.isBookPosture || foldableState.isTabletopPosture) {
                    railState.collapse()
                }
            }

            val isRailExpanded = railState.targetValue == WideNavigationRailValue.Expanded

            Surface(
                color = MaterialTheme.colorScheme.surfaceContainer,
                modifier = Modifier.fillMaxSize()
            ) {
                Row(
                    modifier = Modifier
                        .fillMaxSize()
                        .windowInsetsPadding(WindowInsets.safeDrawing)
                ) {
                    Column(
                        modifier = Modifier.fillMaxHeight(),
                        horizontalAlignment = Alignment.CenterHorizontally
                    ) {
                        WideNavigationRail(
                            state = railState,
                            colors = WideNavigationRailDefaults.colors(
                                containerColor = Color.Transparent
                            ),
                            windowInsets = WindowInsets(0, 0, 0, 0),
                            header = {
                                Row(
                                    modifier = Modifier.padding(start = 16.dp, end = 12.dp, top = 12.dp, bottom = 8.dp),
                                    verticalAlignment = Alignment.CenterVertically,
                                    horizontalArrangement = Arrangement.spacedBy(10.dp)
                                ) {
                                    FilledTonalIconButton(
                                        onClick = {
                                            haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                            scope.launch { railState.toggle() }
                                        },
                                        colors = IconButtonDefaults.filledTonalIconButtonColors(
                                            containerColor = MaterialTheme.colorScheme.surfaceContainerHighest
                                        ),
                                        modifier = Modifier.size(40.dp)
                                    ) {
                                        Icon(
                                            imageVector = if (isRailExpanded) {
                                                Icons.AutoMirrored.Rounded.MenuOpen
                                            } else {
                                                Icons.Rounded.Menu
                                            },
                                            contentDescription = null,
                                            modifier = Modifier.size(20.dp)
                                        )
                                    }
                                    ArcImageLogo(size = 36.dp)
                                    if (isRailExpanded) {
                                        Text(
                                            text = stringResource(R.string.app_name),
                                            style = MaterialTheme.typography.titleMedium,
                                            fontWeight = FontWeight.ExtraBold,
                                            maxLines = 1
                                        )
                                    }
                                }
                            },
                            modifier = Modifier.weight(1f)
                        ) {
                            AppDestination.entries.forEach { destination ->
                                val selected = shellState.activeDestination == destination
                                WideNavigationRailItem(
                                    railExpanded = isRailExpanded,
                                    selected = selected,
                                    onClick = {
                                        if (!selected) {
                                            haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                            shellViewModel.selectDestination(destination)
                                        }
                                    },
                                    iconPosition = WideNavigationRailItemDefaults.iconPositionFor(isRailExpanded),
                                    icon = {
                                        Icon(
                                            imageVector = destinationIcon(destination, selected),
                                            contentDescription = stringResource(destination.labelRes)
                                        )
                                    },
                                    label = {
                                        Text(
                                            text = stringResource(destination.labelRes),
                                            fontWeight = if (selected) FontWeight.Bold else FontWeight.Medium,
                                            maxLines = 1,
                                            overflow = TextOverflow.Ellipsis
                                        )
                                    },
                                    colors = WideNavigationRailItemDefaults.colors(
                                        selectedIconColor = MaterialTheme.colorScheme.onSecondaryContainer,
                                        selectedTextColor = MaterialTheme.colorScheme.onSecondaryContainer,
                                        selectedIndicatorColor = MaterialTheme.colorScheme.secondaryContainer
                                    )
                                )
                            }
                        }

                        // Persistent utility footer anchored at the bottom of the rail
                        Row(
                            modifier = Modifier.padding(horizontal = 8.dp, vertical = 12.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(2.dp)
                        ) {
                            UpdateStatusButton(
                                hasUpdate = shellState.updateCheckResult?.hasUpdate == true,
                                onClick = { shellViewModel.setUpdateDialogVisible(true) }
                            )
                            themeButton()
                        }
                    }

                    // Sculpted Expressive Workspace Sheet
                    Surface(
                        shape = RoundedCornerShape(32.dp),
                        color = MaterialTheme.colorScheme.surface,
                        border = BorderStroke(
                            1.dp,
                            MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.35f)
                        ),
                        modifier = Modifier
                            .weight(1f)
                            .fillMaxHeight()
                            .padding(top = 8.dp, end = 10.dp, bottom = 10.dp)
                    ) {
                        Column(modifier = Modifier.fillMaxSize()) {
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(start = 18.dp, end = 16.dp, top = 14.dp, bottom = 8.dp),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(12.dp)
                            ) {
                                ShellBackButton(onClick = onBackClick)

                                Column(modifier = Modifier.weight(1f)) {
                                    Row(
                                        verticalAlignment = Alignment.CenterVertically,
                                        horizontalArrangement = Arrangement.spacedBy(8.dp)
                                    ) {
                                        Text(
                                            text = stringResource(shellState.activeDestination.labelRes),
                                            style = MaterialTheme.typography.headlineSmall,
                                            fontWeight = FontWeight.ExtraBold,
                                            maxLines = 1,
                                            overflow = TextOverflow.Ellipsis
                                        )
                                        if (!isRailExpanded) {
                                            Text(
                                                text = "· ${stringResource(R.string.app_name)}",
                                                style = MaterialTheme.typography.labelMedium,
                                                color = MaterialTheme.colorScheme.primary,
                                                maxLines = 1
                                            )
                                        }
                                        FoldablePostureChip(posture = foldableState.posture)
                                    }
                                    Text(
                                        text = stringResource(R.string.app_subtitle),
                                        style = MaterialTheme.typography.bodySmall,
                                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis
                                    )
                                }

                                if (foldableState.posture == FoldPosture.EXPANDED_LARGE) {
                                    DesktopShortcutBar(
                                        onShortcut = { shellViewModel.dispatchShortcut(it) }
                                    )
                                }

                                LanguageFlagDropdown(
                                    currentLanguage = shellState.currentLanguage,
                                    expanded = shellState.showLanguageDialog,
                                    onExpandedChange = { shellViewModel.setLanguageDialogVisible(it) },
                                    onSelectLanguage = { shellViewModel.applyAppLanguage(it) }
                                )
                            }

                            ActiveFeatureWorkspace(
                                destination = shellState.activeDestination,
                                foldableState = foldableState,
                                quickLaunchAction = shellState.quickLaunchRequest,
                                onConsumedQuickLaunch = { shellViewModel.consumeQuickLaunch() },
                                onNavigate = { shellViewModel.selectDestination(it) },
                                onRegisterSubBackHandler = { subScreenBackHandler = it },
                                shortcutEvents = shellViewModel.shortcutEvents,
                                archiveViewModel = archiveViewModel,
                                imageStudioViewModel = imageStudioViewModel,
                                fileBrowserViewModel = fileBrowserViewModel,
                                modifier = Modifier.weight(1f)
                            )
                        }
                    }
                }
            }
        }
    }

    if (shellState.showUpdateDialog) {
        AppUpdateDialog(
            currentVersion = shellState.currentVersionName,
            autoCheckEnabled = shellState.autoCheckUpdates,
            includeBetaEnabled = shellState.includeBetaUpdates,
            isChecking = shellState.isCheckingUpdate,
            lastResult = shellState.updateCheckResult,
            onToggleAutoCheck = { shellViewModel.setAutoCheckUpdates(it) },
            onToggleIncludeBeta = { shellViewModel.setIncludeBetaUpdates(it) },
            onCheckNow = { shellViewModel.checkForUpdatesManually() },
            onInstallUpdate = { result ->
                (context as? Activity)?.let { activity ->
                    shellViewModel.launchAvailableUpdate(activity, result)
                }
            },
            onDismiss = { shellViewModel.setUpdateDialogVisible(false) }
        )
    }
}

/** Subtle status badge surfacing active Foldable Book or Tabletop posture. */
@Composable
private fun FoldablePostureChip(posture: FoldPosture) {
    val label = when (posture) {
        FoldPosture.BOOK_POSTURE -> "Book Fold"
        FoldPosture.TABLETOP_POSTURE -> "Tabletop"
        else -> return
    }
    Surface(
        shape = CircleShape,
        color = MaterialTheme.colorScheme.tertiaryContainer,
        contentColor = MaterialTheme.colorScheme.onTertiaryContainer
    ) {
        Row(
            modifier = Modifier.padding(horizontal = 10.dp, vertical = 4.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(4.dp)
        ) {
            Icon(
                imageVector = Icons.Rounded.DevicesFold,
                contentDescription = null,
                modifier = Modifier.size(14.dp)
            )
            Text(
                text = label,
                style = MaterialTheme.typography.labelSmall,
                fontWeight = FontWeight.Bold
            )
        }
    }
}

@Composable
private fun DesktopShortcutBar(
    onShortcut: (ShortcutAction) -> Unit,
    modifier: Modifier = Modifier
) {
    val rawHint = stringResource(R.string.shortcuts_hint)
    val actions = listOf(
        ShortcutAction.OPEN,
        ShortcutAction.SELECT_ALL,
        ShortcutAction.DELETE_SELECTED,
        ShortcutAction.ESCAPE
    )
    val labels = remember(rawHint) { rawHint.split(" • ") }

    Surface(
        shape = CircleShape,
        color = MaterialTheme.colorScheme.surfaceContainerHigh,
        modifier = modifier
    ) {
        Row(
            modifier = Modifier.padding(horizontal = 10.dp, vertical = 4.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(2.dp)
        ) {
            Icon(
                imageVector = Icons.Outlined.Keyboard,
                contentDescription = null,
                modifier = Modifier
                    .padding(start = 4.dp, end = 4.dp)
                    .size(16.dp),
                tint = MaterialTheme.colorScheme.onSurfaceVariant
            )
            if (labels.size == actions.size) {
                labels.forEachIndexed { index, segmentLabel ->
                    ShortcutSegmentButton(
                        label = segmentLabel,
                        onClick = { onShortcut(actions[index]) }
                    )
                    if (index < labels.lastIndex) {
                        Text(
                            text = "•",
                            style = MaterialTheme.typography.labelSmall,
                            color = MaterialTheme.colorScheme.outline
                        )
                    }
                }
            } else {
                ShortcutSegmentButton(
                    label = rawHint,
                    onClick = { onShortcut(ShortcutAction.OPEN) }
                )
            }
        }
    }
}

@Composable
private fun ShortcutSegmentButton(
    label: String,
    onClick: () -> Unit
) {
    val (hoverSource, isHovered) = rememberArcHoverState()
    Surface(
        onClick = onClick,
        shape = CircleShape,
        color = if (isHovered) {
            MaterialTheme.colorScheme.secondaryContainer
        } else {
            Color.Transparent
        },
        modifier = Modifier
            .arcHoverable(hoverSource)
            .pointerHoverIcon(PointerIcon.Hand)
    ) {
        Text(
            text = label,
            style = MaterialTheme.typography.labelSmall,
            color = if (isHovered) {
                MaterialTheme.colorScheme.onSecondaryContainer
            } else {
                MaterialTheme.colorScheme.onSurfaceVariant
            },
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
            modifier = Modifier.padding(horizontal = 7.dp, vertical = 4.dp)
        )
    }
}

@Composable
private fun ShellBackButton(onClick: () -> Unit) {
    FilledTonalIconButton(
        onClick = onClick,
        shape = RoundedCornerShape(14.dp),
        colors = IconButtonDefaults.filledTonalIconButtonColors(
            containerColor = MaterialTheme.colorScheme.surfaceContainerHigh,
            contentColor = MaterialTheme.colorScheme.onSurface
        ),
        modifier = Modifier.size(38.dp)
    ) {
        Icon(
            imageVector = Icons.AutoMirrored.Rounded.ArrowBack,
            contentDescription = stringResource(R.string.action_back),
            modifier = Modifier.size(20.dp)
        )
    }
}

@Composable
fun ArcImageLogo(size: Dp, modifier: Modifier = Modifier) {
    Image(
        painter = painterResource(R.drawable.ic_arcimage_logo),
        contentDescription = null,
        modifier = modifier.size(size)
    )
}

@Composable
private fun UpdateStatusButton(
    hasUpdate: Boolean,
    onClick: () -> Unit
) {
    Box {
        IconButton(onClick = onClick) {
            Icon(
                imageVector = Icons.Rounded.SystemUpdateAlt,
                contentDescription = stringResource(R.string.action_updates),
                tint = if (hasUpdate) {
                    MaterialTheme.colorScheme.primary
                } else {
                    MaterialTheme.colorScheme.onSurfaceVariant
                }
            )
        }
        if (hasUpdate) {
            Box(
                modifier = Modifier
                    .align(Alignment.TopEnd)
                    .padding(top = 8.dp, end = 8.dp)
                    .size(8.dp)
                    .clip(CircleShape)
                    .background(MaterialTheme.colorScheme.primary)
            )
        }
    }
}

@Composable
private fun ActiveFeatureWorkspace(
    destination: AppDestination,
    foldableState: FoldableLayoutState,
    quickLaunchAction: QuickLaunchAction?,
    onConsumedQuickLaunch: () -> Unit,
    onNavigate: (AppDestination) -> Unit,
    onRegisterSubBackHandler: (((() -> Boolean)?) -> Unit),
    shortcutEvents: Flow<ShortcutAction>,
    archiveViewModel: ArchiveViewModel,
    imageStudioViewModel: ImageStudioViewModel,
    fileBrowserViewModel: FileBrowserViewModel,
    modifier: Modifier = Modifier
) {
    val context = LocalContext.current
    val effectsSpec = ArcExpressiveMotion.fastEffectsSpec<Float>()

    AnimatedContent(
        targetState = destination,
        transitionSpec = {
            fadeIn(animationSpec = effectsSpec) togetherWith fadeOut(animationSpec = effectsSpec)
        },
        label = "workspaceDestinationTransition",
        modifier = modifier
    ) { activeDest ->
        when (activeDest) {
            AppDestination.FILES -> {
                FileBrowserScreen(
                    viewModel = fileBrowserViewModel,
                    foldableState = foldableState,
                    onOpenArchive = { uri ->
                        archiveViewModel.openArchiveForInspection(uri)
                        onNavigate(AppDestination.ARCHIVE_MANAGER)
                    },
                    onOpenImages = { uris ->
                        if (uris.isNotEmpty()) {
                            imageStudioViewModel.addImages(uris)
                            onNavigate(AppDestination.IMAGE_STUDIO)
                        }
                    },
                    onCompress = { uris ->
                        if (uris.isNotEmpty()) {
                            archiveViewModel.prepareCompressionFromFiles(uris)
                            onNavigate(AppDestination.ARCHIVE_MANAGER)
                        }
                    },
                    onOpenDocuments = { uris ->
                        if (uris.isNotEmpty()) {
                            val allImages = uris.all { uri: Uri ->
                                val name = DocumentUriHelper.resolveDisplayName(context, uri)
                                val mime = DocumentUriHelper.resolveMimeType(context, uri)
                                ImageFormat.isSupportedImage(name, mime) &&
                                    ArchiveFormat.detectFromFileName(name, mime) == null
                            }
                            if (allImages) {
                                imageStudioViewModel.addImages(uris)
                                onNavigate(AppDestination.IMAGE_STUDIO)
                            } else {
                                archiveViewModel.handleDroppedOrSharedArchiveUris(uris)
                                onNavigate(AppDestination.ARCHIVE_MANAGER)
                            }
                        }
                    },
                    shortcutEvents = shortcutEvents,
                    modifier = Modifier.fillMaxSize()
                )
            }

            AppDestination.ARCHIVE_MANAGER -> {
                ArchiveManagerScreen(
                    viewModel = archiveViewModel,
                    foldableState = foldableState,
                    triggerOpenArchivePicker = quickLaunchAction == QuickLaunchAction.OPEN_ARCHIVE_PICKER,
                    onConsumedQuickLaunch = onConsumedQuickLaunch,
                    shortcutEvents = shortcutEvents,
                    modifier = Modifier.fillMaxSize()
                )
            }

            AppDestination.IMAGE_STUDIO -> {
                ImageStudioScreen(
                    viewModel = imageStudioViewModel,
                    foldableState = foldableState,
                    triggerOpenImagePicker = quickLaunchAction == QuickLaunchAction.OPEN_IMAGE_PICKER,
                    onConsumedQuickLaunch = onConsumedQuickLaunch,
                    onRegisterSubBackHandler = onRegisterSubBackHandler,
                    shortcutEvents = shortcutEvents,
                    modifier = Modifier.fillMaxSize()
                )
            }
        }
    }
}

private fun destinationIcon(destination: AppDestination, selected: Boolean) = when (destination) {
    AppDestination.FILES -> if (selected) Icons.Rounded.Folder else Icons.Outlined.Folder
    AppDestination.ARCHIVE_MANAGER -> if (selected) Icons.Rounded.FolderZip else Icons.Outlined.FolderZip
    AppDestination.IMAGE_STUDIO -> if (selected) {
        Icons.Rounded.PhotoSizeSelectLarge
    } else {
        Icons.Outlined.PhotoSizeSelectLarge
    }
}

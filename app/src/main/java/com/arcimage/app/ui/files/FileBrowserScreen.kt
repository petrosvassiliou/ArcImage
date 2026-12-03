package com.arcimage.app.ui.files

import android.Manifest
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.ArrowUpward
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.ChevronRight
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Compress
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material.icons.rounded.Description
import androidx.compose.material.icons.rounded.Download
import androidx.compose.material.icons.rounded.Folder
import androidx.compose.material.icons.rounded.FolderOpen
import androidx.compose.material.icons.rounded.FolderZip
import androidx.compose.material.icons.rounded.GridView
import androidx.compose.material.icons.rounded.Image
import androidx.compose.material.icons.rounded.MoreVert
import androidx.compose.material.icons.rounded.PhoneAndroid
import androidx.compose.material.icons.rounded.Photo
import androidx.compose.material.icons.rounded.PhotoCamera
import androidx.compose.material.icons.rounded.PhotoSizeSelectLarge
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.SdCard
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material.icons.rounded.Share
import androidx.compose.material.icons.rounded.SwapVert
import androidx.compose.material.icons.rounded.ViewAgenda
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.AssistChip
import androidx.compose.material3.AssistChipDefaults
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Checkbox
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.FilledTonalIconButton
import androidx.compose.material3.FilterChip
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.LifecycleResumeEffect
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import coil.compose.AsyncImage
import coil.request.ImageRequest
import com.arcimage.app.R
import com.arcimage.app.data.files.DeviceFileEntry
import com.arcimage.app.data.files.DeviceFileRepository
import com.arcimage.app.data.files.FileKind
import com.arcimage.app.data.files.FileSortOrder
import com.arcimage.app.data.files.QuickFolder
import com.arcimage.app.model.FileSizeFormatter
import com.arcimage.app.ui.adaptive.FoldableLayoutState
import com.arcimage.app.ui.adaptive.rememberFoldableLayoutState
import com.arcimage.app.ui.components.DropZoneOverlay
import com.arcimage.app.ui.components.FloatingActionPill
import com.arcimage.app.ui.components.PillSearchField
import com.arcimage.app.ui.components.openFileWithSystemApp
import com.arcimage.app.ui.components.shareOutputUri
import com.arcimage.app.ui.theme.ArcExpressiveHeroGradient
import com.arcimage.app.ui.theme.ArcExpressiveMotion
import com.arcimage.app.ui.util.arcFileDropTarget
import com.arcimage.app.ui.util.arcHoverable
import com.arcimage.app.ui.util.arcPointerContextActions
import com.arcimage.app.ui.util.rememberArcHoverState
import com.arcimage.app.ui.viewmodel.FileBrowserUiState
import com.arcimage.app.ui.viewmodel.FileBrowserViewModel
import com.arcimage.app.ui.viewmodel.ShortcutAction
import java.io.File
import java.text.DateFormat
import java.util.Date
import kotlinx.coroutines.flow.Flow

/**
 * Material 3 Expressive File Browser optimized for Android Phones & Foldables:
 * - Compact Phones: thumb-friendly quick chips, sculpted path bar, morphing squircle grid/list, floating selection capsule.
 * - Unfolded & Book Posture Foldables: hinge-aware dual-pane browser with a live File & Folder Inspector right pane.
 * - Tabletop Posture Foldables: visual file grid above the horizontal crease, navigation & batch controls below.
 */
@Composable
fun FileBrowserScreen(
    viewModel: FileBrowserViewModel,
    onOpenArchive: (Uri) -> Unit,
    onOpenImages: (List<Uri>) -> Unit,
    onCompress: (List<Uri>) -> Unit,
    onOpenDocuments: (List<Uri>) -> Unit,
    foldableState: FoldableLayoutState = rememberFoldableLayoutState(),
    shortcutEvents: Flow<ShortcutAction>? = null,
    modifier: Modifier = Modifier
) {
    val state by viewModel.uiState.collectAsStateWithLifecycle()
    val context = LocalContext.current
    val haptics = LocalHapticFeedback.current
    var dropHover by remember { mutableStateOf(false) }
    var pendingDeletePaths by remember { mutableStateOf<Set<String>>(emptySet()) }
    var inspectedPath by rememberSaveable { mutableStateOf<String?>(null) }

    LifecycleResumeEffect(Unit) {
        viewModel.refreshAccess()
        onPauseOrDispose { }
    }

    val legacyPermissionLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.RequestPermission()
    ) { viewModel.refreshAccess() }

    val documentsLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.OpenMultipleDocuments()
    ) { uris -> if (uris.isNotEmpty()) onOpenDocuments(uris) }

    val requestAccess: () -> Unit = {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val appSpecific = Intent(
                Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION,
                Uri.parse("package:${context.packageName}")
            )
            runCatching { context.startActivity(appSpecific) }.onFailure {
                runCatching {
                    context.startActivity(Intent(Settings.ACTION_MANAGE_ALL_FILES_ACCESS_PERMISSION))
                }
            }
        } else {
            legacyPermissionLauncher.launch(Manifest.permission.READ_EXTERNAL_STORAGE)
        }
    }

    LaunchedEffect(shortcutEvents) {
        shortcutEvents?.collect { action ->
            val current = viewModel.uiState.value
            when (action) {
                ShortcutAction.OPEN -> documentsLauncher.launch(arrayOf("*/*"))
                ShortcutAction.SELECT_ALL -> {
                    if (current.hasStorageAccess) viewModel.selectAll()
                }
                ShortcutAction.DELETE_SELECTED -> {
                    if (current.hasStorageAccess && current.selectedPaths.isNotEmpty()) {
                        pendingDeletePaths = current.selectedPaths
                    }
                }
                ShortcutAction.ESCAPE -> {
                    when {
                        pendingDeletePaths.isNotEmpty() -> pendingDeletePaths = emptySet()
                        current.selectedPaths.isNotEmpty() -> viewModel.clearSelection()
                        current.searchQuery.isNotEmpty() -> viewModel.setSearchQuery("")
                    }
                }
                ShortcutAction.NAVIGATE_UP -> {
                    if (current.hasStorageAccess && pendingDeletePaths.isEmpty()) {
                        viewModel.navigateUp()
                    }
                }
            }
        }
    }

    BackHandler(enabled = state.selectedPaths.isNotEmpty() || state.canNavigateUp) {
        if (state.selectedPaths.isNotEmpty()) viewModel.clearSelection() else viewModel.navigateUp()
    }

    val openEntry: (DeviceFileEntry) -> Unit = { entry ->
        inspectedPath = entry.path
        when (entry.kind) {
            FileKind.FOLDER -> viewModel.openDirectory(entry.path)
            FileKind.ARCHIVE -> onOpenArchive(Uri.fromFile(File(entry.path)))
            FileKind.IMAGE -> onOpenImages(listOf(Uri.fromFile(File(entry.path))))
            FileKind.OTHER -> {
                if (!openFileWithSystemApp(context, File(entry.path))) {
                    viewModel.toggleSelection(entry.path)
                }
            }
        }
    }

    val onEntryClick: (DeviceFileEntry) -> Unit = { entry ->
        inspectedPath = entry.path
        if (state.selectedPaths.isNotEmpty()) {
            haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
            viewModel.toggleSelection(entry.path)
        } else {
            openEntry(entry)
        }
    }

    val inspectedEntry = remember(state.visibleEntries, state.selectedPaths, inspectedPath) {
        val target = inspectedPath ?: state.selectedPaths.lastOrNull()
        state.visibleEntries.firstOrNull { it.path == target }
            ?: state.selectedEntries.firstOrNull()
    }

    Box(
        modifier = modifier
            .fillMaxSize()
            .arcFileDropTarget(
                onHoverChanged = { dropHover = it },
                onUrisDropped = onOpenDocuments
            )
    ) {
        if (!state.hasStorageAccess) {
            PermissionOnboarding(
                onGrantAccess = requestAccess,
                onOpenDocuments = { documentsLauncher.launch(arrayOf("*/*")) }
            )
        } else if (foldableState.isTabletopPosture) {
            // =====================================================================
            // FOLDABLE TABLETOP POSTURE:
            // Visual file grid above the horizontal crease; tactile controls below
            // =====================================================================
            Column(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(horizontal = 16.dp, vertical = 8.dp),
                verticalArrangement = Arrangement.spacedBy(foldableState.hingeGutterHeight)
            ) {
                FileListContainer(
                    state = state,
                    inspectedPath = inspectedEntry?.path,
                    onEntryClick = onEntryClick,
                    onOpenEntry = openEntry,
                    onInspectEntry = { inspectedPath = it.path },
                    onToggleSelection = viewModel::toggleSelection,
                    onCompressEntry = { onCompress(listOf(Uri.fromFile(File(it.path)))) },
                    onDeleteEntry = { entry -> pendingDeletePaths = setOf(entry.path) },
                    modifier = Modifier.weight(1f)
                )

                Surface(
                    shape = MaterialTheme.shapes.extraLarge,
                    color = MaterialTheme.colorScheme.surfaceContainerLow,
                    modifier = Modifier
                        .weight(0.85f)
                        .fillMaxWidth()
                ) {
                    Column(
                        modifier = Modifier
                            .fillMaxSize()
                            .padding(16.dp),
                        verticalArrangement = Arrangement.spacedBy(10.dp)
                    ) {
                        LocationChips(
                            state = state,
                            onOpenRoot = viewModel::openRoot,
                            onOpenQuickFolder = viewModel::openQuickFolder
                        )
                        PathToolbar(
                            state = state,
                            onNavigateUp = { viewModel.navigateUp() },
                            onOpenDirectory = viewModel::openDirectory,
                            onSortSelected = viewModel::setSortOrder,
                            onToggleGrid = { viewModel.setGridView(!state.gridView) },
                            onRefresh = viewModel::refresh
                        )
                        PillSearchField(
                            query = state.searchQuery,
                            onQueryChange = viewModel::setSearchQuery,
                            placeholder = stringResource(R.string.files_search_hint),
                            clearDescription = stringResource(R.string.action_clear_selection)
                        )
                        Spacer(Modifier.weight(1f))
                        SelectionBar(
                            state = state,
                            onClear = viewModel::clearSelection,
                            onDeleteSelected = {
                                if (state.selectedPaths.isNotEmpty()) {
                                    pendingDeletePaths = state.selectedPaths
                                }
                            },
                            onCompress = {
                                onCompress(state.selectedEntries.map { Uri.fromFile(File(it.path)) })
                                viewModel.clearSelection()
                            },
                            onEditImages = {
                                onOpenImages(
                                    state.selectedEntries
                                        .filter { it.kind == FileKind.IMAGE }
                                        .map { Uri.fromFile(File(it.path)) }
                                )
                                viewModel.clearSelection()
                            }
                        )
                    }
                }
            }
        } else if (foldableState.supportsDualPane) {
            // =====================================================================
            // UNFOLDED FOLDABLES, BOOK POSTURE & LARGE DISPLAYS:
            // Hinge-aware two-pane File Browser + Live File/Folder Inspector
            // =====================================================================
            Row(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(horizontal = 16.dp, vertical = 8.dp),
                horizontalArrangement = Arrangement.spacedBy(foldableState.hingeGutterWidth)
            ) {
                Column(
                    modifier = Modifier
                        .weight(if (foldableState.isBookPosture) 0.52f else 0.64f)
                        .fillMaxHeight(),
                    verticalArrangement = Arrangement.spacedBy(10.dp)
                ) {
                    LocationChips(
                        state = state,
                        onOpenRoot = viewModel::openRoot,
                        onOpenQuickFolder = viewModel::openQuickFolder
                    )

                    PathToolbar(
                        state = state,
                        onNavigateUp = { viewModel.navigateUp() },
                        onOpenDirectory = viewModel::openDirectory,
                        onSortSelected = viewModel::setSortOrder,
                        onToggleGrid = { viewModel.setGridView(!state.gridView) },
                        onRefresh = viewModel::refresh
                    )

                    PillSearchField(
                        query = state.searchQuery,
                        onQueryChange = viewModel::setSearchQuery,
                        placeholder = stringResource(R.string.files_search_hint),
                        clearDescription = stringResource(R.string.action_clear_selection)
                    )

                    Box(modifier = Modifier.weight(1f).fillMaxWidth()) {
                        FileListContainer(
                            state = state,
                            inspectedPath = inspectedEntry?.path,
                            onEntryClick = { entry ->
                                inspectedPath = entry.path
                                if (state.selectedPaths.isNotEmpty()) {
                                    viewModel.toggleSelection(entry.path)
                                } else if (entry.kind == FileKind.FOLDER) {
                                    viewModel.openDirectory(entry.path)
                                }
                            },
                            onOpenEntry = openEntry,
                            onInspectEntry = { inspectedPath = it.path },
                            onToggleSelection = viewModel::toggleSelection,
                            onCompressEntry = { onCompress(listOf(Uri.fromFile(File(it.path)))) },
                            onDeleteEntry = { entry -> pendingDeletePaths = setOf(entry.path) },
                            modifier = Modifier.fillMaxSize()
                        )

                        SelectionBar(
                            state = state,
                            onClear = viewModel::clearSelection,
                            onDeleteSelected = {
                                if (state.selectedPaths.isNotEmpty()) {
                                    pendingDeletePaths = state.selectedPaths
                                }
                            },
                            onCompress = {
                                onCompress(state.selectedEntries.map { Uri.fromFile(File(it.path)) })
                                viewModel.clearSelection()
                            },
                            onEditImages = {
                                onOpenImages(
                                    state.selectedEntries
                                        .filter { it.kind == FileKind.IMAGE }
                                        .map { Uri.fromFile(File(it.path)) }
                                )
                                viewModel.clearSelection()
                            },
                            modifier = Modifier
                                .align(Alignment.BottomCenter)
                                .padding(12.dp)
                        )
                    }
                }

                FoldableFileInspectorPane(
                    state = state,
                    inspectedEntry = inspectedEntry,
                    onOpenEntry = openEntry,
                    onCompressEntries = { entries ->
                        onCompress(entries.map { Uri.fromFile(File(it.path)) })
                    },
                    onEditImages = { entries ->
                        onOpenImages(
                            entries.filter { it.kind == FileKind.IMAGE }
                                .map { Uri.fromFile(File(it.path)) }
                        )
                    },
                    onDeleteEntries = { entries ->
                        pendingDeletePaths = entries.map { it.path }.toSet()
                    },
                    modifier = Modifier
                        .weight(if (foldableState.isBookPosture) 0.48f else 0.36f)
                        .fillMaxHeight()
                )
            }
        } else {
            // =====================================================================
            // COMPACT PHONES:
            // Expressive single-column browser with floating bottom selection toolbar
            // =====================================================================
            Column(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(horizontal = 16.dp)
                    .padding(top = 6.dp, bottom = 6.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                LocationChips(
                    state = state,
                    onOpenRoot = viewModel::openRoot,
                    onOpenQuickFolder = viewModel::openQuickFolder
                )

                PathToolbar(
                    state = state,
                    onNavigateUp = { viewModel.navigateUp() },
                    onOpenDirectory = viewModel::openDirectory,
                    onSortSelected = viewModel::setSortOrder,
                    onToggleGrid = { viewModel.setGridView(!state.gridView) },
                    onRefresh = viewModel::refresh
                )

                PillSearchField(
                    query = state.searchQuery,
                    onQueryChange = viewModel::setSearchQuery,
                    placeholder = stringResource(R.string.files_search_hint),
                    clearDescription = stringResource(R.string.action_clear_selection)
                )

                Box(modifier = Modifier.weight(1f).fillMaxWidth()) {
                    FileListContainer(
                        state = state,
                        inspectedPath = null,
                        onEntryClick = onEntryClick,
                        onOpenEntry = openEntry,
                        onInspectEntry = { inspectedPath = it.path },
                        onToggleSelection = viewModel::toggleSelection,
                        onCompressEntry = { onCompress(listOf(Uri.fromFile(File(it.path)))) },
                        onDeleteEntry = { entry -> pendingDeletePaths = setOf(entry.path) },
                        modifier = Modifier.fillMaxSize()
                    )

                    SelectionBar(
                        state = state,
                        onClear = viewModel::clearSelection,
                        onDeleteSelected = {
                            if (state.selectedPaths.isNotEmpty()) {
                                pendingDeletePaths = state.selectedPaths
                            }
                        },
                        onCompress = {
                            onCompress(state.selectedEntries.map { Uri.fromFile(File(it.path)) })
                            viewModel.clearSelection()
                        },
                        onEditImages = {
                            onOpenImages(
                                state.selectedEntries
                                    .filter { it.kind == FileKind.IMAGE }
                                    .map { Uri.fromFile(File(it.path)) }
                            )
                            viewModel.clearSelection()
                        },
                        modifier = Modifier
                            .align(Alignment.BottomCenter)
                            .padding(12.dp)
                    )
                }
            }
        }

        DropZoneOverlay(visible = dropHover)
    }

    if (pendingDeletePaths.isNotEmpty()) {
        AlertDialog(
            onDismissRequest = { pendingDeletePaths = emptySet() },
            shape = MaterialTheme.shapes.extraLarge,
            icon = {
                Icon(
                    imageVector = Icons.Rounded.DeleteOutline,
                    contentDescription = null,
                    tint = MaterialTheme.colorScheme.error
                )
            },
            title = { Text(stringResource(R.string.files_delete_title)) },
            text = { Text(stringResource(R.string.files_delete_confirm, pendingDeletePaths.size)) },
            confirmButton = {
                Button(
                    onClick = {
                        val targets = pendingDeletePaths
                        pendingDeletePaths = emptySet()
                        viewModel.deletePaths(targets)
                    },
                    shape = CircleShape,
                    colors = ButtonDefaults.buttonColors(
                        containerColor = MaterialTheme.colorScheme.error,
                        contentColor = MaterialTheme.colorScheme.onError
                    )
                ) {
                    Text(stringResource(R.string.files_action_delete))
                }
            },
            dismissButton = {
                TextButton(onClick = { pendingDeletePaths = emptySet() }) {
                    Text(stringResource(R.string.action_cancel))
                }
            }
        )
    }
}

/**
 * Right-hand Inspector Pane on Unfolded Foldables, Book Posture, and Tablets:
 * surfaces a large live image preview or kind hero badge, metadata stats, and native M3 actions.
 */
@Composable
private fun FoldableFileInspectorPane(
    state: FileBrowserUiState,
    inspectedEntry: DeviceFileEntry?,
    onOpenEntry: (DeviceFileEntry) -> Unit,
    onCompressEntries: (List<DeviceFileEntry>) -> Unit,
    onEditImages: (List<DeviceFileEntry>) -> Unit,
    onDeleteEntries: (List<DeviceFileEntry>) -> Unit,
    modifier: Modifier = Modifier
) {
    val context = LocalContext.current
    Surface(
        shape = MaterialTheme.shapes.extraLarge,
        color = MaterialTheme.colorScheme.surfaceContainerLow,
        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.35f)),
        modifier = modifier
    ) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .verticalScroll(rememberScrollState())
                .padding(18.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            Text(
                text = stringResource(R.string.action_inspect),
                style = MaterialTheme.typography.titleMedium,
                fontWeight = FontWeight.Bold
            )

            if (inspectedEntry != null) {
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .aspectRatio(1.45f)
                        .clip(MaterialTheme.shapes.large)
                        .background(MaterialTheme.colorScheme.surfaceContainerHighest),
                    contentAlignment = Alignment.Center
                ) {
                    FileThumbnail(entry = inspectedEntry, size = null)
                }

                Text(
                    text = inspectedEntry.name,
                    style = MaterialTheme.typography.titleLarge,
                    fontWeight = FontWeight.Bold,
                    maxLines = 2,
                    overflow = TextOverflow.Ellipsis
                )

                Text(
                    text = entrySubtitle(inspectedEntry),
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )

                Surface(
                    shape = MaterialTheme.shapes.medium,
                    color = MaterialTheme.colorScheme.surfaceContainer
                ) {
                    Text(
                        text = inspectedEntry.path,
                        style = MaterialTheme.typography.labelSmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                        maxLines = 3,
                        overflow = TextOverflow.Ellipsis,
                        modifier = Modifier.padding(12.dp).fillMaxWidth()
                    )
                }

                HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.4f))

                Button(
                    onClick = { onOpenEntry(inspectedEntry) },
                    shape = CircleShape,
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Icon(kindIcon(inspectedEntry.kind), contentDescription = null, modifier = Modifier.size(18.dp))
                    Spacer(Modifier.width(8.dp))
                    Text(
                        stringResource(
                            when (inspectedEntry.kind) {
                                FileKind.ARCHIVE -> R.string.action_open_archive
                                FileKind.IMAGE -> R.string.action_open_in_studio
                                else -> R.string.action_open_folder
                            }
                        )
                    )
                }

                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    FilledTonalButton(
                        onClick = { onCompressEntries(listOf(inspectedEntry)) },
                        shape = CircleShape,
                        modifier = Modifier.weight(1f)
                    ) {
                        Icon(Icons.Rounded.Compress, contentDescription = null, modifier = Modifier.size(16.dp))
                        Spacer(Modifier.width(6.dp))
                        Text(stringResource(R.string.action_compress_selection), maxLines = 1)
                    }
                    if (!inspectedEntry.isDirectory) {
                        OutlinedButton(
                            onClick = { shareOutputUri(context, Uri.fromFile(File(inspectedEntry.path))) },
                            shape = CircleShape,
                            modifier = Modifier.weight(1f)
                        ) {
                            Icon(Icons.Rounded.Share, contentDescription = null, modifier = Modifier.size(16.dp))
                            Spacer(Modifier.width(6.dp))
                            Text(stringResource(R.string.action_share), maxLines = 1)
                        }
                    }
                }

                if (state.selectedEntries.size > 1 && state.selectedEntries.any { it.kind == FileKind.IMAGE }) {
                    FilledTonalButton(
                        onClick = { onEditImages(state.selectedEntries) },
                        shape = CircleShape,
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        Icon(Icons.Rounded.PhotoSizeSelectLarge, contentDescription = null, modifier = Modifier.size(18.dp))
                        Spacer(Modifier.width(8.dp))
                        Text(stringResource(R.string.action_open_in_studio))
                    }
                }

                TextButton(
                    onClick = { onDeleteEntries(listOf(inspectedEntry)) },
                    colors = ButtonDefaults.textButtonColors(contentColor = MaterialTheme.colorScheme.error),
                    modifier = Modifier.align(Alignment.End)
                ) {
                    Icon(Icons.Rounded.DeleteOutline, contentDescription = null, modifier = Modifier.size(18.dp))
                    Spacer(Modifier.width(6.dp))
                    Text(stringResource(R.string.files_action_delete))
                }
            } else {
                // Current directory summary when no individual item is focused
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(MaterialTheme.shapes.large)
                        .background(ArcExpressiveHeroGradient)
                        .padding(18.dp)
                ) {
                    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Icon(
                            imageVector = Icons.Rounded.FolderOpen,
                            contentDescription = null,
                            tint = Color.White,
                            modifier = Modifier.size(32.dp)
                        )
                        Text(
                            text = state.currentPath?.substringAfterLast('/')?.ifBlank { "/" }
                                ?: stringResource(R.string.files_internal_storage),
                            style = MaterialTheme.typography.titleMedium,
                            fontWeight = FontWeight.Bold,
                            color = Color.White
                        )
                        Text(
                            text = stringResource(R.string.files_items_count, state.visibleEntries.size),
                            style = MaterialTheme.typography.labelMedium,
                            color = Color.White.copy(alpha = 0.88f)
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun PermissionOnboarding(
    onGrantAccess: () -> Unit,
    onOpenDocuments: () -> Unit
) {
    Box(
        modifier = Modifier
            .fillMaxSize()
            .padding(24.dp),
        contentAlignment = Alignment.Center
    ) {
        Surface(
            shape = MaterialTheme.shapes.extraLarge,
            color = MaterialTheme.colorScheme.surfaceContainerLow,
            border = BorderStroke(1.dp, MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.4f)),
            modifier = Modifier.widthIn(max = 520.dp)
        ) {
            Column(
                modifier = Modifier.padding(30.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(16.dp)
            ) {
                Box(
                    modifier = Modifier
                        .size(88.dp)
                        .clip(RoundedCornerShape(28.dp))
                        .background(ArcExpressiveHeroGradient),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(
                        imageVector = Icons.Rounded.FolderOpen,
                        contentDescription = null,
                        tint = Color.White,
                        modifier = Modifier.size(44.dp)
                    )
                }
                Text(
                    text = stringResource(R.string.files_permission_title),
                    style = MaterialTheme.typography.headlineSmall,
                    textAlign = TextAlign.Center
                )
                Text(
                    text = stringResource(R.string.files_permission_desc),
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    textAlign = TextAlign.Center
                )
                Button(
                    onClick = onGrantAccess,
                    shape = CircleShape,
                    contentPadding = PaddingValues(horizontal = 28.dp, vertical = 14.dp),
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Icon(Icons.Rounded.CheckCircle, contentDescription = null, modifier = Modifier.size(18.dp))
                    Spacer(Modifier.width(8.dp))
                    Text(stringResource(R.string.files_grant_access))
                }
                OutlinedButton(
                    onClick = onOpenDocuments,
                    shape = CircleShape,
                    contentPadding = PaddingValues(horizontal = 28.dp, vertical = 14.dp),
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Text(stringResource(R.string.files_open_documents))
                }
                Text(
                    text = stringResource(R.string.files_drop_hint),
                    style = MaterialTheme.typography.labelMedium,
                    color = MaterialTheme.colorScheme.outline,
                    textAlign = TextAlign.Center
                )
            }
        }
    }
}

@Composable
private fun LocationChips(
    state: FileBrowserUiState,
    onOpenRoot: (String) -> Unit,
    onOpenQuickFolder: (QuickFolder) -> Unit
) {
    LazyRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        items(state.roots, key = { "root:" + it.path }) { root ->
            FilterChip(
                selected = state.activeRootPath == root.path,
                onClick = { onOpenRoot(root.path) },
                label = {
                    Text(
                        root.description ?: stringResource(
                            if (root.isPrimary) R.string.files_internal_storage else R.string.files_external_storage
                        )
                    )
                },
                leadingIcon = {
                    Icon(
                        imageVector = if (root.isPrimary) Icons.Rounded.PhoneAndroid else Icons.Rounded.SdCard,
                        contentDescription = null,
                        modifier = Modifier.size(18.dp)
                    )
                },
                shape = CircleShape
            )
        }
        items(QuickFolder.entries, key = { "quick:" + it.name }) { folder ->
            AssistChip(
                onClick = { onOpenQuickFolder(folder) },
                label = { Text(stringResource(quickFolderLabel(folder))) },
                leadingIcon = {
                    Icon(
                        imageVector = quickFolderIcon(folder),
                        contentDescription = null,
                        modifier = Modifier.size(18.dp)
                    )
                },
                shape = CircleShape,
                colors = AssistChipDefaults.assistChipColors(
                    containerColor = MaterialTheme.colorScheme.surfaceContainerLow
                )
            )
        }
    }
}

@Composable
private fun PathToolbar(
    state: FileBrowserUiState,
    onNavigateUp: () -> Unit,
    onOpenDirectory: (String) -> Unit,
    onSortSelected: (FileSortOrder) -> Unit,
    onToggleGrid: () -> Unit,
    onRefresh: () -> Unit
) {
    val root = state.activeRootPath
    val current = state.currentPath
    val rootLabel = state.roots.firstOrNull { it.path == root }?.let { r ->
        r.description ?: stringResource(
            if (r.isPrimary) R.string.files_internal_storage else R.string.files_external_storage
        )
    } ?: stringResource(R.string.files_internal_storage)
    val crumbs = if (root != null && current != null && current.startsWith(root)) {
        DeviceFileRepository.breadcrumbs(root, current)
    } else {
        emptyList()
    }
    val crumbState = rememberLazyListState()
    LaunchedEffect(crumbs.size) {
        if (crumbs.isNotEmpty()) crumbState.animateScrollToItem(crumbs.size)
    }
    var sortMenu by remember { mutableStateOf(false) }

    Surface(
        shape = CircleShape,
        color = MaterialTheme.colorScheme.surfaceContainerHigh
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 6.dp, vertical = 3.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            FilledTonalIconButton(
                onClick = onNavigateUp,
                enabled = state.canNavigateUp,
                modifier = Modifier.size(36.dp)
            ) {
                Icon(
                    Icons.Rounded.ArrowUpward,
                    contentDescription = stringResource(R.string.files_navigate_up),
                    modifier = Modifier.size(18.dp)
                )
            }
            LazyRow(
                state = crumbState,
                modifier = Modifier.weight(1f).padding(horizontal = 4.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                item(key = "crumb-root") {
                    Crumb(
                        label = rootLabel,
                        isLast = crumbs.isEmpty(),
                        onClick = { root?.let(onOpenDirectory) }
                    )
                }
                itemsIndexed(crumbs, key = { _, c -> c.second }) { index, (name, path) ->
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(
                            imageVector = Icons.Rounded.ChevronRight,
                            contentDescription = null,
                            tint = MaterialTheme.colorScheme.outline,
                            modifier = Modifier.size(18.dp)
                        )
                        Crumb(label = name, isLast = index == crumbs.lastIndex, onClick = { onOpenDirectory(path) })
                    }
                }
            }
            Box {
                IconButton(onClick = { sortMenu = true }, modifier = Modifier.size(38.dp)) {
                    Icon(Icons.Rounded.SwapVert, contentDescription = stringResource(R.string.files_sort))
                }
                DropdownMenu(
                    expanded = sortMenu,
                    onDismissRequest = { sortMenu = false },
                    shape = MaterialTheme.shapes.medium
                ) {
                    FileSortOrder.entries.forEach { order ->
                        DropdownMenuItem(
                            text = { Text(stringResource(sortLabel(order))) },
                            leadingIcon = {
                                RadioButton(selected = state.sortOrder == order, onClick = null)
                            },
                            onClick = {
                                sortMenu = false
                                onSortSelected(order)
                            }
                        )
                    }
                }
            }
            IconButton(onClick = onToggleGrid, modifier = Modifier.size(38.dp)) {
                Icon(
                    imageVector = if (state.gridView) Icons.Rounded.ViewAgenda else Icons.Rounded.GridView,
                    contentDescription = stringResource(
                        if (state.gridView) R.string.files_view_list else R.string.files_view_grid
                    )
                )
            }
            IconButton(onClick = onRefresh, modifier = Modifier.size(38.dp)) {
                Icon(Icons.Rounded.Refresh, contentDescription = stringResource(R.string.files_refresh))
            }
        }
    }
}

@Composable
private fun Crumb(label: String, isLast: Boolean, onClick: () -> Unit) {
    Surface(
        onClick = onClick,
        shape = CircleShape,
        color = if (isLast) MaterialTheme.colorScheme.secondaryContainer else Color.Transparent,
        contentColor = if (isLast) {
            MaterialTheme.colorScheme.onSecondaryContainer
        } else {
            MaterialTheme.colorScheme.onSurfaceVariant
        }
    ) {
        Text(
            text = label,
            style = MaterialTheme.typography.labelLarge,
            fontWeight = if (isLast) FontWeight.Bold else FontWeight.Medium,
            maxLines = 1,
            modifier = Modifier.padding(horizontal = 10.dp, vertical = 6.dp)
        )
    }
}

@Composable
private fun FileListContainer(
    state: FileBrowserUiState,
    inspectedPath: String?,
    onEntryClick: (DeviceFileEntry) -> Unit,
    onOpenEntry: (DeviceFileEntry) -> Unit,
    onInspectEntry: (DeviceFileEntry) -> Unit,
    onToggleSelection: (String) -> Unit,
    onCompressEntry: (DeviceFileEntry) -> Unit,
    onDeleteEntry: (DeviceFileEntry) -> Unit,
    modifier: Modifier = Modifier
) {
    val visible = state.visibleEntries
    val bottomPad = if (state.selectedPaths.isNotEmpty()) 88.dp else 12.dp

    Surface(
        shape = MaterialTheme.shapes.large,
        color = MaterialTheme.colorScheme.surfaceContainerLowest,
        modifier = modifier
            .fillMaxWidth()
            .border(1.dp, MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.42f), MaterialTheme.shapes.large)
    ) {
        Column {
            if (state.isLoading) {
                LinearProgressIndicator(
                    strokeCap = StrokeCap.Round,
                    modifier = Modifier.fillMaxWidth()
                )
            }
            when {
                visible.isEmpty() && !state.isLoading -> EmptyFolderState(
                    isSearch = state.searchQuery.isNotBlank()
                )

                state.gridView -> LazyVerticalGrid(
                    columns = GridCells.Adaptive(minSize = 136.dp),
                    contentPadding = PaddingValues(start = 12.dp, top = 12.dp, end = 12.dp, bottom = bottomPad),
                    horizontalArrangement = Arrangement.spacedBy(10.dp),
                    verticalArrangement = Arrangement.spacedBy(10.dp),
                    modifier = Modifier.fillMaxSize()
                ) {
                    items(visible, key = { it.path }) { entry ->
                        FileGridCard(
                            entry = entry,
                            selected = entry.path in state.selectedPaths,
                            inspected = entry.path == inspectedPath,
                            onClick = { onEntryClick(entry) },
                            onOpen = { onOpenEntry(entry) },
                            onInspect = { onInspectEntry(entry) },
                            onToggleSelection = { onToggleSelection(entry.path) },
                            onCompress = { onCompressEntry(entry) },
                            onDelete = { onDeleteEntry(entry) }
                        )
                    }
                }

                else -> LazyColumn(
                    contentPadding = PaddingValues(start = 8.dp, top = 8.dp, end = 8.dp, bottom = bottomPad),
                    verticalArrangement = Arrangement.spacedBy(4.dp),
                    modifier = Modifier.fillMaxSize()
                ) {
                    items(visible, key = { it.path }) { entry ->
                        FileRow(
                            entry = entry,
                            selected = entry.path in state.selectedPaths,
                            inspected = entry.path == inspectedPath,
                            selectionMode = state.selectedPaths.isNotEmpty(),
                            onClick = { onEntryClick(entry) },
                            onOpen = { onOpenEntry(entry) },
                            onInspect = { onInspectEntry(entry) },
                            onToggleSelection = { onToggleSelection(entry.path) },
                            onCompress = { onCompressEntry(entry) },
                            onDelete = { onDeleteEntry(entry) }
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun FileRow(
    entry: DeviceFileEntry,
    selected: Boolean,
    inspected: Boolean,
    selectionMode: Boolean,
    onClick: () -> Unit,
    onOpen: () -> Unit,
    onInspect: () -> Unit,
    onToggleSelection: () -> Unit,
    onCompress: () -> Unit,
    onDelete: () -> Unit
) {
    val (hoverSource, hovered) = rememberArcHoverState()
    var menuOpen by remember { mutableStateOf(false) }
    val background by animateColorAsState(
        targetValue = when {
            selected -> MaterialTheme.colorScheme.secondaryContainer
            inspected -> MaterialTheme.colorScheme.primaryContainer.copy(alpha = 0.45f)
            hovered -> MaterialTheme.colorScheme.surfaceContainerHigh
            else -> Color.Transparent
        },
        animationSpec = ArcExpressiveMotion.fastEffectsSpec(),
        label = "fileRowBg"
    )
    val radius by animateDpAsState(
        targetValue = if (selected) 24.dp else 18.dp,
        animationSpec = ArcExpressiveMotion.fastSpatialSpec(),
        label = "fileRowRadius"
    )
    Box {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(radius))
                .background(background)
                .arcHoverable(hoverSource)
                .arcPointerContextActions(
                    key = entry.path,
                    onPrimaryClick = onClick,
                    onContextMenuRequested = {
                        onInspect()
                        menuOpen = true
                    }
                )
                .padding(horizontal = 10.dp, vertical = 8.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            FileThumbnail(entry = entry, size = 46.dp)
            Column(modifier = Modifier.weight(1f)) {
                Text(
                    text = entry.name,
                    style = MaterialTheme.typography.titleSmall,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
                Text(
                    text = entrySubtitle(entry),
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    maxLines = 1
                )
            }
            if (selectionMode) {
                Checkbox(checked = selected, onCheckedChange = { onToggleSelection() })
            } else {
                IconButton(
                    onClick = {
                        onInspect()
                        menuOpen = true
                    }
                ) {
                    Icon(
                        imageVector = Icons.Rounded.MoreVert,
                        contentDescription = null,
                        tint = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
            }
        }
        EntryContextMenu(
            expanded = menuOpen,
            entry = entry,
            selected = selected,
            onDismiss = { menuOpen = false },
            onOpen = onOpen,
            onToggleSelection = onToggleSelection,
            onCompress = onCompress,
            onDelete = onDelete
        )
    }
}

@Composable
private fun FileGridCard(
    entry: DeviceFileEntry,
    selected: Boolean,
    inspected: Boolean,
    onClick: () -> Unit,
    onOpen: () -> Unit,
    onInspect: () -> Unit,
    onToggleSelection: () -> Unit,
    onCompress: () -> Unit,
    onDelete: () -> Unit
) {
    val (hoverSource, hovered) = rememberArcHoverState()
    var menuOpen by remember { mutableStateOf(false) }
    val radius by animateDpAsState(
        targetValue = if (selected) 28.dp else 22.dp,
        animationSpec = ArcExpressiveMotion.fastSpatialSpec(),
        label = "fileCardRadius"
    )
    val cardShape = RoundedCornerShape(radius)

    Box {
        Surface(
            shape = cardShape,
            color = when {
                selected -> MaterialTheme.colorScheme.secondaryContainer
                hovered -> MaterialTheme.colorScheme.surfaceContainerHigh
                else -> MaterialTheme.colorScheme.surfaceContainer
            },
            border = if (inspected && !selected) {
                BorderStroke(2.dp, MaterialTheme.colorScheme.primary)
            } else {
                null
            },
            modifier = Modifier
                .fillMaxWidth()
                .arcHoverable(hoverSource)
                .clip(cardShape)
                .arcPointerContextActions(
                    key = entry.path,
                    onPrimaryClick = onClick,
                    onContextMenuRequested = {
                        onInspect()
                        menuOpen = true
                    }
                )
        ) {
            Column(modifier = Modifier.padding(10.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .aspectRatio(1.22f),
                    contentAlignment = Alignment.Center
                ) {
                    FileThumbnail(entry = entry, size = null)
                    if (selected) {
                        Icon(
                            imageVector = Icons.Rounded.CheckCircle,
                            contentDescription = null,
                            tint = MaterialTheme.colorScheme.primary,
                            modifier = Modifier
                                .align(Alignment.TopEnd)
                                .padding(6.dp)
                                .background(MaterialTheme.colorScheme.surface, CircleShape)
                        )
                    } else {
                        IconButton(
                            onClick = {
                                onInspect()
                                menuOpen = true
                            },
                            modifier = Modifier
                                .align(Alignment.TopEnd)
                                .padding(4.dp)
                                .size(30.dp)
                                .background(
                                    MaterialTheme.colorScheme.surface.copy(alpha = 0.82f),
                                    CircleShape
                                )
                        ) {
                            Icon(
                                imageVector = Icons.Rounded.MoreVert,
                                contentDescription = stringResource(R.string.action_inspect),
                                tint = MaterialTheme.colorScheme.onSurfaceVariant,
                                modifier = Modifier.size(18.dp)
                            )
                        }
                    }
                }
                Text(
                    text = entry.name,
                    style = MaterialTheme.typography.labelLarge,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
                Text(
                    text = entrySubtitle(entry),
                    style = MaterialTheme.typography.labelSmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
            }
        }
        EntryContextMenu(
            expanded = menuOpen,
            entry = entry,
            selected = selected,
            onDismiss = { menuOpen = false },
            onOpen = onOpen,
            onToggleSelection = onToggleSelection,
            onCompress = onCompress,
            onDelete = onDelete
        )
    }
}

@Composable
private fun EntryContextMenu(
    expanded: Boolean,
    entry: DeviceFileEntry,
    selected: Boolean,
    onDismiss: () -> Unit,
    onOpen: () -> Unit,
    onToggleSelection: () -> Unit,
    onCompress: () -> Unit,
    onDelete: () -> Unit
) {
    val context = LocalContext.current
    DropdownMenu(
        expanded = expanded,
        onDismissRequest = onDismiss,
        shape = MaterialTheme.shapes.medium
    ) {
        DropdownMenuItem(
            text = {
                Text(
                    stringResource(
                        when (entry.kind) {
                            FileKind.ARCHIVE -> R.string.action_open_archive
                            FileKind.IMAGE -> R.string.action_open_in_studio
                            else -> R.string.action_open_folder
                        }
                    )
                )
            },
            leadingIcon = { Icon(kindIcon(entry.kind), contentDescription = null) },
            onClick = {
                onDismiss()
                onOpen()
            }
        )
        DropdownMenuItem(
            text = { Text(stringResource(if (selected) R.string.action_clear_selection else R.string.action_select)) },
            leadingIcon = { Icon(Icons.Rounded.CheckCircle, contentDescription = null) },
            onClick = {
                onDismiss()
                onToggleSelection()
            }
        )
        DropdownMenuItem(
            text = { Text(stringResource(R.string.action_compress_selection)) },
            leadingIcon = { Icon(Icons.Rounded.Compress, contentDescription = null) },
            onClick = {
                onDismiss()
                onCompress()
            }
        )
        if (!entry.isDirectory) {
            DropdownMenuItem(
                text = { Text(stringResource(R.string.action_share)) },
                leadingIcon = { Icon(Icons.Rounded.Share, contentDescription = null) },
                onClick = {
                    onDismiss()
                    shareOutputUri(context, Uri.fromFile(File(entry.path)))
                }
            )
        }
        DropdownMenuItem(
            text = {
                Text(
                    text = stringResource(R.string.files_action_delete),
                    color = MaterialTheme.colorScheme.error
                )
            },
            leadingIcon = {
                Icon(
                    imageVector = Icons.Rounded.DeleteOutline,
                    contentDescription = null,
                    tint = MaterialTheme.colorScheme.error
                )
            },
            onClick = {
                onDismiss()
                onDelete()
            }
        )
    }
}

@Composable
private fun FileThumbnail(entry: DeviceFileEntry, size: Dp?) {
    val (container, content) = kindColors(entry.kind)
    val shape = if (size == null) MaterialTheme.shapes.medium else RoundedCornerShape(14.dp)
    val boxModifier = (if (size == null) Modifier.fillMaxSize() else Modifier.size(size))
        .clip(shape)
        .background(container)
    Box(modifier = boxModifier, contentAlignment = Alignment.Center) {
        Icon(
            imageVector = kindIcon(entry.kind),
            contentDescription = null,
            tint = content,
            modifier = Modifier.size(if (size == null) 42.dp else 24.dp)
        )
        if (entry.kind == FileKind.IMAGE) {
            val context = LocalContext.current
            AsyncImage(
                model = ImageRequest.Builder(context)
                    .data(File(entry.path))
                    .size(360)
                    .crossfade(true)
                    .build(),
                contentDescription = entry.name,
                contentScale = ContentScale.Crop,
                modifier = Modifier.fillMaxSize()
            )
        }
    }
}

@Composable
private fun EmptyFolderState(isSearch: Boolean) {
    Box(modifier = Modifier.fillMaxSize().padding(32.dp), contentAlignment = Alignment.Center) {
        Column(
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            Box(
                modifier = Modifier
                    .size(76.dp)
                    .clip(RoundedCornerShape(24.dp))
                    .background(MaterialTheme.colorScheme.surfaceContainerHigh),
                contentAlignment = Alignment.Center
            ) {
                Icon(
                    imageVector = if (isSearch) Icons.Rounded.Search else Icons.Rounded.FolderOpen,
                    contentDescription = null,
                    tint = MaterialTheme.colorScheme.onSurfaceVariant,
                    modifier = Modifier.size(36.dp)
                )
            }
            Text(
                text = stringResource(if (isSearch) R.string.files_no_results else R.string.files_empty_folder),
                style = MaterialTheme.typography.titleMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
        }
    }
}

@Composable
private fun SelectionBar(
    state: FileBrowserUiState,
    onClear: () -> Unit,
    onDeleteSelected: () -> Unit,
    onCompress: () -> Unit,
    onEditImages: () -> Unit,
    modifier: Modifier = Modifier
) {
    val count = state.selectedPaths.size
    val hasImages = state.selectedEntries.any { it.kind == FileKind.IMAGE }
    AnimatedVisibility(
        visible = count > 0,
        enter = slideInVertically(ArcExpressiveMotion.defaultSpatialSpec()) { it } +
            fadeIn(ArcExpressiveMotion.fastEffectsSpec()),
        exit = slideOutVertically(ArcExpressiveMotion.fastSpatialSpec()) { it } +
            fadeOut(ArcExpressiveMotion.fastEffectsSpec()),
        modifier = modifier
    ) {
        FloatingActionPill {
            IconButton(onClick = onClear, modifier = Modifier.size(36.dp)) {
                Icon(
                    Icons.Rounded.Close,
                    contentDescription = stringResource(R.string.action_clear_selection)
                )
            }
            Text(
                text = stringResource(R.string.files_selected_count, count),
                style = MaterialTheme.typography.titleSmall,
                modifier = Modifier.weight(1f)
            )
            IconButton(onClick = onDeleteSelected, modifier = Modifier.size(36.dp)) {
                Icon(
                    Icons.Rounded.DeleteOutline,
                    contentDescription = stringResource(R.string.files_action_delete),
                    tint = MaterialTheme.colorScheme.error
                )
            }
            if (hasImages) {
                FilledTonalButton(onClick = onEditImages, shape = CircleShape) {
                    Icon(Icons.Rounded.PhotoSizeSelectLarge, contentDescription = null, modifier = Modifier.size(18.dp))
                    Spacer(Modifier.width(6.dp))
                    Text(stringResource(R.string.action_open_in_studio), maxLines = 1)
                }
            }
            Button(onClick = onCompress, shape = CircleShape) {
                Icon(Icons.Rounded.Compress, contentDescription = null, modifier = Modifier.size(18.dp))
                Spacer(Modifier.width(6.dp))
                Text(stringResource(R.string.action_compress_selection), maxLines = 1)
            }
        }
    }
}

@Composable
private fun entrySubtitle(entry: DeviceFileEntry): String {
    val date = remember(entry.lastModified) {
        DateFormat.getDateInstance(DateFormat.MEDIUM).format(Date(entry.lastModified))
    }
    return if (entry.isDirectory) {
        stringResource(R.string.files_items_count, entry.childCount) + " • " + date
    } else {
        FileSizeFormatter.formatBytes(entry.sizeBytes) + " • " + date
    }
}

@Composable
private fun kindColors(kind: FileKind): Pair<Color, Color> {
    val scheme = MaterialTheme.colorScheme
    return when (kind) {
        FileKind.FOLDER -> scheme.primaryContainer to scheme.onPrimaryContainer
        FileKind.ARCHIVE -> scheme.tertiaryContainer to scheme.onTertiaryContainer
        FileKind.IMAGE -> scheme.secondaryContainer to scheme.onSecondaryContainer
        FileKind.OTHER -> scheme.surfaceContainerHighest to scheme.onSurfaceVariant
    }
}

private fun kindIcon(kind: FileKind): ImageVector = when (kind) {
    FileKind.FOLDER -> Icons.Rounded.Folder
    FileKind.ARCHIVE -> Icons.Rounded.FolderZip
    FileKind.IMAGE -> Icons.Rounded.Image
    FileKind.OTHER -> Icons.Rounded.Description
}

private fun quickFolderLabel(folder: QuickFolder): Int = when (folder) {
    QuickFolder.DOWNLOADS -> R.string.files_quick_downloads
    QuickFolder.CAMERA -> R.string.files_quick_camera
    QuickFolder.PICTURES -> R.string.files_quick_pictures
    QuickFolder.DOCUMENTS -> R.string.files_quick_documents
}

private fun quickFolderIcon(folder: QuickFolder): ImageVector = when (folder) {
    QuickFolder.DOWNLOADS -> Icons.Rounded.Download
    QuickFolder.CAMERA -> Icons.Rounded.PhotoCamera
    QuickFolder.PICTURES -> Icons.Rounded.Photo
    QuickFolder.DOCUMENTS -> Icons.Rounded.Description
}

private fun sortLabel(order: FileSortOrder): Int = when (order) {
    FileSortOrder.NAME -> R.string.files_sort_name
    FileSortOrder.DATE -> R.string.files_sort_date
    FileSortOrder.SIZE -> R.string.files_sort_size
}

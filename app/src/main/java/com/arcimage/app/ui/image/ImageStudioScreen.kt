package com.arcimage.app.ui.image

import android.content.Intent
import android.net.Uri
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.lazy.items as lazyRowItems
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.rounded.AddPhotoAlternate
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material.icons.rounded.DeleteSweep
import androidx.compose.material.icons.rounded.Folder
import androidx.compose.material.icons.rounded.FolderOpen
import androidx.compose.material.icons.rounded.History
import androidx.compose.material.icons.rounded.Image
import androidx.compose.material.icons.rounded.PhotoLibrary
import androidx.compose.material.icons.rounded.PhotoSizeSelectLarge
import androidx.compose.material.icons.rounded.SelectAll
import androidx.compose.material.icons.rounded.Share
import androidx.compose.material.icons.rounded.Tune
import androidx.compose.material3.AssistChip
import androidx.compose.material3.Button
import androidx.compose.material3.Checkbox
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.FilterChip
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Slider
import androidx.compose.material3.Surface
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.adaptive.currentWindowAdaptiveInfo
import androidx.compose.material3.adaptive.layout.AnimatedPane
import androidx.compose.material3.adaptive.layout.ListDetailPaneScaffoldRole
import androidx.compose.material3.adaptive.layout.calculatePaneScaffoldDirectiveWithTwoPanesOnMediumWidth
import androidx.compose.material3.adaptive.navigation.NavigableListDetailPaneScaffold
import androidx.compose.material3.adaptive.navigation.rememberListDetailPaneScaffoldNavigator
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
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
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.DpOffset
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import coil.compose.AsyncImage
import com.arcimage.app.R
import com.arcimage.app.data.files.DeviceFileRepository
import com.arcimage.app.data.recents.RecentImageAction
import com.arcimage.app.data.recents.RecentImageRecord
import com.arcimage.app.data.util.DocumentUriHelper
import com.arcimage.app.model.FileSizeFormatter
import com.arcimage.app.model.ImageBatchItem
import com.arcimage.app.model.ImageFormat
import com.arcimage.app.model.ResizeMode
import com.arcimage.app.ui.adaptive.FoldableLayoutState
import com.arcimage.app.ui.adaptive.rememberFoldableLayoutState
import com.arcimage.app.ui.archive.DeviceFolderPickerDialog
import com.arcimage.app.ui.archive.resolveInitialDestinationFolder
import com.arcimage.app.ui.components.DeterminateProgressDialog
import com.arcimage.app.ui.components.DropZoneOverlay
import com.arcimage.app.ui.components.ExpressiveSplitButton
import com.arcimage.app.ui.components.FloatingActionPill
import com.arcimage.app.ui.components.ModernEmptyState
import com.arcimage.app.ui.components.RoundedListContainer
import com.arcimage.app.ui.components.StatusBannerCard
import com.arcimage.app.ui.components.shareOutputUri
import com.arcimage.app.ui.theme.ArcExpressiveHeroGradient
import com.arcimage.app.ui.theme.ArcExpressiveMotion
import com.arcimage.app.ui.util.arcFileDropTarget
import com.arcimage.app.ui.util.arcHoverable
import com.arcimage.app.ui.util.arcPointerContextActions
import com.arcimage.app.ui.util.rememberArcHoverState
import com.arcimage.app.ui.viewmodel.ImageStudioUiState
import com.arcimage.app.ui.viewmodel.ImageStudioViewModel
import com.arcimage.app.ui.viewmodel.ShortcutAction
import kotlin.math.roundToInt
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.launch

@Composable
fun ImageStudioScreen(
    viewModel: ImageStudioViewModel,
    triggerOpenImagePicker: Boolean,
    onConsumedQuickLaunch: () -> Unit,
    foldableState: FoldableLayoutState = rememberFoldableLayoutState(),
    onRegisterSubBackHandler: (((() -> Boolean)?) -> Unit)? = null,
    shortcutEvents: Flow<ShortcutAction>? = null,
    modifier: Modifier = Modifier
) {
    val uiState by viewModel.uiState.collectAsStateWithLifecycle()
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val adaptiveInfo = currentWindowAdaptiveInfo()
    val directive = calculatePaneScaffoldDirectiveWithTwoPanesOnMediumWidth(adaptiveInfo)
    val navigator = rememberListDetailPaneScaffoldNavigator<String>(scaffoldDirective = directive)
    val isSinglePane = !foldableState.supportsDualPane && !foldableState.isTabletopPosture

    var isDragHovering by rememberSaveable { mutableStateOf(false) }
    var showDestinationPickerDialog by rememberSaveable { mutableStateOf(false) }

    DisposableEffect(navigator, onRegisterSubBackHandler) {
        onRegisterSubBackHandler?.invoke {
            if (navigator.canNavigateBack()) {
                scope.launch { navigator.navigateBack() }
                true
            } else {
                false
            }
        }
        onDispose { onRegisterSubBackHandler?.invoke(null) }
    }

    val photoPickerLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.PickMultipleVisualMedia()
    ) { uris ->
        viewModel.addImages(uris)
    }

    val openImageDocsLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.OpenMultipleDocuments()
    ) { uris ->
        uris.forEach { uri ->
            runCatching {
                context.contentResolver.takePersistableUriPermission(
                    uri,
                    Intent.FLAG_GRANT_READ_URI_PERMISSION
                )
            }
        }
        viewModel.addImages(uris)
    }

    val destinationLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.OpenDocumentTree()
    ) { treeUri ->
        if (treeUri != null) {
            runCatching {
                context.contentResolver.takePersistableUriPermission(
                    treeUri,
                    Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
                )
            }
            val label = DocumentUriHelper.resolveDisplayName(context, treeUri)
            viewModel.setDestinationTree(treeUri, label)
        }
    }

    val requestDestinationPicker: () -> Unit = {
        val canBrowseDevice = runCatching {
            DeviceFileRepository.hasAllFilesAccess(context)
        }.getOrDefault(false)
        if (canBrowseDevice) {
            showDestinationPickerDialog = true
        } else {
            destinationLauncher.launch(null)
        }
    }

    val launchNativePhotoPicker: () -> Unit = {
        photoPickerLauncher.launch(
            PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly)
        )
    }

    LaunchedEffect(triggerOpenImagePicker) {
        if (triggerOpenImagePicker) {
            onConsumedQuickLaunch()
            launchNativePhotoPicker()
        }
    }

    LaunchedEffect(shortcutEvents) {
        shortcutEvents?.collect { action ->
            when (action) {
                ShortcutAction.OPEN -> openImageDocsLauncher.launch(arrayOf("image/*"))
                ShortcutAction.SELECT_ALL -> viewModel.selectAll()
                ShortcutAction.DELETE_SELECTED -> viewModel.removeSelected()
                ShortcutAction.ESCAPE -> viewModel.clearSelection()
                ShortcutAction.NAVIGATE_UP -> Unit
            }
        }
    }

    Box(
        modifier = modifier
            .fillMaxSize()
            .arcFileDropTarget(
                onHoverChanged = { isDragHovering = it },
                onUrisDropped = { uris -> viewModel.addImages(uris) }
            )
    ) {
        if (foldableState.isTabletopPosture) {
            // =====================================================================
            // FOLDABLE TABLETOP POSTURE:
            // Batch photo preview stage above crease; transformation controls below
            // =====================================================================
            Column(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(horizontal = 12.dp, vertical = 6.dp),
                verticalArrangement = Arrangement.spacedBy(foldableState.hingeGutterHeight)
            ) {
                ImageBatchMasterPane(
                    uiState = uiState,
                    isSinglePane = false,
                    estimateItemSize = { viewModel.estimateItemBytes(it) },
                    onAddPhotoPicker = launchNativePhotoPicker,
                    onAddImageDocuments = { openImageDocsLauncher.launch(arrayOf("image/*")) },
                    onChooseDestination = requestDestinationPicker,
                    onOpenSettingsPane = { },
                    onSelectAll = { viewModel.selectAll() },
                    onClearSelection = { viewModel.clearSelection() },
                    onRemoveSelected = { viewModel.removeSelected() },
                    onClearBatch = { viewModel.clearBatch() },
                    onFocusAndInspect = { id -> viewModel.focusItem(id) },
                    onToggleSelect = { viewModel.toggleSelection(it) },
                    onRemoveSingle = { viewModel.removeItem(it) },
                    onProcessBatch = { viewModel.processBatch() },
                    onDismissBanner = { viewModel.dismissBanner() },
                    onAddRecentImage = { rec ->
                        runCatching { Uri.parse(rec.uriString) }.getOrNull()?.let {
                            viewModel.addImages(listOf(it))
                        }
                    },
                    onAddAllRecentImages = { viewModel.addAllRecentImages() },
                    onRemoveRecentImage = { viewModel.removeRecentImage(it) },
                    onClearRecentImages = { viewModel.clearRecentImages() },
                    modifier = Modifier.weight(1f)
                )

                ImageSettingsDetailPane(
                    uiState = uiState,
                    estimateItemSize = { viewModel.estimateItemBytes(it) },
                    showBackButton = false,
                    onNavigateBack = { },
                    onSelectResizeMode = { viewModel.setResizeMode(it) },
                    onChangeCustomPercent = { viewModel.setCustomPercentage(it) },
                    onChangeExactWidth = { viewModel.setExactWidth(it) },
                    onChangeExactHeight = { viewModel.setExactHeight(it) },
                    onToggleAspectRatio = { viewModel.setMaintainAspectRatio(it) },
                    onChangeQuality = { viewModel.setQuality(it) },
                    onSelectFormat = { viewModel.setOutputFormat(it) },
                    onTogglePreserveExif = { viewModel.setPreserveExif(it) },
                    onProcessBatch = { viewModel.processBatch() },
                    modifier = Modifier.weight(1f)
                )
            }
        } else {
            // =====================================================================
            // PHONES, UNFOLDED FOLDABLES, BOOK POSTURE & TABLETS:
            // Hinge-aware NavigableListDetailPaneScaffold (2 panes on ≥600dp & Book Fold)
            // =====================================================================
            NavigableListDetailPaneScaffold(
                navigator = navigator,
                listPane = {
                    AnimatedPane {
                        ImageBatchMasterPane(
                            uiState = uiState,
                            isSinglePane = isSinglePane,
                            estimateItemSize = { viewModel.estimateItemBytes(it) },
                            onAddPhotoPicker = launchNativePhotoPicker,
                            onAddImageDocuments = { openImageDocsLauncher.launch(arrayOf("image/*")) },
                            onChooseDestination = requestDestinationPicker,
                            onOpenSettingsPane = {
                                scope.launch {
                                    navigator.navigateTo(ListDetailPaneScaffoldRole.Detail, "settings")
                                }
                            },
                            onSelectAll = { viewModel.selectAll() },
                            onClearSelection = { viewModel.clearSelection() },
                            onRemoveSelected = { viewModel.removeSelected() },
                            onClearBatch = { viewModel.clearBatch() },
                            onFocusAndInspect = { id ->
                                viewModel.focusItem(id)
                                if (isSinglePane) {
                                    scope.launch {
                                        navigator.navigateTo(ListDetailPaneScaffoldRole.Detail, id)
                                    }
                                }
                            },
                            onToggleSelect = { viewModel.toggleSelection(it) },
                            onRemoveSingle = { viewModel.removeItem(it) },
                            onProcessBatch = { viewModel.processBatch() },
                            onDismissBanner = { viewModel.dismissBanner() },
                            onAddRecentImage = { rec ->
                                runCatching { Uri.parse(rec.uriString) }.getOrNull()?.let {
                                    viewModel.addImages(listOf(it))
                                }
                            },
                            onAddAllRecentImages = { viewModel.addAllRecentImages() },
                            onRemoveRecentImage = { viewModel.removeRecentImage(it) },
                            onClearRecentImages = { viewModel.clearRecentImages() }
                        )
                    }
                },
                detailPane = {
                    AnimatedPane {
                        ImageSettingsDetailPane(
                            uiState = uiState,
                            estimateItemSize = { viewModel.estimateItemBytes(it) },
                            showBackButton = navigator.canNavigateBack(),
                            onNavigateBack = { scope.launch { navigator.navigateBack() } },
                            onSelectResizeMode = { viewModel.setResizeMode(it) },
                            onChangeCustomPercent = { viewModel.setCustomPercentage(it) },
                            onChangeExactWidth = { viewModel.setExactWidth(it) },
                            onChangeExactHeight = { viewModel.setExactHeight(it) },
                            onToggleAspectRatio = { viewModel.setMaintainAspectRatio(it) },
                            onChangeQuality = { viewModel.setQuality(it) },
                            onSelectFormat = { viewModel.setOutputFormat(it) },
                            onTogglePreserveExif = { viewModel.setPreserveExif(it) },
                            onProcessBatch = { viewModel.processBatch() }
                        )
                    }
                }
            )
        }

        DropZoneOverlay(visible = isDragHovering)
    }

    if (showDestinationPickerDialog) {
        DeviceFolderPickerDialog(
            initialDir = resolveInitialDestinationFolder(uiState.destinationTreeUri),
            onSelectDirectory = { dir ->
                val uri = Uri.fromFile(dir)
                val label = dir.name.ifBlank { dir.absolutePath }
                viewModel.setDestinationTree(uri, label)
                showDestinationPickerDialog = false
            },
            onOpenSystemPicker = {
                showDestinationPickerDialog = false
                destinationLauncher.launch(null)
            },
            onDismiss = { showDestinationPickerDialog = false }
        )
    }

    uiState.activeProgress?.let { progress ->
        DeterminateProgressDialog(
            title = stringResource(
                R.string.image_progress_processing,
                (progress.completedCount + 1).coerceAtMost(progress.totalCount),
                progress.totalCount
            ),
            subtitle = progress.currentFileName,
            fraction = progress.fraction,
            onCancel = { viewModel.cancelBatchProcessing() }
        )
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun ImageBatchMasterPane(
    uiState: ImageStudioUiState,
    isSinglePane: Boolean,
    estimateItemSize: (ImageBatchItem) -> Long,
    onAddPhotoPicker: () -> Unit,
    onAddImageDocuments: () -> Unit,
    onChooseDestination: () -> Unit,
    onOpenSettingsPane: () -> Unit,
    onSelectAll: () -> Unit,
    onClearSelection: () -> Unit,
    onRemoveSelected: () -> Unit,
    onClearBatch: () -> Unit,
    onFocusAndInspect: (String) -> Unit,
    onToggleSelect: (String) -> Unit,
    onRemoveSingle: (String) -> Unit,
    onProcessBatch: () -> Unit,
    onDismissBanner: () -> Unit,
    onAddRecentImage: (RecentImageRecord) -> Unit = {},
    onAddAllRecentImages: () -> Unit = {},
    onRemoveRecentImage: (String) -> Unit = {},
    onClearRecentImages: () -> Unit = {},
    modifier: Modifier = Modifier
) {
    Column(
        modifier = modifier
            .fillMaxSize()
            .padding(horizontal = 16.dp, vertical = 10.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        FlowRow(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(8.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            ExpressiveSplitButton(
                text = stringResource(R.string.image_add_photos),
                leadingIcon = Icons.Rounded.AddPhotoAlternate,
                onPrimaryClick = onAddPhotoPicker,
                onTrailingClick = onAddImageDocuments,
                trailingIcon = Icons.Rounded.FolderOpen,
                trailingContentDescription = stringResource(R.string.files_open_documents),
                tonal = true
            )

            if (isSinglePane) {
                OutlinedButton(onClick = onOpenSettingsPane, shape = CircleShape) {
                    Icon(Icons.Rounded.Tune, contentDescription = null, modifier = Modifier.size(18.dp))
                    Spacer(Modifier.width(6.dp))
                    Text(stringResource(R.string.image_settings_title))
                }
            }

            AssistChip(
                onClick = onChooseDestination,
                shape = CircleShape,
                leadingIcon = { Icon(Icons.Rounded.Folder, contentDescription = null, modifier = Modifier.size(18.dp)) },
                label = {
                    Text(
                        text = uiState.destinationLabel
                            ?: stringResource(R.string.archive_default_destination),
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                }
            )

            if (uiState.selectedIds.isNotEmpty()) {
                AssistChip(
                    onClick = onClearSelection,
                    shape = CircleShape,
                    leadingIcon = { Icon(Icons.Rounded.Close, contentDescription = null, modifier = Modifier.size(16.dp)) },
                    label = { Text(stringResource(R.string.selected_count_format, uiState.selectedIds.size)) }
                )
                IconButton(onClick = onRemoveSelected) {
                    Icon(
                        imageVector = Icons.Rounded.DeleteOutline,
                        contentDescription = stringResource(R.string.action_remove_selected),
                        tint = MaterialTheme.colorScheme.error
                    )
                }
            } else if (uiState.batchItems.isNotEmpty()) {
                IconButton(onClick = onSelectAll) {
                    Icon(
                        imageVector = Icons.Rounded.SelectAll,
                        contentDescription = stringResource(R.string.action_select_all)
                    )
                }
                IconButton(onClick = onClearBatch) {
                    Icon(
                        imageVector = Icons.Rounded.DeleteSweep,
                        contentDescription = stringResource(R.string.image_clear_batch)
                    )
                }
            }
        }

        StatusBannerCard(
            banner = uiState.bannerMessage,
            onDismiss = onDismissBanner
        )

        if (uiState.recentImages.isNotEmpty()) {
            RecentPicturesStrip(
                items = uiState.recentImages,
                queuedUriStrings = uiState.batchItems.map { it.uri.toString() }.toSet(),
                onAddSingle = onAddRecentImage,
                onAddAll = onAddAllRecentImages,
                onRemove = onRemoveRecentImage,
                onClearAll = onClearRecentImages
            )
        }

        Box(modifier = Modifier.weight(1f).fillMaxWidth()) {
            if (uiState.batchItems.isEmpty()) {
                ModernEmptyState(
                    icon = Icons.Rounded.PhotoLibrary,
                    title = stringResource(R.string.image_empty_title),
                    description = stringResource(R.string.image_empty_desc),
                    primaryText = stringResource(R.string.image_add_photos),
                    onPrimary = onAddPhotoPicker,
                    secondaryText = stringResource(R.string.files_open_documents),
                    onSecondary = onAddImageDocuments,
                    modifier = Modifier.fillMaxSize()
                )
            } else {
                RoundedListContainer(modifier = Modifier.fillMaxSize()) {
                    LazyVerticalGrid(
                        columns = GridCells.Adaptive(minSize = 160.dp),
                        contentPadding = PaddingValues(start = 12.dp, top = 12.dp, end = 12.dp, bottom = 96.dp),
                        horizontalArrangement = Arrangement.spacedBy(12.dp),
                        verticalArrangement = Arrangement.spacedBy(12.dp),
                        modifier = Modifier.fillMaxSize()
                    ) {
                        items(uiState.batchItems, key = { it.id }) { item ->
                            val estimatedOrActual = item.actualOutputSizeBytes ?: estimateItemSize(item)
                            val (targetW, targetH) = uiState.config.computeTargetDimensions(
                                item.originalWidth,
                                item.originalHeight
                            )
                            ImageGridCard(
                                item = item,
                                targetDimensions = "${item.outputWidth ?: targetW}×${item.outputHeight ?: targetH}",
                                targetFormatLabel = uiState.config.outputFormat.displayName,
                                comparedBytes = estimatedOrActual,
                                isSelected = item.id in uiState.selectedIds,
                                isFocused = item.id == uiState.focusedItemId,
                                onPrimaryClick = { onFocusAndInspect(item.id) },
                                onToggleSelect = { onToggleSelect(item.id) },
                                onSelectAll = onSelectAll,
                                onRemove = { onRemoveSingle(item.id) }
                            )
                        }
                    }
                }

                val activeItems = if (uiState.selectedIds.isNotEmpty()) {
                    uiState.batchItems.filter { it.id in uiState.selectedIds }
                } else {
                    uiState.batchItems
                }
                val activeOriginalBytes = activeItems.sumOf { it.originalSizeBytes }
                val activeOutputBytes = activeItems.sumOf { it.actualOutputSizeBytes ?: estimateItemSize(it) }
                FloatingActionPill(
                    modifier = Modifier
                        .align(Alignment.BottomCenter)
                        .padding(14.dp)
                ) {
                    Column(
                        modifier = Modifier
                            .weight(1f)
                            .padding(end = 4.dp)
                    ) {
                        Text(
                            text = stringResource(
                                R.string.image_savings_badge,
                                FileSizeFormatter.formatBytes(activeOriginalBytes),
                                FileSizeFormatter.formatBytes(activeOutputBytes),
                                FileSizeFormatter.formatDeltaPercent(
                                    activeOriginalBytes,
                                    activeOutputBytes
                                )
                            ),
                            style = MaterialTheme.typography.labelLarge,
                            fontWeight = FontWeight.Bold,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis
                        )
                        Text(
                            text = "${uiState.config.outputFormat.displayName} • ${uiState.config.quality}%",
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                            maxLines = 1
                        )
                    }
                    Button(onClick = onProcessBatch, shape = CircleShape) {
                        Icon(Icons.Rounded.PhotoSizeSelectLarge, contentDescription = null, modifier = Modifier.size(18.dp))
                        Spacer(Modifier.width(8.dp))
                        Text(stringResource(R.string.image_process_batch, activeItems.size))
                    }
                }
            }
        }
    }
}

@Composable
private fun ImageGridCard(
    item: ImageBatchItem,
    targetDimensions: String,
    targetFormatLabel: String,
    comparedBytes: Long,
    isSelected: Boolean,
    isFocused: Boolean,
    onPrimaryClick: () -> Unit,
    onToggleSelect: () -> Unit,
    onSelectAll: () -> Unit,
    onRemove: () -> Unit
) {
    val context = LocalContext.current
    val density = LocalDensity.current
    val (hoverSource, isHovered) = rememberArcHoverState()
    var menuOffset by remember { mutableStateOf<Offset?>(null) }

    val cardRadius by animateDpAsState(
        targetValue = if (isSelected) 28.dp else 22.dp,
        animationSpec = ArcExpressiveMotion.fastSpatialSpec(),
        label = "imageCardRadius"
    )
    val containerColor by animateColorAsState(
        targetValue = when {
            isSelected -> MaterialTheme.colorScheme.secondaryContainer
            isHovered || isFocused -> MaterialTheme.colorScheme.surfaceContainerHigh
            else -> MaterialTheme.colorScheme.surfaceContainer
        },
        animationSpec = ArcExpressiveMotion.fastEffectsSpec(),
        label = "imageCardBg"
    )

    Box {
        Surface(
            shape = RoundedCornerShape(cardRadius),
            color = containerColor,
            border = if (isFocused) BorderStroke(2.dp, MaterialTheme.colorScheme.primary) else null,
            modifier = Modifier
                .fillMaxWidth()
                .arcHoverable(hoverSource)
                .arcPointerContextActions(
                    key = item.id,
                    onPrimaryClick = onPrimaryClick,
                    onContextMenuRequested = { offset -> menuOffset = offset }
                )
        ) {
            Column(modifier = Modifier.padding(8.dp)) {
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .aspectRatio(1.28f)
                        .clip(RoundedCornerShape((cardRadius - 6.dp).coerceAtLeast(14.dp)))
                        .background(MaterialTheme.colorScheme.surfaceVariant),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(
                        imageVector = Icons.Rounded.Image,
                        contentDescription = null,
                        tint = MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.4f),
                        modifier = Modifier.size(36.dp)
                    )
                    AsyncImage(
                        model = item.uri,
                        contentDescription = item.name,
                        contentScale = ContentScale.Crop,
                        modifier = Modifier.fillMaxSize()
                    )

                    Checkbox(
                        checked = isSelected,
                        onCheckedChange = { onToggleSelect() },
                        modifier = Modifier
                            .align(Alignment.TopStart)
                            .padding(2.dp)
                    )

                    Surface(
                        color = MaterialTheme.colorScheme.inverseSurface.copy(alpha = 0.86f),
                        shape = CircleShape,
                        modifier = Modifier
                            .align(Alignment.TopEnd)
                            .padding(8.dp)
                    ) {
                        Text(
                            text = targetFormatLabel,
                            style = MaterialTheme.typography.labelSmall,
                            fontWeight = FontWeight.Bold,
                            color = MaterialTheme.colorScheme.inverseOnSurface,
                            modifier = Modifier.padding(horizontal = 10.dp, vertical = 3.dp)
                        )
                    }
                }

                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(start = 6.dp, end = 6.dp, top = 10.dp, bottom = 4.dp),
                    verticalArrangement = Arrangement.spacedBy(3.dp)
                ) {
                    Text(
                        text = item.name,
                        style = MaterialTheme.typography.bodyMedium,
                        fontWeight = FontWeight.SemiBold,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                    Text(
                        text = "${item.originalWidth}×${item.originalHeight} → $targetDimensions",
                        style = MaterialTheme.typography.labelSmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                    Text(
                        text = stringResource(
                            R.string.image_savings_badge,
                            FileSizeFormatter.formatBytes(item.originalSizeBytes),
                            FileSizeFormatter.formatBytes(comparedBytes),
                            FileSizeFormatter.formatDeltaPercent(item.originalSizeBytes, comparedBytes)
                        ),
                        style = MaterialTheme.typography.labelMedium,
                        color = if (item.actualOutputSizeBytes != null) {
                            MaterialTheme.colorScheme.tertiary
                        } else {
                            MaterialTheme.colorScheme.primary
                        },
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                }
            }
        }

        menuOffset?.let { pos ->
            DropdownMenu(
                expanded = true,
                onDismissRequest = { menuOffset = null },
                offset = with(density) { DpOffset(pos.x.toDp(), 0.dp) },
                shape = MaterialTheme.shapes.medium
            ) {
                DropdownMenuItem(
                    text = { Text(stringResource(R.string.action_inspect)) },
                    leadingIcon = { Icon(Icons.Rounded.Tune, contentDescription = null) },
                    onClick = {
                        menuOffset = null
                        onPrimaryClick()
                    }
                )
                DropdownMenuItem(
                    text = {
                        Text(
                            stringResource(
                                if (isSelected) R.string.action_clear_selection else R.string.action_select
                            )
                        )
                    },
                    leadingIcon = { Icon(Icons.Rounded.CheckCircle, contentDescription = null) },
                    onClick = {
                        menuOffset = null
                        onToggleSelect()
                    }
                )
                if (item.outputUri != null) {
                    DropdownMenuItem(
                        text = { Text(stringResource(R.string.action_share)) },
                        leadingIcon = { Icon(Icons.Rounded.Share, contentDescription = null) },
                        onClick = {
                            menuOffset = null
                            shareOutputUri(context, item.outputUri)
                        }
                    )
                }
                DropdownMenuItem(
                    text = { Text(stringResource(R.string.action_select_all)) },
                    leadingIcon = { Icon(Icons.Rounded.SelectAll, contentDescription = null) },
                    onClick = {
                        menuOffset = null
                        onSelectAll()
                    }
                )
                DropdownMenuItem(
                    text = { Text(stringResource(R.string.action_remove)) },
                    leadingIcon = { Icon(Icons.Rounded.DeleteOutline, contentDescription = null) },
                    onClick = {
                        menuOffset = null
                        onRemove()
                    }
                )
            }
        }
    }
}

@Composable
private fun SettingsSection(
    title: String,
    content: @Composable () -> Unit
) {
    Surface(
        shape = MaterialTheme.shapes.large,
        color = MaterialTheme.colorScheme.surfaceContainer,
        modifier = Modifier.fillMaxWidth()
    ) {
        Column(
            modifier = Modifier.padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            Text(
                text = title,
                style = MaterialTheme.typography.titleSmall,
                fontWeight = FontWeight.Bold,
                color = MaterialTheme.colorScheme.onSurface
            )
            content()
        }
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun ImageSettingsDetailPane(
    uiState: ImageStudioUiState,
    estimateItemSize: (ImageBatchItem) -> Long,
    showBackButton: Boolean,
    onNavigateBack: () -> Unit,
    onSelectResizeMode: (ResizeMode) -> Unit,
    onChangeCustomPercent: (Int) -> Unit,
    onChangeExactWidth: (Int) -> Unit,
    onChangeExactHeight: (Int) -> Unit,
    onToggleAspectRatio: (Boolean) -> Unit,
    onChangeQuality: (Int) -> Unit,
    onSelectFormat: (ImageFormat) -> Unit,
    onTogglePreserveExif: (Boolean) -> Unit,
    onProcessBatch: () -> Unit,
    modifier: Modifier = Modifier
) {
    val haptics = LocalHapticFeedback.current
    val activeItems = if (uiState.selectedIds.isNotEmpty()) {
        uiState.batchItems.filter { it.id in uiState.selectedIds }
    } else {
        uiState.batchItems
    }
    val activeOriginalBytes = activeItems.sumOf { it.originalSizeBytes }
    val activeOutputBytes = activeItems.sumOf { it.actualOutputSizeBytes ?: estimateItemSize(it) }

    var customPctText by rememberSaveable { mutableStateOf(uiState.config.customPercentage.toString()) }
    var widthText by rememberSaveable { mutableStateOf(uiState.config.exactWidth.toString()) }
    var heightText by rememberSaveable { mutableStateOf(uiState.config.exactHeight.toString()) }

    LaunchedEffect(uiState.config.customPercentage) {
        if (customPctText.toIntOrNull() != uiState.config.customPercentage) {
            customPctText = uiState.config.customPercentage.toString()
        }
    }
    LaunchedEffect(uiState.config.exactWidth) {
        if (widthText.toIntOrNull() != uiState.config.exactWidth) {
            widthText = uiState.config.exactWidth.toString()
        }
    }
    LaunchedEffect(uiState.config.exactHeight) {
        if (heightText.toIntOrNull() != uiState.config.exactHeight) {
            heightText = uiState.config.exactHeight.toString()
        }
    }

    Surface(
        color = MaterialTheme.colorScheme.surfaceContainerLow,
        shape = MaterialTheme.shapes.extraLarge,
        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.35f)),
        modifier = modifier
            .fillMaxSize()
            .padding(horizontal = 10.dp, vertical = 10.dp)
    ) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .verticalScroll(rememberScrollState())
                .padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                if (showBackButton) {
                    IconButton(onClick = onNavigateBack) {
                        Icon(
                            imageVector = Icons.AutoMirrored.Rounded.ArrowBack,
                            contentDescription = stringResource(R.string.action_back)
                        )
                    }
                    Spacer(Modifier.width(4.dp))
                }
                Box(
                    modifier = Modifier
                        .size(42.dp)
                        .clip(RoundedCornerShape(14.dp))
                        .background(MaterialTheme.colorScheme.secondaryContainer),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(
                        Icons.Rounded.Tune,
                        contentDescription = null,
                        tint = MaterialTheme.colorScheme.onSecondaryContainer
                    )
                }
                Spacer(Modifier.width(12.dp))
                Text(
                    text = stringResource(R.string.image_settings_title),
                    style = MaterialTheme.typography.titleLarge,
                    fontWeight = FontWeight.Bold
                )
            }

            if (uiState.batchItems.isNotEmpty()) {
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(MaterialTheme.shapes.large)
                        .background(ArcExpressiveHeroGradient)
                        .padding(18.dp)
                ) {
                    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        Text(
                            text = stringResource(R.string.image_comparison_title),
                            style = MaterialTheme.typography.labelLarge,
                            color = Color.White.copy(alpha = 0.9f)
                        )
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.Bottom
                        ) {
                            Column {
                                Text(
                                    text = stringResource(R.string.image_original_label),
                                    style = MaterialTheme.typography.labelSmall,
                                    color = Color.White.copy(alpha = 0.8f)
                                )
                                Text(
                                    text = FileSizeFormatter.formatBytes(activeOriginalBytes),
                                    style = MaterialTheme.typography.titleLarge,
                                    fontWeight = FontWeight.SemiBold,
                                    color = Color.White
                                )
                            }
                            Column(horizontalAlignment = Alignment.End) {
                                Text(
                                    text = stringResource(R.string.image_estimated_or_actual_label),
                                    style = MaterialTheme.typography.labelSmall,
                                    color = Color.White.copy(alpha = 0.8f)
                                )
                                Text(
                                    text = FileSizeFormatter.formatBytes(activeOutputBytes),
                                    style = MaterialTheme.typography.titleLarge,
                                    fontWeight = FontWeight.Bold,
                                    color = Color.White
                                )
                            }
                        }
                        Surface(
                            shape = CircleShape,
                            color = Color.White.copy(alpha = 0.22f),
                            contentColor = Color.White
                        ) {
                            Text(
                                text = FileSizeFormatter.formatDeltaPercent(
                                    activeOriginalBytes,
                                    activeOutputBytes
                                ),
                                style = MaterialTheme.typography.labelMedium,
                                fontWeight = FontWeight.Bold,
                                modifier = Modifier.padding(horizontal = 12.dp, vertical = 4.dp)
                            )
                        }
                    }
                }
            }

            SettingsSection(title = stringResource(R.string.image_resize_mode_label)) {
                FlowRow(
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    verticalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    ResizeMode.entries.forEach { mode ->
                        val selected = uiState.config.resizeMode == mode
                        FilterChip(
                            selected = selected,
                            onClick = {
                                haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                onSelectResizeMode(mode)
                            },
                            shape = CircleShape,
                            label = { Text(stringResource(mode.labelRes)) }
                        )
                    }
                }

                if (uiState.config.resizeMode == ResizeMode.PERCENT_CUSTOM) {
                    OutlinedTextField(
                        value = customPctText,
                        onValueChange = { raw ->
                            val filtered = raw.filter { it.isDigit() }.take(5)
                            customPctText = filtered
                            filtered.toIntOrNull()?.takeIf { it in 1..500 }?.let(onChangeCustomPercent)
                        },
                        label = { Text(stringResource(R.string.image_custom_percent_label)) },
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                        singleLine = true,
                        shape = MaterialTheme.shapes.medium,
                        modifier = Modifier.fillMaxWidth()
                    )
                } else if (uiState.config.resizeMode == ResizeMode.EXACT_PIXELS) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(10.dp)
                    ) {
                        OutlinedTextField(
                            value = widthText,
                            onValueChange = { raw ->
                                val filtered = raw.filter { it.isDigit() }.take(5)
                                widthText = filtered
                                filtered.toIntOrNull()?.takeIf { it in 1..16384 }?.let(onChangeExactWidth)
                            },
                            label = { Text(stringResource(R.string.image_width_px_label)) },
                            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                            singleLine = true,
                            shape = MaterialTheme.shapes.medium,
                            modifier = Modifier.weight(1f)
                        )
                        OutlinedTextField(
                            value = heightText,
                            onValueChange = { raw ->
                                val filtered = raw.filter { it.isDigit() }.take(5)
                                heightText = filtered
                                filtered.toIntOrNull()?.takeIf { it in 1..16384 }?.let(onChangeExactHeight)
                            },
                            label = { Text(stringResource(R.string.image_height_px_label)) },
                            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                            singleLine = true,
                            shape = MaterialTheme.shapes.medium,
                            modifier = Modifier.weight(1f)
                        )
                    }

                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.SpaceBetween
                    ) {
                        Text(
                            text = stringResource(R.string.image_maintain_aspect),
                            style = MaterialTheme.typography.bodyMedium
                        )
                        Switch(
                            checked = uiState.config.maintainAspectRatio,
                            onCheckedChange = onToggleAspectRatio
                        )
                    }
                }
            }

            SettingsSection(title = stringResource(R.string.image_target_format_label)) {
                FlowRow(
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    verticalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    ImageFormat.entries.forEach { fmt ->
                        FilterChip(
                            selected = uiState.config.outputFormat == fmt,
                            onClick = {
                                haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                onSelectFormat(fmt)
                            },
                            shape = CircleShape,
                            label = { Text(fmt.displayName) }
                        )
                    }
                }
            }

            SettingsSection(title = stringResource(R.string.image_quality_label, uiState.config.quality)) {
                Slider(
                    value = uiState.config.quality.toFloat(),
                    onValueChange = { onChangeQuality(it.roundToInt()) },
                    valueRange = 1f..100f,
                    enabled = uiState.config.outputFormat.supportsLossyQuality
                )
                Text(
                    text = stringResource(
                        R.string.image_estimated_output,
                        FileSizeFormatter.formatBytes(activeOutputBytes)
                    ),
                    style = MaterialTheme.typography.labelLarge,
                    color = MaterialTheme.colorScheme.primary
                )
            }

            Surface(
                shape = MaterialTheme.shapes.large,
                color = MaterialTheme.colorScheme.surfaceContainer,
                modifier = Modifier.fillMaxWidth()
            ) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(16.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.SpaceBetween
                ) {
                    Column(modifier = Modifier.weight(1f).padding(end = 12.dp)) {
                        Text(
                            text = stringResource(R.string.image_preserve_exif_label),
                            style = MaterialTheme.typography.titleSmall,
                            fontWeight = FontWeight.Bold
                        )
                        Text(
                            text = stringResource(R.string.image_preserve_exif_desc),
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                    }
                    Switch(
                        checked = uiState.config.preserveExif,
                        onCheckedChange = onTogglePreserveExif,
                        enabled = uiState.config.outputFormat.supportsExifMetadata
                    )
                }
            }

            if (uiState.batchItems.isNotEmpty()) {
                Spacer(modifier = Modifier.height(4.dp))
                val targetCount = if (uiState.selectedIds.isNotEmpty()) {
                    uiState.selectedIds.size
                } else {
                    uiState.batchItems.size
                }
                Button(
                    onClick = onProcessBatch,
                    shape = CircleShape,
                    contentPadding = PaddingValues(horizontal = 24.dp, vertical = 14.dp),
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Icon(Icons.Rounded.PhotoSizeSelectLarge, contentDescription = null, modifier = Modifier.size(18.dp))
                    Spacer(Modifier.width(8.dp))
                    Text(stringResource(R.string.image_process_batch, targetCount))
                }
            }
        }
    }
}

@Composable
private fun RecentPicturesStrip(
    items: List<RecentImageRecord>,
    queuedUriStrings: Set<String>,
    onAddSingle: (RecentImageRecord) -> Unit,
    onAddAll: () -> Unit,
    onRemove: (String) -> Unit,
    onClearAll: () -> Unit,
    modifier: Modifier = Modifier
) {
    Surface(
        shape = MaterialTheme.shapes.extraLarge,
        color = MaterialTheme.colorScheme.surfaceContainerLow,
        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.35f)),
        modifier = modifier.fillMaxWidth()
    ) {
        Column(
            modifier = Modifier.padding(horizontal = 12.dp, vertical = 8.dp),
            verticalArrangement = Arrangement.spacedBy(6.dp)
        ) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Icon(
                    imageVector = Icons.Rounded.History,
                    contentDescription = null,
                    tint = MaterialTheme.colorScheme.primary,
                    modifier = Modifier.size(18.dp)
                )
                Text(
                    text = stringResource(R.string.recents_images_title),
                    style = MaterialTheme.typography.labelLarge,
                    fontWeight = FontWeight.Bold
                )
                Surface(
                    shape = CircleShape,
                    color = MaterialTheme.colorScheme.secondaryContainer
                ) {
                    Text(
                        text = items.size.toString(),
                        style = MaterialTheme.typography.labelSmall,
                        fontWeight = FontWeight.Bold,
                        color = MaterialTheme.colorScheme.onSecondaryContainer,
                        modifier = Modifier.padding(horizontal = 7.dp, vertical = 2.dp)
                    )
                }
                Spacer(Modifier.weight(1f))
                TextButton(
                    onClick = onAddAll,
                    contentPadding = PaddingValues(horizontal = 8.dp, vertical = 2.dp)
                ) {
                    Text(
                        text = stringResource(R.string.recents_add_all),
                        style = MaterialTheme.typography.labelMedium,
                        fontWeight = FontWeight.SemiBold
                    )
                }
                TextButton(
                    onClick = onClearAll,
                    contentPadding = PaddingValues(horizontal = 8.dp, vertical = 2.dp)
                ) {
                    Text(
                        text = stringResource(R.string.recents_clear),
                        style = MaterialTheme.typography.labelMedium
                    )
                }
            }

            LazyRow(
                horizontalArrangement = Arrangement.spacedBy(8.dp),
                contentPadding = PaddingValues(vertical = 2.dp)
            ) {
                lazyRowItems(items, key = { it.uriString }) { record ->
                    val isQueued = record.uriString in queuedUriStrings
                    val badgeText = when (record.action) {
                        RecentImageAction.OPENED -> stringResource(R.string.recents_badge_opened)
                        RecentImageAction.CONVERTED -> stringResource(R.string.recents_badge_converted)
                    }
                    Surface(
                        shape = RoundedCornerShape(16.dp),
                        color = if (isQueued) {
                            MaterialTheme.colorScheme.primaryContainer
                        } else {
                            MaterialTheme.colorScheme.surfaceContainerHigh
                        },
                        border = BorderStroke(
                            width = if (isQueued) 1.5.dp else 1.dp,
                            color = if (isQueued) {
                                MaterialTheme.colorScheme.primary
                            } else {
                                MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.35f)
                            }
                        ),
                        modifier = Modifier
                            .clip(RoundedCornerShape(16.dp))
                            .clickable { onAddSingle(record) }
                    ) {
                        Row(
                            modifier = Modifier.padding(horizontal = 10.dp, vertical = 8.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(10.dp)
                        ) {
                            AsyncImage(
                                model = record.uriString,
                                contentDescription = record.name,
                                contentScale = ContentScale.Crop,
                                modifier = Modifier
                                    .size(40.dp)
                                    .clip(RoundedCornerShape(10.dp))
                                    .background(MaterialTheme.colorScheme.surfaceContainer)
                            )
                            Column(modifier = Modifier.width(152.dp)) {
                                Text(
                                    text = record.name,
                                    style = MaterialTheme.typography.bodyMedium,
                                    fontWeight = FontWeight.SemiBold,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis
                                )
                                val dimsText = if (record.width > 0 && record.height > 0) {
                                    " • ${record.width}×${record.height}"
                                } else {
                                    ""
                                }
                                val sizeText = if (record.sizeBytes > 0L) {
                                    " • ${FileSizeFormatter.formatBytes(record.sizeBytes)}"
                                } else {
                                    ""
                                }
                                Text(
                                    text = "$badgeText$dimsText$sizeText",
                                    style = MaterialTheme.typography.labelSmall,
                                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis
                                )
                            }
                            IconButton(
                                onClick = { onRemove(record.uriString) },
                                modifier = Modifier.size(24.dp)
                            ) {
                                Icon(
                                    imageVector = Icons.Rounded.Close,
                                    contentDescription = stringResource(R.string.action_remove),
                                    modifier = Modifier.size(14.dp)
                                )
                            }
                        }
                    }
                }
            }
        }
    }
}

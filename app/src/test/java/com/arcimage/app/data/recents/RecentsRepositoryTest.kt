package com.arcimage.app.data.recents

import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
class RecentsRepositoryTest {

    @Test
    fun `RecentsRepositoryImpl persists, deduplicates, prunes deleted file URIs, and clears archives and images`() {
        val context = RuntimeEnvironment.getApplication()
        val tempDir = File(context.cacheDir, "recents_test_${System.nanoTime()}").apply { mkdirs() }
        val fileZipA = File(tempDir, "alpha.zip").apply { writeText("zip-a") }
        val fileZipB = File(tempDir, "bravo.7z").apply { writeText("zip-b") }
        val fileImg = File(tempDir, "sunset.webp").apply { writeText("webp-data") }

        val repo = RecentsRepositoryImpl(context)
        repo.clearArchives()
        repo.clearImages()

        repo.recordArchive(
            RecentArchiveRecord(
                uriString = "file://${fileZipA.absolutePath}",
                name = "alpha.zip",
                formatLabel = "ZIP",
                sizeBytes = 512L,
                action = RecentArchiveAction.CREATED
            )
        )
        repo.recordArchive(
            RecentArchiveRecord(
                uriString = "file://${fileZipB.absolutePath}",
                name = "bravo.7z",
                formatLabel = "7Z",
                sizeBytes = 1024L,
                action = RecentArchiveAction.OPENED
            )
        )
        // Re-recording alpha.zip promotes it to index 0 without duplication
        repo.recordArchive(
            RecentArchiveRecord(
                uriString = "file://${fileZipA.absolutePath}",
                name = "alpha.zip",
                formatLabel = "ZIP",
                sizeBytes = 512L,
                action = RecentArchiveAction.EXTRACTED
            )
        )

        assertEquals(2, repo.recentArchives.value.size)
        assertEquals("alpha.zip", repo.recentArchives.value[0].name)
        assertEquals(RecentArchiveAction.EXTRACTED, repo.recentArchives.value[0].action)

        repo.recordImages(
            listOf(
                RecentImageRecord(
                    uriString = "file://${fileImg.absolutePath}",
                    name = "sunset.webp",
                    width = 1920,
                    height = 1080,
                    sizeBytes = 4096L,
                    formatLabel = "WEBP",
                    action = RecentImageAction.CONVERTED
                ),
                RecentImageRecord(
                    uriString = "content://media/external/images/media/42",
                    name = "camera_photo.jpg",
                    width = 4000,
                    height = 3000,
                    sizeBytes = 2_000_000L,
                    formatLabel = "JPG",
                    action = RecentImageAction.OPENED
                )
            )
        )
        assertEquals(2, repo.recentImages.value.size)
        assertEquals("sunset.webp", repo.recentImages.value[0].name)

        // Delete bravo.7z on disk and reload repository -> deleted file:// URI is pruned automatically
        fileZipB.delete()
        val reloaded = RecentsRepositoryImpl(context)
        assertEquals(1, reloaded.recentArchives.value.size)
        assertEquals("alpha.zip", reloaded.recentArchives.value[0].name)
        assertEquals(2, reloaded.recentImages.value.size)

        reloaded.removeImage("content://media/external/images/media/42")
        assertEquals(1, reloaded.recentImages.value.size)

        reloaded.clearArchives()
        reloaded.clearImages()
        assertTrue(reloaded.recentArchives.value.isEmpty())
        assertTrue(reloaded.recentImages.value.isEmpty())

        tempDir.deleteRecursively()
    }
}

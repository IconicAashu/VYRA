package com.vyra.music.data.remote

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class GitHubUpdateManagerTest {

    @Test
    fun `version comparison handles semver tags without alphabetical bugs or downgrades`() {
        assertTrue(GitHubUpdateManager.isReleaseNewer("v1.0.1", "1.0.0", 1))
        assertTrue(GitHubUpdateManager.isReleaseNewer("v1.10.0", "1.2.0", 2))
        assertTrue(GitHubUpdateManager.isReleaseNewer("v1.0.0+2", "1.0.0", 1))
        assertFalse(GitHubUpdateManager.isReleaseNewer("v1.0.0", "1.0.0", 1))
        assertFalse(GitHubUpdateManager.isReleaseNewer("v0.9.9", "1.0.0", 1))
    }

    @Test
    fun `release json parser extracts metadata, assets and rejects source zips as apk`() {
        val sampleJson = """
            {
              "tag_name": "v1.1.0",
              "name": "VYRA v1.1.0",
              "body": "Bug fixes and lyrics improvements.\nSHA256: 0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef",
              "published_at": "2026-11-27T12:00:00Z",
              "html_url": "https://github.com/example/vyra/releases/tag/v1.1.0",
              "assets": [
                {
                  "name": "source.zip",
                  "browser_download_url": "https://github.com/example/vyra/archive/v1.1.0.zip",
                  "size": 1024,
                  "content_type": "application/zip"
                },
                {
                  "name": "vyra-arm64-v8a-release.apk",
                  "browser_download_url": "https://github.com/example/vyra/releases/download/v1.1.0/vyra-arm64-v8a-release.apk",
                  "size": 24000000,
                  "content_type": "application/vnd.android.package-archive"
                }
              ]
            }
        """.trimIndent()

        val release = GitHubUpdateManager.parseReleaseJson(sampleJson)
        assertNotNull(release)
        assertEquals("v1.1.0", release!!.tagName)
        assertEquals(2, release.assets.size)

        val apk = GitHubUpdateManager.selectCompatibleApkAsset(release.assets, listOf("arm64-v8a"))
        assertNotNull(apk)
        assertEquals("vyra-arm64-v8a-release.apk", apk!!.name)

        val sha = GitHubUpdateManager.extractSha256(release.releaseNotes)
        assertEquals("0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef", sha)

        val onlyZip = GitHubUpdateManager.selectCompatibleApkAsset(listOf(release.assets.first()), listOf("arm64-v8a"))
        assertNull(onlyZip)
    }

    @Test
    fun `unconfigured repository returns null api url cleanly`() {
        assertFalse(VyraUpdateConfig.isConfigured)
        assertNull(VyraUpdateConfig.latestReleaseApiUrl())
    }
}

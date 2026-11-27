package com.vyra.music.data.remote

import android.content.Context
import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import com.vyra.music.BuildConfig
import com.vyra.music.ui.screens.settings.getInstalledAppVersionInfo
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.security.MessageDigest
import java.util.Locale

data class SemanticVersion(
    val major: Int,
    val minor: Int,
    val patch: Int,
    val build: Int = 0
) : Comparable<SemanticVersion> {
    override fun compareTo(other: SemanticVersion): Int {
        if (major != other.major) return major.compareTo(other.major)
        if (minor != other.minor) return minor.compareTo(other.minor)
        if (patch != other.patch) return patch.compareTo(other.patch)
        return build.compareTo(other.build)
    }
}

data class GitHubReleaseAsset(
    val name: String,
    val downloadUrl: String,
    val sizeBytes: Long,
    val contentType: String
)

data class GitHubReleaseInfo(
    val tagName: String,
    val releaseName: String,
    val releaseNotes: String,
    val publishedAt: String,
    val htmlUrl: String,
    val assets: List<GitHubReleaseAsset>
)

sealed interface UpdateCheckResult {
    data object NotConfigured : UpdateCheckResult
    data class UpToDate(val installedVersion: String, val latestTag: String) : UpdateCheckResult
    data class UpdateAvailable(
        val installedVersion: String,
        val installedBuild: Long,
        val release: GitHubReleaseInfo,
        val apkAsset: GitHubReleaseAsset,
        val expectedSha256: String?
    ) : UpdateCheckResult
    data class NoCompatibleApk(val installedVersion: String, val release: GitHubReleaseInfo) : UpdateCheckResult
    data class NetworkError(val message: String) : UpdateCheckResult
}

sealed interface ApkPrepareResult {
    data class VerifiedReady(val apkFile: File) : ApkPrepareResult
    data class VerificationFailed(val reason: String, val releasePageUrl: String) : ApkPrepareResult
    data class DownloadFailed(val reason: String) : ApkPrepareResult
}

object GitHubUpdateManager {

    private val versionRegex = Regex("""v?(\d+)(?:\.(\d+))?(?:\.(\d+))?(?:\+(\d+))?""")
    private val sha256Regex = Regex("""\b([a-fA-F0-9]{64})\b""")

    fun parseVersion(raw: String): SemanticVersion? {
        val match = versionRegex.find(raw.trim()) ?: return null
        val major = match.groupValues[1].toIntOrNull() ?: return null
        val minor = match.groupValues[2].toIntOrNull() ?: 0
        val patch = match.groupValues[3].toIntOrNull() ?: 0
        val build = match.groupValues[4].toIntOrNull() ?: 0
        return SemanticVersion(major, minor, patch, build)
    }

    fun isReleaseNewer(
        releaseTag: String,
        installedVersionName: String,
        installedVersionCode: Long
    ): Boolean {
        val remote = parseVersion(releaseTag) ?: return false
        val local = parseVersion(installedVersionName) ?: SemanticVersion(0, 0, 0, installedVersionCode.toInt())
        val baseCmp = SemanticVersion(remote.major, remote.minor, remote.patch)
            .compareTo(SemanticVersion(local.major, local.minor, local.patch))
        if (baseCmp != 0) return baseCmp > 0
        return remote.build > installedVersionCode.toInt()
    }

    fun selectCompatibleApkAsset(
        assets: List<GitHubReleaseAsset>,
        supportedAbis: List<String> = Build.SUPPORTED_ABIS.toList()
    ): GitHubReleaseAsset? {
        val apkAssets = assets.filter {
            it.name.endsWith(".apk", ignoreCase = true) &&
                it.downloadUrl.startsWith("https://", ignoreCase = true)
        }
        if (apkAssets.isEmpty()) return null
        for (abi in supportedAbis) {
            val match = apkAssets.firstOrNull { it.name.contains(abi, ignoreCase = true) }
            if (match != null) return match
        }
        return apkAssets.firstOrNull { it.name.contains("universal", ignoreCase = true) }
            ?: apkAssets.firstOrNull()
    }

    fun extractSha256(releaseNotes: String): String? =
        sha256Regex.find(releaseNotes)?.groupValues?.get(1)?.lowercase(Locale.ROOT)

    suspend fun checkForUpdates(context: Context): UpdateCheckResult = withContext(Dispatchers.IO) {
        val apiUrl = VyraUpdateConfig.latestReleaseApiUrl()
            ?: return@withContext UpdateCheckResult.NotConfigured

        val installed = getInstalledAppVersionInfo(context)
        runCatching {
            val connection = (URL(apiUrl).openConnection() as HttpURLConnection).apply {
                requestMethod = "GET"
                connectTimeout = 10_000
                readTimeout = 10_000
                setRequestProperty("Accept", "application/vnd.github+json")
                setRequestProperty("User-Agent", "VYRA/${installed.versionName}")
            }
            try {
                val code = connection.responseCode
                when {
                    code == 404 -> return@withContext UpdateCheckResult.NetworkError(
                        "No published GitHub releases found for this repository."
                    )
                    code == 403 || code == 429 -> return@withContext UpdateCheckResult.NetworkError(
                        "GitHub API rate limit reached. Please try again later."
                    )
                    code !in 200..299 -> return@withContext UpdateCheckResult.NetworkError(
                        "GitHub Releases returned HTTP $code."
                    )
                }
                val json = connection.inputStream.bufferedReader().use { it.readText() }
                val release = parseReleaseJson(json)
                    ?: return@withContext UpdateCheckResult.NetworkError("Invalid release response from GitHub.")

                if (!isReleaseNewer(release.tagName, installed.versionName, installed.buildNumber)) {
                    return@withContext UpdateCheckResult.UpToDate(
                        installedVersion = installed.versionName,
                        latestTag = release.tagName
                    )
                }

                val apkAsset = selectCompatibleApkAsset(release.assets)
                    ?: return@withContext UpdateCheckResult.NoCompatibleApk(
                        installedVersion = installed.versionName,
                        release = release
                    )

                val sha256 = extractSha256(release.releaseNotes)
                    ?: fetchSha256FromSidecarAsset(release.assets, apkAsset.name, installed.versionName)

                UpdateCheckResult.UpdateAvailable(
                    installedVersion = installed.versionName,
                    installedBuild = installed.buildNumber,
                    release = release,
                    apkAsset = apkAsset,
                    expectedSha256 = sha256
                )
            } finally {
                connection.disconnect()
            }
        }.getOrElse { err ->
            UpdateCheckResult.NetworkError(
                err.message ?: "Unable to connect to GitHub Releases. Check your internet connection."
            )
        }
    }

    private fun fetchSha256FromSidecarAsset(
        assets: List<GitHubReleaseAsset>,
        apkName: String,
        versionName: String
    ): String? {
        val sidecar = assets.firstOrNull {
            (it.name.equals("$apkName.sha256", ignoreCase = true) ||
                it.name.contains("sha256", ignoreCase = true)) &&
                it.downloadUrl.startsWith("https://", ignoreCase = true)
        } ?: return null
        return runCatching {
            val conn = (URL(sidecar.downloadUrl).openConnection() as HttpURLConnection).apply {
                connectTimeout = 8_000
                readTimeout = 8_000
                setRequestProperty("User-Agent", "VYRA/$versionName")
            }
            try {
                if (conn.responseCode !in 200..299) return null
                val text = conn.inputStream.bufferedReader().use { it.readText() }
                extractSha256(text)
            } finally {
                conn.disconnect()
            }
        }.getOrNull()
    }

    suspend fun downloadAndVerifyApk(
        context: Context,
        release: GitHubReleaseInfo,
        apkAsset: GitHubReleaseAsset,
        expectedSha256: String?,
        onProgress: (Float) -> Unit
    ): ApkPrepareResult = withContext(Dispatchers.IO) {
        if (expectedSha256.isNullOrBlank()) {
            return@withContext ApkPrepareResult.VerificationFailed(
                reason = "This release does not provide a verifiable SHA-256 checksum. Open the official GitHub release page to review and download manually.",
                releasePageUrl = release.htmlUrl
            )
        }
        if (!apkAsset.downloadUrl.startsWith("https://", ignoreCase = true)) {
            return@withContext ApkPrepareResult.VerificationFailed(
                reason = "Rejected non-HTTPS download URL.",
                releasePageUrl = release.htmlUrl
            )
        }

        val updatesDir = File(context.cacheDir, "updates").apply { if (!exists()) mkdirs() }
        val targetFile = File(updatesDir, "vyra-update.apk")
        if (targetFile.exists()) targetFile.delete()

        runCatching {
            val connection = (URL(apkAsset.downloadUrl).openConnection() as HttpURLConnection).apply {
                connectTimeout = 15_000
                readTimeout = 30_000
                instanceFollowRedirects = true
                setRequestProperty("User-Agent", "VYRA/${BuildConfig.VERSION_NAME}")
            }
            try {
                if (connection.responseCode !in 200..299) {
                    return@withContext ApkPrepareResult.DownloadFailed("Download failed (HTTP ${connection.responseCode}).")
                }
                val totalBytes = connection.contentLengthLong.takeIf { it > 0 } ?: apkAsset.sizeBytes
                val digest = MessageDigest.getInstance("SHA-256")
                val buffer = ByteArray(16 * 1024)
                var downloaded = 0L

                connection.inputStream.use { input ->
                    FileOutputStream(targetFile).use { output ->
                        while (true) {
                            val read = input.read(buffer)
                            if (read <= 0) break
                            output.write(buffer, 0, read)
                            digest.update(buffer, 0, read)
                            downloaded += read
                            if (totalBytes > 0) {
                                onProgress((downloaded.toFloat() / totalBytes.toFloat()).coerceIn(0f, 1f))
                            }
                        }
                    }
                }
                val actualSha256 = digest.digest().joinToString("") { "%02x".format(it) }
                if (!actualSha256.equals(expectedSha256, ignoreCase = true)) {
                    targetFile.delete()
                    return@withContext ApkPrepareResult.VerificationFailed(
                        reason = "Downloaded APK SHA-256 checksum did not match the release checksum.",
                        releasePageUrl = release.htmlUrl
                    )
                }

                val verifyError = verifyApkIdentityAndSignature(context, targetFile)
                if (verifyError != null) {
                    targetFile.delete()
                    return@withContext ApkPrepareResult.VerificationFailed(
                        reason = verifyError,
                        releasePageUrl = release.htmlUrl
                    )
                }

                ApkPrepareResult.VerifiedReady(targetFile)
            } finally {
                connection.disconnect()
            }
        }.getOrElse { err ->
            targetFile.delete()
            ApkPrepareResult.DownloadFailed(err.message ?: "Download interrupted.")
        }
    }

    @Suppress("DEPRECATION")
    private fun verifyApkIdentityAndSignature(context: Context, apkFile: File): String? {
        val pm = context.packageManager
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            PackageManager.GET_SIGNING_CERTIFICATES
        } else {
            PackageManager.GET_SIGNATURES
        }
        val archiveInfo = pm.getPackageArchiveInfo(apkFile.absolutePath, flags)
            ?: return "Downloaded file is not a valid Android APK."
        if (archiveInfo.packageName != context.packageName) {
            return "APK package ID (${archiveInfo.packageName}) does not match VYRA (${context.packageName})."
        }
        val installedInfo = pm.getPackageInfo(context.packageName, flags)
        val installedCerts = extractCertHashes(installedInfo)
        val archiveCerts = extractCertHashes(archiveInfo)
        if (installedCerts.isEmpty() || archiveCerts.isEmpty() || installedCerts != archiveCerts) {
            return "APK signing certificate does not match the installed VYRA signature."
        }
        return null
    }

    @Suppress("DEPRECATION")
    private fun extractCertHashes(info: PackageInfo): Set<String> {
        val signatures = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            info.signingInfo?.apkContentsSigners ?: emptyArray()
        } else {
            info.signatures ?: emptyArray()
        }
        val md = MessageDigest.getInstance("SHA-256")
        return signatures.map { sig ->
            md.digest(sig.toByteArray()).joinToString("") { "%02x".format(it) }
        }.toSet()
    }

    fun launchApkInstaller(context: Context, apkFile: File): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !context.packageManager.canRequestPackageInstalls()) {
            val permIntent = Intent(
                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                Uri.parse("package:${context.packageName}")
            ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            runCatching { context.startActivity(permIntent) }
            return false
        }
        val uri = FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", apkFile)
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        return runCatching {
            context.startActivity(intent)
            true
        }.getOrDefault(false)
    }

    internal fun parseReleaseJson(raw: String): GitHubReleaseInfo? {
        val root = parseJsonObject(raw) ?: return null
        val tagName = (root["tag_name"] as? String)?.trim().orEmpty()
        if (tagName.isBlank()) return null
        val releaseName = (root["name"] as? String)?.trim().orEmpty().ifBlank { tagName }
        val releaseNotes = (root["body"] as? String)?.trim().orEmpty()
        val publishedAt = (root["published_at"] as? String)?.trim().orEmpty()
        val htmlUrl = (root["html_url"] as? String)?.trim().orEmpty()

        @Suppress("UNCHECKED_CAST")
        val rawAssets = (root["assets"] as? List<Map<String, Any?>>).orEmpty()
        val assets = rawAssets.mapNotNull { obj ->
            val name = (obj["name"] as? String)?.trim().orEmpty()
            val url = (obj["browser_download_url"] as? String)?.trim().orEmpty()
            if (name.isBlank() || url.isBlank()) return@mapNotNull null
            val size = (obj["size"] as? Number)?.toLong() ?: 0L
            val contentType = (obj["content_type"] as? String).orEmpty()
            GitHubReleaseAsset(name, url, size, contentType)
        }

        return GitHubReleaseInfo(
            tagName = tagName,
            releaseName = releaseName,
            releaseNotes = releaseNotes,
            publishedAt = publishedAt,
            htmlUrl = htmlUrl,
            assets = assets
        )
    }

    // Minimal pure-Kotlin JSON parser so GitHub release parsing runs on JVM unit tests too.
    private fun parseJsonObject(raw: String): Map<String, Any?>? {
        var i = 0
        val n = raw.length
        fun skipWs() { while (i < n && raw[i].isWhitespace()) i++ }
        fun readStr(): String {
            i++
            val sb = StringBuilder()
            while (i < n) {
                val c = raw[i++]
                when (c) {
                    '"' -> return sb.toString()
                    '\\' -> if (i < n) {
                        when (val e = raw[i++]) {
                            '"', '\\', '/' -> sb.append(e)
                            'b' -> sb.append('\b')
                            'f' -> sb.append('\u000C')
                            'n' -> sb.append('\n')
                            'r' -> sb.append('\r')
                            't' -> sb.append('\t')
                            'u' -> if (i + 4 <= n) {
                                raw.substring(i, i + 4).toIntOrNull(16)?.let { sb.append(it.toChar()) }
                                i += 4
                            }
                            else -> sb.append(e)
                        }
                    }
                    else -> sb.append(c)
                }
            }
            return sb.toString()
        }
        fun readValue(): Any? {
            skipWs()
            if (i >= n) return null
            return when (raw[i]) {
                '"' -> readStr()
                '{' -> {
                    i++
                    val map = mutableMapOf<String, Any?>()
                    while (i < n) {
                        skipWs()
                        if (i < n && raw[i] == '}') { i++; break }
                        if (i < n && raw[i] == ',') { i++; continue }
                        if (i >= n || raw[i] != '"') { i++; continue }
                        val k = readStr()
                        skipWs()
                        if (i < n && raw[i] == ':') i++
                        map[k] = readValue()
                    }
                    map
                }
                '[' -> {
                    i++
                    val list = mutableListOf<Any?>()
                    while (i < n) {
                        skipWs()
                        if (i < n && raw[i] == ']') { i++; break }
                        if (i < n && raw[i] == ',') { i++; continue }
                        list += readValue()
                    }
                    list
                }
                else -> {
                    val start = i
                    while (i < n && raw[i] !in charArrayOf(',', '}', ']') && !raw[i].isWhitespace()) i++
                    val tok = raw.substring(start, i)
                    when (tok) {
                        "null" -> null
                        "true" -> true
                        "false" -> false
                        else -> tok.toLongOrNull() ?: tok.toDoubleOrNull() ?: tok
                    }
                }
            }
        }
        @Suppress("UNCHECKED_CAST")
        return readValue() as? Map<String, Any?>
    }
}

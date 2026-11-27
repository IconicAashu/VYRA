package com.vyra.music.data.remote

object VyraUpdateConfig {
    // Verified VYRA GitHub repository coordinates.
    // No Git remote is configured in this workspace; set OWNER and REPOSITORY to enable live checks.
    val OWNER: String? = null
    val REPOSITORY: String? = null

    val isConfigured: Boolean
        get() = !OWNER.isNullOrBlank() && !REPOSITORY.isNullOrBlank()

    fun latestReleaseApiUrl(): String? {
        val owner = OWNER?.trim()?.takeIf { it.isNotEmpty() } ?: return null
        val repo = REPOSITORY?.trim()?.takeIf { it.isNotEmpty() } ?: return null
        return "https://api.github.com/repos/$owner/$repo/releases/latest"
    }
}

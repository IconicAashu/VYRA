package com.vyra.music.core.model

data class LocalProfile(
    val id: String,
    val name: String,
    val emailLabel: String = "",
    val photoPath: String? = null,
    val pinSaltBase64: String? = null,
    val pinHashBase64: String? = null,
    val biometricEnabled: Boolean = false,
    val isGuest: Boolean = false,
    val createdAtMs: Long = System.currentTimeMillis()
) {
    val hasPin: Boolean
        get() = !pinSaltBase64.isNullOrBlank() && !pinHashBase64.isNullOrBlank()

    val initials: String
        get() {
            val parts = name.trim().split(Regex("\\s+")).filter { it.isNotEmpty() }
            return when {
                parts.isEmpty() -> "G"
                parts.size == 1 -> parts[0].take(2).uppercase()
                else -> "${parts[0].first()}${parts[1].first()}".uppercase()
            }
        }
}

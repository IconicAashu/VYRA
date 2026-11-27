package com.vyra.music.ui.screens.settings

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.widget.Toast
import androidx.core.content.pm.PackageInfoCompat
import com.vyra.music.BuildConfig

object VyraDeveloperInfo {
    const val APP_NAME = "VYRA"
    const val DEVELOPER_NAME = "Aashu Kumar"
    const val DEVELOPER_EMAIL = "aashu@hilmail.co"
    const val GITHUB_PROFILE_URL = "https://github.com/IconicAashu"
    const val TELEGRAM_URL = "https://t.me/VCDevlopement"

    // No VYRA Git remote is configured in this project; keep null so unverified links stay hidden.
    val PROJECT_REPO_URL: String? = null

    const val UPI_PAYEE_NAME = "Aashu Kumar"
    const val UPI_ID = "iconic-aashu@ybl"
}

data class InstalledAppVersionInfo(
    val versionName: String,
    val buildNumber: Long
)

fun getInstalledAppVersionInfo(context: Context): InstalledAppVersionInfo {
    return runCatching {
        val packageInfo = context.packageManager.getPackageInfo(context.packageName, 0)
        InstalledAppVersionInfo(
            versionName = packageInfo.versionName ?: BuildConfig.VERSION_NAME,
            buildNumber = PackageInfoCompat.getLongVersionCode(packageInfo)
        )
    }.getOrElse {
        InstalledAppVersionInfo(
            versionName = BuildConfig.VERSION_NAME,
            buildNumber = BuildConfig.VERSION_CODE.toLong()
        )
    }
}

fun openExternalUrl(context: Context, url: String) {
    val parsed = runCatching { Uri.parse(url) }.getOrNull()
    if (parsed == null || (parsed.scheme != "https" && parsed.scheme != "http")) {
        Toast.makeText(context, "Invalid link.", Toast.LENGTH_SHORT).show()
        return
    }
    val intent = Intent(Intent.ACTION_VIEW, parsed).apply {
        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
    }
    val started = runCatching {
        context.startActivity(intent)
        true
    }.getOrDefault(false)
    if (!started) {
        Toast.makeText(context, "No app available to open this link.", Toast.LENGTH_SHORT).show()
    }
}

fun openDeveloperEmail(context: Context, subject: String = "VYRA Feedback") {
    val intent = Intent(Intent.ACTION_SENDTO).apply {
        data = Uri.parse("mailto:${VyraDeveloperInfo.DEVELOPER_EMAIL}")
        putExtra(Intent.EXTRA_SUBJECT, subject)
        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
    }
    val started = runCatching {
        context.startActivity(intent)
        true
    }.getOrDefault(false)
    if (!started) {
        Toast.makeText(context, "No email app found on this device.", Toast.LENGTH_SHORT).show()
    }
}

fun copyUpiIdToClipboard(context: Context): Boolean {
    return runCatching {
        val clipboard = context.getSystemService(Context.CLIPBOARD_SERVICE) as? ClipboardManager
            ?: return false
        clipboard.setPrimaryClip(ClipData.newPlainText("VYRA UPI ID", VyraDeveloperInfo.UPI_ID))
        true
    }.getOrDefault(false)
}

fun openUpiPaymentApp(context: Context): Boolean {
    val uri = Uri.Builder()
        .scheme("upi")
        .authority("pay")
        .appendQueryParameter("pa", VyraDeveloperInfo.UPI_ID)
        .appendQueryParameter("pn", VyraDeveloperInfo.UPI_PAYEE_NAME)
        .appendQueryParameter("tn", "Support VYRA Development")
        .appendQueryParameter("cu", "INR")
        .build()
    val intent = Intent(Intent.ACTION_VIEW, uri).apply {
        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
    }
    val canResolve = context.packageManager.queryIntentActivities(intent, 0).isNotEmpty()
    if (!canResolve) {
        Toast.makeText(
            context,
            "No UPI payment app installed. You can copy the UPI ID instead.",
            Toast.LENGTH_LONG
        ).show()
        return false
    }
    return runCatching {
        context.startActivity(intent)
        true
    }.getOrElse {
        Toast.makeText(
            context,
            "Unable to open a UPI payment app on this device.",
            Toast.LENGTH_LONG
        ).show()
        false
    }
}

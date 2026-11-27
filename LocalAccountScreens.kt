package com.vyra.music.ui.screens.account

import android.content.Context
import android.net.Uri
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricPrompt
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.Backspace
import androidx.compose.material.icons.automirrored.rounded.Logout
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.CameraAlt
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.CloudDownload
import androidx.compose.material.icons.rounded.CloudUpload
import androidx.compose.material.icons.rounded.DeleteForever
import androidx.compose.material.icons.rounded.Edit
import androidx.compose.material.icons.rounded.Fingerprint
import androidx.compose.material.icons.rounded.Folder
import androidx.compose.material.icons.rounded.Lock
import androidx.compose.material.icons.rounded.MusicNote
import androidx.compose.material.icons.rounded.Palette
import androidx.compose.material.icons.rounded.Person
import androidx.compose.material.icons.rounded.PhotoLibrary
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import androidx.fragment.app.FragmentActivity
import com.vyra.music.core.model.LocalProfile
import com.vyra.music.theme.VyraTheme
import com.vyra.music.ui.components.VyraArtworkImage
import com.vyra.music.ui.components.VyraPrimaryButton
import com.vyra.music.ui.components.VyraTextField
import java.io.File

@Composable
fun LocalWelcomeScreen(
    existingProfiles: List<LocalProfile>,
    onCreateAccountClick: () -> Unit,
    onContinueAsGuest: () -> Unit,
    onSelectProfile: (LocalProfile) -> Unit,
    onImportBackup: (Uri) -> Unit,
    modifier: Modifier = Modifier
) {
    val colors = VyraTheme.colors
    val typography = VyraTheme.typography
    val spacing = VyraTheme.spacing
    val importLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.OpenDocument()
    ) { uri ->
        if (uri != null) onImportBackup(uri)
    }

    Column(
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.SpaceBetween,
        modifier = modifier
            .fillMaxSize()
            .background(colors.background)
            .statusBarsPadding()
            .navigationBarsPadding()
            .padding(horizontal = spacing.panelPadding, vertical = 28.dp)
    ) {
        Spacer(modifier = Modifier.height(12.dp))

        Column(
            horizontalAlignment = Alignment.CenterHorizontally,
            modifier = Modifier.fillMaxWidth()
        ) {
            Box(
                contentAlignment = Alignment.Center,
                modifier = Modifier
                    .size(72.dp)
                    .clip(RoundedCornerShape(18.dp))
                    .background(colors.primary)
            ) {
                Icon(
                    imageVector = Icons.Rounded.MusicNote,
                    contentDescription = null,
                    tint = colors.onPrimary,
                    modifier = Modifier.size(38.dp)
                )
            }
            Spacer(modifier = Modifier.height(22.dp))
            Text(
                text = "VYRA",
                style = typography.heroTitle,
                color = colors.textPrimary,
                textAlign = TextAlign.Center
            )
            Spacer(modifier = Modifier.height(8.dp))
            Text(
                text = "Your offline music library, tailored for you.",
                style = typography.body,
                color = colors.textSecondary,
                textAlign = TextAlign.Center
            )
        }

        if (existingProfiles.isNotEmpty()) {
            Column(
                verticalArrangement = Arrangement.spacedBy(10.dp),
                modifier = Modifier.fillMaxWidth()
            ) {
                Text(
                    text = "Local Profiles",
                    style = typography.caption.copy(fontWeight = FontWeight.SemiBold),
                    color = colors.textSecondary
                )
                existingProfiles.forEach { profile ->
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(VyraTheme.shapes.card)
                            .background(colors.surface)
                            .clickable { onSelectProfile(profile) }
                            .padding(horizontal = 14.dp, vertical = 12.dp)
                    ) {
                        ProfileAvatarCircle(profile = profile, size = 44.dp)
                        Spacer(modifier = Modifier.width(12.dp))
                        Column(modifier = Modifier.weight(1f)) {
                            Text(
                                text = profile.name,
                                style = typography.songTitle,
                                color = colors.textPrimary
                            )
                            Text(
                                text = if (profile.isGuest) "Guest profile" else if (profile.hasPin) "PIN protected" else "Local profile",
                                style = typography.caption,
                                color = colors.textSecondary
                            )
                        }
                        if (profile.hasPin) {
                            Icon(
                                imageVector = Icons.Rounded.Lock,
                                contentDescription = "Locked",
                                tint = colors.textSecondary,
                                modifier = Modifier.size(18.dp)
                            )
                        }
                    }
                }
            }
        }

        Column(
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(10.dp),
            modifier = Modifier.fillMaxWidth()
        ) {
            VyraPrimaryButton(
                text = "Create Account",
                onClick = onCreateAccountClick,
                modifier = Modifier.fillMaxWidth()
            )
            TextButton(onClick = onContinueAsGuest) {
                Text(
                    text = "Continue as Guest",
                    style = typography.button,
                    color = colors.primary
                )
            }
            TextButton(
                onClick = { importLauncher.launch(arrayOf("application/zip", "application/octet-stream", "*/*")) }
            ) {
                Text(
                    text = "Restore from Backup",
                    style = typography.caption.copy(fontWeight = FontWeight.SemiBold),
                    color = colors.textSecondary
                )
            }
        }
    }
}

@Composable
fun CreateLocalProfileScreen(
    onCreate: (name: String, emailLabel: String, photoUri: Uri?, pin: String?, biometricEnabled: Boolean) -> Unit,
    onCancel: () -> Unit,
    modifier: Modifier = Modifier
) {
    val colors = VyraTheme.colors
    val typography = VyraTheme.typography
    val context = LocalContext.current
    val biometricSupported = remember(context) { isBiometricAvailable(context) }

    var name by remember { mutableStateOf("") }
    var emailLabel by remember { mutableStateOf("") }
    var selectedPhotoUri by remember { mutableStateOf<Uri?>(null) }
    var enablePin by remember { mutableStateOf(false) }
    var pinDigits by remember { mutableStateOf("") }
    var useSixDigitPin by remember { mutableStateOf(false) }
    var enableBiometric by remember { mutableStateOf(false) }

    var pendingCameraUri by remember { mutableStateOf<Uri?>(null) }

    val galleryLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.PickVisualMedia()
    ) { uri ->
        if (uri != null) selectedPhotoUri = uri
    }

    val cameraLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.TakePicture()
    ) { success ->
        if (success && pendingCameraUri != null) {
            selectedPhotoUri = pendingCameraUri
        }
    }

    val requiredPinLen = if (useSixDigitPin) 6 else 4
    val canSubmit = name.isNotBlank() && (!enablePin || pinDigits.length == requiredPinLen)

    Column(
        modifier = modifier
            .fillMaxSize()
            .background(colors.background)
            .statusBarsPadding()
            .navigationBarsPadding()
            .verticalScroll(rememberScrollState())
            .padding(horizontal = VyraTheme.spacing.panelPadding, vertical = 20.dp)
    ) {
        Row(
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween,
            modifier = Modifier.fillMaxWidth()
        ) {
            Text(
                text = "Create Account",
                style = typography.heroTitle,
                color = colors.textPrimary
            )
            TextButton(onClick = onCancel) {
                Text("Cancel", color = colors.primary)
            }
        }
        Text(
            text = "Stored strictly on this device. No internet or server needed.",
            style = typography.songSubtitle,
            color = colors.textSecondary
        )
        Spacer(modifier = Modifier.height(22.dp))

        Column(
            horizontalAlignment = Alignment.CenterHorizontally,
            modifier = Modifier.fillMaxWidth()
        ) {
            Box(
                contentAlignment = Alignment.Center,
                modifier = Modifier
                    .size(92.dp)
                    .clip(CircleShape)
                    .background(colors.surface)
            ) {
                if (selectedPhotoUri != null) {
                    VyraArtworkImage(
                        imageUrl = selectedPhotoUri.toString(),
                        fallbackRes = null,
                        contentDescription = "Profile photo",
                        shape = CircleShape,
                        modifier = Modifier.fillMaxSize()
                    )
                } else {
                    Icon(
                        imageVector = Icons.Rounded.Person,
                        contentDescription = null,
                        tint = colors.primary,
                        modifier = Modifier.size(40.dp)
                    )
                }
            }
            Spacer(modifier = Modifier.height(10.dp))
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                TextButton(
                    onClick = {
                        galleryLauncher.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly))
                    }
                ) {
                    Icon(Icons.Rounded.PhotoLibrary, contentDescription = null, tint = colors.primary, modifier = Modifier.size(16.dp))
                    Spacer(modifier = Modifier.width(6.dp))
                    Text("Gallery", color = colors.primary)
                }
                TextButton(
                    onClick = {
                        val photoUri = createTempCameraUri(context)
                        pendingCameraUri = photoUri
                        cameraLauncher.launch(photoUri)
                    }
                ) {
                    Icon(Icons.Rounded.CameraAlt, contentDescription = null, tint = colors.primary, modifier = Modifier.size(16.dp))
                    Spacer(modifier = Modifier.width(6.dp))
                    Text("Take Photo", color = colors.primary)
                }
            }
        }

        Spacer(modifier = Modifier.height(16.dp))
        Text("Name", style = typography.caption, color = colors.textSecondary)
        Spacer(modifier = Modifier.height(6.dp))
        VyraTextField(
            value = name,
            onValueChange = { name = it },
            placeholder = "Your name"
        )

        Spacer(modifier = Modifier.height(14.dp))
        Text("Email (optional label only)", style = typography.caption, color = colors.textSecondary)
        Spacer(modifier = Modifier.height(6.dp))
        VyraTextField(
            value = emailLabel,
            onValueChange = { emailLabel = it },
            placeholder = "name@local",
            keyboardType = KeyboardType.Email
        )

        Spacer(modifier = Modifier.height(18.dp))
        Row(
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween,
            modifier = Modifier.fillMaxWidth()
        ) {
            Column(modifier = Modifier.weight(1f)) {
                Text("PIN Lock", style = typography.songTitle, color = colors.textPrimary)
                Text("Protect your profile with a local salted PIN", style = typography.caption, color = colors.textSecondary)
            }
            Switch(
                checked = enablePin,
                onCheckedChange = {
                    enablePin = it
                    if (!it) {
                        pinDigits = ""
                        enableBiometric = false
                    }
                },
                colors = SwitchDefaults.colors(checkedThumbColor = colors.onPrimary, checkedTrackColor = colors.primary)
            )
        }

        if (enablePin) {
            Spacer(modifier = Modifier.height(10.dp))
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                listOf(false to "4-digit PIN", true to "6-digit PIN").forEach { (isSix, label) ->
                    val selected = useSixDigitPin == isSix
                    Box(
                        modifier = Modifier
                            .clip(RoundedCornerShape(10.dp))
                            .background(if (selected) colors.primaryTint else colors.surface)
                            .border(1.dp, if (selected) colors.primary else Color.Transparent, RoundedCornerShape(10.dp))
                            .clickable {
                                useSixDigitPin = isSix
                                pinDigits = pinDigits.take(if (isSix) 6 else 4)
                            }
                            .padding(horizontal = 12.dp, vertical = 8.dp)
                    ) {
                        Text(label, style = typography.caption, color = if (selected) colors.primary else colors.textPrimary)
                    }
                }
            }
            Spacer(modifier = Modifier.height(10.dp))
            VyraTextField(
                value = pinDigits,
                onValueChange = { raw ->
                    pinDigits = raw.filter { it.isDigit() }.take(requiredPinLen)
                },
                placeholder = "Enter $requiredPinLen-digit PIN",
                isPassword = true,
                keyboardType = KeyboardType.NumberPassword
            )

            if (biometricSupported) {
                Spacer(modifier = Modifier.height(12.dp))
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.SpaceBetween,
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Column(modifier = Modifier.weight(1f)) {
                        Text("Biometric Unlock", style = typography.songTitle, color = colors.textPrimary)
                        Text("Use fingerprint or face to unlock", style = typography.caption, color = colors.textSecondary)
                    }
                    Switch(
                        checked = enableBiometric,
                        onCheckedChange = { enableBiometric = it },
                        colors = SwitchDefaults.colors(checkedThumbColor = colors.onPrimary, checkedTrackColor = colors.primary)
                    )
                }
            }
        }

        Spacer(modifier = Modifier.height(26.dp))
        VyraPrimaryButton(
            text = "Create Profile",
            enabled = canSubmit,
            onClick = {
                onCreate(
                    name,
                    emailLabel,
                    selectedPhotoUri,
                    if (enablePin) pinDigits else null,
                    enableBiometric
                )
            },
            modifier = Modifier.fillMaxWidth()
        )
    }
}

@Composable
fun PinUnlockScreen(
    profile: LocalProfile,
    onVerifyPin: (String) -> Boolean,
    onBiometricSuccess: () -> Unit,
    onSwitchProfile: () -> Unit,
    modifier: Modifier = Modifier
) {
    val colors = VyraTheme.colors
    val typography = VyraTheme.typography
    val context = LocalContext.current
    val haptic = LocalHapticFeedback.current
    val biometricSupported = remember(context) { isBiometricAvailable(context) }

    var enteredPin by remember { mutableStateOf("") }
    var errorText by remember { mutableStateOf<String?>(null) }

    val triggerBiometric: () -> Unit = {
        val activity = context as? FragmentActivity
        if (activity != null && biometricSupported) {
            showBiometricPrompt(
                activity = activity,
                title = "Unlock ${profile.name}",
                subtitle = "Authenticate to open your local VYRA profile",
                onSucceeded = onBiometricSuccess
            )
        }
    }

    LaunchedEffect(profile.id) {
        if (profile.biometricEnabled && biometricSupported) {
            triggerBiometric()
        }
    }

    Column(
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.SpaceBetween,
        modifier = modifier
            .fillMaxSize()
            .background(colors.background)
            .statusBarsPadding()
            .navigationBarsPadding()
            .padding(horizontal = 28.dp, vertical = 28.dp)
    ) {
        Column(horizontalAlignment = Alignment.CenterHorizontally) {
            Spacer(modifier = Modifier.height(20.dp))
            ProfileAvatarCircle(profile = profile, size = 76.dp)
            Spacer(modifier = Modifier.height(14.dp))
            Text(profile.name, style = typography.sectionTitle, color = colors.textPrimary)
            Spacer(modifier = Modifier.height(4.dp))
            Text(
                text = errorText ?: "Enter your PIN to unlock",
                style = typography.songSubtitle,
                color = if (errorText != null) colors.error else colors.textSecondary
            )
            Spacer(modifier = Modifier.height(20.dp))
            Row(horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                repeat(6) { idx ->
                    val filled = idx < enteredPin.length
                    Box(
                        modifier = Modifier
                            .size(14.dp)
                            .clip(CircleShape)
                            .background(if (filled) colors.primary else colors.surface)
                            .border(1.dp, if (filled) colors.primary else colors.divider, CircleShape)
                    )
                }
            }
        }

        Column(
            verticalArrangement = Arrangement.spacedBy(14.dp),
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            val rows = listOf(
                listOf("1", "2", "3"),
                listOf("4", "5", "6"),
                listOf("7", "8", "9"),
                listOf("BIO", "0", "DEL")
            )
            rows.forEach { row ->
                Row(horizontalArrangement = Arrangement.spacedBy(22.dp)) {
                    row.forEach { key ->
                        when (key) {
                            "BIO" -> {
                                IconButton(
                                    onClick = triggerBiometric,
                                    enabled = profile.biometricEnabled && biometricSupported,
                                    modifier = Modifier.size(68.dp)
                                ) {
                                    if (profile.biometricEnabled && biometricSupported) {
                                        Icon(
                                            imageVector = Icons.Rounded.Fingerprint,
                                            contentDescription = "Unlock with biometrics",
                                            tint = colors.primary,
                                            modifier = Modifier.size(30.dp)
                                        )
                                    }
                                }
                            }
                            "DEL" -> {
                                IconButton(
                                    onClick = {
                                        if (enteredPin.isNotEmpty()) {
                                            enteredPin = enteredPin.dropLast(1)
                                            errorText = null
                                        }
                                    },
                                    modifier = Modifier.size(68.dp)
                                ) {
                                    Icon(
                                        imageVector = Icons.AutoMirrored.Rounded.Backspace,
                                        contentDescription = "Delete digit",
                                        tint = colors.textPrimary,
                                        modifier = Modifier.size(24.dp)
                                    )
                                }
                            }
                            else -> {
                                Box(
                                    contentAlignment = Alignment.Center,
                                    modifier = Modifier
                                        .size(68.dp)
                                        .clip(CircleShape)
                                        .background(colors.surface)
                                        .clickable {
                                            haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                            if (enteredPin.length < 6) {
                                                val next = enteredPin + key
                                                enteredPin = next
                                                errorText = null
                                                if (next.length == 4 || next.length == 6) {
                                                    if (onVerifyPin(next)) {
                                                        enteredPin = ""
                                                    } else if (next.length == 6) {
                                                        errorText = "Incorrect PIN"
                                                        enteredPin = ""
                                                    }
                                                }
                                            }
                                        }
                                ) {
                                    Text(
                                        text = key,
                                        style = typography.sectionTitle,
                                        color = colors.textPrimary
                                    )
                                }
                            }
                        }
                    }
                }
            }
        }

        TextButton(onClick = onSwitchProfile) {
            Text("Switch Profile", style = typography.button, color = colors.primary)
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun LocalAccountBottomSheet(
    activeProfile: LocalProfile,
    allProfiles: List<LocalProfile>,
    onDismiss: () -> Unit,
    onSwitchProfile: (String) -> Unit,
    onAddProfileClick: () -> Unit,
    onUpdateProfile: (name: String, email: String, photoUri: Uri?) -> Unit,
    onUpdatePin: (newPin: String?, biometric: Boolean) -> Unit,
    onOpenAppearance: () -> Unit,
    onOpenFolders: () -> Unit,
    onExportBackup: (Uri) -> Unit,
    onImportBackup: (Uri) -> Unit,
    onSignOut: () -> Unit,
    onDeleteAccount: () -> Unit
) {
    val colors = VyraTheme.colors
    val typography = VyraTheme.typography
    val context = LocalContext.current
    val biometricSupported = remember(context) { isBiometricAvailable(context) }

    var showEditDialog by remember { mutableStateOf(false) }
    var showPinDialog by remember { mutableStateOf(false) }
    var showDeleteConfirm by remember { mutableStateOf(false) }

    val exportLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.CreateDocument("application/zip")
    ) { uri ->
        if (uri != null) onExportBackup(uri)
    }

    val importLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.OpenDocument()
    ) { uri ->
        if (uri != null) onImportBackup(uri)
    }

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        containerColor = colors.surface,
        shape = VyraTheme.shapes.topSheet
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .navigationBarsPadding()
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp)
                .padding(bottom = 24.dp)
        ) {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                modifier = Modifier.fillMaxWidth()
            ) {
                ProfileAvatarCircle(profile = activeProfile, size = 56.dp)
                Spacer(modifier = Modifier.width(14.dp))
                Column(modifier = Modifier.weight(1f)) {
                    Text(activeProfile.name, style = typography.sectionTitle, color = colors.textPrimary)
                    if (activeProfile.emailLabel.isNotBlank()) {
                        Text(activeProfile.emailLabel, style = typography.songSubtitle, color = colors.textSecondary)
                    } else if (activeProfile.isGuest) {
                        Text("Guest (Local only)", style = typography.songSubtitle, color = colors.textSecondary)
                    }
                }
            }

            if (allProfiles.size > 1) {
                Spacer(modifier = Modifier.height(16.dp))
                Text("Switch Profile", style = typography.caption, color = colors.textSecondary)
                Spacer(modifier = Modifier.height(8.dp))
                allProfiles.filter { it.id != activeProfile.id }.forEach { other ->
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(VyraTheme.shapes.card)
                            .clickable {
                                onSwitchProfile(other.id)
                                onDismiss()
                            }
                            .padding(vertical = 8.dp, horizontal = 4.dp)
                    ) {
                        ProfileAvatarCircle(profile = other, size = 34.dp)
                        Spacer(modifier = Modifier.width(10.dp))
                        Text(other.name, style = typography.body, color = colors.textPrimary, modifier = Modifier.weight(1f))
                        if (other.hasPin) {
                            Icon(Icons.Rounded.Lock, contentDescription = null, tint = colors.textSecondary, modifier = Modifier.size(16.dp))
                        }
                    }
                }
            }

            Spacer(modifier = Modifier.height(14.dp))
            HorizontalDivider(color = colors.divider)
            Spacer(modifier = Modifier.height(6.dp))

            AccountMenuRow(Icons.Rounded.Add, "Add Local Profile") {
                onDismiss()
                onAddProfileClick()
            }
            if (!activeProfile.isGuest) {
                AccountMenuRow(Icons.Rounded.Edit, "Edit Profile") {
                    showEditDialog = true
                }
                AccountMenuRow(Icons.Rounded.Lock, if (activeProfile.hasPin) "Change PIN & Biometrics" else "Set PIN & Biometrics") {
                    showPinDialog = true
                }
            }
            AccountMenuRow(Icons.Rounded.Palette, "Appearance") {
                onDismiss()
                onOpenAppearance()
            }
            AccountMenuRow(Icons.Rounded.Folder, "Library Folders") {
                onDismiss()
                onOpenFolders()
            }
            AccountMenuRow(Icons.Rounded.CloudUpload, "Backup Profile (.zip)") {
                val safeName = activeProfile.name.replace(Regex("[^a-zA-Z0-9_-]"), "_").ifBlank { "profile" }
                exportLauncher.launch("vyra_${safeName}_backup.zip")
            }
            AccountMenuRow(Icons.Rounded.CloudDownload, "Restore Profile from Backup") {
                importLauncher.launch(arrayOf("application/zip", "application/octet-stream", "*/*"))
            }
            AccountMenuRow(Icons.AutoMirrored.Rounded.Logout, "Sign Out") {
                onDismiss()
                onSignOut()
            }
            AccountMenuRow(Icons.Rounded.DeleteForever, "Delete Account", tint = colors.error) {
                showDeleteConfirm = true
            }
        }
    }

    if (showEditDialog) {
        var editName by remember(activeProfile.id) { mutableStateOf(activeProfile.name) }
        var editEmail by remember(activeProfile.id) { mutableStateOf(activeProfile.emailLabel) }
        var editPhoto by remember(activeProfile.id) { mutableStateOf<Uri?>(null) }
        val picker = rememberLauncherForActivityResult(ActivityResultContracts.PickVisualMedia()) { uri ->
            if (uri != null) editPhoto = uri
        }

        AlertDialog(
            onDismissRequest = { showEditDialog = false },
            title = { Text("Edit Profile") },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    TextButton(
                        onClick = { picker.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly)) }
                    ) {
                        Text("Change Photo", color = colors.primary)
                    }
                    VyraTextField(value = editName, onValueChange = { editName = it }, placeholder = "Name")
                    VyraTextField(value = editEmail, onValueChange = { editEmail = it }, placeholder = "Email label")
                }
            },
            confirmButton = {
                TextButton(
                    onClick = {
                        onUpdateProfile(editName, editEmail, editPhoto)
                        showEditDialog = false
                    }
                ) { Text("Save", color = colors.primary) }
            },
            dismissButton = {
                TextButton(onClick = { showEditDialog = false }) { Text("Cancel", color = colors.textSecondary) }
            }
        )
    }

    if (showPinDialog) {
        var newPin by remember { mutableStateOf("") }
        var bio by remember(activeProfile.biometricEnabled) { mutableStateOf(activeProfile.biometricEnabled) }
        AlertDialog(
            onDismissRequest = { showPinDialog = false },
            title = { Text("PIN & Biometrics") },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    VyraTextField(
                        value = newPin,
                        onValueChange = { newPin = it.filter { c -> c.isDigit() }.take(6) },
                        placeholder = "New 4 or 6-digit PIN (blank removes)",
                        isPassword = true,
                        keyboardType = KeyboardType.NumberPassword
                    )
                    if (biometricSupported) {
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.SpaceBetween,
                            modifier = Modifier.fillMaxWidth()
                        ) {
                            Text("Biometric Unlock", style = typography.body)
                            Switch(checked = bio, onCheckedChange = { bio = it })
                        }
                    }
                }
            },
            confirmButton = {
                TextButton(
                    enabled = newPin.isEmpty() || newPin.length == 4 || newPin.length == 6,
                    onClick = {
                        onUpdatePin(newPin.takeIf { it.isNotEmpty() }, bio)
                        showPinDialog = false
                    }
                ) { Text("Save", color = colors.primary) }
            },
            dismissButton = {
                TextButton(onClick = { showPinDialog = false }) { Text("Cancel", color = colors.textSecondary) }
            }
        )
    }

    if (showDeleteConfirm) {
        AlertDialog(
            onDismissRequest = { showDeleteConfirm = false },
            title = { Text("Delete Account?") },
            text = { Text("Removes \"${activeProfile.name}\" and its playlists/favorites/settings. Your music files on device storage will never be touched.") },
            confirmButton = {
                TextButton(
                    onClick = {
                        showDeleteConfirm = false
                        onDismiss()
                        onDeleteAccount()
                    }
                ) { Text("Delete", color = colors.error) }
            },
            dismissButton = {
                TextButton(onClick = { showDeleteConfirm = false }) { Text("Cancel", color = colors.textSecondary) }
            }
        )
    }
}

@Composable
private fun AccountMenuRow(
    icon: ImageVector,
    label: String,
    tint: Color = VyraTheme.colors.textPrimary,
    onClick: () -> Unit
) {
    Row(
        verticalAlignment = Alignment.CenterVertically,
        modifier = Modifier
            .fillMaxWidth()
            .clip(VyraTheme.shapes.card)
            .clickable(onClick = onClick)
            .padding(vertical = 13.dp, horizontal = 6.dp)
    ) {
        Icon(icon, contentDescription = null, tint = tint, modifier = Modifier.size(21.dp))
        Spacer(modifier = Modifier.width(14.dp))
        Text(label, style = VyraTheme.typography.body, color = tint)
    }
}

@Composable
fun ProfileAvatarCircle(
    profile: LocalProfile,
    size: androidx.compose.ui.unit.Dp
) {
    val colors = VyraTheme.colors
    val typography = VyraTheme.typography
    Box(
        contentAlignment = Alignment.Center,
        modifier = Modifier
            .size(size)
            .clip(CircleShape)
            .background(colors.primaryTint)
    ) {
        if (!profile.photoPath.isNullOrBlank()) {
            VyraArtworkImage(
                imageUrl = File(profile.photoPath).toURI().toString(),
                fallbackRes = null,
                contentDescription = profile.name,
                shape = CircleShape,
                modifier = Modifier.fillMaxSize()
            )
        } else {
            Text(
                text = profile.initials,
                style = typography.caption.copy(fontWeight = FontWeight.Bold),
                color = colors.primary
            )
        }
    }
}

private fun createTempCameraUri(context: Context): Uri {
    val dir = File(context.cacheDir, "camera").apply { if (!exists()) mkdirs() }
    val file = File(dir, "avatar_capture_${System.currentTimeMillis()}.jpg")
    return FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", file)
}

private fun isBiometricAvailable(context: Context): Boolean {
    val manager = BiometricManager.from(context)
    return manager.canAuthenticate(BiometricManager.Authenticators.BIOMETRIC_WEAK) ==
        BiometricManager.BIOMETRIC_SUCCESS
}

private fun showBiometricPrompt(
    activity: FragmentActivity,
    title: String,
    subtitle: String,
    onSucceeded: () -> Unit
) {
    val executor = ContextCompat.getMainExecutor(activity)
    val prompt = BiometricPrompt(
        activity,
        executor,
        object : BiometricPrompt.AuthenticationCallback() {
            override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult) {
                super.onAuthenticationSucceeded(result)
                onSucceeded()
            }
        }
    )
    val info = BiometricPrompt.PromptInfo.Builder()
        .setTitle(title)
        .setSubtitle(subtitle)
        .setNegativeButtonText("Use PIN")
        .build()
    prompt.authenticate(info)
}

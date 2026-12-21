package com.aartiq.aavija

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.SystemClock
import android.provider.Settings
import android.view.WindowManager
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.Crossfade
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.snap
import androidx.compose.animation.core.tween
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.focusable
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.waitForUpOrCancellation
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ColorFilter
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.withTransform
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.input.key.KeyEventType
import androidx.compose.ui.input.key.key
import androidx.compose.ui.input.key.onKeyEvent
import androidx.compose.ui.input.key.type
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.platform.LocalLifecycleOwner
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlin.math.cos
import kotlin.math.sin

/**
 * Aavija's cinematic first launch.
 *
 * Seven full-screen scenes, in the order the product guide requires:
 *   1. Come here.                 (logo, Begin)
 *   2. Your camera sees the gesture. (Allow camera)
 *   3. Close your hand to grab.   (real camera practice)
 *   4. Open it to catch.          (fist → open within ten seconds)
 *   5. Sign in with Google.       (optional, skipped freely)
 *   6. Find your device.          (real PIN pairing, or Pair later)
 *   7. You're ready.              (logo, Open the app)
 *
 * The practice scenes share the app's existing MediaPipe pipeline through
 * [GestureCameraController.setPracticeMode], which exposes only settled hand
 * poses. No frame is saved, sent, or screenshotted while this screen is open.
 */
@Composable
fun FirstLaunchOnboarding(
    runtime: AavijaRuntime,
    advertiser: BonjourAdvertiser,
    macDiscovery: MacDiscovery,
    onComplete: () -> Unit,
    modifier: Modifier = Modifier,
    authManager: AavijaAuthManager? = null,
    onSignInGoogle: (() -> Unit)? = null,
) {
    val context = LocalContext.current
    val pad = 24.dp
    val deep = Color(0xFF04101C)
    val sea = Color(0xFF12495A)
    val cyan = Color(0xFF6FE0F2)
    val ice = Color(0xFFEAF6FB)
    val mist = Color(0xFF93B4C2)

    val reduceMotion = remember { !android.animation.ValueAnimator.areAnimatorsEnabled() }
    val haptic = LocalHapticFeedback.current
    val controller = runtime.gestureCamera


    var scene by rememberSaveable { mutableIntStateOf(0) }
    var soundOn by rememberSaveable {
        mutableStateOf(runtime.settingsStore.state.value.soundEffectsEnabled)
    }
    var cameraGranted by rememberSaveable {
        mutableStateOf(
            ContextCompat.checkSelfPermission(context, Manifest.permission.CAMERA) ==
                PackageManager.PERMISSION_GRANTED
        )
    }
    var hasRequestedCamera by rememberSaveable { mutableStateOf(false) }
    var cameraAttempt by rememberSaveable { mutableIntStateOf(0) }
    var fallback by rememberSaveable { mutableStateOf(PracticeFallback.NONE) }
    var burst by remember { mutableIntStateOf(0) }
    var cameraOwned by remember { mutableStateOf(false) }
    var lifecycleResumed by remember { mutableStateOf(true) }
    var permissionDeniedPermanently by rememberSaveable { mutableStateOf(false) }
    var noHandHint by remember { mutableStateOf(false) }

    val hasCamera = remember {
        context.packageManager.hasSystemFeature(PackageManager.FEATURE_CAMERA_ANY)
    }
    val cameraError by controller.error.collectAsState()
    val handPresent by controller.handPresent.collectAsState()
    val palm by controller.palm.collectAsState()
    val adState by advertiser.state.collectAsState()
    val pin by advertiser.typedPin.collectAsState()
    val macs by macDiscovery.macs.collectAsState()

    val permissionLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.RequestPermission(),
    ) { granted ->
        runtime.endExternalPrompt()
        cameraGranted = granted
        hasRequestedCamera = true
        if (granted) {
            fallback = PracticeFallback.NONE
            cameraAttempt += 1
            if (scene == 1) scene = 2
        } else {
            val activity = context.findActivity()
            permissionDeniedPermanently = activity != null &&
                !ActivityCompat.shouldShowRequestPermissionRationale(activity, Manifest.permission.CAMERA)
            fallback = PracticeFallback.PERMISSION
            if (scene == 1) scene = 2
        }
    }

    fun requestCamera() {
        if (cameraGranted) {
            if (scene == 1) scene = 2
            return
        }
        if (!hasCamera) {
            fallback = PracticeFallback.NO_CAMERA
            scene = 2
            return
        }
        runtime.beginExternalPrompt()
        permissionLauncher.launch(Manifest.permission.CAMERA)
    }

    fun complete() {
        AavijaSounds.enabled = soundOn
        AavijaSounds.stopAmbient()
        onComplete()
    }

    fun playGrab() {
        if (!soundOn) return
        AavijaSounds.grab()
        if (runtime.settingsStore.state.value.hapticsEnabled) {
            haptic.performHapticFeedback(HapticFeedbackType.LongPress)
        }
    }

    fun playRelease() {
        if (!soundOn) return
        AavijaSounds.release()
        if (runtime.settingsStore.state.value.hapticsEnabled) {
            haptic.performHapticFeedback(HapticFeedbackType.LongPress)
        }
    }

    // Very low ambient music across the six setup scenes. It pauses with the
    // app, stops on mute, and never plays outside this flow.
    LaunchedEffect(soundOn, lifecycleResumed) {
        when {
            !soundOn -> AavijaSounds.stopAmbient()
            lifecycleResumed -> AavijaSounds.startAmbient(context)
            else -> AavijaSounds.pauseAmbient()
        }
    }

    // Stop the camera when this screen is not visible or not practising.
    val lifecycleOwner = LocalLifecycleOwner.current
    DisposableEffect(lifecycleOwner) {
        val observer = LifecycleEventObserver { _, event ->
            when (event) {
                Lifecycle.Event.ON_START -> {
                    lifecycleResumed = true
                    val nowGranted = ContextCompat.checkSelfPermission(
                        context,
                        Manifest.permission.CAMERA,
                    ) == PackageManager.PERMISSION_GRANTED
                    if (nowGranted && !cameraGranted) {
                        cameraGranted = true
                        if (fallback == PracticeFallback.PERMISSION) {
                            fallback = PracticeFallback.NONE
                        }
                        cameraAttempt += 1
                    }
                }
                Lifecycle.Event.ON_STOP -> {
                    lifecycleResumed = false
                    if (cameraOwned && controller.isRunning) controller.release()
                }
                else -> Unit
            }
        }
        lifecycleOwner.lifecycle.addObserver(observer)
        onDispose {
            lifecycleOwner.lifecycle.removeObserver(observer)
            if (cameraOwned && controller.isRunning) controller.release()
            controller.setPracticeMode(false)
            AavijaSounds.stopAmbient()
        }
    }

    val wantsCamera = scene in 2..3 &&
        cameraGranted &&
        hasCamera &&
        lifecycleResumed &&
        fallback == PracticeFallback.NONE

    LaunchedEffect(wantsCamera, fallback, cameraAttempt, scene) {
        if (wantsCamera) {
            if (!controller.isRunning) {
                controller.setPracticeMode(true)
                controller.start()
                cameraOwned = true
            } else {
                // Gesture mode already owns the camera. Borrow it read-only and
                // never release it when the walkthrough closes. If we started
                // it for practice earlier, cameraOwned stays true.
                controller.setPracticeMode(true)
            }
        } else {
            if (cameraOwned && controller.isRunning) controller.release()
            cameraOwned = false
            controller.setPracticeMode(false)
        }
    }

    LaunchedEffect(cameraError, scene) {
        if (cameraError != null && scene in 2..3 && fallback == PracticeFallback.NONE) {
            // Give setPracticeMode/start a moment to clear a stale message from
            // an earlier attempt before treating this as a live failure.
            delay(800)
            if (controller.error.value != null) fallback = PracticeFallback.TRACKER
        }
    }

    // The practice state machine: read-only poses in, UI state out.
    val practice = remember { GesturePractice() }
    var practiceState by remember { mutableStateOf(GesturePractice.State()) }

    LaunchedEffect(scene, fallback) {
        practice.reset()
        practiceState = GesturePractice.State()
        noHandHint = false
        if (scene != 2 && scene != 3) return@LaunchedEffect
        while (isActive) {
            val next = practice.tick(controller.pose.value, SystemClock.elapsedRealtime())
            val grabbedNow = next.held && !practiceState.held
            val openedNow = next.opened && !practiceState.opened
            if (grabbedNow) playGrab()
            if (openedNow) {
                playRelease()
                burst += 1
            }
            practiceState = next
            delay(80)
        }
    }

    // After five seconds with no hand, say how to stand — not an error.
    LaunchedEffect(scene, handPresent, fallback) {
        noHandHint = false
        if (scene in 2..3 && cameraGranted && hasCamera &&
            fallback == PracticeFallback.NONE && !handPresent
        ) {
            delay(5_000)
            if (!controller.handPresent.value && scene in 2..3) noHandHint = true
        }
    }

    val cameraSucceeded = when (scene) {
        2 -> practiceState.held
        3 -> practiceState.opened
        else -> false
    }
    val sceneSucceeded = cameraSucceeded

    val displayPalm = remember(palm) { palm?.let { HandPoint(1f - it.x, it.y, it.z) } }
    val lightHeld = when (scene) {
        2 -> practiceState.held
        3 -> practiceState.held || practiceState.opened
        else -> false
    }

    BackHandler {
        if (scene > 0) {
            scene -= 1
        } else {
            complete()
        }
    }

    Box(
        modifier = modifier
            .fillMaxSize()
            .background(deep),
    ) {
        CinematicBackdrop(
            palm = displayPalm,
            held = lightHeld,
            burst = burst,
            quiet = scene == 1 || scene == 4 || scene == 5,
            holdProgress = practiceState.holdProgress,
            reduceMotion = reduceMotion,
            modifier = Modifier.fillMaxSize(),
        )

        Column(
            modifier = Modifier
                .fillMaxSize()
                .statusBarsPadding()
                .navigationBarsPadding(),
        ) {
            OnboardingTopBar(
                scene = scene,
                totalScenes = 7,
                soundOn = soundOn,
                onToggleSound = {
                    soundOn = !soundOn
                    AavijaSounds.enabled = soundOn
                    runtime.settingsStore.setSoundEffectsEnabled(soundOn)
                },
                onSkip = { complete() },
                cyan = cyan,
                ice = ice,
                mist = mist,
            )

            Crossfade(
                targetState = scene,
                animationSpec = if (reduceMotion) snap() else tween(420, easing = FastOutSlowInEasing),
                label = "onboarding_scene",
                modifier = Modifier
                    .fillMaxWidth()
                    .weight(1f),
            ) { current ->
                Box(
                    modifier = Modifier
                        .fillMaxSize()
                        .padding(horizontal = 28.dp),
                    contentAlignment = Alignment.Center,
                ) {
                    when (current) {
                        0 -> LogoScene(reduceMotion = reduceMotion)
                        1 -> CameraPermissionScene(
                            granted = cameraGranted,
                            hasCamera = hasCamera,
                            cameraError = cameraError,
                            cyan = cyan,
                            ice = ice,
                            mist = mist,
                        )
                        2, 3 -> PracticeScene(
                            scene = current,
                            fallback = fallback,
                            cameraGranted = cameraGranted,
                            hasCamera = hasCamera,
                            permissionDeniedPermanently = permissionDeniedPermanently,
                            cameraError = cameraError,
                            noHandHint = noHandHint,
                            practiceState = practiceState,
                            onRequestCamera = { requestCamera() },
                            onRetryCamera = {
                                fallback = PracticeFallback.NONE
                                cameraAttempt += 1
                            },
                            onOpenSettings = {
                                val intent = Intent(
                                    Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                    Uri.parse("package:${context.packageName}"),
                                ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                context.startActivity(intent)
                            },
                            onSkip = { complete() },
                            cyan = cyan,
                            ice = ice,
                            mist = mist,
                        )
                        4 -> GoogleSignInScene(
                            authManager = authManager,
                            onSignIn = onSignInGoogle,
                            ice = ice,
                            mist = mist,
                        )
                        5 -> PairingScene(
                            advertiser = advertiser,
                            macs = macs,
                            state = adState,
                            pin = pin,
                            cyan = cyan,
                            ice = ice,
                            mist = mist,
                        )
                        6 -> LogoScene(reduceMotion = reduceMotion)
                    }
                }
            }

            OnboardingCaption(
                scene = scene,
                succeeded = if (scene == 5) adState.isPaired || adState.pairedMacName != null else sceneSucceeded,
                timedOut = practiceState.timedOut,
                reduceMotion = reduceMotion,
                cyan = cyan,
                ice = ice,
                mist = mist,
                onPrimary = {
                    when (scene) {
                        0 -> scene = 1
                        1 -> requestCamera()
                        2 -> when {
                            sceneSucceeded -> scene = 3
                            !cameraGranted && hasCamera -> requestCamera()
                        }
                        3 -> when {
                            sceneSucceeded -> scene = 4
                            !cameraGranted && hasCamera -> requestCamera()
                        }
                        // Sign-in is optional: Continue always advances.
                        4 -> scene = 5
                        5 -> scene = 6
                        6 -> complete()
                    }
                },
                primaryLabel = primaryLabel(scene, sceneSucceeded, adState, cameraGranted),
                primaryEnabled = primaryEnabled(scene, sceneSucceeded, cameraGranted, hasCamera),
            )
        }
    }
}

private enum class PracticeFallback { NONE, PERMISSION, NO_CAMERA, TRACKER }

private fun primaryLabel(
    scene: Int,
    succeeded: Boolean,
    state: BonjourAdvertiser.AdState,
    cameraGranted: Boolean,
): String = when (scene) {
    0 -> "Begin"
    1 -> if (cameraGranted) "Continue" else "Allow camera"
    2 -> when {
        succeeded -> "Continue"
        !cameraGranted -> "Allow camera"
        else -> "Close your hand"
    }
    3 -> when {
        succeeded -> "Continue"
        !cameraGranted -> "Allow camera"
        else -> "Open your palm"
    }
    4 -> "Continue"
    5 -> if (state.isPaired || state.pairedMacName != null) "Continue" else "Pair later"
    else -> "Open the app"
}

private fun primaryEnabled(
    scene: Int,
    succeeded: Boolean,
    cameraGranted: Boolean,
    hasCamera: Boolean,
): Boolean = when (scene) {
    2, 3 -> succeeded || (!cameraGranted && hasCamera)
    1 -> true
    else -> true
}

@Composable
private fun OnboardingTopBar(
    scene: Int,
    totalScenes: Int,
    soundOn: Boolean,
    onToggleSound: () -> Unit,
    onSkip: () -> Unit,
    cyan: Color,
    ice: Color,
    mist: Color,
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 20.dp, vertical = 16.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Row(
            modifier = Modifier.weight(1f),
            horizontalArrangement = Arrangement.spacedBy(6.dp),
        ) {
            repeat(totalScenes) { index ->
                val on = index <= scene
                val color by animateColorAsState(
                    if (on) cyan else Color.White.copy(alpha = 0.13f),
                    tween(420),
                    label = "progress_$index",
                )
                Box(
                    modifier = Modifier
                        .weight(1f)
                        .height(3.dp)
                        .clip(RoundedCornerShape(3.dp))
                        .background(color),
                )
            }
        }
        Spacer(Modifier.width(12.dp))
        Image(
            painter = painterResource(
                id = if (soundOn) R.drawable.ic_volume_on else R.drawable.ic_volume_off,
            ),
            contentDescription = if (soundOn) "Mute sounds" else "Unmute sounds",
            colorFilter = ColorFilter.tint(if (soundOn) cyan else mist),
            contentScale = ContentScale.Fit,
            modifier = Modifier
                .clip(CircleShape)
                .clickable(onClick = onToggleSound)
                .padding(8.dp)
                .size(22.dp),
        )
        TextButton(onClick = onSkip) {
            Text(
                text = if (scene == 4) "Pair later" else "Skip",
                fontSize = 15.sp,
                fontWeight = FontWeight.Medium,
                color = if (scene == 4) cyan else mist,
            )
        }
    }
}

@Composable
private fun LogoScene(reduceMotion: Boolean) {
    var arrived by remember { mutableStateOf(false) }
    LaunchedEffect(Unit) { arrived = true }
    val entrance = if (reduceMotion) 0 else 1600
    val delay = if (reduceMotion) 0 else 300
    val alpha by animateFloatAsState(
        targetValue = if (arrived) 1f else 0f,
        animationSpec = tween(entrance, delayMillis = delay, easing = FastOutSlowInEasing),
        label = "logo_alpha",
    )
    val shift by animateFloatAsState(
        targetValue = if (arrived) 0f else 22f,
        animationSpec = tween(entrance, delayMillis = delay, easing = FastOutSlowInEasing),
        label = "logo_shift",
    )
    val scale by animateFloatAsState(
        targetValue = if (arrived) 1f else 0.92f,
        animationSpec = androidx.compose.animation.core.spring(
            dampingRatio = 0.80f,
            stiffness = 160f,
        ),
        label = "logo_scale",
    )

    Box(
        modifier = Modifier.fillMaxSize(),
        contentAlignment = Alignment.Center,
    ) {
        Image(
            painter = painterResource(id = R.drawable.aavija_logo_wide),
            contentDescription = "આવી જા",
            contentScale = ContentScale.Fit,
            modifier = Modifier
                .fillMaxWidth(0.82f)
                .widthIn(max = 330.dp)
                .aspectRatio(1536f / 304f)
                .graphicsLayer {
                    this.alpha = alpha
                    translationY = shift.dp.toPx()
                    scaleX = scale
                    scaleY = scale
                },
        )
    }
}

@Composable
private fun CameraPermissionScene(
    granted: Boolean,
    hasCamera: Boolean,
    cameraError: String?,
    cyan: Color,
    ice: Color,
    mist: Color,
) {
    Column(
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center,
    ) {
        Box(
            modifier = Modifier
                .size(150.dp)
                .clip(CircleShape)
                .background(
                    Brush.radialGradient(
                        listOf(cyan.copy(alpha = 0.24f), Color.Transparent),
                    )
                ),
            contentAlignment = Alignment.Center,
        ) {
            Surface(
                shape = CircleShape,
                color = Color.Transparent,
                border = BorderStroke(1.dp, cyan.copy(alpha = 0.35f)),
                modifier = Modifier.size(96.dp),
            ) {
                Box(contentAlignment = Alignment.Center) {
                    Image(
                        painter = painterResource(id = R.drawable.ic_eye_transparent),
                        contentDescription = null,
                        colorFilter = ColorFilter.tint(if (granted) Color(0xFF7CF7C4) else cyan),
                        modifier = Modifier.size(46.dp),
                    )
                }
            }
        }
        Spacer(Modifier.height(26.dp))
        Text(
            text = if (!hasCamera) {
                "No camera found"
            } else if (granted) {
                "Camera access is on"
            } else {
                "Camera access is off"
            },
            fontSize = 24.sp,
            fontWeight = FontWeight.Bold,
            color = ice,
            textAlign = TextAlign.Center,
        )
        Spacer(Modifier.height(10.dp))
        Text(
            text = if (!hasCamera) {
                "This device doesn't have a camera. You can still finish setup."
            } else if (granted) {
                "Aavija only looks for your hand while you practice. Frames are never recorded or sent."
            } else {
                "Aavija needs the camera to see your hand. It runs only while you practice, and frames are never recorded or sent."
            },
            fontSize = 16.sp,
            lineHeight = 23.sp,
            color = mist,
            textAlign = TextAlign.Center,
        )
        if (cameraError != null) {
            Spacer(Modifier.height(12.dp))
            Text(
                text = cameraError,
                fontSize = 13.sp,
                color = Color(0xFFF59E0B),
                textAlign = TextAlign.Center,
            )
        }
    }
}

@Composable
private fun PracticeScene(
    scene: Int,
    fallback: PracticeFallback,
    cameraGranted: Boolean,
    hasCamera: Boolean,
    permissionDeniedPermanently: Boolean,
    cameraError: String?,
    noHandHint: Boolean,
    practiceState: GesturePractice.State,
    onRequestCamera: () -> Unit,
    onRetryCamera: () -> Unit,
    onOpenSettings: () -> Unit,
    onSkip: () -> Unit,
    cyan: Color,
    ice: Color,
    mist: Color,
) {
    val effectiveFallback = if (!cameraGranted) PracticeFallback.PERMISSION else fallback
    val showCamera = cameraGranted && hasCamera &&
        fallback != PracticeFallback.PERMISSION &&
        fallback != PracticeFallback.NO_CAMERA &&
        fallback != PracticeFallback.TRACKER

    Column(
        modifier = Modifier.fillMaxSize(),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center,
    ) {
        if (showCamera) {
            // No camera preview: the cinematic field is the practice surface,
            // so the light itself reacts to the hand without a mirrored video.
            Text(
                text = when {
                    scene == 2 && practiceState.held -> "\u0A9C\u0AA4\u0AC1\u0A82 \u0A9B\u0AC7"
                    scene == 3 && practiceState.opened -> "\u0A86\u0AB5\u0AA4\u0AC1\u0A82 \u0A9B\u0AC7"
                    scene == 3 && practiceState.held -> "Now open your palm"
                    scene == 2 -> "Close your fist"
                    else -> "Close your fist, then open it"
                },
                fontSize = 15.sp,
                fontWeight = FontWeight.SemiBold,
                color = if (practiceState.held) cyan else mist,
                textAlign = TextAlign.Center,
            )
            Spacer(Modifier.height(10.dp))
            if (noHandHint && !practiceState.held) {
                Text(
                    text = "Hold your hand about an arm's length from the camera.",
                    fontSize = 14.sp,
                    color = Color(0xFFFDE68A),
                    textAlign = TextAlign.Center,
                    modifier = Modifier.padding(horizontal = 16.dp),
                )
                Spacer(Modifier.height(8.dp))
            }
        } else {
            // Camera needed for the real gesture: ask for it instead of
            // offering a simulated tap demo.
            Surface(
                shape = RoundedCornerShape(22.dp),
                color = Color(0xFF0A1C28),
                border = BorderStroke(1.dp, Color.White.copy(alpha = 0.10f)),
                modifier = Modifier.fillMaxWidth(),
            ) {
                Column(
                    modifier = Modifier.padding(20.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,
                ) {
                    Image(
                        painter = painterResource(id = R.drawable.ic_eye_transparent),
                        contentDescription = null,
                        colorFilter = ColorFilter.tint(cyan),
                        modifier = Modifier.size(44.dp),
                    )
                    Spacer(Modifier.height(10.dp))
                    Text(
                        text = when (effectiveFallback) {
                            PracticeFallback.PERMISSION -> "Camera permission needed"
                            PracticeFallback.NO_CAMERA -> "No camera on this device"
                            else -> "Hand tracking couldn't start"
                        },
                        fontSize = 17.sp,
                        fontWeight = FontWeight.Bold,
                        color = ice,
                        textAlign = TextAlign.Center,
                    )
                    Spacer(Modifier.height(6.dp))
                    Text(
                        text = when (effectiveFallback) {
                            PracticeFallback.PERMISSION ->
                                "Aavija can't see the gesture without the camera. It only runs while you practise, and no frames are recorded or sent."
                            PracticeFallback.NO_CAMERA ->
                                "This device has no camera, so the hand gesture can't be practised here. You can still finish setup."
                            else ->
                                cameraError ?: "The on-device hand model did not start. Your files and privacy are unaffected."
                        },
                        fontSize = 13.sp,
                        lineHeight = 19.sp,
                        color = mist,
                        textAlign = TextAlign.Center,
                    )
                    Spacer(Modifier.height(14.dp))
                    when (effectiveFallback) {
                        PracticeFallback.PERMISSION -> {
                            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                Button(
                                    onClick = onRequestCamera,
                                    colors = ButtonDefaults.buttonColors(
                                        containerColor = cyan.copy(alpha = 0.84f),
                                        contentColor = Color(0xFF04101C),
                                    ),
                                    shape = RoundedCornerShape(16.dp),
                                    modifier = Modifier.border(
                                        1.dp,
                                        cyan.copy(alpha = 0.38f),
                                        RoundedCornerShape(16.dp),
                                    ),
                                ) {
                                    Text("Allow camera", fontSize = 13.sp, fontWeight = FontWeight.Bold)
                                }
                                if (permissionDeniedPermanently) {
                                    TextButton(onClick = onOpenSettings) {
                                        Text("Open settings", color = cyan, fontSize = 13.sp)
                                    }
                                }
                            }
                        }
                        PracticeFallback.TRACKER -> {
                            TextButton(onClick = onRetryCamera) {
                                Text("Try camera again", color = cyan, fontSize = 13.sp)
                            }
                        }
                        else -> Unit
                    }
                }
            }
            Spacer(Modifier.height(10.dp))
            TextButton(onClick = onSkip) {
                Text("Skip for now", fontSize = 13.sp, color = mist)
            }
        }

        Text(
            text = when {
                practiceState.timedOut -> "Close your hand and try again."
                scene == 3 && practiceState.releaseRemainingMs != null && practiceState.held ->
                    "${(practiceState.releaseRemainingMs!! / 1000L).coerceAtLeast(0L)}s to open your palm"
                else -> ""
            },
            fontSize = 14.sp,
            fontWeight = FontWeight.SemiBold,
            color = if (practiceState.timedOut) Color(0xFFFCA5A5) else mist,
            textAlign = TextAlign.Center,
            modifier = Modifier.padding(top = 10.dp, start = 12.dp, end = 12.dp),
        )
    }
}

@Composable
private fun OnboardingCaption(
    scene: Int,
    succeeded: Boolean,
    timedOut: Boolean,
    reduceMotion: Boolean,
    cyan: Color,
    ice: Color,
    mist: Color,
    onPrimary: () -> Unit,
    primaryLabel: String,
    primaryEnabled: Boolean,
) {
    val title = when (scene) {
        0 -> "Come here."
        1 -> "Your camera sees the gesture."
        2 -> if (succeeded) "જતું છે" else "Close your hand to grab."
        3 -> if (succeeded) "આવતું છે" else "Open it to catch."
        4 -> "Sign in with Google."
        5 -> "Find your device."
        else -> "You're ready."
    }
    val subtitle = when (scene) {
        0 -> "That's what Aavija means. Your files come to you, through the air."
        1 -> "It runs only while you practise. No frames are recorded or sent."
        2 -> if (succeeded) "Got it. You're holding the file." else "Try it now. Close your fist in front of the camera."
        3 -> if (succeeded) "It's arriving. That's the whole trick." else "Close your fist, then open your palm. You have ten seconds."
        4 -> "Optional. It only links your account for optional cloud features. Pairing and local Wi-Fi transfers never need it."
        5 -> if (succeeded) "Paired. You can find this device again in Settings." else "Open Aavija on your Mac or PC on the same Wi-Fi, then type the PIN it shows."
        else -> "No cloud. No cables. Just your hand."
    }
    val showTouchOnButton = false

    Column(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 28.dp)
            .padding(bottom = 26.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        WordReveal(
            text = title,
            fontSize = if (scene == 2 || scene == 3) 30.sp else 32.sp,
            color = ice,
            reduceMotion = reduceMotion,
            textAlign = TextAlign.Center,
        )
        Spacer(Modifier.height(10.dp))
        FadeInText(
            text = subtitle,
            fontSize = 16.sp,
            lineHeight = 23.sp,
            color = mist,
            reduceMotion = reduceMotion,
        )
        Spacer(Modifier.height(20.dp))
        Button(
            onClick = onPrimary,
            enabled = primaryEnabled,
            shape = RoundedCornerShape(27.dp),
            colors = ButtonDefaults.buttonColors(
                containerColor = ice.copy(alpha = 0.86f),
                contentColor = Color(0xFF04101C),
                disabledContainerColor = Color.White.copy(alpha = 0.16f),
                disabledContentColor = Color.White.copy(alpha = 0.42f),
            ),
            modifier = Modifier
                .fillMaxWidth()
                .height(54.dp)
                .shadow(12.dp, RoundedCornerShape(27.dp), spotColor = cyan.copy(alpha = 0.35f))
                .border(1.dp, ice.copy(alpha = 0.24f), RoundedCornerShape(27.dp)),
        ) {
            Text(
                text = primaryLabel,
                fontSize = 16.sp,
                fontWeight = FontWeight.Bold,
            )
        }
    }
}

/**
 * Optional account step. It never blocks: the primary button always advances,
 * and local pairing/transfers work whether or not the user signs in.
 */
@Composable
private fun GoogleSignInScene(
    authManager: AavijaAuthManager?,
    onSignIn: (() -> Unit)?,
    ice: Color,
    mist: Color,
) {
    val user = authManager?.user?.collectAsState()?.value
    val status = authManager?.statusMessage?.collectAsState()?.value
    val loading = authManager?.isLoading?.collectAsState()?.value ?: false

    Column(
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        Surface(
            shape = CircleShape,
            color = Color.White,
            modifier = Modifier.size(76.dp),
        ) {
            Box(modifier = Modifier.padding(18.dp), contentAlignment = Alignment.Center) {
                Image(
                    painter = painterResource(id = R.drawable.ic_google_logo),
                    contentDescription = null,
                    modifier = Modifier.fillMaxSize(),
                    contentScale = ContentScale.Fit,
                )
            }
        }

        if (user != null) {
            Text(
                text = user.email?.let { "Signed in as $it" } ?: user.displayName ?: "Signed in",
                color = ice,
                fontSize = 15.sp,
                textAlign = TextAlign.Center,
            )
        } else {
            Button(
                onClick = { onSignIn?.invoke() },
                enabled = onSignIn != null && !loading,
                shape = RoundedCornerShape(24.dp),
                colors = ButtonDefaults.buttonColors(
                    containerColor = ice.copy(alpha = 0.9f),
                    contentColor = Color(0xFF04101C),
                ),
            ) {
                Text(
                    text = if (loading) "Signing in…" else "Sign in with Google",
                    fontWeight = FontWeight.Bold,
                )
            }
        }

        if (!status.isNullOrBlank()) {
            Text(text = status, color = mist, fontSize = 12.sp, textAlign = TextAlign.Center)
        }

        Text(
            text = "Optional. Sign-in identity is never sent to analytics.",
            color = mist,
            fontSize = 12.sp,
            textAlign = TextAlign.Center,
        )
    }
}

@Composable
private fun PairingScene(
    advertiser: BonjourAdvertiser,
    macs: List<MacDiscovery.MacDevice>,
    state: BonjourAdvertiser.AdState,
    pin: String,
    cyan: Color,
    ice: Color,
    mist: Color,
) {
    val pairedName = state.pairedMacName
    Column(
        modifier = Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState()),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center,
    ) {
        if (state.pairingRequestActive && state.selectedMac != null) {
            val selected = state.selectedMac.orEmpty()
            Text(
                text = "Type the PIN shown on $selected",
                fontSize = 20.sp,
                fontWeight = FontWeight.Bold,
                color = ice,
                textAlign = TextAlign.Center,
            )
            Spacer(Modifier.height(8.dp))
            Text(
                text = "The PIN is used once and never sent over Wi-Fi.",
                fontSize = 13.sp,
                color = mist,
                textAlign = TextAlign.Center,
            )
            Spacer(Modifier.height(16.dp))
            OutlinedTextField(
                value = pin,
                onValueChange = { advertiser.setPin(it) },
                singleLine = true,
                label = { Text("6-digit PIN") },
                keyboardOptions = KeyboardOptions(
                    keyboardType = KeyboardType.NumberPassword,
                    imeAction = ImeAction.Done,
                ),
                keyboardActions = KeyboardActions(
                    onDone = { advertiser.submitPin() },
                ),
                colors = OutlinedTextFieldDefaults.colors(
                    focusedBorderColor = cyan,
                    unfocusedBorderColor = Color.White.copy(alpha = 0.22f),
                    focusedTextColor = ice,
                    unfocusedTextColor = ice,
                    cursorColor = cyan,
                ),
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 8.dp),
            )
            Spacer(Modifier.height(12.dp))
            Button(
                onClick = { advertiser.submitPin() },
                enabled = pin.length == 6,
                colors = ButtonDefaults.buttonColors(
                    containerColor = cyan.copy(alpha = 0.84f),
                    contentColor = Color(0xFF04101C),
                ),
                shape = RoundedCornerShape(18.dp),
                modifier = Modifier
                    .fillMaxWidth()
                    .border(1.dp, cyan.copy(alpha = 0.38f), RoundedCornerShape(18.dp)),
            ) {
                Text("Pair", fontWeight = FontWeight.Bold)
            }
            if (state.lastRejection != null) {
                Spacer(Modifier.height(8.dp))
                Text(
                    text = state.lastRejection!!,
                    fontSize = 13.sp,
                    color = Color(0xFFFCA5A5),
                    textAlign = TextAlign.Center,
                )
            }
            TextButton(onClick = { advertiser.dismissPairingRequest() }) {
                Text("Cancel", color = mist, fontSize = 13.sp)
            }
        } else if (pairedName != null) {
            Text("✓", fontSize = 54.sp, color = Color(0xFF7CF7C4))
            Spacer(Modifier.height(10.dp))
            Text(
                text = "Paired with $pairedName",
                fontSize = 22.sp,
                fontWeight = FontWeight.Bold,
                color = ice,
                textAlign = TextAlign.Center,
            )
            Spacer(Modifier.height(8.dp))
            Text(
                text = "Your files can now travel between this phone and your computer.",
                fontSize = 14.sp,
                color = mist,
                textAlign = TextAlign.Center,
            )
        } else {
            Text(
                text = "Computers on this Wi-Fi",
                fontSize = 20.sp,
                fontWeight = FontWeight.Bold,
                color = ice,
                textAlign = TextAlign.Center,
            )
            Spacer(Modifier.height(6.dp))
            Text(
                text = "Open Aavija on your Mac or PC. It will show a PIN — type it here.",
                fontSize = 13.sp,
                color = mist,
                textAlign = TextAlign.Center,
            )
            Spacer(Modifier.height(16.dp))
            if (macs.isEmpty()) {
                Surface(
                    shape = RoundedCornerShape(18.dp),
                    color = Color(0xFF0A1C28),
                    border = BorderStroke(1.dp, Color.White.copy(alpha = 0.10f)),
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Column(
                        modifier = Modifier.padding(18.dp),
                        horizontalAlignment = Alignment.CenterHorizontally,
                    ) {
                        Text("No computers found yet", fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = ice)
                        Spacer(Modifier.height(4.dp))
                        Text(
                            "Keep this screen open. Make sure both devices are on the same Wi-Fi and VPNs are off.",
                            fontSize = 12.sp,
                            lineHeight = 17.sp,
                            color = mist,
                            textAlign = TextAlign.Center,
                        )
                    }
                }
            } else {
                macs.forEach { mac ->
                    Surface(
                        shape = RoundedCornerShape(16.dp),
                        color = Color(0xFF0A1C28),
                        border = BorderStroke(1.dp, Color.White.copy(alpha = 0.10f)),
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(vertical = 4.dp),
                    ) {
                        Row(
                            modifier = Modifier.padding(horizontal = 14.dp, vertical = 12.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Text(if (mac.isWindows) "🪟" else "💻", fontSize = 20.sp)
                            Spacer(Modifier.width(10.dp))
                            Column(modifier = Modifier.weight(1f)) {
                                Text(mac.name, fontSize = 14.sp, fontWeight = FontWeight.Bold, color = ice)
                                Text(
                                    if (mac.isWindows) "Windows PC" else "Mac",
                                    fontSize = 11.sp,
                                    color = mist,
                                )
                            }
                            TextButton(
                                onClick = {
                                    advertiser.setMacTargetActive(true)
                                    advertiser.selectMac(mac.name)
                                },
                            ) {
                                Text("Pair", color = cyan, fontSize = 13.sp, fontWeight = FontWeight.Bold)
                            }
                        }
                    }
                }
            }
            Spacer(Modifier.height(10.dp))
            Text(
                text = "You can pair later in Settings. Nothing is shared until you choose a device.",
                fontSize = 12.sp,
                color = mist.copy(alpha = 0.85f),
                textAlign = TextAlign.Center,
            )
        }
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun WordReveal(
    text: String,
    fontSize: androidx.compose.ui.unit.TextUnit,
    color: Color,
    reduceMotion: Boolean,
    textAlign: TextAlign,
) {
    val words = remember(text) { text.split(" ") }
    var visible by remember(text) { mutableIntStateOf(if (reduceMotion) words.size else 0) }
    LaunchedEffect(text) {
        if (reduceMotion) {
            visible = words.size
            return@LaunchedEffect
        }
        visible = 0
        for (i in words.indices) {
            visible = i + 1
            delay(110)
        }
    }
    FlowRow(
        horizontalArrangement = Arrangement.Center,
        verticalArrangement = Arrangement.Center,
    ) {
        words.forEachIndexed { index, word ->
            val shown = index < visible
            val alpha by animateFloatAsState(
                targetValue = if (shown) 1f else 0f,
                animationSpec = tween(520, easing = FastOutSlowInEasing),
                label = "word_alpha_$index",
            )
            val shift by animateFloatAsState(
                targetValue = if (shown) 0f else 18f,
                animationSpec = tween(520, easing = FastOutSlowInEasing),
                label = "word_shift_$index",
            )
            Text(
                text = word + if (index < words.lastIndex) " " else "",
                fontSize = fontSize,
                lineHeight = fontSize * 1.16f,
                fontWeight = FontWeight.Bold,
                color = color,
                textAlign = textAlign,
                modifier = Modifier.graphicsLayer {
                    this.alpha = alpha
                    translationY = shift
                },
            )
        }
    }
}

@Composable
private fun FadeInText(
    text: String,
    fontSize: androidx.compose.ui.unit.TextUnit,
    lineHeight: androidx.compose.ui.unit.TextUnit,
    color: Color,
    reduceMotion: Boolean,
) {
    var shown by remember(text) { mutableStateOf(reduceMotion) }
    LaunchedEffect(text) {
        if (!reduceMotion) {
            delay(360)
            shown = true
        }
    }
    val alpha by animateFloatAsState(
        targetValue = if (shown) 1f else 0f,
        animationSpec = tween(700),
        label = "subtitle_alpha",
    )
    Text(
        text = text,
        fontSize = fontSize,
        lineHeight = lineHeight,
        color = color.copy(alpha = color.alpha * alpha),
        textAlign = TextAlign.Center,
        modifier = Modifier.fillMaxWidth(),
    )
}

/**
 * The cinematic field behind every scene. It is a hand-drawn approximation of
 * the prototype: drifting sea-glow, a cloud of particles, a light that follows
 * the palm, a ring that fills while the fist settles, and rings that burst on
 * release. It draws from state only — never from camera frames.
 */
@Composable
internal fun CinematicBackdrop(
    palm: HandPoint?,
    held: Boolean,
    burst: Int,
    quiet: Boolean,
    holdProgress: Float,
    reduceMotion: Boolean,
    modifier: Modifier = Modifier,
) {
    val transition = rememberInfiniteTransition(label = "onboarding_orb")
    val animatedTime by transition.animateFloat(
        initialValue = 0f,
        targetValue = 1f,
        animationSpec = infiniteRepeatable(
            animation = tween(
                durationMillis = if (reduceMotion) 1 else 18_000,
                easing = LinearEasing,
            ),
            repeatMode = RepeatMode.Restart,
        ),
        label = "orb_time",
    )
    val time = if (reduceMotion) 0f else animatedTime
    val burstAmount = remember { Animatable(0f) }
    LaunchedEffect(burst) {
        if (burst > 0) {
            burstAmount.snapTo(1f)
            burstAmount.animateTo(0f, tween(950, easing = FastOutSlowInEasing))
        }
    }
    val palmX by animateFloatAsState(palm?.x ?: 0.5f, tween(220), label = "palm_x")
    val palmY by animateFloatAsState(palm?.y ?: 0.36f, tween(220), label = "palm_y")
    val heldAmount by animateFloatAsState(if (held) 1f else 0f, tween(240), label = "held_amount")
    val progress by animateFloatAsState(
        holdProgress.coerceIn(0f, 1f),
        tween(90, easing = LinearEasing),
        label = "hold_progress",
    )

    Canvas(modifier = modifier) {
        val w = size.width
        val h = size.height
        val center = Offset(
            x = w * palmX.coerceIn(0.08f, 0.92f),
            y = h * palmY.coerceIn(0.12f, 0.82f),
        )
        val baseRadius = if (quiet) w * 0.36f else w * 0.27f
        val radius = baseRadius * (1f - 0.58f * heldAmount) +
            burstAmount.value * w * 0.42f

        // Deep radial sea, then slow drifting glow blobs.
        // Deep elliptical sea gradient (not a circular glow): it fills the
        // frame the way the prototype's `radial-gradient(120% 70% at 50% 36%)`
        // does. Draw a circular gradient and squash it non-uniformly around its
        // centre, cancelling the squash on the drawn rect itself.
        val gradientCenter = Offset(w * 0.5f, h * 0.36f)
        val radiusX = w * 0.85f
        // Keep the sea glow present behind the lower caption/button area too;
        // the taller ellipse removes the abrupt dark footer seen on phones.
        val radiusY = h * 0.96f
        val gradientRadius = maxOf(radiusX, radiusY)
        val scaleX = radiusX / gradientRadius
        val scaleY = radiusY / gradientRadius
        val seaBrush = Brush.radialGradient(
            colors = listOf(Color(0xFF12495A), Color(0xFF04101C)),
            center = gradientCenter,
            radius = gradientRadius,
        )
        withTransform({
            scale(scaleX = scaleX, scaleY = scaleY, pivot = gradientCenter)
        }) {
            val adjustedWidth = w / scaleX
            val adjustedHeight = h / scaleY
            drawRect(
                brush = seaBrush,
                topLeft = Offset(
                    gradientCenter.x - gradientCenter.x / scaleX,
                    gradientCenter.y - gradientCenter.y / scaleY,
                ),
                size = Size(adjustedWidth, adjustedHeight),
            )
        }

        drawCircle(
            brush = Brush.radialGradient(
                colors = listOf(Color(0xFF1FB6C9).copy(alpha = if (reduceMotion) 0.16f else 0.22f), Color.Transparent),
            ),
            center = Offset(
                w * (0.30f + 0.16f * sin(time * 6.283f)),
                h * (0.34f + 0.10f * cos(time * 4.6f)),
            ),
            radius = w * 0.45f,
        )
        drawCircle(
            brush = Brush.radialGradient(
                colors = listOf(Color(0xFF3B5BDB).copy(alpha = if (reduceMotion) 0.12f else 0.18f), Color.Transparent),
            ),
            center = Offset(
                w * (0.70f + 0.12f * cos(time * 5.1f)),
                h * (0.45f + 0.12f * sin(time * 3.9f)),
            ),
            radius = w * 0.42f,
        )
        drawCircle(
            brush = Brush.radialGradient(
                colors = listOf(Color(0xFF17A589).copy(alpha = if (reduceMotion) 0.10f else 0.14f), Color.Transparent),
            ),
            center = Offset(
                w * (0.48f + 0.18f * sin(time * 3.2f)),
                h * (0.72f + 0.08f * cos(time * 5.7f)),
            ),
            radius = w * 0.38f,
        )

        // Particle cloud. A held fist pulls the cloud inward and speeds it up.
        val particleCount = 210
        for (i in 0 until particleCount) {
            val phase = i * 2.3999632f
            val orbit = 0.28f + ((i * 37) % 100) / 100f * 0.72f
            val speed = 0.16f + ((i * 13) % 9) * 0.045f
            val angle = phase + time * 6.283f * speed * (1f + heldAmount * 2.2f)
            val wobble = 1f + 0.07f * sin(time * 6.283f * 1.6f + phase)
            val r = radius * orbit * wobble
            val px = center.x + cos(angle) * r
            val py = center.y + sin(angle) * r * 0.62f
            val len = (2f + ((i * 7) % 5) * 1.4f) * (1f + heldAmount * 0.8f)
            val alpha = (if (quiet) 0.22f else 0.14f) +
                (0.24f * (0.5f + 0.5f * sin(time * 6.283f * 1.4f + phase)))
            val color = if (i % 7 == 0) {
                Color(0xFFBEAAFF).copy(alpha = alpha * 0.85f)
            } else {
                Color(0xFF6FE0F2).copy(alpha = alpha)
            }
            drawLine(
                color = color,
                start = Offset(px, py),
                end = Offset(px + cos(angle) * len, py + sin(angle) * len),
                strokeWidth = 1f + ((i * 3) % 4) * 0.35f,
                cap = StrokeCap.Round,
            )
        }

        // Three slow orbital ellipses around the light.
        if (!quiet) {
            repeat(3) { ringIndex ->
                val ringRadius = radius * (1.18f + ringIndex * 0.16f)
                val rotation = time * (24f + ringIndex * 12f) * if (ringIndex % 2 == 0) 1f else -1f
                drawOval(
                    color = Color(0xFF6FE0F2).copy(alpha = 0.20f - ringIndex * 0.045f),
                    topLeft = Offset(center.x - ringRadius, center.y - ringRadius * 0.34f),
                    size = Size(ringRadius * 2f, ringRadius * 0.68f),
                    style = Stroke(width = 1.dp.toPx()),
                    alpha = 0.8f,
                )
                // A subtle rotating tick gives the ellipse a sense of spin.
                val tick = Math.toRadians(rotation.toDouble())
                drawCircle(
                    color = Color(0xFFEAF6FB).copy(alpha = 0.45f - ringIndex * 0.1f),
                    radius = 1.6f + ringIndex * 0.5f,
                    center = Offset(
                        center.x + cos(tick).toFloat() * ringRadius,
                        center.y + sin(tick).toFloat() * ringRadius * 0.34f,
                    ),
                )
            }
        }

        // The light itself.
        val glowRadius = radius * (0.62f + heldAmount * 0.32f)
        drawCircle(
            brush = Brush.radialGradient(
                colors = listOf(
                    Color(0xFFEAF6FB).copy(alpha = if (quiet) 0.14f else 0.22f + 0.58f * heldAmount),
                    Color(0xFF6FE0F2).copy(alpha = 0.18f + 0.20f * heldAmount),
                    Color.Transparent,
                ),
                center = center,
                radius = glowRadius,
            ),
            radius = glowRadius,
            center = center,
        )
        drawCircle(
            color = Color(0xFFEAF6FB).copy(alpha = if (quiet) 0.10f else 0.28f + 0.35f * heldAmount),
            radius = 3f + 7f * heldAmount,
            center = center,
        )

        // Fill ring while the pose stabilises.
        if (progress > 0f && !quiet) {
            val ringRadius = baseRadius * 1.06f
            drawArc(
                color = Color(0xFFEAF6FB).copy(alpha = 0.85f),
                startAngle = -90f,
                sweepAngle = 360f * progress,
                useCenter = false,
                topLeft = Offset(center.x - ringRadius, center.y - ringRadius),
                size = Size(ringRadius * 2f, ringRadius * 2f),
                style = Stroke(width = 3.dp.toPx(), cap = StrokeCap.Round),
            )
        }

        // Release burst.
        if (burstAmount.value > 0.02f) {
            repeat(3) { i ->
                val radiusOut = (1f - burstAmount.value) * (w * 0.55f - i * w * 0.10f) + baseRadius
                drawCircle(
                    color = Color(0xFFEAF6FB).copy(alpha = burstAmount.value * (0.55f - i * 0.13f)),
                    radius = radiusOut,
                    center = center,
                    style = Stroke(width = (1f + burstAmount.value * 5f)),
                )
            }
        }
    }
}

private fun Context.findActivity(): Activity? {
    var current = this
    while (current is android.content.ContextWrapper) {
        if (current is Activity) return current
        current = current.baseContext
    }
    return current as? Activity
}

/**
 * The Help & Setup content that used to be the second half of the startup
 * guide. Settings keeps it available after onboarding is finished.
 */
@Composable
fun HelpSheet(
    onDismiss: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val colors = LocalAavijaColors.current
    val isDark = colors.isDark
    val glassBg = if (isDark) Color(0xEE090D1A) else Color(0xF2FFFFFF)
    val glassBorder = if (isDark) Color.White.copy(alpha = 0.15f) else Color(0x330284C7)

    BackHandler(onBack = onDismiss)

    Box(
        modifier = modifier
            .fillMaxSize()
            .background(Color.Black.copy(alpha = 0.65f))
            .clickable(onClick = onDismiss),
        contentAlignment = Alignment.Center,
    ) {
        Surface(
            modifier = Modifier
                .fillMaxWidth(0.92f)
                .fillMaxHeight(0.88f)
                .clickable(enabled = false) {}
                .shadow(32.dp, RoundedCornerShape(32.dp)),
            shape = RoundedCornerShape(32.dp),
            color = glassBg,
            border = BorderStroke(1.2.dp, glassBorder),
        ) {
            Column(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(24.dp)
                    .verticalScroll(rememberScrollState()),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Text(
                        text = "Help & Setup",
                        fontSize = 20.sp,
                        fontWeight = FontWeight.Bold,
                        color = colors.textPrimary,
                    )
                    TextButton(onClick = onDismiss) {
                        Text("Close", color = colors.primary, fontWeight = FontWeight.SemiBold)
                    }
                }
                Spacer(Modifier.height(16.dp))
                GuideSlidePlatforms(isDark = isDark)
                Spacer(Modifier.height(24.dp))
                GuideSlideTips(isDark = isDark)
                Spacer(Modifier.height(12.dp))
            }
        }
    }
}

/** Platform install list (kept from the old guide, now shown in Settings). */
@Composable
private fun GuideSlidePlatforms(isDark: Boolean) {
    Column(
        horizontalAlignment = Alignment.CenterHorizontally,
        modifier = Modifier.fillMaxWidth(),
    ) {
        Text(
            text = "Install & Connect Across OS",
            fontSize = 18.sp,
            fontWeight = FontWeight.ExtraBold,
            color = if (isDark) Color.White else Color(0xFF0F172A),
            textAlign = TextAlign.Center,
        )
        Spacer(Modifier.height(14.dp))
        PlatformInstallItem(
            iconRes = R.drawable.ic_apple_logo_clean,
            tint = if (isDark) Color.White else Color.Black,
            title = "macOS (Apple Silicon & Intel)",
            desc = "Download the .dmg. Lives in your menu bar as 'આવી જા'. Grant Camera & Screen Capture permissions.",
            isDark = isDark,
        )
        Spacer(Modifier.height(8.dp))
        PlatformInstallItem(
            iconRes = R.drawable.ic_windows_logo,
            tint = null,
            title = "Windows 10 / 11",
            desc = "Run Aavija for Windows. It stays in the tray and finds your phone on the same Wi-Fi.",
            isDark = isDark,
        )
        Spacer(Modifier.height(8.dp))
        PlatformInstallItem(
            iconRes = R.drawable.ic_android_logo,
            tint = null,
            title = "Android (Phones & Tablets)",
            desc = "This app. Magic Blackout OLED mode and a full-screen photo viewer are included.",
            isDark = isDark,
        )
    }
}

@Composable
private fun PlatformInstallItem(
    iconRes: Int,
    tint: Color?,
    title: String,
    desc: String,
    isDark: Boolean,
) {
    Surface(
        shape = RoundedCornerShape(16.dp),
        color = if (isDark) Color(0xFF111728) else Color(0xFFF8FAFC),
        border = BorderStroke(1.dp, if (isDark) Color.White.copy(alpha = 0.08f) else Color.Black.copy(alpha = 0.08f)),
        modifier = Modifier.fillMaxWidth(),
    ) {
        Row(
            modifier = Modifier.padding(12.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Surface(
                shape = RoundedCornerShape(10.dp),
                color = if (isDark) Color(0xFF192238) else Color(0xFFE2E8F0),
                modifier = Modifier.size(42.dp),
            ) {
                Box(
                    contentAlignment = Alignment.Center,
                    modifier = Modifier.padding(6.dp),
                ) {
                    Image(
                        painter = painterResource(id = iconRes),
                        contentDescription = title,
                        colorFilter = tint?.let { ColorFilter.tint(it) },
                        contentScale = ContentScale.Fit,
                        modifier = Modifier.fillMaxSize(),
                    )
                }
            }
            Spacer(Modifier.width(12.dp))
            Column(modifier = Modifier.weight(1f)) {
                Text(
                    text = title,
                    fontSize = 13.sp,
                    fontWeight = FontWeight.Bold,
                    color = if (isDark) Color(0xFFF1F5F9) else Color(0xFF0F172A),
                )
                Text(
                    text = desc,
                    fontSize = 11.sp,
                    color = if (isDark) Color(0xFF94A3B8) else Color(0xFF64748B),
                    lineHeight = 15.sp,
                )
            }
        }
    }
}

/** Pro tips (kept from the old guide, now shown in Settings). */
@Composable
private fun GuideSlideTips(isDark: Boolean) {
    Column(
        horizontalAlignment = Alignment.CenterHorizontally,
        modifier = Modifier.fillMaxWidth(),
    ) {
        Text(
            text = "Pro Tips for Magic Sharing",
            fontSize = 18.sp,
            fontWeight = FontWeight.ExtraBold,
            color = if (isDark) Color.White else Color(0xFF0F172A),
            textAlign = TextAlign.Center,
        )
        Spacer(Modifier.height(12.dp))
        Column(
            modifier = Modifier.fillMaxWidth(),
            verticalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            TipRow("📶", "Same Wi-Fi Network", "Devices must be on the same local router (disable VPNs on both).", isDark)
            TipRow("🪄", "Magic Blackout Mode", "Tap Blackout Screen to turn the phone pitch-black while the hand camera stays active.", isDark)
            TipRow("🔍", "Retina Active App", "On Mac, choose 'Active App' to share only your focused window.", isDark)
        }
    }
}

@Composable
private fun TipRow(icon: String, title: String, text: String, isDark: Boolean) {
    Row(
        modifier = Modifier.fillMaxWidth(),
        verticalAlignment = Alignment.Top,
    ) {
        Text(icon, fontSize = 14.sp)
        Spacer(Modifier.width(10.dp))
        Column {
            Text(
                text = title,
                fontSize = 12.5.sp,
                fontWeight = FontWeight.Bold,
                color = if (isDark) Color.White else Color(0xFF0F172A),
            )
            Text(
                text = text,
                fontSize = 11.5.sp,
                color = if (isDark) Color(0xFF94A3B8) else Color(0xFF64748B),
                lineHeight = 15.sp,
            )
        }
    }
}

package com.aartiq.aavija

import android.animation.ValueAnimator
import androidx.activity.compose.BackHandler
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.widthIn
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.delay

/**
 * The cinematic launch splash, matching `Aavija first launch.html`.
 *
 * The same drifting particle field, orbital ellipses and palm-light from the
 * onboarding animate behind the mark, and the logo arrives with the prototype's
 * fade / rise / settle (2s, 0.3s delay). It is deliberately short, tappable and
 * never shown for direct actions such as a share intent.
 */
@Composable
fun AavijaSplashScreen(
    onDismiss: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val reduceMotion = remember { !ValueAnimator.areAnimatorsEnabled() }

    BackHandler { onDismiss() }

    LaunchedEffect(Unit) {
        delay(if (reduceMotion) 900L else 2400L)
        onDismiss()
    }

    var arrived by remember { mutableStateOf(false) }
    LaunchedEffect(Unit) { arrived = true }

    val duration = if (reduceMotion) 0 else 1800
    val startDelay = if (reduceMotion) 0 else 250
    val alpha by animateFloatAsState(
        targetValue = if (arrived) 1f else 0f,
        animationSpec = tween(duration, delayMillis = startDelay, easing = FastOutSlowInEasing),
        label = "splash_alpha",
    )
    val shift by animateFloatAsState(
        targetValue = if (arrived) 0f else 26f,
        animationSpec = tween(duration, delayMillis = startDelay, easing = FastOutSlowInEasing),
        label = "splash_shift",
    )
    val scale by animateFloatAsState(
        targetValue = if (arrived) 1f else 0.90f,
        animationSpec = tween(duration, delayMillis = startDelay, easing = FastOutSlowInEasing),
        label = "splash_scale",
    )

    Box(
        modifier = modifier
            .fillMaxSize()
            .background(Color(0xFF04101C))
            .pointerInput(Unit) { detectTapGestures { onDismiss() } },
        contentAlignment = Alignment.Center,
    ) {
        CinematicBackdrop(
            palm = null,
            held = false,
            burst = 0,
            quiet = false,
            holdProgress = 0f,
            reduceMotion = reduceMotion,
            modifier = Modifier.fillMaxSize(),
        )

        Image(
            painter = painterResource(id = R.drawable.aavija_logo_wide),
            contentDescription = "આવી જા",
            contentScale = ContentScale.Fit,
            modifier = Modifier
                .fillMaxWidth(0.74f)
                .widthIn(max = 310.dp)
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

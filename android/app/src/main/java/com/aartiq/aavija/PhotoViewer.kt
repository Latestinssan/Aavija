package com.aartiq.aavija

import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.widget.Toast
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.gestures.detectTransformGestures
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.roundToInt
import kotlin.math.sin

/**
 * Full-screen edge-to-edge photo viewer without glowing borders.
 *
 * Supports:
 * - Edge-to-edge full screen presentation (no card, no border)
 * - Interactive multi-touch Pinch to Zoom (1x to 5x)
 * - Two-finger and one-finger pan when zoomed in
 * - Double-tap to zoom in / reset to 1x
 * - Swipe down to dismiss when at 1x
 * - Floating clean overlay UI on top: "આવતું છે ✨", "Open in Photos", and "Done"
 * - Tap anywhere to toggle UI overlay controls
 */
@Composable
fun ReceivedPhotoViewer(
    image: BonjourAdvertiser.ReceivedImage,
    onDismiss: () -> Unit,
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val configuration = LocalConfiguration.current
    val density = LocalDensity.current

    val screenWidthPx = with(density) { configuration.screenWidthDp.dp.toPx() }
    val screenHeightPx = with(density) { configuration.screenHeightDp.dp.toPx() }

    val bitmap by produceState<Bitmap?>(initialValue = null, image.uri) {
        value = withContext(Dispatchers.IO) {
            runCatching { decodePreview(context, image.uri) }.getOrNull()
        }
    }

    var isVisible by remember { mutableStateOf(false) }
    LaunchedEffect(Unit) {
        delay(20)
        isVisible = true
    }

    // Toggle controls visibility on single tap
    var showControls by remember { mutableStateOf(true) }

    // Arrival animation: the cinematic field behind the photo plus one burst
    // and a word-by-word "આવતું છે" the moment the preview opens. The picture
    // itself is held back for a beat so the animation is seen first, then the
    // burst blooms as the photo lands.
    val reduceMotion = remember { !android.animation.ValueAnimator.areAnimatorsEnabled() }
    var photoArrived by remember { mutableStateOf(false) }
    var arrivalBurst by remember { mutableIntStateOf(0) }
    LaunchedEffect(Unit) {
        if (reduceMotion) {
            photoArrived = true
            arrivalBurst = 1
        } else {
            delay(1100)
            photoArrived = true
            arrivalBurst = 1
        }
    }

    // Pinch-to-zoom and pan state
    var scale by remember { mutableFloatStateOf(1f) }
    var panOffset by remember { mutableStateOf(Offset.Zero) }

    // Swipe down to dismiss state (active only when scale is 1x)
    var dragOffsetY by remember { mutableFloatStateOf(0f) }
    val animatedDragY = remember { Animatable(0f) }

    fun triggerDismiss() {
        if (!isVisible) return
        isVisible = false
        scope.launch {
            delay(200)
            onDismiss()
        }
    }

    val entranceProgress by animateFloatAsState(
        targetValue = if (isVisible && photoArrived) 1f else 0f,
        animationSpec = spring(
            dampingRatio = 0.80f,
            stiffness = Spring.StiffnessMediumLow,
        ),
        label = "entrance-progress",
    )

    val backdropAlpha by animateFloatAsState(
        targetValue = if (isVisible) 1f else 0f,
        animationSpec = tween(200, easing = FastOutSlowInEasing),
        label = "backdrop-alpha",
    )

    val dragScale = (1f - (dragOffsetY / 1400f).coerceIn(0f, 0.20f))
    val currentTranslationY = (1f - entranceProgress) * 80f + dragOffsetY

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(Color.Black.copy(alpha = backdropAlpha)),
        contentAlignment = Alignment.Center,
    ) {
        // Cinematic field behind the photo: visible while the picture eases in
        // and around its edges, so the preview arrives out of the same light
        // the onboarding taught.
        CinematicBackdrop(
            palm = null,
            held = false,
            burst = arrivalBurst,
            quiet = false,
            holdProgress = 0f,
            reduceMotion = reduceMotion,
            modifier = Modifier.fillMaxSize(),
        )

        // Full screen edge-to-edge photograph with pinch, zoom, and pan
        Box(
            modifier = Modifier
                .fillMaxSize()
                .offset { IntOffset(0, currentTranslationY.roundToInt()) }
                .pointerInput(Unit) {
                    detectTapGestures(
                        onDoubleTap = { tapOffset ->
                            if (scale > 1.2f) {
                                scale = 1f
                                panOffset = Offset.Zero
                            } else {
                                scale = 2.5f
                                val maxX = (screenWidthPx * 1.5f) / 2f
                                val maxY = (screenHeightPx * 1.5f) / 2f
                                panOffset = Offset(
                                    x = ((screenWidthPx / 2f - tapOffset.x) * 1.5f).coerceIn(-maxX, maxX),
                                    y = ((screenHeightPx / 2f - tapOffset.y) * 1.5f).coerceIn(-maxY, maxY),
                                )
                            }
                        },
                        onTap = {
                            showControls = !showControls
                        },
                    )
                }
                .pointerInput(Unit) {
                    detectTransformGestures { _, pan, zoom, _ ->
                        val newScale = (scale * zoom).coerceIn(1f, 5f)
                        scale = newScale

                        if (newScale > 1.05f) {
                            // Pan while zoomed
                            val maxX = (screenWidthPx * (newScale - 1f)) / 2f
                            val maxY = (screenHeightPx * (newScale - 1f)) / 2f
                            panOffset = Offset(
                                x = (panOffset.x + pan.x).coerceIn(-maxX, maxX),
                                y = (panOffset.y + pan.y).coerceIn(-maxY, maxY),
                            )
                        } else {
                            panOffset = Offset.Zero
                            // Vertical pull down to dismiss when at 1x
                            if (pan.y > 0 || dragOffsetY > 0) {
                                dragOffsetY = (dragOffsetY + pan.y * 0.85f).coerceAtLeast(0f)
                                if (dragOffsetY > 160f) {
                                    triggerDismiss()
                                }
                            }
                        }
                    }
                }
                .graphicsLayer {
                    scaleX = scale * dragScale * (0.85f + 0.15f * entranceProgress)
                    scaleY = scale * dragScale * (0.85f + 0.15f * entranceProgress)
                    translationX = panOffset.x
                    translationY = panOffset.y
                    alpha = entranceProgress.coerceIn(0f, 1f)
                },
            contentAlignment = Alignment.Center,
        ) {
            if (bitmap != null) {
                Image(
                    bitmap = bitmap!!.asImageBitmap(),
                    contentDescription = image.name,
                    contentScale = ContentScale.Fit,
                    modifier = Modifier.fillMaxSize(),
                )
            }
        }

        // Decode spinner, shown immediately (not gated by the photo's delayed
        // entrance) so a slow decode never looks like a dead screen.
        if (bitmap == null) {
            Column(
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.Center,
                modifier = Modifier.align(Alignment.Center),
            ) {
                CircularProgressIndicator(
                    color = Color.White,
                    strokeWidth = 2.5.dp,
                    modifier = Modifier.size(36.dp),
                )
                Spacer(Modifier.height(12.dp))
                Text(
                    "Loading screenshot…",
                    color = Color.White.copy(alpha = 0.80f),
                    fontSize = 13.sp,
                    fontWeight = FontWeight.Medium,
                )
            }
        }

        // Arrival burst over the picture: light, rings and particles bloom
        // once as the photo lands.
        ArrivalBurstOverlay(
            reduceMotion = reduceMotion,
            modifier = Modifier.fillMaxSize(),
        )

        // The headline the walkthrough promised, word by word: "આવતું છે".
        ArrivalCaption(
            trigger = photoArrived,
            reduceMotion = reduceMotion,
            modifier = Modifier.align(Alignment.Center),
        )

        // Floating UI Controls on top of the image
        AnimatedVisibility(
            visible = showControls,
            enter = fadeIn(tween(180)) + slideInVertically(initialOffsetY = { -it / 2 }),
            exit = fadeOut(tween(150)) + slideOutVertically(targetOffsetY = { -it / 2 }),
            modifier = Modifier.align(Alignment.TopCenter),
        ) {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 20.dp, vertical = 28.dp),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                // Gujarati Arrival Pill: "આવતું છે ✨"
                Surface(
                    color = Color.Black.copy(alpha = 0.65f),
                    shape = RoundedCornerShape(18.dp),
                    border = BorderStroke(1.dp, Color.White.copy(alpha = 0.20f)),
                ) {
                    Row(
                        modifier = Modifier.padding(horizontal = 14.dp, vertical = 8.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Text(
                            text = "આવતું છે ✨",
                            fontSize = 15.sp,
                            fontWeight = FontWeight.Bold,
                            color = Color.White,
                            letterSpacing = 0.5.sp,
                        )
                    }
                }

                // Quick Close Circle Button ("✕")
                Surface(
                    color = Color.Black.copy(alpha = 0.65f),
                    shape = CircleShape,
                    border = BorderStroke(1.dp, Color.White.copy(alpha = 0.20f)),
                    modifier = Modifier
                        .size(38.dp)
                        .clickable(
                            interactionSource = remember { MutableInteractionSource() },
                            indication = null,
                            onClick = { triggerDismiss() },
                        ),
                ) {
                    Box(contentAlignment = Alignment.Center) {
                        Text(
                            text = "✕",
                            fontSize = 15.sp,
                            fontWeight = FontWeight.SemiBold,
                            color = Color.White,
                        )
                    }
                }
            }
        }

        // Bottom Floating Action Pill on top of the image — it waits for the
        // photo so it never floats alone over the empty field.
        AnimatedVisibility(
            visible = showControls && photoArrived,
            enter = fadeIn(tween(180)) + slideInVertically(initialOffsetY = { it / 2 }),
            exit = fadeOut(tween(150)) + slideOutVertically(targetOffsetY = { it / 2 }),
            modifier = Modifier.align(Alignment.BottomCenter),
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 20.dp, vertical = 28.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                Surface(
                    color = Color.Black.copy(alpha = 0.75f),
                    shape = RoundedCornerShape(26.dp),
                    border = BorderStroke(1.dp, Color.White.copy(alpha = 0.20f)),
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Column(
                        modifier = Modifier.padding(horizontal = 14.dp, vertical = 12.dp),
                        horizontalAlignment = Alignment.CenterHorizontally,
                    ) {
                        // Image details
                        Text(
                            image.name,
                            color = Color.White.copy(alpha = 0.90f),
                            fontSize = 14.sp,
                            fontWeight = FontWeight.SemiBold,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                            textAlign = TextAlign.Center,
                        )

                        Spacer(Modifier.height(10.dp))

                        // Action Buttons: "Open in Photos" and "Done"
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(10.dp),
                        ) {
                            Button(
                                onClick = { openInGallery(context, image.uri) },
                                modifier = Modifier
                                    .weight(1.3f)
                                    .height(46.dp),
                                shape = RoundedCornerShape(16.dp),
                                colors = ButtonDefaults.buttonColors(
                                    containerColor = Color.White,
                                    contentColor = Color.Black,
                                ),
                            ) {
                                Text(
                                    "Open in Photos",
                                    fontSize = 14.sp,
                                    fontWeight = FontWeight.Bold,
                                )
                            }

                            Button(
                                onClick = { triggerDismiss() },
                                modifier = Modifier
                                    .weight(0.8f)
                                    .height(46.dp),
                                shape = RoundedCornerShape(16.dp),
                                colors = ButtonDefaults.buttonColors(
                                    containerColor = Color.White.copy(alpha = 0.16f),
                                    contentColor = Color.White,
                                ),
                            ) {
                                Text(
                                    "Done",
                                    fontSize = 14.sp,
                                    fontWeight = FontWeight.SemiBold,
                                )
                            }
                        }
                    }
                }
            }
        }
    }
}

/**
 * One-shot arrival burst over the incoming photo: a light bloom, three
 * expanding rings and a fan of particle streaks, all fading together. It draws
 * from time only — never from the picture itself — and is skipped entirely
 * when the user asked for reduced motion.
 */
@Composable
private fun ArrivalBurstOverlay(
    reduceMotion: Boolean,
    modifier: Modifier = Modifier,
) {
    if (reduceMotion) return

    val progress = remember { Animatable(1f) }
    LaunchedEffect(Unit) {
        progress.snapTo(1f)
        progress.animateTo(0f, tween(1500, easing = FastOutSlowInEasing))
    }

    Canvas(modifier = modifier) {
        val t = progress.value
        if (t <= 0.02f) return@Canvas

        val cx = size.width / 2f
        val cy = size.height * 0.44f
        val minDim = minOf(size.width, size.height)
        val grown = 1f - t

        // Light bloom behind the words.
        drawCircle(
            brush = Brush.radialGradient(
                colors = listOf(
                    Color(0xFFEAF6FB).copy(alpha = 0.46f * t),
                    Color(0xFF6FE0F2).copy(alpha = 0.20f * t),
                    Color.Transparent,
                ),
            ),
            center = Offset(cx, cy),
            radius = minDim * (0.18f + 0.55f * grown),
        )

        // Three rings racing outward, staggered.
        repeat(3) { i ->
            drawCircle(
                color = Color(0xFFEAF6FB).copy(alpha = (t * (0.62f - i * 0.16f)).coerceAtLeast(0f)),
                radius = minDim * (0.12f + 0.70f * grown + i * 0.10f),
                center = Offset(cx, cy),
                style = Stroke(width = 1.5f + t * 4f, cap = StrokeCap.Round),
            )
        }

        // Particle streaks fanning out from the light.
        repeat(120) { i ->
            val angle = i * 2.3999632f
            val spread = 0.35f + ((i * 37) % 100) / 100f
            val r = minDim * (0.10f + 0.72f * grown * spread)
            val px = cx + cos(angle) * r
            val py = cy + sin(angle) * r
            val len = (3f + ((i * 7) % 5) * 2f) * t
            val color = if (i % 7 == 0) {
                Color(0xFFBEAAFF).copy(alpha = 0.72f * t)
            } else {
                Color(0xFF6FE0F2).copy(alpha = 0.66f * t)
            }
            drawLine(
                color = color,
                start = Offset(px, py),
                end = Offset(px + cos(angle) * len, py + sin(angle) * len),
                strokeWidth = 1f + ((i * 3) % 4) * 0.4f,
                cap = StrokeCap.Round,
            )
        }
    }
}

/**
 * The arrival headline, revealed word by word the way the walkthrough does it
 * (110 ms apart), then faded away so the picture can be enjoyed alone.
 */
@Composable
private fun ArrivalCaption(
    trigger: Boolean,
    reduceMotion: Boolean,
    modifier: Modifier = Modifier,
) {
    val words = remember { listOf("આવતું", "છે") }
    var visible by remember { mutableIntStateOf(0) }
    var faded by remember { mutableStateOf(false) }

    LaunchedEffect(trigger) {
        if (!trigger) return@LaunchedEffect
        if (reduceMotion) {
            visible = words.size
            delay(1400)
            faded = true
            return@LaunchedEffect
        }
        for (i in words.indices) {
            visible = i + 1
            delay(110)
        }
        delay(1700)
        faded = true
    }

    val alpha by animateFloatAsState(
        targetValue = if (faded) 0f else 1f,
        animationSpec = tween(if (faded) 700 else 260, easing = FastOutSlowInEasing),
        label = "arrival_caption_alpha",
    )

    Row(
        modifier = modifier.graphicsLayer { this.alpha = alpha },
        horizontalArrangement = Arrangement.spacedBy(12.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        words.forEachIndexed { index, word ->
            val shown = index < visible
            val wordAlpha by animateFloatAsState(
                targetValue = if (shown) 1f else 0f,
                animationSpec = tween(520, easing = FastOutSlowInEasing),
                label = "arrival_word_alpha_$index",
            )
            val shift by animateFloatAsState(
                targetValue = if (shown) 0f else 18f,
                animationSpec = tween(520, easing = FastOutSlowInEasing),
                label = "arrival_word_shift_$index",
            )
            Text(
                text = word,
                fontSize = 34.sp,
                fontWeight = FontWeight.Bold,
                color = Color(0xFFEAF6FB),
                textAlign = TextAlign.Center,
                modifier = Modifier.graphicsLayer {
                    this.alpha = wordAlpha
                    translationY = shift
                },
            )
        }
    }
}

/** Hand the saved image to whatever gallery/Photos app is installed. */
private fun openInGallery(context: Context, uri: Uri) {
    val intent = Intent(Intent.ACTION_VIEW).apply {
        setDataAndType(uri, "image/*")
        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
    }
    runCatching { context.startActivity(intent) }.onFailure {
        Toast.makeText(context, "No Photos app could open it.", Toast.LENGTH_SHORT).show()
    }
}

/**
 * Decode a preview-sized bitmap without loading a 50-megapixel screenshot at
 * full resolution. Two passes: bounds first, then a sampled decode.
 */
private fun decodePreview(context: Context, uri: Uri, maxDimension: Int = 2_600): Bitmap? {
    val resolver = context.contentResolver

    val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
    resolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it, null, bounds) }
    val width = bounds.outWidth
    val height = bounds.outHeight
    if (width <= 0 || height <= 0) return null

    var sample = 1
    while (max(width, height) / sample > maxDimension) sample *= 2

    val options = BitmapFactory.Options().apply {
        inSampleSize = sample
        inPreferredConfig = Bitmap.Config.ARGB_8888
    }
    return resolver.openInputStream(uri)?.use {
        BitmapFactory.decodeStream(it, null, options)
    }
}

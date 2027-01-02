package com.pwplayer.exo

import android.Manifest
import android.content.ContentUris
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.net.Uri
import android.net.wifi.WifiManager
import android.os.BatteryManager
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.provider.Settings
import android.util.Base64
import android.util.Log
import android.view.Surface
import java.io.ByteArrayOutputStream
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.media3.common.AudioAttributes
import androidx.media3.common.C
import androidx.media3.common.MediaItem
import androidx.media3.common.PlaybackException
import androidx.media3.common.PlaybackParameters
import androidx.media3.common.Player
import androidx.media3.common.TrackSelectionOverride
import androidx.media3.common.Tracks
import androidx.media3.common.VideoSize
import androidx.media3.common.text.CueGroup
import androidx.media3.exoplayer.DefaultRenderersFactory
import androidx.media3.exoplayer.ExoPlaybackException
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.Renderer
import androidx.media3.exoplayer.mediacodec.MediaCodecSelector
import androidx.media3.exoplayer.source.ProgressiveMediaSource
import androidx.media3.exoplayer.trackselection.DefaultTrackSelector
import androidx.media3.exoplayer.video.MediaCodecVideoRenderer
import androidx.media3.exoplayer.video.VideoRendererEventListener
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.SignalInfo
import org.godotengine.godot.plugin.UsedByGodot
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.Locale

class PWExoPlayerPlugin(godot: Godot) : GodotPlugin(godot) {

    companion object {
        private const val TAG = "PWExoPlayerPlugin"
        private const val REQ_STORAGE_PERMISSION = 4701

        private val SIGNAL_VIDEO_SIZE_CHANGED =
            SignalInfo("video_size_changed", Integer::class.java, Integer::class.java)
        private val SIGNAL_CODEC_INFO_CHANGED =
            SignalInfo("codec_info_changed", String::class.java, String::class.java)
        private val SIGNAL_PLAYBACK_STATE_CHANGED =
            SignalInfo("playback_state_changed", String::class.java)
        private val SIGNAL_IS_PLAYING_CHANGED =
            SignalInfo("is_playing_changed", java.lang.Boolean::class.java)
        private val SIGNAL_PLAYER_ERROR =
            SignalInfo("player_error", String::class.java)
        private val SIGNAL_MEDIA_LIST_READY =
            SignalInfo("media_list_ready", String::class.java)
        private val SIGNAL_PERMISSION_RESULT =
            SignalInfo("permission_result", java.lang.Boolean::class.java)
        private val SIGNAL_SMB_LIST_READY =
            SignalInfo("smb_list_ready", String::class.java)
        private val SIGNAL_SMB_SUB_LIST_READY =
            SignalInfo("smb_sub_list_ready", String::class.java)
        private val SIGNAL_SMB_SUB_LOADED =
            SignalInfo("smb_sub_loaded", String::class.java, String::class.java, String::class.java)
        private val SIGNAL_LOCAL_SUB_LIST_READY =
            SignalInfo("local_sub_list_ready", String::class.java)
        private val SIGNAL_LOCAL_SUB_LOADED =
            SignalInfo("local_sub_loaded", String::class.java, String::class.java, String::class.java)
        private val SIGNAL_EMBEDDED_SUB_TRACKS_CHANGED =
            SignalInfo("embedded_sub_tracks_changed", String::class.java)
        private val SIGNAL_EMBEDDED_CUE_CHANGED =
            SignalInfo("embedded_cue_changed", String::class.java)
        private val SIGNAL_EMBEDDED_CUE_BITMAP_CHANGED =
            SignalInfo("embedded_cue_bitmap_changed", String::class.java)
        private val SIGNAL_AUDIO_TRACKS_CHANGED =
            SignalInfo("audio_tracks_changed", String::class.java)
        private val SIGNAL_WEBVIEW_URL_CHANGED =
            SignalInfo("webview_url_changed", String::class.java)
        private val SIGNAL_WEBVIEW_VIDEO_LINK_CLICKED =
            SignalInfo("webview_video_link_clicked", String::class.java)
        private val SIGNAL_WEBVIEW_PLEX_REQUEST =
            SignalInfo("webview_plex_request", String::class.java, String::class.java)
        private val SIGNAL_IMAGE_READY =
            SignalInfo("image_ready", String::class.java, String::class.java, String::class.java)
        private val SIGNAL_LOCAL_DIR_LIST_READY =
            SignalInfo("local_dir_list_ready", String::class.java)
        private val SIGNAL_DLNA_LOCATIONS_READY =
            SignalInfo("dlna_locations_ready", String::class.java)
        private val SIGNAL_FILE_SEARCH_RESULTS_READY =
            SignalInfo("file_search_results_ready", String::class.java)
        private val SIGNAL_FILE_OP_FINISHED =
            SignalInfo("file_op_finished", String::class.java)
        private val SIGNAL_USB_VOLUMES_CHANGED =
            SignalInfo("usb_volumes_changed", String::class.java)

        private val VIDEO_EXTENSIONS = setOf("mp4", "mkv", "webm", "mov", "m4v", "avi", "ts")
        private val IMAGE_EXTENSIONS = setOf("jpg", "jpeg", "png", "heic", "heif")
        private val SUBTITLE_EXTENSIONS = setOf("srt", "vtt", "ass", "ssa")
        private val AUTO_SUB_PRIORITY = listOf("srt", "ass", "vtt", "ssa")
        private const val MAX_SUB_BYTES = 4 * 1024 * 1024

        @JvmStatic
        @Volatile
        private var instance: PWExoPlayerPlugin? = null

        /**
         * Called via JavaClassWrapper from GDScript so Godot passes the native android.view.Surface
         * directly without @UsedByGodot primitive marshaling limitations.
         */
        @JvmStatic
        fun setSurfacesStatic(left: Surface?, right: Surface?) {
            instance?.bindSurfaces(left, right)
        }

        @JvmStatic
        fun clearSurfacesStatic() {
            instance?.bindSurfaces(null, null)
        }

        @JvmStatic
        fun setWebViewSurfaceStatic(surface: Surface?, width: Int, height: Int) {
            instance?.bindWebViewSurface(surface, width, height)
        }
    }

    private var player: ExoPlayer? = null
    private val stereoRenderer = StereoSurfaceRenderer()
    private val smbManager = SmbClientManager()
    private val usbOtgManager = UsbOtgManager(
        activityProvider = { activity },
        onVolumesChanged = { json -> emitSignal(SIGNAL_USB_VOLUMES_CHANGED, json) }
    )
    private val webViewManager = WebViewManager(
        activityProvider = { activity },
        onUrlChanged = { url -> emitSignal(SIGNAL_WEBVIEW_URL_CHANGED, url) },
        onVideoLinkClicked = { url -> emitSignal(SIGNAL_WEBVIEW_VIDEO_LINK_CLICKED, url) },
        onPlexRequest = { source, payload -> emitSignal(SIGNAL_WEBVIEW_PLEX_REQUEST, source, payload) }
    )
    private val mediaPlaySeq = java.util.concurrent.atomic.AtomicLong(0L)

    private var leftSurface: Surface? = null
    private var rightSurface: Surface? = null
    private var exoVideoSurface: Surface? = null

    @Volatile private var stereoMode: Int = StereoSurfaceRenderer.MODE_MONO
    @Volatile private var swapEyes: Boolean = false
    @Volatile private var fisheyeMode: Boolean = false
    @Volatile private var alphaPackMode: Boolean = false
    @Volatile private var cachedVideoWidth: Int = 0
    @Volatile private var cachedVideoHeight: Int = 0
    @Volatile private var cachedVideoCodec: String = ""
    @Volatile private var cachedAudioCodec: String = ""
    @Volatile private var cachedEmbeddedTracksJson: String = "[]"
    @Volatile private var cachedEmbeddedCueText: String = ""
    @Volatile private var cachedEmbeddedCueBitmapB64: String = ""
    @Volatile private var cachedAudioTracksJson: String = "[]"
    @Volatile private var cachedPositionMs: Long = 0L
    @Volatile private var cachedDurationMs: Long = 0L
    @Volatile private var cachedIsPlaying: Boolean = false
    @Volatile private var audioDelayMs: Long = 0L

    private var currentUri: String? = null
    private var positionPollRunnable: Runnable? = null
    private val mainHandler by lazy { android.os.Handler(android.os.Looper.getMainLooper()) }

    init {
        instance = this
    }

    override fun getPluginName(): String = "PWExoPlayer"

    override fun getPluginSignals(): Set<SignalInfo> = setOf(
        SIGNAL_VIDEO_SIZE_CHANGED,
        SIGNAL_CODEC_INFO_CHANGED,
        SIGNAL_PLAYBACK_STATE_CHANGED,
        SIGNAL_IS_PLAYING_CHANGED,
        SIGNAL_PLAYER_ERROR,
        SIGNAL_MEDIA_LIST_READY,
        SIGNAL_PERMISSION_RESULT,
        SIGNAL_SMB_LIST_READY,
        SIGNAL_SMB_SUB_LIST_READY,
        SIGNAL_SMB_SUB_LOADED,
        SIGNAL_LOCAL_SUB_LIST_READY,
        SIGNAL_LOCAL_SUB_LOADED,
        SIGNAL_EMBEDDED_SUB_TRACKS_CHANGED,
        SIGNAL_EMBEDDED_CUE_CHANGED,
        SIGNAL_EMBEDDED_CUE_BITMAP_CHANGED,
        SIGNAL_AUDIO_TRACKS_CHANGED,
        SIGNAL_WEBVIEW_URL_CHANGED,
        SIGNAL_WEBVIEW_VIDEO_LINK_CLICKED,
        SIGNAL_WEBVIEW_PLEX_REQUEST,
        SIGNAL_IMAGE_READY,
        SIGNAL_LOCAL_DIR_LIST_READY,
        SIGNAL_DLNA_LOCATIONS_READY,
        SIGNAL_FILE_SEARCH_RESULTS_READY,
        SIGNAL_FILE_OP_FINISHED,
        SIGNAL_USB_VOLUMES_CHANGED
    )

    private fun ensurePlayer(): ExoPlayer? {
        val ctx = activity ?: return null
        player?.let { return it }

        val audioAttrs = AudioAttributes.Builder()
            .setUsage(C.USAGE_MEDIA)
            .setContentType(C.AUDIO_CONTENT_TYPE_MOVIE)
            .build()

        // Allow full 8K (8192x4096) VR180/VR360 hardware decoding and highest-bitrate HLS/DASH streams.
        val trackSelector = DefaultTrackSelector(ctx).apply {
            parameters = buildUponParameters()
                .setMaxVideoSize(8192, 4096)
                .setViewportSize(8192, 4096, false)
                .setMaxVideoBitrate(Int.MAX_VALUE)
                .setForceHighestSupportedBitrate(true)
                .setExceedVideoConstraintsIfNecessary(true)
                .setExceedRendererCapabilitiesIfNecessary(true)
                .build()
        }

        val renderersFactory = object : DefaultRenderersFactory(ctx) {
            override fun buildVideoRenderers(
                context: Context,
                extensionRendererMode: Int,
                mediaCodecSelector: MediaCodecSelector,
                enableDecoderFallback: Boolean,
                eventHandler: android.os.Handler,
                eventListener: VideoRendererEventListener,
                allowedVideoJoiningTimeMs: Long,
                out: java.util.ArrayList<Renderer>
            ) {
                // Shift video presentation timing by +audioDelayMs relative to the audio master clock:
                // +delay delays audio (advances video), -delay advances audio (delays video, e.g. BT headphones).
                // Works uniformly across all hardware and FFmpeg software audio decoders.
                val videoRenderer = object : MediaCodecVideoRenderer(
                    context,
                    getCodecAdapterFactory(),
                    mediaCodecSelector,
                    allowedVideoJoiningTimeMs,
                    enableDecoderFallback,
                    eventHandler,
                    eventListener,
                    MAX_DROPPED_VIDEO_FRAME_COUNT_TO_NOTIFY
                ) {
                    override fun render(positionUs: Long, elapsedRealtimeUs: Long) {
                        val delayUs = audioDelayMs * 1000L
                        val shiftedPosUs = if (delayUs == 0L) positionUs else (positionUs + delayUs).coerceAtLeast(0L)
                        super.render(shiftedPosUs, elapsedRealtimeUs)
                    }
                }
                out.add(videoRenderer)
            }
        }
            .setEnableDecoderFallback(true)
            .setExtensionRendererMode(DefaultRenderersFactory.EXTENSION_RENDERER_MODE_ON)

        val exo = ExoPlayer.Builder(ctx, renderersFactory)
            .setTrackSelector(trackSelector)
            .setAudioAttributes(audioAttrs, true)
            .build()
        exo.volume = 1.0f

        exo.addListener(object : Player.Listener {
            override fun onVideoSizeChanged(videoSize: VideoSize) {
                cachedVideoWidth = videoSize.width
                cachedVideoHeight = videoSize.height
                stereoRenderer.setVideoSize(videoSize.width, videoSize.height)
                emitSignal(SIGNAL_VIDEO_SIZE_CHANGED, videoSize.width, videoSize.height)
                updateCodecInfo(exo)
            }

            override fun onTracksChanged(tracks: Tracks) {
                updateCodecInfo(exo)
                updateEmbeddedSubtitleTracks(tracks)
                updateAudioTracks(tracks)
            }

            override fun onCues(cueGroup: CueGroup) {
                val bitmapCues = cueGroup.cues.filter { it.bitmap != null }
                if (bitmapCues.isNotEmpty()) {
                    if (cachedEmbeddedCueText.isNotEmpty()) {
                        cachedEmbeddedCueText = ""
                        emitSignal(SIGNAL_EMBEDDED_CUE_CHANGED, "")
                    }
                    val b64 = encodeCueBitmapsToBase64Png(bitmapCues)
                    if (b64 != cachedEmbeddedCueBitmapB64) {
                        cachedEmbeddedCueBitmapB64 = b64
                        emitSignal(SIGNAL_EMBEDDED_CUE_BITMAP_CHANGED, b64)
                    }
                    return
                }
                if (cachedEmbeddedCueBitmapB64.isNotEmpty()) {
                    cachedEmbeddedCueBitmapB64 = ""
                    emitSignal(SIGNAL_EMBEDDED_CUE_BITMAP_CHANGED, "")
                }
                val text = cueGroup.cues
                    .mapNotNull { it.text?.toString()?.trim() }
                    .filter { it.isNotEmpty() }
                    .joinToString("\n")
                    .replace(Regex("\\{[^}]*\\}"), "")
                    .trim()
                if (text != cachedEmbeddedCueText) {
                    cachedEmbeddedCueText = text
                    emitSignal(SIGNAL_EMBEDDED_CUE_CHANGED, text)
                }
            }

            override fun onPlaybackStateChanged(playbackState: Int) {
                val stateStr = when (playbackState) {
                    Player.STATE_IDLE -> "idle"
                    Player.STATE_BUFFERING -> "buffering"
                    Player.STATE_READY -> "ready"
                    Player.STATE_ENDED -> "ended"
                    else -> "idle"
                }
                cachedDurationMs = exo.duration.coerceAtLeast(0L)
                if (playbackState == Player.STATE_READY) {
                    updateCodecInfo(exo)
                }
                emitSignal(SIGNAL_PLAYBACK_STATE_CHANGED, stateStr)
            }

            override fun onIsPlayingChanged(isPlaying: Boolean) {
                cachedIsPlaying = isPlaying
                emitSignal(SIGNAL_IS_PLAYING_CHANGED, isPlaying)
            }

            override fun onPlayerError(error: PlaybackException) {
                val friendly = formatPlaybackError(error)
                // Exception chains can contain signed stream URLs and Plex credentials.
                Log.e(TAG, "Playback error (${error.errorCodeName})")
                emitSignal(SIGNAL_PLAYER_ERROR, friendly)
            }
        })

        player = exo
        attachActiveOutputSurface()
        startPositionPoller()
        return exo
    }

    private fun startPositionPoller() {
        stopPositionPoller()
        val r = object : Runnable {
            override fun run() {
                player?.let { exo ->
                    cachedPositionMs = exo.currentPosition.coerceAtLeast(0L)
                    val d = exo.duration
                    cachedDurationMs = if (d > 0) d else 0L
                    cachedIsPlaying = exo.isPlaying
                }
                mainHandler.postDelayed(this, 200L)
            }
        }
        positionPollRunnable = r
        mainHandler.post(r)
    }

    private fun stopPositionPoller() {
        positionPollRunnable?.let { mainHandler.removeCallbacks(it) }
        positionPollRunnable = null
    }

    fun bindSurfaces(left: Surface?, right: Surface?) {
        runOnUiThread {
            leftSurface = left
            rightSurface = right
            attachActiveOutputSurface()
        }
    }

    fun bindWebViewSurface(surface: Surface?, width: Int, height: Int) {
        webViewManager.setSurface(surface, width, height)
    }

    @UsedByGodot
    fun webViewSetVisible(visible: Boolean) {
        webViewManager.setVisible(visible)
    }

    @UsedByGodot
    fun webViewLoadUrl(url: String) {
        webViewManager.loadUrl(url)
    }

    @UsedByGodot
    fun webViewSetPlexHook(script: String) {
        webViewManager.setPlexHook(script)
    }

    @UsedByGodot
    fun webViewPlexResult(id: String, success: Boolean) {
        webViewManager.plexResult(id, success)
    }

    @UsedByGodot
    fun webViewGoBack() {
        webViewManager.goBack()
    }

    @UsedByGodot
    fun webViewGoForward() {
        webViewManager.goForward()
    }

    @UsedByGodot
    fun webViewReload() {
        webViewManager.reload()
    }

    @UsedByGodot
    fun webViewTouch(action: Int, x: Float, y: Float) {
        webViewManager.dispatchTouch(action, x, y)
    }

    @UsedByGodot
    fun webViewScroll(deltaY: Float, x: Float, y: Float) {
        webViewManager.scrollBy(deltaY, x, y)
    }

    @UsedByGodot
    fun webViewInjectText(text: String) {
        webViewManager.injectText(text)
    }

    @UsedByGodot
    fun webViewBackspace() {
        webViewManager.injectBackspace()
    }

    @UsedByGodot
    fun webViewEnter() {
        webViewManager.injectEnter()
    }

    @UsedByGodot
    fun webViewArrowKey(direction: Int) {
        webViewManager.injectArrowKey(direction)
    }

    @UsedByGodot
    fun webViewClearInput() {
        webViewManager.clearFocusedInput()
    }

    @UsedByGodot
    fun getBatteryPercent(): Int {
        val act = activity ?: return -1
        try {
            val bm = act.getSystemService(Context.BATTERY_SERVICE) as? BatteryManager
            if (bm != null) {
                val cap = bm.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
                if (cap in 0..100) return cap
            }
        } catch (_: Exception) {}
        return try {
            val intent = act.registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
            val level = intent?.getIntExtra(BatteryManager.EXTRA_LEVEL, -1) ?: -1
            val scale = intent?.getIntExtra(BatteryManager.EXTRA_SCALE, -1) ?: -1
            if (level >= 0 && scale > 0) ((level * 100f) / scale.toFloat()).toInt().coerceIn(0, 100) else -1
        } catch (_: Exception) {
            -1
        }
    }

    @UsedByGodot
    fun isBatteryCharging(): Boolean {
        val act = activity ?: return false
        try {
            val bm = act.getSystemService(Context.BATTERY_SERVICE) as? BatteryManager
            if (bm != null && bm.isCharging) return true
        } catch (_: Exception) {}
        return try {
            val intent = act.registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
            val status = intent?.getIntExtra(BatteryManager.EXTRA_STATUS, -1) ?: -1
            status == BatteryManager.BATTERY_STATUS_CHARGING || status == BatteryManager.BATTERY_STATUS_FULL
        } catch (_: Exception) {
            false
        }
    }

    private fun attachActiveOutputSurface() {
        val exo = player ?: return
        // Always route ExoPlayer through StereoSurfaceRenderer's GLES SurfaceTexture.
        // Keeping MediaCodec permanently attached to glInputSurface avoids Android BufferQueue
        // producer conflicts when switching Mono <-> SBS <-> TB <-> Fisheye mid-playback.
        val glInputSurface = stereoRenderer.start()
        if (glInputSurface == null) {
            Log.e(TAG, "StereoSurfaceRenderer failed to provide input Surface; falling back to direct surface")
            exo.setVideoSurface(leftSurface)
            return
        }
        stereoRenderer.stereoMode = stereoMode
        stereoRenderer.swapEyes = swapEyes
        stereoRenderer.fisheyeMode = fisheyeMode
        stereoRenderer.alphaPackMode = alphaPackMode
        // Never fall back rightSurface to leftSurface (that would overwrite the left eye with the right half).
        val targetRight = if (stereoMode == StereoSurfaceRenderer.MODE_MONO) null else rightSurface
        stereoRenderer.setOutputSurfaces(leftSurface, targetRight)
        if (exoVideoSurface !== glInputSurface) {
            exoVideoSurface = glInputSurface
            exo.setVideoSurface(glInputSurface)
        }
    }

    @UsedByGodot
    fun setStereoMode(mode: Int) {
        stereoMode = mode.coerceIn(StereoSurfaceRenderer.MODE_MONO, StereoSurfaceRenderer.MODE_FS)
        runOnUiThread {
            stereoRenderer.stereoMode = stereoMode
            if (stereoMode == StereoSurfaceRenderer.MODE_FS) {
                stereoRenderer.resetFrameSequential()
            }
            attachActiveOutputSurface()
        }
    }

    @UsedByGodot
    fun setFisheyeMode(enabled: Boolean) {
        fisheyeMode = enabled
        runOnUiThread {
            stereoRenderer.fisheyeMode = enabled
            attachActiveOutputSurface()
        }
    }

    @UsedByGodot
    fun setAlphaPackMode(enabled: Boolean) {
        alphaPackMode = enabled
        runOnUiThread {
            stereoRenderer.alphaPackMode = enabled
            attachActiveOutputSurface()
        }
    }

    @UsedByGodot
    fun setVideoColorProfile(profile: Int, colorSpace: Int) {
        stereoRenderer.colorProfile = profile.coerceIn(0, 6)
        stereoRenderer.colorSpace = colorSpace.coerceIn(0, 4)
        stereoRenderer.requestRedraw()
    }

    @UsedByGodot
    fun setVideoContrastGamma(contrast: Float, gammaVal: Float) {
        stereoRenderer.contrast = contrast.coerceIn(0.5f, 2.0f)
        stereoRenderer.gammaVal = gammaVal.coerceIn(0.5f, 2.0f)
        stereoRenderer.requestRedraw()
    }

    @UsedByGodot
    fun setVideoAdjustments(brightness: Float, hueDeg: Float, saturation: Float, horizOffset: Float, zoom: Float) {
        stereoRenderer.brightness = brightness.coerceIn(-0.5f, 0.5f)
        stereoRenderer.hueDeg = hueDeg.coerceIn(-180f, 180f)
        stereoRenderer.saturation = saturation.coerceIn(0f, 2f)
        stereoRenderer.horizOffset = horizOffset.coerceIn(-0.1f, 0.1f)
        stereoRenderer.zoom = zoom.coerceIn(0.5f, 2f)
        stereoRenderer.requestRedraw()
    }

    @UsedByGodot
    fun setAudioDelayMs(delayMs: Int) {
        audioDelayMs = delayMs.toLong().coerceIn(-1000L, 1000L)
    }

    @UsedByGodot
    fun setSwapEyes(swap: Boolean) {
        swapEyes = swap
        stereoRenderer.swapEyes = swap
        runOnUiThread {
            attachActiveOutputSurface()
        }
    }

    private fun formatPlaybackError(error: PlaybackException): String {
        val exoErr = error as? ExoPlaybackException
        if (exoErr != null && exoErr.type == ExoPlaybackException.TYPE_RENDERER) {
            val fmt = exoErr.rendererFormat
            val mime = fmt?.sampleMimeType ?: ""
            val codec = formatCodecLabel(mime).ifEmpty { mime }
            if (mime.startsWith("video/", ignoreCase = true)) {
                val w = fmt?.width ?: -1
                val h = fmt?.height ?: -1
                val dimStr = if (w > 0 && h > 0) "${w}×${h} " else ""
                if (w > 8192 || h > 8192) {
                    return "Unsupported video: ${dimStr}${codec} exceeds Quest 3 decoder max (8192×8192)"
                }
                if (exoErr.rendererFormatSupport == C.FORMAT_EXCEEDS_CAPABILITIES) {
                    return "Unsupported video: ${dimStr}${codec} exceeds Quest 3 decoder capabilities"
                }
                if (exoErr.rendererFormatSupport == C.FORMAT_UNSUPPORTED_SUBTYPE ||
                    exoErr.rendererFormatSupport == C.FORMAT_UNSUPPORTED_TYPE
                ) {
                    return "Unsupported video codec: ${dimStr}${codec}"
                }
                return "Video decoder failed for ${dimStr}${codec}"
            }
            if (mime.startsWith("audio/", ignoreCase = true)) {
                return "Unsupported audio codec: $codec"
            }
        }
        return when (error.errorCode) {
            PlaybackException.ERROR_CODE_PARSING_CONTAINER_UNSUPPORTED ->
                "Unsupported video container format"
            PlaybackException.ERROR_CODE_PARSING_CONTAINER_MALFORMED ->
                "Corrupted or malformed video file"
            PlaybackException.ERROR_CODE_IO_FILE_NOT_FOUND ->
                "Video file not found"
            PlaybackException.ERROR_CODE_IO_NO_PERMISSION ->
                "Permission denied reading video file"
            PlaybackException.ERROR_CODE_IO_NETWORK_CONNECTION_FAILED,
            PlaybackException.ERROR_CODE_IO_NETWORK_CONNECTION_TIMEOUT ->
                "Network connection failed or timed out"
            PlaybackException.ERROR_CODE_IO_BAD_HTTP_STATUS ->
                "Server returned an HTTP error loading stream"
            PlaybackException.ERROR_CODE_DECODER_INIT_FAILED ->
                "Hardware decoder failed to initialize"
            else ->
                "${error.errorCodeName}: ${safePlaybackMessage(error.cause ?: error, "Playback failed")}"
        }
    }

    private fun safePlaybackMessage(error: Throwable, fallback: String): String {
        return error.message?.takeUnless { it.contains("X-Plex-Token", ignoreCase = true) } ?: fallback
    }

    private fun formatCodecLabel(mime: String?): String {
        if (mime.isNullOrBlank()) return ""
        return when (mime.lowercase(Locale.US)) {
            "video/hevc" -> "HEVC"
            "video/avc" -> "H.264"
            "video/x-vnd.on2.vp9" -> "VP9"
            "video/x-vnd.on2.vp8" -> "VP8"
            "video/av01" -> "AV1"
            "video/mp4v-es" -> "MPEG-4"
            "video/dolby-vision" -> "DV"
            "audio/mp4a-latm" -> "AAC"
            "audio/opus" -> "Opus"
            "audio/vorbis" -> "Vorbis"
            "audio/mpeg" -> "MP3"
            "audio/ac3" -> "AC-3"
            "audio/eac3", "audio/eac3-joc" -> "E-AC-3"
            "audio/vnd.dts" -> "DTS"
            "audio/vnd.dts.hd", "audio/vnd.dts.hd;profile=lbr" -> "DTS-HD"
            "audio/vnd.dts.uhd", "audio/vnd.dts.uhd;profile=p2" -> "DTS:X"
            "audio/true-hd" -> "TrueHD"
            "audio/alac" -> "ALAC"
            "audio/x-ms-wma" -> "WMA"
            "audio/flac" -> "FLAC"
            "audio/raw" -> "PCM"
            else -> mime.substringAfter('/').uppercase(Locale.US)
        }
    }

    private fun formatSubtitleMime(mime: String?): String {
        if (mime.isNullOrBlank()) return ""
        return when (mime.lowercase(Locale.US)) {
            "application/x-subrip" -> "SRT"
            "text/x-ssa" -> "ASS"
            "text/vtt" -> "VTT"
            "application/x-quicktime-tx3g" -> "TX3G"
            "application/ttml+xml" -> "TTML"
            "application/cea-608" -> "CC608"
            "application/cea-708" -> "CC708"
            "application/pgs" -> "PGS"
            "application/vobsub" -> "VobSub"
            else -> mime.substringAfter('/').uppercase(Locale.US)
        }
    }

    private fun updateEmbeddedSubtitleTracks(tracks: Tracks) {
        val arr = JSONArray()
        var textGroupIdx = 0
        for (group in tracks.groups) {
            if (group.type != C.TRACK_TYPE_TEXT) continue
            for (t in 0 until group.length) {
                val fmt = group.getTrackFormat(t)
                val langRaw = fmt.language?.trim().orEmpty()
                val langName = if (langRaw.isNotEmpty() && !langRaw.equals("und", ignoreCase = true)) {
                    val disp = Locale.forLanguageTag(langRaw).getDisplayLanguage(Locale.ENGLISH)
                    if (disp.isNotBlank() && !disp.equals("und", ignoreCase = true)) disp else langRaw.uppercase(Locale.US)
                } else {
                    ""
                }
                val lbl = fmt.label?.trim().orEmpty()
                val rawSubMime = if (fmt.sampleMimeType.equals("application/x-media3-cues", ignoreCase = true) && !fmt.codecs.isNullOrBlank()) {
                    fmt.codecs
                } else {
                    fmt.sampleMimeType
                }
                val fmtTag = formatSubtitleMime(rawSubMime)
                val parts = mutableListOf<String>()
                if (langName.isNotEmpty()) parts.add(langName)
                if (lbl.isNotEmpty() && !lbl.equals(langName, ignoreCase = true)) parts.add(lbl)
                var title = if (parts.isNotEmpty()) parts.joinToString(" — ") else "Track ${arr.length() + 1}"
                if (fmtTag.isNotEmpty()) {
                    title = "$title [$fmtTag]"
                }
                arr.put(JSONObject().apply {
                    put("group_idx", textGroupIdx)
                    put("track_idx", t)
                    put("label", title)
                    put("language", langRaw)
                    put("selected", group.isTrackSelected(t))
                })
            }
            textGroupIdx++
        }
        val json = arr.toString()
        if (json != cachedEmbeddedTracksJson) {
            cachedEmbeddedTracksJson = json
            emitSignal(SIGNAL_EMBEDDED_SUB_TRACKS_CHANGED, json)
        }
    }

    @UsedByGodot
    fun selectEmbeddedSubtitle(textGroupIdx: Int, trackIdx: Int) {
        runOnUiThread {
            val exo = player ?: return@runOnUiThread
            val builder = exo.trackSelectionParameters.buildUpon()
                .clearOverridesOfType(C.TRACK_TYPE_TEXT)
            if (textGroupIdx < 0 || trackIdx < 0) {
                builder.setTrackTypeDisabled(C.TRACK_TYPE_TEXT, true)
                exo.trackSelectionParameters = builder.build()
                if (cachedEmbeddedCueText.isNotEmpty()) {
                    cachedEmbeddedCueText = ""
                    emitSignal(SIGNAL_EMBEDDED_CUE_CHANGED, "")
                }
                if (cachedEmbeddedCueBitmapB64.isNotEmpty()) {
                    cachedEmbeddedCueBitmapB64 = ""
                    emitSignal(SIGNAL_EMBEDDED_CUE_BITMAP_CHANGED, "")
                }
                return@runOnUiThread
            }
            var curTextGroup = 0
            var matched = false
            for (group in exo.currentTracks.groups) {
                if (group.type != C.TRACK_TYPE_TEXT) continue
                if (curTextGroup == textGroupIdx && trackIdx < group.length) {
                    builder.setTrackTypeDisabled(C.TRACK_TYPE_TEXT, false)
                    builder.addOverride(TrackSelectionOverride(group.mediaTrackGroup, listOf(trackIdx)))
                    matched = true
                    break
                }
                curTextGroup++
            }
            if (matched) {
                exo.trackSelectionParameters = builder.build()
            }
        }
    }

    private fun findOpaqueBounds(
        pixels: IntArray,
        stride: Int,
        x0: Int,
        y0: Int,
        x1: Int,
        y1: Int
    ): IntArray? {
        var minX = x1
        var maxX = x0 - 1
        var minY = y1
        var maxY = y0 - 1
        for (y in y0 until y1) {
            val rowOff = y * stride
            for (x in x0 until x1) {
                val a = (pixels[rowOff + x] ushr 24) and 0xFF
                if (a > 24) {
                    if (x < minX) minX = x
                    if (x > maxX) maxX = x
                    if (y < minY) minY = y
                    if (y > maxY) maxY = y
                }
            }
        }
        return if (maxX >= minX && maxY >= minY) intArrayOf(minX, minY, maxX - minX + 1, maxY - minY + 1) else null
    }

    private fun computeNormalizedAlphaIoU(
        pixels: IntArray,
        stride: Int,
        b1: IntArray,
        b2: IntArray
    ): Float {
        val sampleW = 32
        val sampleH = 16
        var inter = 0
        var union = 0
        for (sy in 0 until sampleH) {
            val fy = (sy + 0.5f) / sampleH.toFloat()
            val y1 = (b1[1] + (fy * b1[3]).toInt()).coerceIn(b1[1], b1[1] + b1[3] - 1)
            val y2 = (b2[1] + (fy * b2[3]).toInt()).coerceIn(b2[1], b2[1] + b2[3] - 1)
            val r1 = y1 * stride
            val r2 = y2 * stride
            for (sx in 0 until sampleW) {
                val fx = (sx + 0.5f) / sampleW.toFloat()
                val x1 = (b1[0] + (fx * b1[2]).toInt()).coerceIn(b1[0], b1[0] + b1[2] - 1)
                val x2 = (b2[0] + (fx * b2[2]).toInt()).coerceIn(b2[0], b2[0] + b2[2] - 1)
                val o1 = ((pixels[r1 + x1] ushr 24) and 0xFF) > 24
                val o2 = ((pixels[r2 + x2] ushr 24) and 0xFF) > 24
                if (o1 || o2) {
                    union++
                    if (o1 && o2) inter++
                }
            }
        }
        return if (union > 0) inter.toFloat() / union.toFloat() else 0f
    }

    /**
     * 3D SBS / TB Blu-ray PGS tracks often bake two identical left/right (or top/bottom)
     * copies into a single subtitle bitmap. Detect mirrored halves and crop to a single copy.
     */
    private fun deduplicateStereoSubtitleBitmap(bmp: Bitmap): Bitmap {
        val w = bmp.width
        val h = bmp.height
        if (w < 80 || h < 16) return bmp
        val mode = stereoMode
        if (mode != StereoSurfaceRenderer.MODE_SBS && mode != StereoSurfaceRenderer.MODE_TB) {
            return bmp
        }
        val pixels = IntArray(w * h)
        bmp.getPixels(pixels, 0, w, 0, 0, w, h)

        if (mode == StereoSurfaceRenderer.MODE_SBS && w >= 120) {
            // Find a clean transparent vertical split column near the horizontal center.
            var splitX = w / 2
            val searchStart = (w * 0.35f).toInt().coerceAtLeast(1)
            val searchEnd = (w * 0.65f).toInt().coerceAtMost(w - 1)
            var bestDist = Int.MAX_VALUE
            for (x in searchStart until searchEnd) {
                var empty = true
                for (y in 0 until h) {
                    if (((pixels[y * w + x] ushr 24) and 0xFF) > 24) {
                        empty = false
                        break
                    }
                }
                if (empty) {
                    val d = kotlin.math.abs(x - w / 2)
                    if (d < bestDist) {
                        bestDist = d
                        splitX = x
                    }
                }
            }
            val leftB = findOpaqueBounds(pixels, w, 0, 0, splitX, h)
            val rightB = findOpaqueBounds(pixels, w, splitX, 0, w, h)
            if (leftB != null && rightB != null) {
                val maxW = maxOf(leftB[2], rightB[2]).coerceAtLeast(1)
                val maxH = maxOf(leftB[3], rightB[3]).coerceAtLeast(1)
                val sameSize = kotlin.math.abs(leftB[2] - rightB[2]) <= maxOf(16, (maxW * 0.15f).toInt()) &&
                    kotlin.math.abs(leftB[3] - rightB[3]) <= maxOf(12, (maxH * 0.15f).toInt())
                if (sameSize) {
                    val iou = computeNormalizedAlphaIoU(pixels, w, leftB, rightB)
                    if (iou >= 0.58f) {
                        val pad = 4
                        val cx = (leftB[0] - pad).coerceAtLeast(0)
                        val cy = (leftB[1] - pad).coerceAtLeast(0)
                        val cw = (leftB[2] + pad * 2).coerceAtMost(splitX - cx).coerceAtLeast(1)
                        val ch = (leftB[3] + pad * 2).coerceAtMost(h - cy).coerceAtLeast(1)
                        return Bitmap.createBitmap(bmp, cx, cy, cw, ch)
                    }
                }
            }
        } else if (mode == StereoSurfaceRenderer.MODE_TB && h >= 64) {
            var splitY = h / 2
            val searchStart = (h * 0.35f).toInt().coerceAtLeast(1)
            val searchEnd = (h * 0.65f).toInt().coerceAtMost(h - 1)
            var bestDist = Int.MAX_VALUE
            for (y in searchStart until searchEnd) {
                var empty = true
                val rowOff = y * w
                for (x in 0 until w) {
                    if (((pixels[rowOff + x] ushr 24) and 0xFF) > 24) {
                        empty = false
                        break
                    }
                }
                if (empty) {
                    val d = kotlin.math.abs(y - h / 2)
                    if (d < bestDist) {
                        bestDist = d
                        splitY = y
                    }
                }
            }
            val topB = findOpaqueBounds(pixels, w, 0, 0, w, splitY)
            val botB = findOpaqueBounds(pixels, w, 0, splitY, w, h)
            if (topB != null && botB != null) {
                val maxW = maxOf(topB[2], botB[2]).coerceAtLeast(1)
                val maxH = maxOf(topB[3], botB[3]).coerceAtLeast(1)
                val sameSize = kotlin.math.abs(topB[2] - botB[2]) <= maxOf(16, (maxW * 0.15f).toInt()) &&
                    kotlin.math.abs(topB[3] - botB[3]) <= maxOf(12, (maxH * 0.15f).toInt())
                if (sameSize && computeNormalizedAlphaIoU(pixels, w, topB, botB) >= 0.58f) {
                    val pad = 4
                    val cx = (topB[0] - pad).coerceAtLeast(0)
                    val cy = (topB[1] - pad).coerceAtLeast(0)
                    val cw = (topB[2] + pad * 2).coerceAtMost(w - cx).coerceAtLeast(1)
                    val ch = (topB[3] + pad * 2).coerceAtMost(splitY - cy).coerceAtLeast(1)
                    return Bitmap.createBitmap(bmp, cx, cy, cw, ch)
                }
            }
        }
        return bmp
    }

    private fun encodeCueBitmapsToBase64Png(bitmapCues: List<androidx.media3.common.text.Cue>): String {
        if (bitmapCues.isEmpty()) return ""
        // In 3D SBS/TB modes, some PGS tracks emit separate left-eye and right-eye cues.
        // Filter out mirrored duplicate cues before compositing.
        val filteredCues = if (stereoMode == StereoSurfaceRenderer.MODE_SBS && bitmapCues.size >= 2) {
            val leftHalf = bitmapCues.filter { it.position != androidx.media3.common.text.Cue.DIMEN_UNSET && it.position < 0.45f }
            val rightHalf = bitmapCues.filter { it.position != androidx.media3.common.text.Cue.DIMEN_UNSET && it.position >= 0.45f }
            if (leftHalf.isNotEmpty() && leftHalf.size == rightHalf.size) leftHalf else bitmapCues
        } else if (stereoMode == StereoSurfaceRenderer.MODE_TB && bitmapCues.size >= 2) {
            val topHalf = bitmapCues.filter { it.line != androidx.media3.common.text.Cue.DIMEN_UNSET && it.line < 0.45f }
            val botHalf = bitmapCues.filter { it.line != androidx.media3.common.text.Cue.DIMEN_UNSET && it.line >= 0.45f }
            if (topHalf.isNotEmpty() && topHalf.size == botHalf.size) topHalf else bitmapCues
        } else {
            bitmapCues
        }
        val rawBitmaps = filteredCues.mapNotNull { it.bitmap }
        if (rawBitmaps.isEmpty()) return ""
        val createdBitmaps = mutableListOf<Bitmap>()
        val bitmaps = rawBitmaps.map { src ->
            val dedup = deduplicateStereoSubtitleBitmap(src)
            if (dedup !== src) createdBitmaps.add(dedup)
            dedup
        }
        var composite: Bitmap? = null
        return try {
            val target = if (bitmaps.size == 1) {
                bitmaps[0]
            } else {
                val maxW = bitmaps.maxOf { it.width }.coerceAtLeast(1)
                val gap = 8
                val totalH = (bitmaps.sumOf { it.height } + gap * (bitmaps.size - 1)).coerceAtLeast(1)
                val bmp = Bitmap.createBitmap(maxW, totalH, Bitmap.Config.ARGB_8888)
                val canvas = Canvas(bmp)
                var y = 0f
                for (b in bitmaps) {
                    val x = ((maxW - b.width) * 0.5f).coerceAtLeast(0f)
                    canvas.drawBitmap(b, x, y, null)
                    y += b.height + gap
                }
                composite = bmp
                bmp
            }
            val baos = ByteArrayOutputStream()
            target.compress(Bitmap.CompressFormat.PNG, 100, baos)
            Base64.encodeToString(baos.toByteArray(), Base64.NO_WRAP)
        } catch (e: Exception) {
            Log.w(TAG, "Failed to encode PGS bitmap cue: ${e.message}")
            ""
        } finally {
            composite?.recycle()
            for (b in createdBitmaps) b.recycle()
        }
    }

    private fun formatChannelLabel(channels: Int): String = when (channels) {
        1 -> "1.0"
        2 -> "2.0"
        6 -> "5.1"
        8 -> "7.1"
        else -> if (channels > 0) "${channels}ch" else ""
    }

    private fun updateAudioTracks(tracks: Tracks) {
        val arr = JSONArray()
        var audioGroupIdx = 0
        for (group in tracks.groups) {
            if (group.type != C.TRACK_TYPE_AUDIO) continue
            for (t in 0 until group.length) {
                val fmt = group.getTrackFormat(t)
                val langRaw = fmt.language?.trim().orEmpty()
                val langName = if (langRaw.isNotEmpty() && !langRaw.equals("und", ignoreCase = true)) {
                    val disp = Locale.forLanguageTag(langRaw).getDisplayLanguage(Locale.ENGLISH)
                    if (disp.isNotBlank() && !disp.equals("und", ignoreCase = true)) disp else langRaw.uppercase(Locale.US)
                } else {
                    ""
                }
                val codec = formatCodecLabel(fmt.sampleMimeType)
                val ch = formatChannelLabel(fmt.channelCount)
                val parts = mutableListOf<String>()
                parts.add(if (langName.isNotEmpty()) langName else "Track ${arr.length() + 1}")
                if (codec.isNotEmpty()) parts.add(codec)
                if (ch.isNotEmpty()) parts.add(ch)
                val title = parts.joinToString(" • ")
                arr.put(JSONObject().apply {
                    put("group_idx", audioGroupIdx)
                    put("track_idx", t)
                    put("label", title)
                    put("language", langRaw)
                    put("selected", group.isTrackSelected(t))
                })
            }
            audioGroupIdx++
        }
        val json = arr.toString()
        if (json != cachedAudioTracksJson) {
            cachedAudioTracksJson = json
            emitSignal(SIGNAL_AUDIO_TRACKS_CHANGED, json)
        }
    }

    @UsedByGodot
    fun selectAudioTrack(audioGroupIdx: Int, trackIdx: Int) {
        runOnUiThread {
            val exo = player ?: return@runOnUiThread
            val builder = exo.trackSelectionParameters.buildUpon()
                .clearOverridesOfType(C.TRACK_TYPE_AUDIO)
            var curAudioGroup = 0
            var matched = false
            for (group in exo.currentTracks.groups) {
                if (group.type != C.TRACK_TYPE_AUDIO) continue
                if (curAudioGroup == audioGroupIdx && trackIdx >= 0 && trackIdx < group.length) {
                    builder.setTrackTypeDisabled(C.TRACK_TYPE_AUDIO, false)
                    builder.addOverride(TrackSelectionOverride(group.mediaTrackGroup, listOf(trackIdx)))
                    matched = true
                    break
                }
                curAudioGroup++
            }
            if (matched) {
                exo.trackSelectionParameters = builder.build()
                updateCodecInfo(exo)
            }
        }
    }

    private fun updateCodecInfo(exo: ExoPlayer) {
        val vf = exo.videoFormat
        if (vf != null && vf.frameRate > 1.0f) {
            stereoRenderer.setVideoFrameRate(vf.frameRate)
        }
        val vCodec = formatCodecLabel(vf?.sampleMimeType)
        val aCodec = formatCodecLabel(exo.audioFormat?.sampleMimeType)
        if (vCodec != cachedVideoCodec || aCodec != cachedAudioCodec) {
            cachedVideoCodec = vCodec
            cachedAudioCodec = aCodec
            emitSignal(SIGNAL_CODEC_INFO_CHANGED, vCodec, aCodec)
        }
    }

    @UsedByGodot
    fun getVideoCodec(): String = cachedVideoCodec

    @UsedByGodot
    fun getAudioCodec(): String = cachedAudioCodec

    private fun stopVideoSilently() {
        currentUri = null
        runOnUiThread {
            player?.let { exo ->
                exo.stop()
                exo.clearMediaItems()
            }
            cachedIsPlaying = false
            cachedPositionMs = 0L
            cachedDurationMs = 0L
            cachedVideoWidth = 0
            cachedVideoHeight = 0
            cachedVideoCodec = ""
            cachedAudioCodec = ""
            cachedEmbeddedTracksJson = "[]"
            cachedEmbeddedCueText = ""
            cachedEmbeddedCueBitmapB64 = ""
            cachedAudioTracksJson = "[]"
            stereoRenderer.clearSurfaces()
        }
    }

    @UsedByGodot
    fun closeVideo() {
        mediaPlaySeq.incrementAndGet()
        currentUri = null
        runOnUiThread {
            player?.let { exo ->
                exo.stop()
                exo.clearMediaItems()
            }
            cachedIsPlaying = false
            cachedPositionMs = 0L
            cachedDurationMs = 0L
            cachedVideoWidth = 0
            cachedVideoHeight = 0
            cachedVideoCodec = ""
            cachedAudioCodec = ""
            cachedEmbeddedTracksJson = "[]"
            cachedEmbeddedCueText = ""
            cachedEmbeddedCueBitmapB64 = ""
            cachedAudioTracksJson = "[]"
            stereoRenderer.clearSurfaces()
            emitSignal(SIGNAL_PLAYBACK_STATE_CHANGED, "idle")
            emitSignal(SIGNAL_IS_PLAYING_CHANGED, false)
            emitSignal(SIGNAL_VIDEO_SIZE_CHANGED, 0, 0)
            emitSignal(SIGNAL_CODEC_INFO_CHANGED, "", "")
            emitSignal(SIGNAL_EMBEDDED_SUB_TRACKS_CHANGED, "[]")
            emitSignal(SIGNAL_EMBEDDED_CUE_CHANGED, "")
            emitSignal(SIGNAL_EMBEDDED_CUE_BITMAP_CHANGED, "")
            emitSignal(SIGNAL_AUDIO_TRACKS_CHANGED, "[]")
        }
    }

    @UsedByGodot
    fun loadUri(uriString: String) {
        loadUriInternal(uriString, bumpSeq = !uriString.trim().startsWith("http://127.0.0.1:"))
    }

    private fun loadUriInternal(uriString: String, bumpSeq: Boolean) {
        val trimmed = uriString.trim()
        if (trimmed.isEmpty()) {
            emitSignal(SIGNAL_PLAYER_ERROR, "Empty video path or URL")
            return
        }
        if (bumpSeq) {
            mediaPlaySeq.incrementAndGet()
        }
        currentUri = trimmed
        runOnUiThread {
            val exo = ensurePlayer() ?: return@runOnUiThread
            try {
                val uri = when {
                    trimmed.startsWith("/") -> Uri.fromFile(File(trimmed))
                    trimmed.startsWith("http://", true) ||
                        trimmed.startsWith("https://", true) ||
                        trimmed.startsWith("content://", true) ||
                        trimmed.startsWith("file://", true) ||
                        trimmed.startsWith("rtsp://", true) -> Uri.parse(trimmed)
                    else -> Uri.parse(trimmed)
                }
                val item = MediaItem.fromUri(uri)
                cachedEmbeddedTracksJson = "[]"
                cachedEmbeddedCueText = ""
                cachedEmbeddedCueBitmapB64 = ""
                cachedAudioTracksJson = "[]"
                emitSignal(SIGNAL_EMBEDDED_SUB_TRACKS_CHANGED, "[]")
                emitSignal(SIGNAL_EMBEDDED_CUE_CHANGED, "")
                emitSignal(SIGNAL_EMBEDDED_CUE_BITMAP_CHANGED, "")
                emitSignal(SIGNAL_AUDIO_TRACKS_CHANGED, "[]")
                exo.trackSelectionParameters = exo.trackSelectionParameters.buildUpon()
                    .clearOverridesOfType(C.TRACK_TYPE_TEXT)
                    .setTrackTypeDisabled(C.TRACK_TYPE_TEXT, false)
                    .clearOverridesOfType(C.TRACK_TYPE_AUDIO)
                    .setTrackTypeDisabled(C.TRACK_TYPE_AUDIO, false)
                    .build()
                attachActiveOutputSurface()
                if (UsbOtgManager.isUsbUri(trimmed)) {
                    val mediaSource = ProgressiveMediaSource.Factory(usbOtgManager.createDataSourceFactory())
                        .createMediaSource(item)
                    exo.setMediaSource(mediaSource)
                } else {
                    exo.setMediaItem(item)
                }
                exo.prepare()
                exo.playWhenReady = true
            } catch (e: Exception) {
                Log.e(TAG, "loadUri failed: ${e.javaClass.simpleName}")
                emitSignal(SIGNAL_PLAYER_ERROR, safePlaybackMessage(e, "Failed to load video"))
            }
        }
    }

    @UsedByGodot
    fun play() {
        runOnUiThread {
            ensurePlayer()?.play()
        }
    }

    @UsedByGodot
    fun pause() {
        runOnUiThread {
            player?.pause()
        }
    }

    @UsedByGodot
    fun stop() {
        runOnUiThread {
            player?.stop()
        }
    }

    @UsedByGodot
    fun togglePlayPause() {
        runOnUiThread {
            val exo = player ?: return@runOnUiThread
            if (exo.isPlaying) {
                exo.pause()
            } else {
                if (exo.playbackState == Player.STATE_ENDED) {
                    exo.seekTo(0L)
                }
                exo.play()
            }
        }
    }

    @UsedByGodot
    fun seekTo(positionMs: Long) {
        runOnUiThread {
            val exo = player ?: return@runOnUiThread
            val clamped = positionMs.coerceAtLeast(0L)
            exo.seekTo(clamped)
            cachedPositionMs = clamped
            if (stereoMode == StereoSurfaceRenderer.MODE_FS) {
                stereoRenderer.resetFrameSequential()
            }
        }
    }

    @UsedByGodot
    fun getPositionMs(): Long = cachedPositionMs

    @UsedByGodot
    fun getDurationMs(): Long = cachedDurationMs

    @UsedByGodot
    fun isPlaying(): Boolean = cachedIsPlaying

    @UsedByGodot
    fun setVolume(volume: Float) {
        val v = volume.coerceIn(0f, 1f)
        runOnUiThread {
            ensurePlayer()?.volume = v
        }
    }

    @UsedByGodot
    fun setPlaybackSpeed(speed: Float) {
        val s = speed.coerceIn(0.25f, 4.0f)
        runOnUiThread {
            ensurePlayer()?.playbackParameters = PlaybackParameters(s)
        }
    }

    @UsedByGodot
    fun setLooping(loop: Boolean) {
        runOnUiThread {
            ensurePlayer()?.repeatMode = if (loop) Player.REPEAT_MODE_ONE else Player.REPEAT_MODE_OFF
        }
    }

    @UsedByGodot
    fun getVideoWidth(): Int = cachedVideoWidth

    @UsedByGodot
    fun getVideoHeight(): Int = cachedVideoHeight

    @UsedByGodot
    fun hasStoragePermission(): Boolean {
        val act = activity ?: return false
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            ContextCompat.checkSelfPermission(act, Manifest.permission.READ_MEDIA_VIDEO) == PackageManager.PERMISSION_GRANTED &&
                ContextCompat.checkSelfPermission(act, Manifest.permission.READ_MEDIA_IMAGES) == PackageManager.PERMISSION_GRANTED
        } else {
            ContextCompat.checkSelfPermission(act, Manifest.permission.READ_EXTERNAL_STORAGE) == PackageManager.PERMISSION_GRANTED
        }
    }

    @UsedByGodot
    fun requestStoragePermission() {
        val act = activity ?: return
        val perms = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            arrayOf(Manifest.permission.READ_MEDIA_VIDEO, Manifest.permission.READ_MEDIA_IMAGES)
        } else {
            arrayOf(Manifest.permission.READ_EXTERNAL_STORAGE)
        }
        val missing = perms.filter {
            ContextCompat.checkSelfPermission(act, it) != PackageManager.PERMISSION_GRANTED
        }
        if (missing.isEmpty()) {
            emitSignal(SIGNAL_PERMISSION_RESULT, true)
            return
        }
        runOnUiThread {
            ActivityCompat.requestPermissions(act, missing.toTypedArray(), REQ_STORAGE_PERMISSION)
        }
    }

    override fun onMainRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>?,
        grantResults: IntArray?
    ) {
        if (requestCode == REQ_STORAGE_PERMISSION) {
            val granted = grantResults != null && grantResults.isNotEmpty() &&
                grantResults.any { it == PackageManager.PERMISSION_GRANTED }
            emitSignal(SIGNAL_PERMISSION_RESULT, granted)
            if (granted) {
                listLocalDirectory("")
            }
        }
    }

    @UsedByGodot
    fun getStorageVolumesJson(): String {
        usbOtgManager.start()
        return usbOtgManager.getStorageVolumesJson()
    }

    @UsedByGodot
    fun refreshUsbDevices() {
        usbOtgManager.start()
        Thread({
            usbOtgManager.scanAllDevices(autoRequestPermission = true)
        }, "UsbRefreshWorker").start()
    }

    @UsedByGodot
    fun requestUsbPermission(deviceId: Int) {
        usbOtgManager.start()
        usbOtgManager.requestUsbPermission(deviceId)
    }

    @UsedByGodot
    fun ejectUsbVolume(volId: String) {
        usbOtgManager.ejectVolume(volId)
    }

    @UsedByGodot
    fun listLocalDirectory(dirPath: String) {
        val act = activity ?: return
        Thread({
            try {
                if (UsbOtgManager.isUsbUri(dirPath)) {
                    emitSignal(SIGNAL_LOCAL_DIR_LIST_READY, usbOtgManager.listDirectoryJson(dirPath))
                    return@Thread
                }
                val extRoot = Environment.getExternalStorageDirectory()
                val internalCanon = extRoot.canonicalPath.trimEnd('/')
                val osRemovable = usbOtgManager.getOsRemovableRoots()

                var activeRoot = extRoot
                var activeRootCanon = internalCanon
                var activeRootLabel = "/sdcard"
                var isInternalRoot = true

                val reqTrimmed = dirPath.trim()
                var targetDir = if (reqTrimmed.isEmpty()) extRoot else File(reqTrimmed)
                val targetCanon = try { targetDir.canonicalPath.trimEnd('/') } catch (_: Exception) { internalCanon }

                var matched = (targetCanon == internalCanon || targetCanon.startsWith("$internalCanon/"))
                if (!matched) {
                    for (ov in osRemovable) {
                        val ovCanon = try { ov.rootDir.canonicalPath.trimEnd('/') } catch (_: Exception) { ov.rootDir.absolutePath.trimEnd('/') }
                        if (targetCanon == ovCanon || targetCanon.startsWith("$ovCanon/")) {
                            activeRoot = ov.rootDir
                            activeRootCanon = ovCanon
                            activeRootLabel = "USB (${ov.label})"
                            isInternalRoot = false
                            matched = true
                            break
                        }
                    }
                }
                if (!targetDir.exists() || !targetDir.isDirectory || !matched) {
                    targetDir = extRoot
                    activeRoot = extRoot
                    activeRootCanon = internalCanon
                    activeRootLabel = "/sdcard"
                    isInternalRoot = true
                }
                val rootCanon = activeRootCanon
                val finalCanon = try { targetDir.canonicalPath.trimEnd('/') } catch (_: Exception) { rootCanon }
                val relFromRoot = if (finalCanon == rootCanon) {
                    ""
                } else {
                    finalCanon.substring(rootCanon.length).trimStart('/')
                }
                val displayDir = if (relFromRoot.isEmpty()) activeRootLabel else "$activeRootLabel/$relFromRoot"
                val parentDir = if (relFromRoot.isEmpty()) {
                    ""
                } else {
                    val p = targetDir.parentFile
                    val pCanon = try { p?.canonicalPath?.trimEnd('/') ?: "" } catch (_: Exception) { "" }
                    if (pCanon == rootCanon || pCanon.startsWith("$rootCanon/")) pCanon else ""
                }

                val dirMap = LinkedHashMap<String, JSONObject>()
                val fileMap = LinkedHashMap<String, JSONObject>()
                val subStems = HashSet<String>()

                // 1. Direct filesystem listing for folders, visible media files, & matching subtitles
                try {
                    targetDir.listFiles()?.forEach { child ->
                        val cname = child.name
                        if (cname.startsWith(".")) return@forEach
                        if (child.isDirectory) {
                            val key = cname.lowercase(Locale.US)
                            if (!dirMap.containsKey(key)) {
                                dirMap[key] = JSONObject().apply {
                                    put("name", cname)
                                    put("path", child.absolutePath)
                                    put("is_dir", true)
                                    put("size", 0L)
                                    put("mtime", child.lastModified() / 1000L)
                                }
                            }
                        } else if (child.isFile) {
                            val ext = child.extension.lowercase(Locale.US)
                            if (ext in SUBTITLE_EXTENSIONS) {
                                subStems.add(cname.substringBeforeLast('.', cname).lowercase(Locale.US))
                            } else if (ext in VIDEO_EXTENSIONS || ext in IMAGE_EXTENSIONS) {
                                val key = cname.lowercase(Locale.US)
                                fileMap[key] = JSONObject().apply {
                                    put("name", cname)
                                    put("uri", child.absolutePath)
                                    put("path", child.absolutePath)
                                    put("file_path", child.absolutePath)
                                    put("folder", relFromRoot)
                                    put("is_dir", false)
                                    put("is_image", ext in IMAGE_EXTENSIONS)
                                    put("size", child.length())
                                    put("mtime", child.lastModified() / 1000L)
                                }
                            }
                        }
                    }
                } catch (e: Exception) {
                    Log.w(TAG, "Direct listFiles failed for $finalCanon: ${e.message}")
                }

                // 2. Hybrid MediaStore merge so scoped storage videos & images always appear with content:// URIs
                fun mergeMediaStore(isImages: Boolean) {
                    try {
                        val collection = if (isImages) {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                                MediaStore.Images.Media.getContentUri(MediaStore.VOLUME_EXTERNAL)
                            } else {
                                MediaStore.Images.Media.EXTERNAL_CONTENT_URI
                            }
                        } else {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                                MediaStore.Video.Media.getContentUri(MediaStore.VOLUME_EXTERNAL)
                            } else {
                                MediaStore.Video.Media.EXTERNAL_CONTENT_URI
                            }
                        }
                        val projection = arrayOf(
                            MediaStore.MediaColumns._ID,
                            MediaStore.MediaColumns.DISPLAY_NAME,
                            MediaStore.MediaColumns.DATA,
                            MediaStore.MediaColumns.SIZE,
                            MediaStore.MediaColumns.RELATIVE_PATH,
                            MediaStore.MediaColumns.DATE_MODIFIED
                        )
                        act.contentResolver.query(collection, projection, null, null, null)?.use { cursor ->
                            val idCol = cursor.getColumnIndexOrThrow(MediaStore.MediaColumns._ID)
                            val nameCol = cursor.getColumnIndexOrThrow(MediaStore.MediaColumns.DISPLAY_NAME)
                            val dataCol = cursor.getColumnIndex(MediaStore.MediaColumns.DATA)
                            val sizeCol = cursor.getColumnIndex(MediaStore.MediaColumns.SIZE)
                            val relCol = cursor.getColumnIndex(MediaStore.MediaColumns.RELATIVE_PATH)
                            val dateCol = cursor.getColumnIndex(MediaStore.MediaColumns.DATE_MODIFIED)
                            while (cursor.moveToNext()) {
                                val id = cursor.getLong(idCol)
                                val name = cursor.getString(nameCol) ?: continue
                                val ext = name.substringAfterLast('.', "").lowercase(Locale.US)
                                if (isImages && ext !in IMAGE_EXTENSIONS) continue
                                if (!isImages && ext !in VIDEO_EXTENSIONS) continue
                                val dataPath = if (dataCol >= 0) (cursor.getString(dataCol) ?: "") else ""
                                val size = if (sizeCol >= 0) cursor.getLong(sizeCol) else 0L
                                val dateMod = if (dateCol >= 0) cursor.getLong(dateCol) else 0L
                                var itemRel = if (relCol >= 0) (cursor.getString(relCol) ?: "") else ""
                                itemRel = itemRel.replace('\\', '/').trim('/')
                                if (itemRel.isEmpty() && dataPath.startsWith("$rootCanon/")) {
                                    val sub = dataPath.substring(rootCanon.length + 1)
                                    val lastSlash = sub.lastIndexOf('/')
                                    itemRel = if (lastSlash > 0) sub.substring(0, lastSlash) else ""
                                }

                                if (itemRel.equals(relFromRoot, ignoreCase = true)) {
                                    val contentUri = ContentUris.withAppendedId(collection, id).toString()
                                    val key = name.lowercase(Locale.US)
                                    val resolvedPath = if (dataPath.isNotEmpty()) dataPath else File(targetDir, name).absolutePath
                                    fileMap[key] = JSONObject().apply {
                                        put("name", name)
                                        put("uri", contentUri)
                                        put("path", resolvedPath)
                                        put("file_path", resolvedPath)
                                        put("folder", relFromRoot)
                                        put("is_dir", false)
                                        put("is_image", isImages)
                                        put("size", size)
                                        put("mtime", dateMod)
                                    }
                                } else {
                                    val childFolderName = if (relFromRoot.isEmpty()) {
                                        if (itemRel.isNotEmpty()) itemRel.substringBefore('/') else ""
                                    } else if (itemRel.startsWith("$relFromRoot/", ignoreCase = true)) {
                                        itemRel.substring(relFromRoot.length + 1).substringBefore('/')
                                    } else {
                                        ""
                                    }
                                    if (childFolderName.isNotEmpty() && !childFolderName.startsWith(".")) {
                                        val dkey = childFolderName.lowercase(Locale.US)
                                        if (!dirMap.containsKey(dkey)) {
                                            dirMap[dkey] = JSONObject().apply {
                                                val subF = File(targetDir, childFolderName)
                                                put("name", childFolderName)
                                                put("path", subF.absolutePath)
                                                put("is_dir", true)
                                                put("size", 0L)
                                                put("mtime", subF.lastModified() / 1000L)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    } catch (e: Exception) {
                        Log.w(TAG, "MediaStore merge (images=$isImages) failed: ${e.message}")
                    }
                }
                if (isInternalRoot) {
                    mergeMediaStore(false)
                    mergeMediaStore(true)
                }

                // Also check MediaStore.Files for subtitle stems in this folder (scoped storage support)
                if (isInternalRoot) try {
                    val filesUri = MediaStore.Files.getContentUri("external")
                    val subProj = arrayOf(
                        MediaStore.MediaColumns.DISPLAY_NAME,
                        MediaStore.MediaColumns.DATA,
                        MediaStore.MediaColumns.RELATIVE_PATH
                    )
                    act.contentResolver.query(filesUri, subProj, null, null, null)?.use { c ->
                        val nameCol = c.getColumnIndex(MediaStore.MediaColumns.DISPLAY_NAME)
                        val dataCol = c.getColumnIndex(MediaStore.MediaColumns.DATA)
                        val relCol = c.getColumnIndex(MediaStore.MediaColumns.RELATIVE_PATH)
                        while (c.moveToNext()) {
                            val sname = if (nameCol >= 0) (c.getString(nameCol) ?: "") else ""
                            if (sname.isEmpty()) continue
                            val sext = sname.substringAfterLast('.', "").lowercase(Locale.US)
                            if (sext !in SUBTITLE_EXTENSIONS) continue
                            val sdata = if (dataCol >= 0) (c.getString(dataCol) ?: "") else ""
                            var srel = if (relCol >= 0) (c.getString(relCol) ?: "") else ""
                            srel = srel.replace('\\', '/').trim('/')
                            if (srel.isEmpty() && sdata.startsWith("$rootCanon/")) {
                                val sub = sdata.substring(rootCanon.length + 1)
                                val lastSlash = sub.lastIndexOf('/')
                                srel = if (lastSlash > 0) sub.substring(0, lastSlash) else ""
                            }
                            if (srel.equals(relFromRoot, ignoreCase = true)) {
                                subStems.add(sname.substringBeforeLast('.', sname).lowercase(Locale.US))
                            }
                        }
                    }
                } catch (_: Exception) {}

                for (obj in fileMap.values) {
                    val isImg = obj.optBoolean("is_image", false)
                    val stem = obj.optString("name").substringBeforeLast('.', "").lowercase(Locale.US)
                    obj.put("has_sub", !isImg && stem.isNotEmpty() && subStems.contains(stem))
                }

                val sortedDirs = dirMap.values.sortedBy { it.optString("name").lowercase(Locale.US) }
                val sortedFiles = fileMap.values.sortedBy { it.optString("name").lowercase(Locale.US) }
                val arr = JSONArray()
                sortedDirs.forEach { arr.put(it) }
                sortedFiles.forEach { arr.put(it) }

                val out = JSONObject()
                    .put("ok", true)
                    .put("dir", finalCanon)
                    .put("display_dir", displayDir)
                    .put("parent", parentDir)
                    .put("read_only", false)
                    .put("items", arr)
                    .toString()
                emitSignal(SIGNAL_LOCAL_DIR_LIST_READY, out)
            } catch (e: Exception) {
                Log.e(TAG, "listLocalDirectory failed for $dirPath", e)
                val errOut = JSONObject()
                    .put("ok", false)
                    .put("dir", dirPath)
                    .put("error", e.message ?: "Cannot open folder")
                    .toString()
                emitSignal(SIGNAL_LOCAL_DIR_LIST_READY, errOut)
            }
        }, "LocalDirWorker").start()
    }

    @UsedByGodot
    fun scanLocalVideos() {
        val act = activity ?: return
        Thread {
            val seenPaths = HashSet<String>()
            val results = JSONArray()

            // 1. Query Android MediaStore (recommended on Quest Horizon OS / scoped storage).
            try {
                val collection = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    MediaStore.Video.Media.getContentUri(MediaStore.VOLUME_EXTERNAL)
                } else {
                    MediaStore.Video.Media.EXTERNAL_CONTENT_URI
                }
                val projection = arrayOf(
                    MediaStore.Video.Media._ID,
                    MediaStore.Video.Media.DISPLAY_NAME,
                    MediaStore.Video.Media.DATA,
                    MediaStore.Video.Media.SIZE,
                    MediaStore.Video.Media.DURATION,
                    MediaStore.Video.Media.RELATIVE_PATH
                )
                act.contentResolver.query(
                    collection,
                    projection,
                    null,
                    null,
                    "${MediaStore.Video.Media.DATE_MODIFIED} DESC"
                )?.use { cursor ->
                    val idCol = cursor.getColumnIndexOrThrow(MediaStore.Video.Media._ID)
                    val nameCol = cursor.getColumnIndexOrThrow(MediaStore.Video.Media.DISPLAY_NAME)
                    val dataCol = cursor.getColumnIndex(MediaStore.Video.Media.DATA)
                    val sizeCol = cursor.getColumnIndex(MediaStore.Video.Media.SIZE)
                    val durCol = cursor.getColumnIndex(MediaStore.Video.Media.DURATION)
                    val relCol = cursor.getColumnIndex(MediaStore.Video.Media.RELATIVE_PATH)

                    while (cursor.moveToNext()) {
                        val id = cursor.getLong(idCol)
                        val name = cursor.getString(nameCol) ?: "Video $id"
                        val contentUri = ContentUris.withAppendedId(collection, id).toString()
                        val dataPath = if (dataCol >= 0) cursor.getString(dataCol) else null
                        val size = if (sizeCol >= 0) cursor.getLong(sizeCol) else 0L
                        val dur = if (durCol >= 0) cursor.getLong(durCol) else 0L
                        val rel = if (relCol >= 0) (cursor.getString(relCol) ?: "") else ""
                        val key = dataPath ?: contentUri
                        if (seenPaths.add(key)) {
                            results.put(JSONObject().apply {
                                put("name", name)
                                put("path", contentUri)
                                put("file_path", dataPath ?: "")
                                put("folder", rel.trimEnd('/'))
                                put("is_image", false)
                                put("size", size)
                                put("duration_ms", dur)
                            })
                        }
                    }
                }
            } catch (e: Exception) {
                Log.w(TAG, "MediaStore video query failed: ${e.message}")
            }

            // 1b. Query Android MediaStore for .jpg / .jpeg / .png images.
            try {
                val imgCollection = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    MediaStore.Images.Media.getContentUri(MediaStore.VOLUME_EXTERNAL)
                } else {
                    MediaStore.Images.Media.EXTERNAL_CONTENT_URI
                }
                val imgProjection = arrayOf(
                    MediaStore.Images.Media._ID,
                    MediaStore.Images.Media.DISPLAY_NAME,
                    MediaStore.Images.Media.DATA,
                    MediaStore.Images.Media.SIZE,
                    MediaStore.Images.Media.RELATIVE_PATH
                )
                act.contentResolver.query(
                    imgCollection,
                    imgProjection,
                    null,
                    null,
                    "${MediaStore.Images.Media.DATE_MODIFIED} DESC"
                )?.use { cursor ->
                    val idCol = cursor.getColumnIndexOrThrow(MediaStore.Images.Media._ID)
                    val nameCol = cursor.getColumnIndexOrThrow(MediaStore.Images.Media.DISPLAY_NAME)
                    val dataCol = cursor.getColumnIndex(MediaStore.Images.Media.DATA)
                    val sizeCol = cursor.getColumnIndex(MediaStore.Images.Media.SIZE)
                    val relCol = cursor.getColumnIndex(MediaStore.Images.Media.RELATIVE_PATH)

                    while (cursor.moveToNext()) {
                        val id = cursor.getLong(idCol)
                        val name = cursor.getString(nameCol) ?: continue
                        val ext = name.substringAfterLast('.', "").lowercase(Locale.US)
                        if (ext !in IMAGE_EXTENSIONS) continue
                        val contentUri = ContentUris.withAppendedId(imgCollection, id).toString()
                        val dataPath = if (dataCol >= 0) cursor.getString(dataCol) else null
                        val size = if (sizeCol >= 0) cursor.getLong(sizeCol) else 0L
                        val rel = if (relCol >= 0) (cursor.getString(relCol) ?: "") else ""
                        val key = dataPath ?: contentUri
                        if (seenPaths.add(key)) {
                            results.put(JSONObject().apply {
                                put("name", name)
                                put("path", contentUri)
                                put("file_path", dataPath ?: "")
                                put("folder", rel.trimEnd('/'))
                                put("is_image", true)
                                put("size", size)
                                put("duration_ms", 0L)
                            })
                        }
                    }
                }
            } catch (e: Exception) {
                Log.w(TAG, "MediaStore image query failed: ${e.message}")
            }

            // 2. Fallback direct scan of common Quest folders.
            val extRoot = Environment.getExternalStorageDirectory()
            val folders = listOf("Movies", "Pictures", "Download", "Downloads", "DCIM", "Videos")
            for (folderName in folders) {
                val dir = File(extRoot, folderName)
                if (!dir.exists() || !dir.isDirectory) continue
                try {
                    dir.walkTopDown().maxDepth(3).forEach { file ->
                        if (file.isFile) {
                            val ext = file.extension.lowercase(Locale.US)
                            if ((ext in VIDEO_EXTENSIONS || ext in IMAGE_EXTENSIONS) && seenPaths.add(file.absolutePath)) {
                                results.put(JSONObject().apply {
                                    put("name", file.name)
                                    put("path", file.absolutePath)
                                    put("file_path", file.absolutePath)
                                    put("folder", folderName)
                                    put("is_image", ext in IMAGE_EXTENSIONS)
                                    put("size", file.length())
                                    put("duration_ms", 0L)
                                })
                            }
                        }
                    }
                } catch (e: Exception) {
                    Log.w(TAG, "Folder scan failed for $folderName: ${e.message}")
                }
            }

            emitSignal(SIGNAL_MEDIA_LIST_READY, results.toString())
        }.start()
    }

    private fun cleanupOldImageCache(cacheDir: File) {
        try {
            cacheDir.listFiles()?.forEach { f ->
                if (f.isFile && f.name.startsWith("pw_img_")) {
                    f.delete()
                }
            }
        } catch (_: Exception) {
        }
    }

    @UsedByGodot
    fun loadLocalImage(uriString: String, filePath: String) {
        val act = activity ?: return
        val seq = mediaPlaySeq.incrementAndGet()
        stopVideoSilently()
        Thread({
            try {
                cleanupOldImageCache(act.cacheDir)
                val ext = (if (filePath.isNotEmpty()) filePath else uriString)
                    .substringBefore('?').substringAfterLast('.', "jpg").lowercase(Locale.US)
                val outFile = File(act.cacheDir, "pw_img_${seq}.${ext}")
                val directFile = if (filePath.isNotEmpty() && !UsbOtgManager.isUsbUri(filePath)) File(filePath) else null
                if (UsbOtgManager.isUsbUri(uriString) || UsbOtgManager.isUsbUri(filePath)) {
                    val srcUsb = if (UsbOtgManager.isUsbUri(uriString)) uriString else filePath
                    usbOtgManager.copyFileTo(srcUsb, outFile)
                } else if (directFile != null && directFile.isFile && directFile.canRead()) {
                    directFile.inputStream().use { ins -> outFile.outputStream().use { ins.copyTo(it) } }
                } else {
                    val uri = Uri.parse(uriString)
                    act.contentResolver.openInputStream(uri)?.use { ins ->
                        outFile.outputStream().use { ins.copyTo(it) }
                    } ?: throw RuntimeException("Cannot open local image URI")
                }
                if (mediaPlaySeq.get() == seq) {
                    if (HeicSpatialDecoder.isHeicExt(ext)) {
                        val rawBytes = outFile.readBytes()
                        outFile.delete()
                        val dec = HeicSpatialDecoder.decodeToCacheFile(rawBytes, act.cacheDir, seq, 4096)
                        if (mediaPlaySeq.get() == seq) {
                            emitSignal(SIGNAL_IMAGE_READY, dec.outFile.absolutePath, if (dec.isSpatial) "heic_spatial" else "heic", "")
                        }
                    } else {
                        emitSignal(SIGNAL_IMAGE_READY, outFile.absolutePath, ext, "")
                    }
                }
            } catch (e: Exception) {
                Log.e(TAG, "loadLocalImage failed", e)
                if (mediaPlaySeq.get() == seq) {
                    emitSignal(SIGNAL_IMAGE_READY, "", "", "Image load failed: ${e.message ?: "Unknown error"}")
                }
            }
        }, "LocalImageWorker").start()
    }

    @UsedByGodot
    fun decodeHeicFile(filePath: String) {
        val act = activity ?: return
        val seq = mediaPlaySeq.incrementAndGet()
        stopVideoSilently()
        Thread({
            try {
                cleanupOldImageCache(act.cacheDir)
                val f = File(filePath)
                if (!f.isFile || !f.canRead()) {
                    throw RuntimeException("Cannot read HEIC file")
                }
                val rawBytes = f.readBytes()
                val dec = HeicSpatialDecoder.decodeToCacheFile(rawBytes, act.cacheDir, seq, 4096)
                if (mediaPlaySeq.get() == seq) {
                    emitSignal(SIGNAL_IMAGE_READY, dec.outFile.absolutePath, if (dec.isSpatial) "heic_spatial" else "heic", "")
                }
            } catch (e: Exception) {
                Log.e(TAG, "decodeHeicFile failed", e)
                if (mediaPlaySeq.get() == seq) {
                    emitSignal(SIGNAL_IMAGE_READY, "", "", "HEIC decode error: ${e.message ?: "Failed to decode HEIC"}")
                }
            }
        }, "HeicDecodeWorker").start()
    }

    @UsedByGodot
    fun smbLoadImage(serverInput: String, username: String, password: String, share: String, relPath: String) {
        val act = activity ?: return
        val seq = mediaPlaySeq.incrementAndGet()
        stopVideoSilently()
        Thread({
            try {
                cleanupOldImageCache(act.cacheDir)
                val ext = relPath.substringAfterLast('.', "jpg").lowercase(Locale.US)
                val outFile = File(act.cacheDir, "pw_img_${seq}.${ext}")
                smbManager.readBinaryFileTo(serverInput, username, password, share, relPath, outFile)
                if (mediaPlaySeq.get() == seq) {
                    if (HeicSpatialDecoder.isHeicExt(ext)) {
                        val rawBytes = outFile.readBytes()
                        outFile.delete()
                        val dec = HeicSpatialDecoder.decodeToCacheFile(rawBytes, act.cacheDir, seq, 4096)
                        if (mediaPlaySeq.get() == seq) {
                            emitSignal(SIGNAL_IMAGE_READY, dec.outFile.absolutePath, if (dec.isSpatial) "heic_spatial" else "heic", "")
                        }
                    } else {
                        emitSignal(SIGNAL_IMAGE_READY, outFile.absolutePath, ext, "")
                    }
                }
            } catch (e: Exception) {
                Log.e(TAG, "smbLoadImage failed", e)
                if (mediaPlaySeq.get() == seq) {
                    emitSignal(SIGNAL_IMAGE_READY, "", "", "SMB image error: ${e.message ?: "Failed to read image"}")
                }
            }
        }, "SmbImageWorker").start()
    }

    @UsedByGodot
    fun smbList(serverInput: String, username: String, password: String, share: String, relPath: String) {
        Thread({
            val json = smbManager.listDirectory(serverInput, username, password, share, relPath)
            emitSignal(SIGNAL_SMB_LIST_READY, json)
        }, "SmbListWorker").start()
    }

    @UsedByGodot
    fun smbSearch(
        serverInput: String,
        username: String,
        password: String,
        share: String,
        relPath: String,
        query: String,
        includeImages: Boolean
    ) {
        Thread({
            val json = smbManager.searchDirectory(serverInput, username, password, share, relPath, query, includeImages)
            emitSignal(SIGNAL_FILE_SEARCH_RESULTS_READY, json)
        }, "SmbSearchWorker").start()
    }

    @UsedByGodot
    fun smbFileOp(
        op: String,
        serverInput: String,
        username: String,
        password: String,
        itemsJson: String,
        destShare: String,
        destRelPath: String
    ) {
        Thread({
            val json = smbManager.runFileOp(op, serverInput, username, password, itemsJson, destShare, destRelPath)
            emitSignal(SIGNAL_FILE_OP_FINISHED, json)
        }, "SmbFileOpWorker").start()
    }

    @UsedByGodot
    fun searchLocalDirectory(dirPath: String, query: String, includeImages: Boolean) {
        val act = activity ?: return
        Thread({
            try {
                if (UsbOtgManager.isUsbUri(dirPath)) {
                    emitSignal(SIGNAL_FILE_SEARCH_RESULTS_READY, usbOtgManager.searchDirectoryJson(dirPath, query, includeImages))
                    return@Thread
                }
                val qLower = query.trim().lowercase(Locale.US)
                val extRoot = Environment.getExternalStorageDirectory()
                val internalCanon = extRoot.canonicalPath.trimEnd('/')
                var rootCanon = internalCanon
                var rootLabel = "/sdcard"
                var targetDir = if (dirPath.trim().isEmpty()) extRoot else File(dirPath.trim())
                val targetCanon = try { targetDir.canonicalPath.trimEnd('/') } catch (_: Exception) { internalCanon }
                var matched = (targetCanon == internalCanon || targetCanon.startsWith("$internalCanon/"))
                if (!matched) {
                    for (ov in usbOtgManager.getOsRemovableRoots()) {
                        val ovCanon = try { ov.rootDir.canonicalPath.trimEnd('/') } catch (_: Exception) { ov.rootDir.absolutePath.trimEnd('/') }
                        if (targetCanon == ovCanon || targetCanon.startsWith("$ovCanon/")) {
                            rootCanon = ovCanon
                            rootLabel = "USB (${ov.label})"
                            matched = true
                            break
                        }
                    }
                }
                if (!targetDir.exists() || !targetDir.isDirectory || !matched) {
                    targetDir = extRoot
                    rootCanon = internalCanon
                    rootLabel = "/sdcard"
                }
                val baseCanon = try { targetDir.canonicalPath.trimEnd('/') } catch (_: Exception) { rootCanon }
                val baseRelFromRoot = if (baseCanon == rootCanon) "" else baseCanon.substring(rootCanon.length).trimStart('/')

                if (qLower.isEmpty()) {
                    emitSignal(
                        SIGNAL_FILE_SEARCH_RESULTS_READY,
                        JSONObject().put("ok", true).put("source", "local").put("query", query)
                            .put("items", JSONArray()).put("truncated", false).toString()
                    )
                    return@Thread
                }

                val matchMap = LinkedHashMap<String, JSONObject>()
                val maxResults = 200
                val maxDepth = 8
                val truncated = booleanArrayOf(false)

                fun walkDir(dir: File, relFromBase: String, depth: Int) {
                    if (matchMap.size >= maxResults) {
                        truncated[0] = true
                        return
                    }
                    val children = try { dir.listFiles() } catch (_: Exception) { null } ?: return
                    val subDirs = mutableListOf<Pair<File, String>>()
                    for (child in children) {
                        val cname = child.name
                        if (cname.startsWith(".")) continue
                        if (child.isDirectory) {
                            if (depth < maxDepth) {
                                val nextRel = if (relFromBase.isEmpty()) cname else "$relFromBase/$cname"
                                subDirs.add(child to nextRel)
                            }
                        } else if (child.isFile) {
                            val ext = child.extension.lowercase(Locale.US)
                            val isImg = ext in IMAGE_EXTENSIONS
                            val isVid = ext in VIDEO_EXTENSIONS
                            if ((isVid || (includeImages && isImg)) && cname.lowercase(Locale.US).contains(qLower)) {
                                val parentCanon = try { child.parentFile?.canonicalPath?.trimEnd('/') ?: baseCanon } catch (_: Exception) { baseCanon }
                                val parentRelRoot = if (parentCanon == rootCanon) "" else parentCanon.substring(rootCanon.length).trimStart('/')
                                val dispDir = if (parentRelRoot.isEmpty()) rootLabel else "$rootLabel/$parentRelRoot"
                                val absPath = child.absolutePath
                                matchMap[absPath.lowercase(Locale.US)] = JSONObject().apply {
                                    put("name", cname)
                                    put("path", absPath)
                                    put("uri", absPath)
                                    put("file_path", absPath)
                                    put("dir", parentCanon)
                                    put("display_dir", dispDir)
                                    put("rel_folder", relFromBase)
                                    put("is_image", isImg)
                                    put("size", child.length())
                                }
                                if (matchMap.size >= maxResults) {
                                    truncated[0] = true
                                    return
                                }
                            }
                        }
                    }
                    for ((sd, sdRel) in subDirs) {
                        if (matchMap.size >= maxResults) {
                            truncated[0] = true
                            break
                        }
                        walkDir(sd, sdRel, depth + 1)
                    }
                }
                walkDir(targetDir, "", 0)

                // Also merge MediaStore matches under baseRelFromRoot for Android scoped storage
                fun mergeMsSearch(isImgs: Boolean) {
                    if (matchMap.size >= maxResults) return
                    try {
                        val collection = if (isImgs) {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                                MediaStore.Images.Media.getContentUri(MediaStore.VOLUME_EXTERNAL)
                            } else {
                                MediaStore.Images.Media.EXTERNAL_CONTENT_URI
                            }
                        } else {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                                MediaStore.Video.Media.getContentUri(MediaStore.VOLUME_EXTERNAL)
                            } else {
                                MediaStore.Video.Media.EXTERNAL_CONTENT_URI
                            }
                        }
                        val projection = arrayOf(
                            MediaStore.MediaColumns._ID,
                            MediaStore.MediaColumns.DISPLAY_NAME,
                            MediaStore.MediaColumns.SIZE,
                            MediaStore.MediaColumns.DATA,
                            MediaStore.MediaColumns.RELATIVE_PATH
                        )
                        act.contentResolver.query(collection, projection, null, null, null)?.use { cursor ->
                            val idCol = cursor.getColumnIndexOrThrow(MediaStore.MediaColumns._ID)
                            val nameCol = cursor.getColumnIndexOrThrow(MediaStore.MediaColumns.DISPLAY_NAME)
                            val sizeCol = cursor.getColumnIndexOrThrow(MediaStore.MediaColumns.SIZE)
                            val dataCol = cursor.getColumnIndex(MediaStore.MediaColumns.DATA)
                            val relCol = cursor.getColumnIndex(MediaStore.MediaColumns.RELATIVE_PATH)
                            while (cursor.moveToNext() && matchMap.size < maxResults) {
                                val cname = cursor.getString(nameCol) ?: continue
                                if (!cname.lowercase(Locale.US).contains(qLower)) continue
                                val ext = cname.substringAfterLast('.', "").lowercase(Locale.US)
                                if (isImgs && ext !in IMAGE_EXTENSIONS) continue
                                if (!isImgs && ext !in VIDEO_EXTENSIONS) continue
                                val rawData = if (dataCol >= 0) (cursor.getString(dataCol) ?: "") else ""
                                val rawRel = if (relCol >= 0) (cursor.getString(relCol) ?: "").trim('/') else ""
                                val itemDirRel = when {
                                    rawRel.isNotEmpty() -> rawRel
                                    rawData.startsWith("$rootCanon/") -> File(rawData).parentFile?.absolutePath?.removePrefix(rootCanon)?.trim('/') ?: ""
                                    else -> ""
                                }
                                if (baseRelFromRoot.isNotEmpty() &&
                                    !itemDirRel.equals(baseRelFromRoot, ignoreCase = true) &&
                                    !itemDirRel.lowercase(Locale.US).startsWith(baseRelFromRoot.lowercase(Locale.US) + "/")
                                ) {
                                    continue
                                }
                                val id = cursor.getLong(idCol)
                                val contentUri = android.content.ContentUris.withAppendedId(collection, id).toString()
                                val itemDirAbs = if (itemDirRel.isEmpty()) rootCanon else "$rootCanon/$itemDirRel"
                                val absPath = if (rawData.isNotEmpty()) rawData else "$itemDirAbs/$cname"
                                val relFromBase = when {
                                    baseRelFromRoot.isEmpty() -> itemDirRel
                                    itemDirRel.equals(baseRelFromRoot, true) -> ""
                                    else -> itemDirRel.substring(baseRelFromRoot.length).trimStart('/')
                                }
                                val key = absPath.lowercase(Locale.US)
                                if (!matchMap.containsKey(key)) {
                                    matchMap[key] = JSONObject().apply {
                                        put("name", cname)
                                        put("path", absPath)
                                        put("uri", contentUri)
                                        put("file_path", absPath)
                                        put("dir", itemDirAbs)
                                        put("display_dir", if (itemDirRel.isEmpty()) "/sdcard" else "/sdcard/$itemDirRel")
                                        put("rel_folder", relFromBase)
                                        put("is_image", isImgs)
                                        put("size", cursor.getLong(sizeCol))
                                    }
                                }
                            }
                        }
                    } catch (_: Exception) {}
                }
                mergeMsSearch(false)
                if (includeImages) mergeMsSearch(true)

                val sorted = matchMap.values.sortedBy { it.optString("name").lowercase(Locale.US) }
                val arr = JSONArray()
                sorted.forEach { arr.put(it) }
                emitSignal(
                    SIGNAL_FILE_SEARCH_RESULTS_READY,
                    JSONObject()
                        .put("ok", true)
                        .put("source", "local")
                        .put("query", query)
                        .put("base_dir", baseCanon)
                        .put("items", arr)
                        .put("truncated", truncated[0])
                        .toString()
                )
            } catch (e: Exception) {
                emitSignal(
                    SIGNAL_FILE_SEARCH_RESULTS_READY,
                    JSONObject()
                        .put("ok", false)
                        .put("source", "local")
                        .put("query", query)
                        .put("error", e.message ?: "Local search failed")
                        .put("items", JSONArray())
                        .toString()
                )
            }
        }, "LocalSearchWorker").start()
    }

    private fun uniqueLocalDestFile(destDir: File, baseName: String, isDir: Boolean): File {
        val direct = File(destDir, baseName)
        if (!direct.exists()) return direct
        val dot = if (isDir) -1 else baseName.lastIndexOf('.')
        val stem = if (dot > 0) baseName.substring(0, dot) else baseName
        val ext = if (dot > 0) baseName.substring(dot) else ""
        for (i in 1..999) {
            val cand = File(destDir, "$stem ($i)$ext")
            if (!cand.exists()) return cand
        }
        return direct
    }

    private fun copyLocalRecursive(src: File, dst: File): Boolean {
        val srcCanon = src.canonicalPath.trimEnd('/')
        val dstCanon = dst.canonicalPath.trimEnd('/')
        if (dstCanon == srcCanon || dstCanon.startsWith("$srcCanon/")) return false
        if (src.isDirectory) {
            if (!dst.exists() && !dst.mkdirs()) return false
            val kids = src.listFiles() ?: return true
            for (k in kids) {
                if (!copyLocalRecursive(k, File(dst, k.name))) return false
            }
            return true
        }
        src.inputStream().use { ins ->
            dst.outputStream().use { outs ->
                val buf = ByteArray(256 * 1024)
                while (true) {
                    val n = ins.read(buf)
                    if (n <= 0) break
                    outs.write(buf, 0, n)
                }
            }
        }
        return true
    }

    @UsedByGodot
    fun localFileOp(op: String, itemsJson: String, destDirPath: String) {
        val act = activity ?: return
        Thread({
            val action = op.trim().lowercase(Locale.US)
            try {
                val items = JSONArray(itemsJson)
                val destDir = if (destDirPath.trim().isNotEmpty()) File(destDirPath.trim()) else null
                var succeeded = 0
                val failed = mutableListOf<String>()
                val scanPaths = mutableListOf<String>()

                for (i in 0 until items.length()) {
                    val obj = items.optJSONObject(i) ?: continue
                    val rawPath = obj.optString("file_path", obj.optString("path", "")).trim()
                    val uriStr = obj.optString("uri", "").trim()
                    val nm = obj.optString("name", File(rawPath).name)
                    val isDir = obj.optBoolean("is_dir", false)
                    val srcFile = if (rawPath.isNotEmpty()) File(rawPath) else null
                    try {
                        when (action) {
                            "delete" -> {
                                var ok = false
                                if (srcFile != null && srcFile.exists()) {
                                    ok = if (srcFile.isDirectory) srcFile.deleteRecursively() else srcFile.delete()
                                    if (ok) scanPaths.add(srcFile.absolutePath)
                                }
                                if (!ok && uriStr.startsWith("content://")) {
                                    ok = act.contentResolver.delete(Uri.parse(uriStr), null, null) > 0
                                }
                                if (ok) succeeded++ else failed.add(nm)
                            }
                            "copy" -> {
                                if (srcFile == null || !srcFile.exists() || destDir == null || !destDir.isDirectory) {
                                    failed.add(nm)
                                } else {
                                    val dst = uniqueLocalDestFile(destDir, nm, isDir || srcFile.isDirectory)
                                    if (copyLocalRecursive(srcFile, dst)) {
                                        scanPaths.add(dst.absolutePath)
                                        succeeded++
                                    } else {
                                        failed.add(nm)
                                    }
                                }
                            }
                            "move" -> {
                                if (srcFile == null || !srcFile.exists() || destDir == null || !destDir.isDirectory) {
                                    failed.add(nm)
                                } else {
                                    val exactDst = File(destDir, nm)
                                    if (exactDst.canonicalPath == srcFile.canonicalPath) {
                                        succeeded++
                                    } else {
                                        val dst = uniqueLocalDestFile(destDir, nm, isDir || srcFile.isDirectory)
                                        val ok = if (srcFile.renameTo(dst)) {
                                            true
                                        } else if (copyLocalRecursive(srcFile, dst)) {
                                            if (srcFile.isDirectory) srcFile.deleteRecursively() else srcFile.delete()
                                        } else {
                                            false
                                        }
                                        if (ok) {
                                            scanPaths.add(srcFile.absolutePath)
                                            scanPaths.add(dst.absolutePath)
                                            succeeded++
                                        } else {
                                            failed.add(nm)
                                        }
                                    }
                                }
                            }
                        }
                    } catch (e: Exception) {
                        Log.e(TAG, "Local $action failed for $nm", e)
                        failed.add(nm)
                    }
                }

                if (scanPaths.isNotEmpty()) {
                    try {
                        android.media.MediaScannerConnection.scanFile(act, scanPaths.toTypedArray(), null, null)
                    } catch (_: Exception) {}
                }

                val needPerm = failed.isNotEmpty() && Build.VERSION.SDK_INT >= Build.VERSION_CODES.R && !Environment.isExternalStorageManager()
                val errMsg = when {
                    failed.isEmpty() -> ""
                    needPerm -> "Permission required: Grant 'All Files Access' in Android Settings to modify files."
                    else -> "Failed on ${failed.size} item(s): ${failed.take(3).joinToString(", ")}"
                }
                emitSignal(
                    SIGNAL_FILE_OP_FINISHED,
                    JSONObject()
                        .put("ok", failed.isEmpty())
                        .put("op", action)
                        .put("source", "local")
                        .put("count", succeeded)
                        .put("failed", failed.size)
                        .put("needs_all_files_permission", needPerm)
                        .put("error", errMsg)
                        .toString()
                )
            } catch (e: Exception) {
                emitSignal(
                    SIGNAL_FILE_OP_FINISHED,
                    JSONObject()
                        .put("ok", false)
                        .put("op", action)
                        .put("source", "local")
                        .put("count", 0)
                        .put("error", e.message ?: "Local file operation failed")
                        .toString()
                )
            }
        }, "LocalFileOpWorker").start()
    }

    @UsedByGodot
    fun loadLocalVideo(uriString: String, filePath: String, relFolder: String, displayName: String) {
        val seq = mediaPlaySeq.incrementAndGet()
        loadUriInternal(uriString, bumpSeq = false)
        Thread({
            val found = findAndReadMatchingLocalSubtitle(uriString, filePath, relFolder, displayName)
            if (found != null && mediaPlaySeq.get() == seq) {
                emitSignal(SIGNAL_LOCAL_SUB_LOADED, found.first, found.second, "")
            }
        }, "LocalAutoSubWorker").start()
    }

    @UsedByGodot
    fun hasAllFilesPermission(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            Environment.isExternalStorageManager()
        } else {
            hasStoragePermission()
        }
    }

    @UsedByGodot
    fun requestAllFilesPermission() {
        val act = activity ?: return
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            requestStoragePermission()
            return
        }
        runOnUiThread {
            try {
                val intent = Intent(
                    Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION,
                    Uri.parse("package:${act.packageName}")
                )
                act.startActivity(intent)
            } catch (e: Exception) {
                try {
                    act.startActivity(Intent(Settings.ACTION_MANAGE_ALL_FILES_ACCESS_PERMISSION))
                } catch (e2: Exception) {
                    Log.e(TAG, "Failed to open All Files Access settings", e2)
                }
            }
        }
    }

    private data class LocalVideoLocation(
        val dir: File?,
        val relFolder: String,
        val baseName: String
    )

    private fun resolveLocalVideoLocation(
        videoUri: String,
        filePath: String,
        relFolderHint: String,
        displayNameHint: String
    ): LocalVideoLocation {
        var resolvedFilePath = filePath.trim()
        var resolvedRel = relFolderHint.trim().trim('/')
        var resolvedName = displayNameHint.trim()

        if (resolvedFilePath.isEmpty()) {
            when {
                videoUri.startsWith("/") -> resolvedFilePath = videoUri
                videoUri.startsWith("file://", true) -> {
                    resolvedFilePath = Uri.parse(videoUri).path ?: ""
                }
                videoUri.startsWith("content://", true) -> {
                    val act = activity
                    if (act != null) {
                        try {
                            val cols = arrayOf(
                                MediaStore.MediaColumns.DATA,
                                MediaStore.MediaColumns.RELATIVE_PATH,
                                MediaStore.MediaColumns.DISPLAY_NAME
                            )
                            act.contentResolver.query(Uri.parse(videoUri), cols, null, null, null)?.use { c ->
                                if (c.moveToFirst()) {
                                    val dataIdx = c.getColumnIndex(MediaStore.MediaColumns.DATA)
                                    val relIdx = c.getColumnIndex(MediaStore.MediaColumns.RELATIVE_PATH)
                                    val nameIdx = c.getColumnIndex(MediaStore.MediaColumns.DISPLAY_NAME)
                                    if (dataIdx >= 0) {
                                        val d = c.getString(dataIdx)
                                        if (!d.isNullOrBlank()) resolvedFilePath = d
                                    }
                                    if (relIdx >= 0 && resolvedRel.isEmpty()) {
                                        val r = c.getString(relIdx)
                                        if (!r.isNullOrBlank()) resolvedRel = r.trim('/')
                                    }
                                    if (nameIdx >= 0 && resolvedName.isEmpty()) {
                                        val n = c.getString(nameIdx)
                                        if (!n.isNullOrBlank()) resolvedName = n
                                    }
                                }
                            }
                        } catch (e: Exception) {
                            Log.w(TAG, "Failed to query MediaStore for video location: ${e.message}")
                        }
                    }
                }
            }
        }

        val dir: File? = when {
            resolvedFilePath.isNotEmpty() -> File(resolvedFilePath).parentFile
            resolvedRel.isNotEmpty() -> File(Environment.getExternalStorageDirectory(), resolvedRel)
            else -> null
        }

        if (resolvedRel.isEmpty() && dir != null) {
            val extRootPath = Environment.getExternalStorageDirectory().absolutePath.trimEnd('/')
            val dirAbs = dir.absolutePath
            if (dirAbs.startsWith("$extRootPath/")) {
                resolvedRel = dirAbs.substring(extRootPath.length + 1).trim('/')
            }
        }

        val rawName = when {
            resolvedName.isNotEmpty() -> resolvedName
            resolvedFilePath.isNotEmpty() -> File(resolvedFilePath).name
            else -> videoUri.substringAfterLast('/')
        }
        val baseName = rawName.substringBeforeLast('.', rawName)
        return LocalVideoLocation(dir, resolvedRel, baseName)
    }

    private fun readLocalText(pathOrUri: String): String {
        if (UsbOtgManager.isUsbUri(pathOrUri)) {
            val bytes = usbOtgManager.readFileBytes(pathOrUri, MAX_SUB_BYTES)
            return String(bytes, Charsets.UTF_8)
        }
        val act = activity
        val stream = if (pathOrUri.startsWith("content://", true)) {
            act?.contentResolver?.openInputStream(Uri.parse(pathOrUri))
                ?: throw IllegalStateException("Unable to open subtitle URI")
        } else {
            File(pathOrUri).inputStream()
        }
        return stream.use { input ->
            val buf = ByteArray(16384)
            val out = java.io.ByteArrayOutputStream()
            var total = 0
            while (total < MAX_SUB_BYTES) {
                val want = minOf(buf.size, MAX_SUB_BYTES - total)
                val r = input.read(buf, 0, want)
                if (r <= 0) break
                out.write(buf, 0, r)
                total += r
            }
            out.toString(Charsets.UTF_8.name())
        }
    }

    private data class LocalSubEntry(val name: String, val pathOrUri: String, val size: Long)

    private fun collectLocalSubtitlesInFolder(loc: LocalVideoLocation): List<LocalSubEntry> {
        val entries = mutableListOf<LocalSubEntry>()
        val seenNames = HashSet<String>()

        // 1. Direct filesystem scan of the video's folder.
        val dir = loc.dir
        if (dir != null && dir.exists() && dir.isDirectory) {
            try {
                dir.listFiles()?.forEach { f ->
                    if (f.isFile) {
                        val ext = f.extension.lowercase(Locale.US)
                        if (ext in SUBTITLE_EXTENSIONS && seenNames.add(f.name.lowercase(Locale.US))) {
                            entries.add(LocalSubEntry(f.name, f.absolutePath, f.length()))
                        }
                    }
                }
            } catch (e: Exception) {
                Log.w(TAG, "Direct local subtitle scan failed: ${e.message}")
            }
        }

        // 2. MediaStore.Files query fallback (useful when scoped storage restricts listFiles).
        val act = activity
        if (act != null && (loc.relFolder.isNotEmpty() || dir != null)) {
            try {
                val filesUri = MediaStore.Files.getContentUri("external")
                val cols = arrayOf(
                    MediaStore.Files.FileColumns._ID,
                    MediaStore.Files.FileColumns.DISPLAY_NAME,
                    MediaStore.Files.FileColumns.DATA,
                    MediaStore.Files.FileColumns.SIZE,
                    MediaStore.Files.FileColumns.RELATIVE_PATH
                )
                val (selection, selArgs) = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q && loc.relFolder.isNotEmpty()) {
                    Pair(
                        "${MediaStore.Files.FileColumns.RELATIVE_PATH} = ? OR ${MediaStore.Files.FileColumns.RELATIVE_PATH} = ?",
                        arrayOf("${loc.relFolder}/", loc.relFolder)
                    )
                } else if (dir != null) {
                    val dirPrefix = dir.absolutePath.trimEnd('/') + "/"
                    Pair("${MediaStore.Files.FileColumns.DATA} LIKE ?", arrayOf("$dirPrefix%"))
                } else {
                    Pair(null, null)
                }
                if (selection != null) {
                    act.contentResolver.query(filesUri, cols, selection, selArgs, null)?.use { c ->
                        val idCol = c.getColumnIndexOrThrow(MediaStore.Files.FileColumns._ID)
                        val nameCol = c.getColumnIndex(MediaStore.Files.FileColumns.DISPLAY_NAME)
                        val dataCol = c.getColumnIndex(MediaStore.Files.FileColumns.DATA)
                        val sizeCol = c.getColumnIndex(MediaStore.Files.FileColumns.SIZE)
                        while (c.moveToNext()) {
                            val dataPath = if (dataCol >= 0) (c.getString(dataCol) ?: "") else ""
                            // Skip nested subdirectories when querying by DATA LIKE.
                            if (dir != null && dataPath.isNotEmpty()) {
                                val parent = File(dataPath).parentFile
                                if (parent != null && parent.absolutePath != dir.absolutePath) continue
                            }
                            val name = (if (nameCol >= 0) c.getString(nameCol) else null)
                                ?: File(dataPath).name
                            if (name.isBlank()) continue
                            val ext = name.substringAfterLast('.', "").lowercase(Locale.US)
                            if (ext !in SUBTITLE_EXTENSIONS) continue
                            if (!seenNames.add(name.lowercase(Locale.US))) continue
                            val id = c.getLong(idCol)
                            val contentUri = ContentUris.withAppendedId(filesUri, id).toString()
                            val size = if (sizeCol >= 0) c.getLong(sizeCol) else 0L
                            val openTarget = if (dataPath.isNotEmpty() && File(dataPath).canRead()) dataPath else contentUri
                            entries.add(LocalSubEntry(name, openTarget, size))
                        }
                    }
                }
            } catch (e: Exception) {
                Log.w(TAG, "MediaStore local subtitle scan failed: ${e.message}")
            }
        }

        entries.sortBy { it.name.lowercase(Locale.US) }
        return entries
    }

    private fun findAndReadMatchingLocalSubtitle(
        videoUri: String,
        filePath: String,
        relFolder: String,
        displayName: String
    ): Pair<String, String>? {
        return try {
            if (UsbOtgManager.isUsbUri(videoUri) || UsbOtgManager.isUsbUri(filePath)) {
                val srcUsb = if (UsbOtgManager.isUsbUri(videoUri)) videoUri else filePath
                return usbOtgManager.findAndReadAutoSubtitle(srcUsb)
            }
            val loc = resolveLocalVideoLocation(videoUri, filePath, relFolder, displayName)
            if (loc.baseName.isEmpty()) return null
            val allSubs = collectLocalSubtitlesInFolder(loc)
            var bestEntry: LocalSubEntry? = null
            var bestRank = Int.MAX_VALUE
            for (entry in allSubs) {
                val dotIdx = entry.name.lastIndexOf('.')
                if (dotIdx <= 0) continue
                val entryBase = entry.name.substring(0, dotIdx)
                if (!entryBase.equals(loc.baseName, ignoreCase = true)) continue
                val ext = entry.name.substring(dotIdx + 1).lowercase(Locale.US)
                val rank = AUTO_SUB_PRIORITY.indexOf(ext)
                if (rank in 0 until bestRank) {
                    bestRank = rank
                    bestEntry = entry
                }
            }
            val chosen = bestEntry ?: return null
            val content = readLocalText(chosen.pathOrUri)
            Pair(chosen.name, content)
        } catch (e: Exception) {
            Log.w(TAG, "Auto-load local subtitle failed: ${e.message}")
            null
        }
    }

    @UsedByGodot
    fun localListSubtitles(videoUri: String, filePath: String, relFolder: String) {
        Thread({
            try {
                if (UsbOtgManager.isUsbUri(videoUri) || UsbOtgManager.isUsbUri(filePath)) {
                    val srcUsb = if (UsbOtgManager.isUsbUri(videoUri)) videoUri else filePath
                    val subs = usbOtgManager.listSubtitlesForVideo(srcUsb)
                    val arr = JSONArray()
                    for ((name, uri, size) in subs) {
                        arr.put(JSONObject().apply {
                            put("source", "local")
                            put("name", name)
                            put("path", uri)
                            put("size", size)
                        })
                    }
                    val res = JSONObject().apply {
                        put("ok", true)
                        put("source", "local")
                        put("dir", relFolder)
                        put("needs_all_files_permission", false)
                        put("items", arr)
                    }
                    emitSignal(SIGNAL_LOCAL_SUB_LIST_READY, res.toString())
                    return@Thread
                }
                val loc = resolveLocalVideoLocation(videoUri, filePath, relFolder, "")
                val subs = collectLocalSubtitlesInFolder(loc)
                val arr = JSONArray()
                for (entry in subs) {
                    arr.put(JSONObject().apply {
                        put("source", "local")
                        put("name", entry.name)
                        put("path", entry.pathOrUri)
                        put("size", entry.size)
                    })
                }
                val needsPerm = Build.VERSION.SDK_INT >= Build.VERSION_CODES.R && !Environment.isExternalStorageManager()
                val dirLabel = loc.relFolder.ifEmpty { loc.dir?.absolutePath ?: "" }
                val res = JSONObject().apply {
                    put("ok", true)
                    put("source", "local")
                    put("dir", dirLabel)
                    put("needs_all_files_permission", needsPerm)
                    put("items", arr)
                }
                emitSignal(SIGNAL_LOCAL_SUB_LIST_READY, res.toString())
            } catch (e: Exception) {
                Log.e(TAG, "localListSubtitles failed", e)
                val res = JSONObject().apply {
                    put("ok", false)
                    put("source", "local")
                    put("error", e.message ?: "Failed to list local subtitles")
                }
                emitSignal(SIGNAL_LOCAL_SUB_LIST_READY, res.toString())
            }
        }, "LocalSubListWorker").start()
    }

    @UsedByGodot
    fun localLoadSubtitle(pathOrUri: String, displayName: String) {
        Thread({
            try {
                val content = readLocalText(pathOrUri)
                emitSignal(SIGNAL_LOCAL_SUB_LOADED, displayName, content, "")
            } catch (e: Exception) {
                Log.e(TAG, "localLoadSubtitle failed", e)
                emitSignal(SIGNAL_LOCAL_SUB_LOADED, displayName, "", e.message ?: "Failed to load local subtitle")
            }
        }, "LocalSubLoadWorker").start()
    }

    @UsedByGodot
    fun dlnaDiscover(timeoutMs: Int) {
        val durMs = timeoutMs.coerceIn(1000, 6000)
        Thread({
            val foundLocations = LinkedHashSet<String>()
            var multicastLock: WifiManager.MulticastLock? = null
            try {
                val appCtx = activity?.applicationContext
                if (appCtx != null) {
                    val wm = appCtx.getSystemService(Context.WIFI_SERVICE) as? WifiManager
                    if (wm != null) {
                        multicastLock = wm.createMulticastLock("PWPlayerDLNA").apply {
                            setReferenceCounted(false)
                            acquire()
                        }
                    }
                }
            } catch (e: Exception) {
                Log.w(TAG, "MulticastLock unavailable (continuing SSDP): ${e.message}")
            }

            val sockets = mutableListOf<java.net.DatagramSocket>()
            try {
                val ssdpGroup = java.net.InetAddress.getByName("239.255.255.250")
                val targets = listOf(
                    "urn:schemas-upnp-org:device:MediaServer:1",
                    "urn:schemas-upnp-org:service:ContentDirectory:1"
                )

                // Bind per non-loopback IPv4 interface so Wi-Fi always sends SSDP reliably on Quest 3.
                try {
                    val ifaces = java.net.NetworkInterface.getNetworkInterfaces()
                    while (ifaces != null && ifaces.hasMoreElements()) {
                        val ni = ifaces.nextElement()
                        if (!ni.isUp || ni.isLoopback || ni.isVirtual) continue
                        val addrs = ni.inetAddresses
                        while (addrs.hasMoreElements()) {
                            val addr = addrs.nextElement()
                            if (addr is java.net.Inet4Address && !addr.isLoopbackAddress && !addr.isLinkLocalAddress) {
                                try {
                                    val s = java.net.DatagramSocket(0, addr)
                                    s.reuseAddress = true
                                    s.soTimeout = 250
                                    sockets.add(s)
                                } catch (_: Exception) {
                                }
                            }
                        }
                    }
                } catch (_: Exception) {
                }

                if (sockets.isEmpty()) {
                    val fallback = java.net.DatagramSocket(0)
                    fallback.reuseAddress = true
                    fallback.soTimeout = 250
                    sockets.add(fallback)
                }

                fun sendProbes() {
                    for (st in targets) {
                        val payload = (
                            "M-SEARCH * HTTP/1.1\r\n" +
                            "HOST: 239.255.255.250:1900\r\n" +
                            "MAN: \"ssdp:discover\"\r\n" +
                            "MX: 2\r\n" +
                            "ST: $st\r\n" +
                            "USER-AGENT: PWVRPlayer/1.3 UPnP/1.0 DLNADOC/1.50\r\n\r\n"
                        ).toByteArray(Charsets.UTF_8)
                        for (sock in sockets) {
                            try {
                                sock.send(java.net.DatagramPacket(payload, payload.size, ssdpGroup, 1900))
                            } catch (_: Exception) {
                            }
                        }
                    }
                }

                sendProbes()
                val startTime = System.currentTimeMillis()
                var resent = false
                val buf = ByteArray(4096)

                while (System.currentTimeMillis() - startTime < durMs) {
                    if (!resent && System.currentTimeMillis() - startTime >= 650) {
                        resent = true
                        sendProbes()
                    }
                    for (sock in sockets) {
                        try {
                            val pkt = java.net.DatagramPacket(buf, buf.size)
                            sock.receive(pkt)
                            val resp = String(pkt.data, pkt.offset, pkt.length, Charsets.UTF_8)
                            for (line in resp.replace("\r\n", "\n").split("\n")) {
                                val colon = line.indexOf(':')
                                if (colon > 0 && line.substring(0, colon).trim().equals("location", ignoreCase = true)) {
                                    val loc = line.substring(colon + 1).trim()
                                    if (loc.startsWith("http://") || loc.startsWith("https://")) {
                                        foundLocations.add(loc)
                                    }
                                }
                            }
                        } catch (_: java.net.SocketTimeoutException) {
                        } catch (_: Exception) {
                        }
                    }
                }
            } catch (e: Exception) {
                Log.e(TAG, "dlnaDiscover error", e)
            } finally {
                for (sock in sockets) {
                    try { sock.close() } catch (_: Exception) {}
                }
                try {
                    if (multicastLock?.isHeld == true) {
                        multicastLock.release()
                    }
                } catch (_: Exception) {}
            }

            val arr = JSONArray()
            for (loc in foundLocations) {
                arr.put(loc)
            }
            emitSignal(SIGNAL_DLNA_LOCATIONS_READY, arr.toString())
        }, "DlnaDiscoverWorker").start()
    }

    @UsedByGodot
    fun smbPlay(serverInput: String, username: String, password: String, share: String, relPath: String) {
        val seq = mediaPlaySeq.incrementAndGet()
        Thread({
            try {
                val url = smbManager.prepareStreamUrl(serverInput, username, password, share, relPath)
                loadUriInternal(url, bumpSeq = false)
                // Auto-load a matching .srt or .ass subtitle file in the same SMB folder if present.
                Thread({
                    val found = smbManager.findAndReadMatchingSubtitle(serverInput, username, password, share, relPath)
                    if (found != null && mediaPlaySeq.get() == seq) {
                        emitSignal(SIGNAL_SMB_SUB_LOADED, found.first, found.second, "")
                    }
                }, "SmbAutoSubWorker").start()
            } catch (e: Exception) {
                Log.e(TAG, "smbPlay failed", e)
                emitSignal(SIGNAL_PLAYER_ERROR, "SMB error: ${e.message ?: "Failed to open file"}")
            }
        }, "SmbPlayWorker").start()
    }

    @UsedByGodot
    fun smbListSubtitles(serverInput: String, username: String, password: String, share: String, dirPath: String) {
        Thread({
            val json = smbManager.listSubtitles(serverInput, username, password, share, dirPath)
            emitSignal(SIGNAL_SMB_SUB_LIST_READY, json)
        }, "SmbSubListWorker").start()
    }

    @UsedByGodot
    fun smbLoadSubtitle(serverInput: String, username: String, password: String, share: String, relPath: String, displayName: String) {
        Thread({
            try {
                val content = smbManager.readTextFile(serverInput, username, password, share, relPath)
                emitSignal(SIGNAL_SMB_SUB_LOADED, displayName, content, "")
            } catch (e: Exception) {
                Log.e(TAG, "smbLoadSubtitle failed", e)
                emitSignal(SIGNAL_SMB_SUB_LOADED, displayName, "", e.message ?: "Failed to load subtitle")
            }
        }, "SmbSubLoadWorker").start()
    }

    @UsedByGodot
    fun releasePlayer() {
        runOnUiThread {
            stopPositionPoller()
            player?.setVideoSurface(null)
            player?.release()
            player = null
            exoVideoSurface = null
            stereoRenderer.release()
            cachedIsPlaying = false
            cachedPositionMs = 0L
            cachedDurationMs = 0L
        }
    }

    override fun onMainResume() {
        super.onMainResume()
        usbOtgManager.start()
    }

    override fun onMainPause() {
        super.onMainPause()
        player?.pause()
    }

    override fun onMainDestroy() {
        stopPositionPoller()
        player?.setVideoSurface(null)
        player?.release()
        player = null
        exoVideoSurface = null
        stereoRenderer.release()
        usbOtgManager.shutdown()
        smbManager.shutdown()
        webViewManager.release()
        if (instance === this) {
            instance = null
        }
        super.onMainDestroy()
    }
}

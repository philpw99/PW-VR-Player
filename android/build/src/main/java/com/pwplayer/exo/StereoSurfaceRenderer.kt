package com.pwplayer.exo

import android.graphics.SurfaceTexture
import android.opengl.EGL14
import android.opengl.EGLConfig
import android.opengl.EGLContext
import android.opengl.EGLDisplay
import android.opengl.EGLSurface
import android.opengl.GLES11Ext
import android.opengl.GLES20
import android.opengl.Matrix
import android.os.Handler
import android.os.HandlerThread
import android.util.Log
import android.view.Surface
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.FloatBuffer
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

/**
 * Dedicated GL thread that splits ExoPlayer's SurfaceTexture output into separate
 * Left/Right OpenXR composition layer Surfaces for stereoscopic SBS and TB playback.
 * For Mono playback, ExoPlayer binds directly to the OpenXR Surface (zero extra pass).
 */
class StereoSurfaceRenderer {

    companion object {
        private const val TAG = "StereoSurfaceRenderer"
        const val MODE_MONO = 0
        const val MODE_SBS = 1
        const val MODE_TB = 2
        const val MODE_FS = 3

        private const val VERTEX_SHADER = """
            precision highp float;
            attribute vec4 aPosition;
            attribute vec2 aTexCoord;
            varying vec2 vLocalUv;
            void main() {
                gl_Position = aPosition;
                vLocalUv = aTexCoord;
            }
        """

        private const val FRAGMENT_SHADER = """
            #extension GL_OES_EGL_image_external : require
            precision highp float;
            varying vec2 vLocalUv;
            uniform samplerExternalOES sTexture;
            uniform mat4 uStMatrix;
            uniform vec2 uUvOffset;
            uniform vec2 uUvScale;
            uniform vec2 uTexelSize;
            uniform int uFisheye;
            uniform int uAlphaPack;
            uniform int uColorAdjust;
            uniform int uColorProfile;
            uniform int uColorSpace;
            uniform float uBrightness;
            uniform float uContrast;
            uniform float uGamma;
            uniform vec2 uHueCosSin;
            uniform float uSaturation;
            uniform float uEyeOffsetX;
            uniform float uZoom;

            const float PI = 3.14159265359;
            const float HALF_PI = 1.57079632679;

            float sampleAlphaClamped(vec2 pos, vec2 lo, vec2 hi) {
                vec2 p = clamp(pos, lo, hi);
                vec2 uv = (uStMatrix * vec4(p.x, 1.0 - p.y, 0.0, 1.0)).xy;
                return texture2D(sTexture, uv).r;
            }

            vec3 applyColorSpace(vec3 srgb, int cs) {
                if (cs == 0) {
                    return srgb;
                }
                vec3 lin = pow(max(srgb, vec3(0.0)), vec3(2.2));
                if (cs == 1) {
                    lin = pow(lin, vec3(2.4 / 2.2));
                } else if (cs == 2) {
                    vec3 m = vec3(
                        1.22494 * lin.r - 0.22470 * lin.g,
                        -0.04206 * lin.r + 1.04190 * lin.g,
                        -0.01964 * lin.r - 0.07864 * lin.g + 1.09790 * lin.b
                    );
                    lin = clamp(m, vec3(0.0), vec3(1.0));
                } else if (cs == 3) {
                    vec3 m = vec3(
                        0.82246 * lin.r + 0.17754 * lin.g,
                        0.03319 * lin.r + 0.96681 * lin.g,
                        0.01708 * lin.r + 0.07240 * lin.g + 0.91052 * lin.b
                    );
                    lin = clamp(m, vec3(0.0), vec3(1.0));
                } else if (cs == 4) {
                    vec3 r2020 = vec3(
                        1.66050 * lin.r - 0.58765 * lin.g - 0.07285 * lin.b,
                        -0.12455 * lin.r + 1.13290 * lin.g - 0.00835 * lin.b,
                        -0.01815 * lin.r - 0.10058 * lin.g + 1.11873 * lin.b
                    );
                    vec3 mapped = clamp(mix(lin, max(r2020, vec3(0.0)), 0.75), vec3(0.0), vec3(1.0));
                    mapped = pow(mapped, vec3(1.22));
                    lin = clamp((mapped * 1.25) / (vec3(1.0) + mapped * 0.25), vec3(0.0), vec3(1.0));
                }
                return pow(max(lin, vec3(0.0)), vec3(1.0 / 2.2));
            }

            vec3 applyColorProfile(vec3 c, int prof) {
                c = clamp(c, vec3(0.0), vec3(1.0));
                if (prof == 1) {
                    c = max(c - vec3(0.015), vec3(0.0)) / 0.985;
                    vec3 sc = c * c * (vec3(3.0) - 2.0 * c);
                    c = mix(c, sc, 0.30);
                    c *= vec3(1.03, 1.00, 0.95);
                    float luma = dot(c, vec3(0.2126, 0.7152, 0.0722));
                    c = mix(vec3(luma), c, 1.06);
                } else if (prof == 2) {
                    c = (c - vec3(0.5)) * 1.12 + vec3(0.5);
                    c = clamp(c, vec3(0.0), vec3(1.0));
                    float maxc = max(c.r, max(c.g, c.b));
                    float luma = dot(c, vec3(0.2126, 0.7152, 0.0722));
                    float vib = 1.24 - 0.12 * maxc;
                    c = mix(vec3(luma), c, vib);
                } else if (prof == 3) {
                    c = (c - vec3(0.5)) * 0.96 + vec3(0.5);
                    c *= vec3(1.06, 0.99, 0.83);
                } else if (prof == 4) {
                    c = (c - vec3(0.5)) * 1.05 + vec3(0.5);
                    c *= vec3(0.94, 1.00, 1.07);
                } else if (prof == 5) {
                    float luma = dot(c, vec3(0.2126, 0.7152, 0.0722));
                    float shW = pow(clamp(1.0 - luma, 0.0, 1.0), 1.4);
                    vec3 lifted = pow(max(c, vec3(0.0001)), vec3(0.78));
                    c = mix(c, lifted, shW * 0.85);
                } else if (prof == 6) {
                    float luma = dot(c, vec3(0.2126, 0.7152, 0.0722));
                    float sc = luma * luma * (3.0 - 2.0 * luma);
                    c = vec3(mix(luma, sc, 0.25));
                }
                return clamp(c, vec3(0.0), vec3(1.0));
            }

            vec3 applyColorAdjust(vec3 col) {
                if (uColorAdjust == 0) {
                    return col;
                }
                if (uColorSpace != 0) {
                    col = applyColorSpace(col, uColorSpace);
                }
                if (uColorProfile != 0) {
                    col = applyColorProfile(col, uColorProfile);
                }
                if (abs(uContrast - 1.0) > 0.001) {
                    col = clamp((col - vec3(0.5)) * uContrast + vec3(0.5), 0.0, 1.0);
                }
                if (abs(uGamma - 1.0) > 0.001) {
                    col = pow(max(col, vec3(0.0)), vec3(1.0 / max(uGamma, 0.1)));
                }
                col = clamp(col + vec3(uBrightness * 0.65), 0.0, 1.0);
                // Fast branchless Rodrigues hue rotation around (1,1,1)/sqrt(3).
                vec3 k = vec3(0.57735027);
                col = col * uHueCosSin.x + cross(k, col) * uHueCosSin.y + k * dot(k, col) * (1.0 - uHueCosSin.x);
                float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
                col = mix(vec3(luma), col, uSaturation);
                return clamp(col, 0.0, 1.0);
            }

            void main() {
                vec2 adjUv = (vLocalUv - vec2(0.5)) / max(uZoom, 0.1) + vec2(0.5) + vec2(uEyeOffsetX, 0.0);
                if (adjUv.x < 0.0 || adjUv.x > 1.0 || adjUv.y < 0.0 || adjUv.y > 1.0) {
                    gl_FragColor = (uAlphaPack == 1)
                        ? vec4(0.0, 0.0, 0.0, 0.0)
                        : vec4(0.0, 0.0, 0.0, 1.0);
                    return;
                }
                vec2 srcUv = adjUv;
                float fishEdge = 1.0;
                if (uFisheye == 1) {
                    // Convert VR180 Equirectangular output coordinates to 180-deg equidistant Fisheye UV.
                    float lon = (adjUv.x - 0.5) * PI;
                    float lat = (adjUv.y - 0.5) * PI;
                    float cosLat = cos(lat);
                    float x = cosLat * sin(lon);
                    float y = sin(lat);
                    float z = clamp(cosLat * cos(lon), -1.0, 1.0);
                    float theta = acos(z);
                    float r = theta / HALF_PI;
                    if (r > 1.0) {
                        gl_FragColor = (uAlphaPack == 1)
                            ? vec4(0.0, 0.0, 0.0, 0.0)
                            : vec4(0.0, 0.0, 0.0, 1.0);
                        return;
                    }
                    fishEdge = smoothstep(1.0, 0.992, r);
                    float lenXY = length(vec2(x, y));
                    vec2 dirXY = (lenXY > 0.00001) ? (vec2(x, y) / lenXY) : vec2(0.0, 0.0);
                    srcUv = vec2(0.5) + dirXY * (r * 0.5);
                }
                vec2 subUv = clamp(srcUv, 0.0, 1.0) * uUvScale + uUvOffset;

                if (uAlphaPack == 1) {
                    // DeoVR Alpha-Pack spec: 40%-scaled red-channel alpha matte split into 6 segments
                    // in the dead corners around the SBS fisheye circles (top-down image coords: my = 1 - subUv.y).
                    float mx = clamp(subUv.x, 0.0, 1.0);
                    float my = clamp(1.0 - subUv.y, 0.0, 1.0);
                    vec2 halfTex = uTexelSize * 0.5;
                    float ax;
                    float axLo;
                    float axHi;
                    if (mx < 0.5) {
                        ax = 0.4 + mx * 0.4;
                        axLo = 0.4 + halfTex.x;
                        axHi = 0.6 - halfTex.x;
                    } else if (mx < 0.75) {
                        ax = 0.9 + (mx - 0.5) * 0.4;
                        axLo = 0.9 + halfTex.x;
                        axHi = 1.0 - halfTex.x;
                    } else {
                        ax = (mx - 0.75) * 0.4;
                        axLo = 0.0 + halfTex.x;
                        axHi = 0.1 - halfTex.x;
                    }
                    float ay;
                    float ayLo;
                    float ayHi;
                    if (my < 0.5) {
                        ay = 0.8 + my * 0.4;
                        ayLo = 0.8 + halfTex.y;
                        ayHi = 1.0 - halfTex.y;
                    } else {
                        ay = (my - 0.5) * 0.4;
                        ayLo = 0.0 + halfTex.y;
                        ayHi = 0.2 - halfTex.y;
                    }

                    // Sample alpha FIRST: transparent background (~65%) exits in 1 OES fetch without
                    // fetching RGB, and solid interior (~32%) skips edge filtering (2 fetches total).
                    vec2 center = vec2(ax, ay);
                    vec2 lo = vec2(axLo, ayLo);
                    vec2 hi = vec2(axHi, ayHi);
                    float rawAlpha = sampleAlphaClamped(center, lo, hi);
                    if (rawAlpha <= 0.06) {
                        gl_FragColor = vec4(0.0, 0.0, 0.0, 0.0);
                        return;
                    }

                    vec2 texUv = (uStMatrix * vec4(subUv, 0.0, 1.0)).xy;
                    vec3 adjCol = applyColorAdjust(texture2D(sTexture, texUv).rgb);

                    if (rawAlpha >= 0.94) {
                        gl_FragColor = vec4(adjCol * fishEdge, fishEdge);
                        return;
                    }

                    // Edge-only (~3% of pixels): 4 diagonal bilinear taps smooth 40% matte & 4:2:0 chroma steps.
                    vec2 stepUv = uTexelSize * 1.25;
                    float diagAvg = (
                        sampleAlphaClamped(center + vec2( stepUv.x,  stepUv.y), lo, hi) +
                        sampleAlphaClamped(center + vec2(-stepUv.x,  stepUv.y), lo, hi) +
                        sampleAlphaClamped(center + vec2( stepUv.x, -stepUv.y), lo, hi) +
                        sampleAlphaClamped(center + vec2(-stepUv.x, -stepUv.y), lo, hi)
                    ) * 0.25;
                    float edgeMask = smoothstep(0.06, 0.16, rawAlpha) * smoothstep(0.94, 0.84, rawAlpha);
                    float filtered = mix(rawAlpha, rawAlpha * 0.4 + diagAvg * 0.6, edgeMask);
                    float alpha = smoothstep(0.14, 0.86, filtered) * fishEdge;
                    gl_FragColor = vec4(adjCol * alpha, alpha);
                    return;
                }

                vec2 texUv = (uStMatrix * vec4(subUv, 0.0, 1.0)).xy;
                vec3 adjCol = applyColorAdjust(texture2D(sTexture, texUv).rgb);
                gl_FragColor = vec4(adjCol, 1.0);
            }
        """

        private val QUAD_COORDS = floatArrayOf(
            -1f, -1f,
             1f, -1f,
            -1f,  1f,
             1f,  1f,
        )

        private val QUAD_UVS = floatArrayOf(
            0f, 0f,
            1f, 0f,
            0f, 1f,
            1f, 1f,
        )
    }

    private var thread: HandlerThread? = null
    private var handler: Handler? = null

    private var eglDisplay: EGLDisplay = EGL14.EGL_NO_DISPLAY
    private var eglContext: EGLContext = EGL14.EGL_NO_CONTEXT
    private var eglConfig: EGLConfig? = null
    private var pbufferSurface: EGLSurface = EGL14.EGL_NO_SURFACE

    private var leftEglSurface: EGLSurface = EGL14.EGL_NO_SURFACE
    private var rightEglSurface: EGLSurface = EGL14.EGL_NO_SURFACE
    private var leftOutputSurface: Surface? = null
    private var rightOutputSurface: Surface? = null

    private var oesTextureId: Int = 0
    private var inputTexture: SurfaceTexture? = null
    @Volatile var inputSurface: Surface? = null
        private set

    private var program: Int = 0
    private var aPositionLoc: Int = -1
    private var aTexCoordLoc: Int = -1
    private var uStMatrixLoc: Int = -1
    private var uUvOffsetLoc: Int = -1
    private var uUvScaleLoc: Int = -1
    private var uTexelSizeLoc: Int = -1
    private var uFisheyeLoc: Int = -1
    private var uAlphaPackLoc: Int = -1
    private var uColorAdjustLoc: Int = -1
    private var uColorProfileLoc: Int = -1
    private var uColorSpaceLoc: Int = -1
    private var uBrightnessLoc: Int = -1
    private var uContrastLoc: Int = -1
    private var uGammaLoc: Int = -1
    private var uHueCosSinLoc: Int = -1
    private var uSaturationLoc: Int = -1
    private var uEyeOffsetXLoc: Int = -1
    private var uZoomLoc: Int = -1

    private val stMatrix = FloatArray(16)
    private val vertexBuffer: FloatBuffer
    private val uvBuffer: FloatBuffer

    @Volatile var stereoMode: Int = MODE_MONO
    @Volatile var swapEyes: Boolean = false
    @Volatile var fisheyeMode: Boolean = false
    @Volatile var alphaPackMode: Boolean = false
    @Volatile var colorProfile: Int = 0
    @Volatile var colorSpace: Int = 0
    @Volatile var brightness: Float = 0.0f
    @Volatile var contrast: Float = 1.0f
    @Volatile var gammaVal: Float = 1.0f
    @Volatile var hueDeg: Float = 0.0f
    @Volatile var saturation: Float = 1.0f
    @Volatile var horizOffset: Float = 0.0f
    @Volatile var zoom: Float = 1.0f
    @Volatile private var videoFrameRate: Float = 0.0f
    @Volatile private var frameAvailable = false
    @Volatile private var hasFrame = false
    private var fsFrameCounter: Long = 0L
    private var fsLastTsNs: Long = Long.MIN_VALUE
    private var fsBothEyesPrimed: Boolean = false

    @Volatile private var videoWidth = 1920
    @Volatile private var videoHeight = 1080
    private var released = false

    init {
        vertexBuffer = ByteBuffer.allocateDirect(QUAD_COORDS.size * 4)
            .order(ByteOrder.nativeOrder()).asFloatBuffer().apply {
                put(QUAD_COORDS)
                position(0)
            }
        uvBuffer = ByteBuffer.allocateDirect(QUAD_UVS.size * 4)
            .order(ByteOrder.nativeOrder()).asFloatBuffer().apply {
                put(QUAD_UVS)
                position(0)
            }
        Matrix.setIdentityM(stMatrix, 0)
    }

    fun start(): Surface? {
        if (inputSurface != null && !released) return inputSurface
        released = false

        val t = HandlerThread("PWStereoGL").apply { start() }
        thread = t
        val h = Handler(t.looper)
        handler = h

        val latch = CountDownLatch(1)
        h.post {
            try {
                initEgl()
                initGlResources()
            } catch (e: Exception) {
                Log.e(TAG, "Failed to initialize EGL/GL", e)
            } finally {
                latch.countDown()
            }
        }
        latch.await(3, TimeUnit.SECONDS)
        return inputSurface
    }

    fun setOutputSurfaces(left: Surface?, right: Surface?) {
        val h = handler ?: return
        val latch = CountDownLatch(1)
        h.post {
            try {
                val needLeft = leftOutputSurface !== left || (left != null && leftEglSurface == EGL14.EGL_NO_SURFACE)
                if (needLeft) {
                    destroyEglWindowSurface(leftEglSurface)
                    leftEglSurface = EGL14.EGL_NO_SURFACE
                    leftOutputSurface = left
                    if (left != null && left.isValid && eglDisplay != EGL14.EGL_NO_DISPLAY && eglConfig != null) {
                        leftEglSurface = createWindowSurface(left)
                    }
                }
                val needRight = rightOutputSurface !== right || (right != null && rightEglSurface == EGL14.EGL_NO_SURFACE)
                if (needRight) {
                    destroyEglWindowSurface(rightEglSurface)
                    rightEglSurface = EGL14.EGL_NO_SURFACE
                    rightOutputSurface = right
                    if (right != null && right.isValid && eglDisplay != EGL14.EGL_NO_DISPLAY && eglConfig != null) {
                        rightEglSurface = createWindowSurface(right)
                    }
                }
                // Re-render last frame immediately so mode switches (Mono/SBS/TB/Swap/Fisheye) show right away.
                if (inputTexture != null && program != 0) {
                    drawCurrentFrame()
                }
            } catch (e: Exception) {
                Log.e(TAG, "Error updating output surfaces", e)
            } finally {
                latch.countDown()
            }
        }
        latch.await(2, TimeUnit.SECONDS)
    }

    fun setVideoSize(width: Int, height: Int) {
        if (width > 0 && height > 0) {
            videoWidth = width
            videoHeight = height
            handler?.post {
                inputTexture?.setDefaultBufferSize(width, height)
            }
        }
    }

    fun setVideoFrameRate(fps: Float) {
        videoFrameRate = if (fps > 1.0f && fps <= 240.0f) fps else 0.0f
    }

    fun resetFrameSequential() {
        handler?.post {
            fsFrameCounter = 0L
            fsLastTsNs = Long.MIN_VALUE
            fsBothEyesPrimed = false
        }
    }

    fun requestRedraw() {
        handler?.post {
            if (inputTexture != null && program != 0 && hasFrame) {
                drawCurrentFrame()
            }
        }
    }

    fun clearSurfaces() {
        hasFrame = false
        frameAvailable = false
        val h = handler ?: return
        val latch = CountDownLatch(1)
        h.post {
            fsFrameCounter = 0L
            fsLastTsNs = Long.MIN_VALUE
            fsBothEyesPrimed = false
            try {
                if (leftEglSurface != EGL14.EGL_NO_SURFACE && leftOutputSurface?.isValid == true) {
                    if (EGL14.eglMakeCurrent(eglDisplay, leftEglSurface, leftEglSurface, eglContext)) {
                        GLES20.glClearColor(0f, 0f, 0f, 0f)
                        GLES20.glClear(GLES20.GL_COLOR_BUFFER_BIT)
                        EGL14.eglSwapBuffers(eglDisplay, leftEglSurface)
                    }
                }
                if (rightEglSurface != EGL14.EGL_NO_SURFACE && rightOutputSurface?.isValid == true) {
                    if (EGL14.eglMakeCurrent(eglDisplay, rightEglSurface, rightEglSurface, eglContext)) {
                        GLES20.glClearColor(0f, 0f, 0f, 0f)
                        GLES20.glClear(GLES20.GL_COLOR_BUFFER_BIT)
                        EGL14.eglSwapBuffers(eglDisplay, rightEglSurface)
                    }
                }
            } catch (e: Exception) {
                Log.w(TAG, "clearSurfaces failed: ${e.message}")
            } finally {
                latch.countDown()
            }
        }
        latch.await(1, TimeUnit.SECONDS)
    }

    fun release() {
        if (released) return
        released = true
        val h = handler
        val t = thread
        handler = null
        thread = null
        if (h != null && t != null) {
            val latch = CountDownLatch(1)
            h.post {
                try {
                    destroyGlAndEgl()
                } catch (e: Exception) {
                    Log.e(TAG, "Error releasing EGL/GL", e)
                } finally {
                    latch.countDown()
                }
            }
            latch.await(2, TimeUnit.SECONDS)
            t.quitSafely()
        }
    }

    private fun initEgl() {
        eglDisplay = EGL14.eglGetDisplay(EGL14.EGL_DEFAULT_DISPLAY)
        if (eglDisplay == EGL14.EGL_NO_DISPLAY) {
            throw RuntimeException("eglGetDisplay failed")
        }
        val version = IntArray(2)
        if (!EGL14.eglInitialize(eglDisplay, version, 0, version, 1)) {
            throw RuntimeException("eglInitialize failed")
        }
        val attribList = intArrayOf(
            EGL14.EGL_RED_SIZE, 8,
            EGL14.EGL_GREEN_SIZE, 8,
            EGL14.EGL_BLUE_SIZE, 8,
            EGL14.EGL_ALPHA_SIZE, 8,
            EGL14.EGL_RENDERABLE_TYPE, EGL14.EGL_OPENGL_ES2_BIT,
            EGL14.EGL_SURFACE_TYPE, EGL14.EGL_WINDOW_BIT or EGL14.EGL_PBUFFER_BIT,
            EGL14.EGL_NONE
        )
        val configs = arrayOfNulls<EGLConfig>(1)
        val numConfigs = IntArray(1)
        if (!EGL14.eglChooseConfig(eglDisplay, attribList, 0, configs, 0, 1, numConfigs, 0) || numConfigs[0] == 0) {
            throw RuntimeException("eglChooseConfig failed")
        }
        eglConfig = configs[0]

        val contextAttribs = intArrayOf(
            EGL14.EGL_CONTEXT_CLIENT_VERSION, 2,
            EGL14.EGL_NONE
        )
        eglContext = EGL14.eglCreateContext(eglDisplay, eglConfig, EGL14.EGL_NO_CONTEXT, contextAttribs, 0)
        if (eglContext == EGL14.EGL_NO_CONTEXT) {
            throw RuntimeException("eglCreateContext failed")
        }

        val pbufferAttribs = intArrayOf(
            EGL14.EGL_WIDTH, 1,
            EGL14.EGL_HEIGHT, 1,
            EGL14.EGL_NONE
        )
        pbufferSurface = EGL14.eglCreatePbufferSurface(eglDisplay, eglConfig, pbufferAttribs, 0)
        EGL14.eglMakeCurrent(eglDisplay, pbufferSurface, pbufferSurface, eglContext)
    }

    private fun initGlResources() {
        val textures = IntArray(1)
        GLES20.glGenTextures(1, textures, 0)
        oesTextureId = textures[0]
        GLES20.glBindTexture(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, oesTextureId)
        GLES20.glTexParameteri(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, GLES20.GL_TEXTURE_MIN_FILTER, GLES20.GL_LINEAR)
        GLES20.glTexParameteri(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, GLES20.GL_TEXTURE_MAG_FILTER, GLES20.GL_LINEAR)
        GLES20.glTexParameteri(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, GLES20.GL_TEXTURE_WRAP_S, GLES20.GL_CLAMP_TO_EDGE)
        GLES20.glTexParameteri(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, GLES20.GL_TEXTURE_WRAP_T, GLES20.GL_CLAMP_TO_EDGE)

        program = createProgram(VERTEX_SHADER, FRAGMENT_SHADER)
        aPositionLoc = GLES20.glGetAttribLocation(program, "aPosition")
        aTexCoordLoc = GLES20.glGetAttribLocation(program, "aTexCoord")
        uStMatrixLoc = GLES20.glGetUniformLocation(program, "uStMatrix")
        uUvOffsetLoc = GLES20.glGetUniformLocation(program, "uUvOffset")
        uUvScaleLoc = GLES20.glGetUniformLocation(program, "uUvScale")
        uTexelSizeLoc = GLES20.glGetUniformLocation(program, "uTexelSize")
        uFisheyeLoc = GLES20.glGetUniformLocation(program, "uFisheye")
        uAlphaPackLoc = GLES20.glGetUniformLocation(program, "uAlphaPack")
        uColorAdjustLoc = GLES20.glGetUniformLocation(program, "uColorAdjust")
        uColorProfileLoc = GLES20.glGetUniformLocation(program, "uColorProfile")
        uColorSpaceLoc = GLES20.glGetUniformLocation(program, "uColorSpace")
        uBrightnessLoc = GLES20.glGetUniformLocation(program, "uBrightness")
        uContrastLoc = GLES20.glGetUniformLocation(program, "uContrast")
        uGammaLoc = GLES20.glGetUniformLocation(program, "uGamma")
        uHueCosSinLoc = GLES20.glGetUniformLocation(program, "uHueCosSin")
        uSaturationLoc = GLES20.glGetUniformLocation(program, "uSaturation")
        uEyeOffsetXLoc = GLES20.glGetUniformLocation(program, "uEyeOffsetX")
        uZoomLoc = GLES20.glGetUniformLocation(program, "uZoom")

        val st = SurfaceTexture(oesTextureId)
        st.setDefaultBufferSize(videoWidth, videoHeight)
        st.setOnFrameAvailableListener({
            frameAvailable = true
            drawCurrentFrame()
        }, handler)
        inputTexture = st
        inputSurface = Surface(st)
    }

    private fun drawCurrentFrame() {
        val st = inputTexture ?: return
        if (released || eglDisplay == EGL14.EGL_NO_DISPLAY) return

        EGL14.eglMakeCurrent(eglDisplay, pbufferSurface, pbufferSurface, eglContext)
        val isNewFrame = frameAvailable
        if (frameAvailable) {
            frameAvailable = false
            try {
                st.updateTexImage()
                st.getTransformMatrix(stMatrix)
                hasFrame = true
            } catch (e: Exception) {
                Log.w(TAG, "updateTexImage failed: ${e.message}")
                return
            }
        }
        if (!hasFrame) return

        val hOff = horizOffset
        if (stereoMode == MODE_FS) {
            if (isNewFrame) {
                val tsNs = st.timestamp
                if (fsLastTsNs == Long.MIN_VALUE || tsNs <= fsLastTsNs || (tsNs - fsLastTsNs) > 500_000_000L) {
                    fsFrameCounter = 0L
                    fsBothEyesPrimed = false
                } else {
                    val dtNs = tsNs - fsLastTsNs
                    val fps = videoFrameRate
                    val step = if (fps > 1.0f) {
                        val frameDurNs = 1_000_000_000.0 / fps.toDouble()
                        kotlin.math.round(dtNs.toDouble() / frameDurNs).toLong().coerceIn(1L, 8L)
                    } else {
                        1L
                    }
                    fsFrameCounter += step
                }
                fsLastTsNs = tsNs
            }
            var isRightEye = (fsFrameCounter and 1L) != 0L
            if (swapEyes) {
                isRightEye = !isRightEye
            }
            if (!fsBothEyesPrimed) {
                if (leftEglSurface != EGL14.EGL_NO_SURFACE && leftOutputSurface?.isValid == true) {
                    renderToSurface(leftEglSurface, 0.0f, 0.0f, 1.0f, 1.0f, hOff)
                }
                if (rightEglSurface != EGL14.EGL_NO_SURFACE && rightOutputSurface?.isValid == true) {
                    renderToSurface(rightEglSurface, 0.0f, 0.0f, 1.0f, 1.0f, -hOff)
                }
                fsBothEyesPrimed = true
            } else if (isRightEye) {
                if (rightEglSurface != EGL14.EGL_NO_SURFACE && rightOutputSurface?.isValid == true) {
                    renderToSurface(rightEglSurface, 0.0f, 0.0f, 1.0f, 1.0f, -hOff)
                }
            } else {
                if (leftEglSurface != EGL14.EGL_NO_SURFACE && leftOutputSurface?.isValid == true) {
                    renderToSurface(leftEglSurface, 0.0f, 0.0f, 1.0f, 1.0f, hOff)
                }
            }
            return
        }

        val leftOffsetX: Float
        val leftOffsetY: Float
        val rightOffsetX: Float
        val rightOffsetY: Float
        val scaleX: Float
        val scaleY: Float

        when (stereoMode) {
            MODE_SBS -> {
                scaleX = 0.5f
                scaleY = 1.0f
                leftOffsetX = if (swapEyes) 0.5f else 0.0f
                rightOffsetX = if (swapEyes) 0.0f else 0.5f
                leftOffsetY = 0.0f
                rightOffsetY = 0.0f
            }
            MODE_TB -> {
                scaleX = 1.0f
                scaleY = 0.5f
                leftOffsetX = 0.0f
                rightOffsetX = 0.0f
                // Pre-stMatrix coords have (0,0) at bottom-left, so Top half is v in [0.5, 1.0].
                leftOffsetY = if (swapEyes) 0.0f else 0.5f
                rightOffsetY = if (swapEyes) 0.5f else 0.0f
            }
            else -> {
                scaleX = 1.0f
                scaleY = 1.0f
                leftOffsetX = 0.0f
                leftOffsetY = 0.0f
                rightOffsetX = 0.0f
                rightOffsetY = 0.0f
            }
        }

        // Always clear right surface only if bound; in MONO mode render full frame to leftSurface.
        if (leftEglSurface != EGL14.EGL_NO_SURFACE && leftOutputSurface?.isValid == true) {
            renderToSurface(leftEglSurface, leftOffsetX, leftOffsetY, scaleX, scaleY, hOff)
        }
        if (stereoMode != MODE_MONO && rightEglSurface != EGL14.EGL_NO_SURFACE && rightOutputSurface?.isValid == true) {
            renderToSurface(rightEglSurface, rightOffsetX, rightOffsetY, scaleX, scaleY, -hOff)
        }
    }

    private fun renderToSurface(
        eglSurface: EGLSurface,
        uvOffsetX: Float,
        uvOffsetY: Float,
        uvScaleX: Float,
        uvScaleY: Float,
        eyeOffsetX: Float
    ) {
        if (!EGL14.eglMakeCurrent(eglDisplay, eglSurface, eglSurface, eglContext)) {
            return
        }
        val widthArr = IntArray(1)
        val heightArr = IntArray(1)
        EGL14.eglQuerySurface(eglDisplay, eglSurface, EGL14.EGL_WIDTH, widthArr, 0)
        EGL14.eglQuerySurface(eglDisplay, eglSurface, EGL14.EGL_HEIGHT, heightArr, 0)
        val w = widthArr[0].coerceAtLeast(1)
        val h = heightArr[0].coerceAtLeast(1)

        GLES20.glViewport(0, 0, w, h)
        GLES20.glClearColor(0f, 0f, 0f, if (alphaPackMode) 0f else 1f)
        GLES20.glClear(GLES20.GL_COLOR_BUFFER_BIT)

        GLES20.glUseProgram(program)
        GLES20.glActiveTexture(GLES20.GL_TEXTURE0)
        GLES20.glBindTexture(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, oesTextureId)

        GLES20.glUniformMatrix4fv(uStMatrixLoc, 1, false, stMatrix, 0)
        GLES20.glUniform2f(uUvOffsetLoc, uvOffsetX, uvOffsetY)
        GLES20.glUniform2f(uUvScaleLoc, uvScaleX, uvScaleY)
        val tw = videoWidth.coerceAtLeast(64).toFloat()
        val th = videoHeight.coerceAtLeast(64).toFloat()
        GLES20.glUniform2f(uTexelSizeLoc, 1f / tw, 1f / th)
        GLES20.glUniform1i(uFisheyeLoc, if (fisheyeMode) 1 else 0)
        GLES20.glUniform1i(uAlphaPackLoc, if (alphaPackMode) 1 else 0)
        val prof = colorProfile
        val cs = colorSpace
        val br = brightness
        val ct = contrast
        val gm = gammaVal
        val hd = hueDeg
        val sat = saturation
        val needsColor = prof != 0 || cs != 0 || kotlin.math.abs(br) > 0.001f || kotlin.math.abs(ct - 1.0f) > 0.001f || kotlin.math.abs(gm - 1.0f) > 0.001f || kotlin.math.abs(hd) > 0.1f || kotlin.math.abs(sat - 1.0f) > 0.001f
        GLES20.glUniform1i(uColorAdjustLoc, if (needsColor) 1 else 0)
        GLES20.glUniform1i(uColorProfileLoc, prof)
        GLES20.glUniform1i(uColorSpaceLoc, cs)
        GLES20.glUniform1f(uBrightnessLoc, br)
        GLES20.glUniform1f(uContrastLoc, ct)
        GLES20.glUniform1f(uGammaLoc, gm)
        val hueRad = Math.toRadians(hd.toDouble())
        GLES20.glUniform2f(uHueCosSinLoc, kotlin.math.cos(hueRad).toFloat(), kotlin.math.sin(hueRad).toFloat())
        GLES20.glUniform1f(uSaturationLoc, sat)
        GLES20.glUniform1f(uEyeOffsetXLoc, eyeOffsetX)
        GLES20.glUniform1f(uZoomLoc, zoom.coerceIn(0.5f, 2.0f))

        GLES20.glEnableVertexAttribArray(aPositionLoc)
        GLES20.glVertexAttribPointer(aPositionLoc, 2, GLES20.GL_FLOAT, false, 0, vertexBuffer)

        GLES20.glEnableVertexAttribArray(aTexCoordLoc)
        GLES20.glVertexAttribPointer(aTexCoordLoc, 2, GLES20.GL_FLOAT, false, 0, uvBuffer)

        GLES20.glDrawArrays(GLES20.GL_TRIANGLE_STRIP, 0, 4)

        GLES20.glDisableVertexAttribArray(aPositionLoc)
        GLES20.glDisableVertexAttribArray(aTexCoordLoc)

        EGL14.eglSwapBuffers(eglDisplay, eglSurface)
    }

    private fun createWindowSurface(surface: Surface): EGLSurface {
        val attribs = intArrayOf(EGL14.EGL_NONE)
        val eglSurface = EGL14.eglCreateWindowSurface(eglDisplay, eglConfig, surface, attribs, 0)
        if (eglSurface == EGL14.EGL_NO_SURFACE) {
            Log.e(TAG, "eglCreateWindowSurface failed: ${EGL14.eglGetError()}")
        }
        return eglSurface
    }

    private fun destroyEglWindowSurface(surface: EGLSurface) {
        if (surface != EGL14.EGL_NO_SURFACE && eglDisplay != EGL14.EGL_NO_DISPLAY) {
            EGL14.eglDestroySurface(eglDisplay, surface)
        }
    }

    private fun destroyGlAndEgl() {
        inputSurface?.release()
        inputSurface = null
        inputTexture?.setOnFrameAvailableListener(null)
        inputTexture?.release()
        inputTexture = null

        if (program != 0) {
            GLES20.glDeleteProgram(program)
            program = 0
        }
        if (oesTextureId != 0) {
            GLES20.glDeleteTextures(1, intArrayOf(oesTextureId), 0)
            oesTextureId = 0
        }

        destroyEglWindowSurface(leftEglSurface)
        leftEglSurface = EGL14.EGL_NO_SURFACE
        destroyEglWindowSurface(rightEglSurface)
        rightEglSurface = EGL14.EGL_NO_SURFACE
        leftOutputSurface = null
        rightOutputSurface = null

        if (eglDisplay != EGL14.EGL_NO_DISPLAY) {
            EGL14.eglMakeCurrent(eglDisplay, EGL14.EGL_NO_SURFACE, EGL14.EGL_NO_SURFACE, EGL14.EGL_NO_CONTEXT)
            if (pbufferSurface != EGL14.EGL_NO_SURFACE) {
                EGL14.eglDestroySurface(eglDisplay, pbufferSurface)
                pbufferSurface = EGL14.EGL_NO_SURFACE
            }
            if (eglContext != EGL14.EGL_NO_CONTEXT) {
                EGL14.eglDestroyContext(eglDisplay, eglContext)
                eglContext = EGL14.EGL_NO_CONTEXT
            }
            EGL14.eglTerminate(eglDisplay)
            eglDisplay = EGL14.EGL_NO_DISPLAY
        }
        eglConfig = null
    }

    private fun createProgram(vertexSource: String, fragmentSource: String): Int {
        val vs = compileShader(GLES20.GL_VERTEX_SHADER, vertexSource)
        val fs = compileShader(GLES20.GL_FRAGMENT_SHADER, fragmentSource)
        val prog = GLES20.glCreateProgram()
        GLES20.glAttachShader(prog, vs)
        GLES20.glAttachShader(prog, fs)
        GLES20.glLinkProgram(prog)
        val linkStatus = IntArray(1)
        GLES20.glGetProgramiv(prog, GLES20.GL_LINK_STATUS, linkStatus, 0)
        if (linkStatus[0] == 0) {
            val info = GLES20.glGetProgramInfoLog(prog)
            GLES20.glDeleteProgram(prog)
            throw RuntimeException("Could not link shader program: $info")
        }
        GLES20.glDeleteShader(vs)
        GLES20.glDeleteShader(fs)
        return prog
    }

    private fun compileShader(type: Int, source: String): Int {
        val shader = GLES20.glCreateShader(type)
        GLES20.glShaderSource(shader, source)
        GLES20.glCompileShader(shader)
        val compiled = IntArray(1)
        GLES20.glGetShaderiv(shader, GLES20.GL_COMPILE_STATUS, compiled, 0)
        if (compiled[0] == 0) {
            val info = GLES20.glGetShaderInfoLog(shader)
            GLES20.glDeleteShader(shader)
            throw RuntimeException("Could not compile shader $type: $info")
        }
        return shader
    }
}

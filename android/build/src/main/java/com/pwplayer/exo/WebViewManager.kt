package com.pwplayer.exo

import android.annotation.SuppressLint
import android.app.Activity
import android.app.Presentation
import android.content.Context
import android.graphics.Color
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.net.Uri
import android.os.Bundle
import android.os.SystemClock
import android.util.Log
import android.view.Display
import android.view.InputDevice
import android.view.KeyCharacterMap
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.Surface
import android.view.View
import android.view.ViewGroup
import android.view.WindowManager
import android.webkit.JsPromptResult
import android.webkit.JsResult
import android.webkit.URLUtil
import android.webkit.WebChromeClient
import android.webkit.WebResourceRequest
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.FrameLayout
import org.json.JSONObject
import java.util.Locale

/**
 * Renders an interactive, hardware-accelerated Android WebView onto an OpenXRCompositionLayerQuad
 * Surface using a private VirtualDisplay + Presentation window so it works cleanly in VR on Quest 3.
 */
class WebViewManager(
    private val activityProvider: () -> Activity?,
    private val onUrlChanged: (String) -> Unit,
    private val onVideoLinkClicked: (String) -> Unit,
    private val onPlexRequest: (String, String) -> Unit
) {
    companion object {
        private const val TAG = "WebViewManager"
        private const val PLEX_PROMPT = "PWPLEX:"
        private const val MAX_PLEX_FIELD_LENGTH = 8192
        private val PLEX_REQUEST_ID = Regex("[A-Za-z0-9]{1,64}")
        const val DEFAULT_WIDTH = 1280
        const val DEFAULT_HEIGHT = 684
        private const val VIRTUAL_DPI = 160
        const val DEFAULT_HOME_URL = "https://www.google.com"
        private val VIDEO_URL_EXTENSIONS = setOf(
            "mp4", "m4v", "mkv", "mov", "webm", "avi",
            "ts", "m2ts", "mts", "flv", "wmv", "3gp",
            "mpg", "mpeg", "ogv", "m3u8", "mpd"
        )
    }

    private var virtualDisplay: VirtualDisplay? = null
    private var presentation: WebPresentation? = null
    private var webView: WebView? = null
    private var boundSurface: Surface? = null
    private var boundWidth: Int = 0
    private var boundHeight: Int = 0
    private var currentUrl: String = ""
    private var pendingUrl: String = ""
    private var isVisible: Boolean = false
    private var downTimeMs: Long = 0L
    private var lastVideoLinkUrl: String = ""
    private var lastVideoLinkTimeMs: Long = 0L
    private var plexHook = ""

    private fun isHttpUrl(url: String): Boolean {
        return url.startsWith("http://", ignoreCase = true) ||
            url.startsWith("https://", ignoreCase = true)
    }

    private fun hasVideoExtension(pathOrName: String?): Boolean {
        if (pathOrName.isNullOrBlank()) return false
        val clean = pathOrName.substringBefore('?').substringBefore('#').trimEnd('/')
        val dotIdx = clean.lastIndexOf('.')
        if (dotIdx < 0 || dotIdx == clean.length - 1) return false
        val ext = clean.substring(dotIdx + 1).lowercase(Locale.US)
        return ext in VIDEO_URL_EXTENSIONS
    }

    private fun hasStreamSuffix(pathOrUrl: String?): Boolean {
        if (pathOrUrl.isNullOrBlank()) return false
        val clean = pathOrUrl.substringBefore('?').substringBefore('#').trimEnd('/')
        return clean.lowercase(Locale.US).endsWith("/stream")
    }

    private fun isVideoUrl(url: String): Boolean {
        val trimmed = url.trim()
        if (!isHttpUrl(trimmed)) return false
        val path = try {
            Uri.parse(trimmed).path
        } catch (_: Exception) {
            null
        }
        return hasVideoExtension(path) ||
            hasVideoExtension(trimmed) ||
            hasStreamSuffix(path) ||
            hasStreamSuffix(trimmed)
    }

    private fun notifyVideoLinkClicked(url: String) {
        val trimmed = url.trim()
        if (trimmed.isEmpty()) return
        val now = SystemClock.uptimeMillis()
        if (trimmed == lastVideoLinkUrl && (now - lastVideoLinkTimeMs) < 1000L) {
            return
        }
        lastVideoLinkUrl = trimmed
        lastVideoLinkTimeMs = now
        onVideoLinkClicked(trimmed)
    }

    private val selectPolyfillJs = """
        (function() {
            if (window.__pwSelectPolyfill) return;
            window.__pwSelectPolyfill = true;

            var activePopup = null;
            var activeSelect = null;

            function closePopup() {
                if (activePopup && activePopup.parentNode) {
                    activePopup.parentNode.removeChild(activePopup);
                }
                activePopup = null;
                activeSelect = null;
            }

            function findSelect(ev) {
                var path = (typeof ev.composedPath === 'function') ? ev.composedPath() : [ev.target];
                for (var i = 0; i < path.length; i++) {
                    var n = path[i];
                    if (n && n.tagName && n.tagName.toUpperCase() === 'SELECT') {
                        if (n.multiple || (n.size && n.size > 1) || n.disabled) return null;
                        return n;
                    }
                }
                return null;
            }

            function applySelectIndex(sel, idx) {
                try {
                    var opt = sel.options[idx];
                    if (!opt || opt.disabled) return;
                    var valDesc = Object.getOwnPropertyDescriptor(HTMLSelectElement.prototype, 'value');
                    var idxDesc = Object.getOwnPropertyDescriptor(HTMLSelectElement.prototype, 'selectedIndex');
                    if (idxDesc && idxDesc.set) idxDesc.set.call(sel, idx); else sel.selectedIndex = idx;
                    if (valDesc && valDesc.set) valDesc.set.call(sel, opt.value); else sel.value = opt.value;
                    sel.dispatchEvent(new Event('input', { bubbles: true }));
                    sel.dispatchEvent(new Event('change', { bubbles: true }));
                } catch (err) {}
            }

            function openPopup(sel) {
                if (activeSelect === sel && activePopup) {
                    closePopup();
                    return;
                }
                closePopup();
                activeSelect = sel;

                var rect = sel.getBoundingClientRect();
                var popup = document.createElement('div');
                popup.id = '__pw_select_popup';
                popup.style.cssText = [
                    'position:fixed',
                    'z-index:2147483647',
                    'background:#121a27',
                    'color:#eef5ff',
                    'border:2px solid #4fb4ff',
                    'border-radius:10px',
                    'box-shadow:0 10px 30px rgba(0,0,0,0.65)',
                    'max-height:60vh',
                    'overflow-y:auto',
                    'min-width:' + Math.max(200, Math.round(rect.width)) + 'px',
                    'max-width:85vw',
                    'padding:6px 0',
                    'font-family:sans-serif',
                    'font-size:18px',
                    'line-height:1.35'
                ].join(';');

                var children = sel.children;
                var optIndex = 0;
                function addOption(opt, idx, indent) {
                    var item = document.createElement('div');
                    var isSel = (idx === sel.selectedIndex);
                    item.textContent = (isSel ? '✓ ' : '   ') + (opt.textContent || opt.label || '');
                    item.style.cssText = [
                        'padding:11px 16px',
                        'padding-left:' + (indent ? '28px' : '16px'),
                        'cursor:pointer',
                        'white-space:nowrap',
                        'overflow:hidden',
                        'text-overflow:ellipsis',
                        'background:' + (isSel ? '#1d4d7a' : 'transparent'),
                        'color:' + (opt.disabled ? '#6f7c91' : (isSel ? '#ffffff' : '#e2ecfa'))
                    ].join(';');
                    if (!opt.disabled) {
                        item.addEventListener('click', function(ev) {
                            ev.preventDefault();
                            ev.stopPropagation();
                            var targetSel = activeSelect;
                            closePopup();
                            if (targetSel) applySelectIndex(targetSel, idx);
                        });
                    }
                    popup.appendChild(item);
                }

                for (var c = 0; c < children.length; c++) {
                    var ch = children[c];
                    var tag = (ch.tagName || '').toUpperCase();
                    if (tag === 'OPTGROUP') {
                        var hdr = document.createElement('div');
                        hdr.textContent = ch.label || '';
                        hdr.style.cssText = 'padding:8px 14px 4px;font-size:14px;font-weight:bold;color:#7cb8ff;';
                        popup.appendChild(hdr);
                        for (var k = 0; k < ch.children.length; k++) {
                            if ((ch.children[k].tagName || '').toUpperCase() === 'OPTION') {
                                addOption(ch.children[k], optIndex++, true);
                            }
                        }
                    } else if (tag === 'OPTION') {
                        addOption(ch, optIndex++, false);
                    }
                }

                document.body.appendChild(popup);
                activePopup = popup;

                var pw = popup.offsetWidth || 240;
                var ph = popup.offsetHeight || 200;
                var left = Math.max(8, Math.min(window.innerWidth - pw - 8, rect.left));
                var top = rect.bottom + 4;
                if (top + ph > window.innerHeight - 8) {
                    top = Math.max(8, rect.top - ph - 4);
                }
                popup.style.left = Math.round(left) + 'px';
                popup.style.top = Math.round(top) + 'px';
            }

            document.addEventListener('pointerdown', function(ev) {
                var sel = findSelect(ev);
                if (sel) {
                    ev.preventDefault();
                    ev.stopPropagation();
                }
            }, true);

            document.addEventListener('mousedown', function(ev) {
                var sel = findSelect(ev);
                if (sel) {
                    ev.preventDefault();
                    ev.stopPropagation();
                }
            }, true);

            document.addEventListener('click', function(ev) {
                if (activePopup && activePopup.contains(ev.target)) return;
                var sel = findSelect(ev);
                if (sel) {
                    ev.preventDefault();
                    ev.stopPropagation();
                    openPopup(sel);
                    return;
                }
                if (activePopup) closePopup();
            }, true);

            document.addEventListener('keydown', function(ev) {
                if (ev.key === 'Escape' && activePopup) {
                    closePopup();
                    return;
                }
                var sel = findSelect(ev);
                if (sel && (ev.key === 'Enter' || ev.key === ' ' || ev.key === 'ArrowDown' || ev.key === 'ArrowUp')) {
                    ev.preventDefault();
                    ev.stopPropagation();
                    openPopup(sel);
                }
            }, true);

            try {
                if (window.HTMLSelectElement && HTMLSelectElement.prototype) {
                    HTMLSelectElement.prototype.showPicker = function() {
                        if (!this.multiple && !(this.size > 1) && !this.disabled) openPopup(this);
                    };
                }
                if (window.HTMLInputElement && HTMLInputElement.prototype) {
                    HTMLInputElement.prototype.showPicker = function() {};
                }
            } catch (err) {}
        })();
    """.trimIndent()

    private fun installSelectPolyfill(view: WebView?) {
        view?.evaluateJavascript(selectPolyfillJs, null)
    }

    fun setPlexHook(script: String) {
        activityProvider()?.runOnUiThread {
            if (plexHook.isNotEmpty() && script != plexHook) {
                webView?.evaluateJavascript("window.__pwPlex && window.__pwPlex.dispose();", null)
            }
            plexHook = script
            if (script.isNotEmpty()) webView?.evaluateJavascript(script, null)
        }
    }

    fun plexResult(id: String, success: Boolean) {
        if (!PLEX_REQUEST_ID.matches(id)) return
        activityProvider()?.runOnUiThread {
            if (plexHook.isEmpty()) return@runOnUiThread
            webView?.evaluateJavascript(
                "window.__pwPlex && window.__pwPlex.finish(${JSONObject.quote(id)}, $success);", null
            )
        }
    }

    private fun handlePlexPrompt(view: WebView?, frameUrl: String?, message: String?): Boolean {
        if (plexHook.isEmpty() || view == null || view !== webView || frameUrl == null ||
            message == null || !message.startsWith(PLEX_PROMPT) ||
            message.length - PLEX_PROMPT.length !in 2..MAX_PLEX_FIELD_LENGTH
        ) return false
        // Trust only WebView's current top-level URL, never an origin supplied in the JSON.
        // Both URLs are browser-serialized; compare the entire authority including the port.
        val source = view.url ?: return false
        if (source.length > MAX_PLEX_FIELD_LENGTH || frameUrl.length > MAX_PLEX_FIELD_LENGTH ||
            !isHttpUrl(source) || !isHttpUrl(frameUrl)
        ) return false
        val top = Uri.parse(source)
        val frame = Uri.parse(frameUrl)
        if (top.host.isNullOrEmpty() || top.encodedUserInfo != null ||
            !top.scheme.equals(frame.scheme, ignoreCase = true) ||
            !top.encodedAuthority.equals(frame.encodedAuthority, ignoreCase = true)
        ) return false
        val payload = message.substring(PLEX_PROMPT.length)
        if (!payload.startsWith('{') || !payload.endsWith('}')) return false
        onPlexRequest(source, payload)
        return true
    }

    private inner class WebPresentation(
        outerContext: Context,
        display: Display
    ) : Presentation(outerContext, display) {
        var createdWebView: WebView? = null
        private var customView: View? = null
        private var customViewCallback: WebChromeClient.CustomViewCallback? = null

        @SuppressLint("SetJavaScriptEnabled")
        override fun onCreate(savedInstanceState: Bundle?) {
            super.onCreate(savedInstanceState)
            window?.addFlags(
                WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                    WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or
                    WindowManager.LayoutParams.FLAG_HARDWARE_ACCELERATED
            )
            window?.setLayout(
                WindowManager.LayoutParams.MATCH_PARENT,
                WindowManager.LayoutParams.MATCH_PARENT
            )

            val container = FrameLayout(context)
            container.setBackgroundColor(Color.WHITE)

            val wv = WebView(context).apply {
                setBackgroundColor(Color.WHITE)
                layoutParams = FrameLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT,
                    ViewGroup.LayoutParams.MATCH_PARENT
                )
                settings.apply {
                    javaScriptEnabled = true
                    domStorageEnabled = true
                    databaseEnabled = true
                    useWideViewPort = true
                    loadWithOverviewMode = true
                    builtInZoomControls = false
                    displayZoomControls = false
                    mediaPlaybackRequiresUserGesture = false
                    mixedContentMode = WebSettings.MIXED_CONTENT_COMPATIBILITY_MODE
                    setSupportMultipleWindows(false)
                }
                webViewClient = object : WebViewClient() {
                    override fun shouldOverrideUrlLoading(view: WebView?, request: WebResourceRequest?): Boolean {
                        val targetUrl = request?.url?.toString()?.trim().orEmpty()
                        if (isVideoUrl(targetUrl)) {
                            notifyVideoLinkClicked(targetUrl)
                            return true
                        }
                        return false
                    }

                    override fun onPageCommitVisible(view: WebView?, url: String?) {
                        super.onPageCommitVisible(view, url)
                        installSelectPolyfill(view)
                    }

                    override fun onPageFinished(view: WebView?, url: String?) {
                        super.onPageFinished(view, url)
                        installSelectPolyfill(view)
                        if (plexHook.isNotEmpty()) view?.evaluateJavascript(plexHook, null)
                        if (!url.isNullOrBlank()) {
                            currentUrl = url
                            onUrlChanged(url)
                        }
                    }

                    override fun doUpdateVisitedHistory(view: WebView?, url: String?, isReload: Boolean) {
                        super.doUpdateVisitedHistory(view, url, isReload)
                        installSelectPolyfill(view)
                        if (!url.isNullOrBlank() && url != currentUrl) {
                            currentUrl = url
                            onUrlChanged(url)
                        }
                    }
                }
                setDownloadListener { url, _, contentDisposition, mimetype, _ ->
                    val targetUrl = url?.trim().orEmpty()
                    if (!isHttpUrl(targetUrl)) return@setDownloadListener
                    val mimeLower = mimetype?.lowercase(Locale.US).orEmpty()
                    val guessedName = try {
                        URLUtil.guessFileName(targetUrl, contentDisposition, mimetype)
                    } catch (_: Exception) {
                        ""
                    }
                    if (isVideoUrl(targetUrl) ||
                        mimeLower.startsWith("video/") ||
                        mimeLower == "application/vnd.apple.mpegurl" ||
                        mimeLower == "application/x-mpegurl" ||
                        mimeLower == "application/dash+xml" ||
                        hasVideoExtension(guessedName)
                    ) {
                        notifyVideoLinkClicked(targetUrl)
                    }
                }
                webChromeClient = object : WebChromeClient() {
                    override fun onJsAlert(view: WebView?, url: String?, message: String?, result: JsResult?): Boolean {
                        result?.confirm()
                        return true
                    }

                    override fun onJsConfirm(view: WebView?, url: String?, message: String?, result: JsResult?): Boolean {
                        result?.confirm()
                        return true
                    }

                    override fun onJsPrompt(
                        view: WebView?,
                        url: String?,
                        message: String?,
                        defaultValue: String?,
                        result: JsPromptResult?
                    ): Boolean {
                        if (handlePlexPrompt(view, url, message)) {
                            result?.confirm("ok")
                        } else {
                            result?.cancel()
                        }
                        return true
                    }

                    override fun onShowCustomView(view: View?, callback: CustomViewCallback?) {
                        if (view == null) {
                            callback?.onCustomViewHidden()
                            return
                        }
                        customView?.let { container.removeView(it) }
                        customView = view
                        customViewCallback = callback
                        container.addView(
                            view,
                            FrameLayout.LayoutParams(
                                ViewGroup.LayoutParams.MATCH_PARENT,
                                ViewGroup.LayoutParams.MATCH_PARENT
                            )
                        )
                    }

                    override fun onHideCustomView() {
                        customView?.let { container.removeView(it) }
                        customView = null
                        customViewCallback?.onCustomViewHidden()
                        customViewCallback = null
                    }
                }
            }
            container.addView(wv)
            setContentView(container)
            createdWebView = wv
        }
    }

    fun setSurface(surface: Surface?, width: Int = DEFAULT_WIDTH, height: Int = DEFAULT_HEIGHT) {
        val act = activityProvider() ?: return
        act.runOnUiThread {
            if (surface == null || !surface.isValid) {
                boundSurface = null
                virtualDisplay?.surface = null
                return@runOnUiThread
            }
            val w = width.coerceAtLeast(64)
            val h = height.coerceAtLeast(64)
            if (boundSurface === surface && boundWidth == w && boundHeight == h &&
                virtualDisplay != null && presentation != null && webView != null
            ) {
                return@runOnUiThread
            }
            boundSurface = surface
            boundWidth = w
            boundHeight = h
            try {
                if (virtualDisplay == null) {
                    val dm = act.getSystemService(Context.DISPLAY_SERVICE) as DisplayManager
                    virtualDisplay = dm.createVirtualDisplay(
                        "PWPlayerWebView",
                        w,
                        h,
                        VIRTUAL_DPI,
                        surface,
                        DisplayManager.VIRTUAL_DISPLAY_FLAG_OWN_CONTENT_ONLY
                    )
                } else {
                    virtualDisplay?.resize(w, h, VIRTUAL_DPI)
                    virtualDisplay?.surface = surface
                    presentation?.window?.setLayout(
                        WindowManager.LayoutParams.MATCH_PARENT,
                        WindowManager.LayoutParams.MATCH_PARENT
                    )
                    webView?.requestLayout()
                    webView?.invalidate()
                }

                val disp = virtualDisplay?.display
                if (disp != null && presentation == null) {
                    val pres = WebPresentation(act, disp)
                    pres.show()
                    presentation = pres
                    webView = pres.createdWebView
                    val initialUrl = pendingUrl.ifEmpty { currentUrl.ifEmpty { DEFAULT_HOME_URL } }
                    pendingUrl = ""
                    if (initialUrl.isNotEmpty()) {
                        loadUrlInternal(initialUrl)
                    }
                }
            } catch (e: Exception) {
                Log.e(TAG, "Failed to initialize WebView VirtualDisplay/Presentation", e)
            }
        }
    }

    fun setVisible(visible: Boolean) {
        val act = activityProvider() ?: return
        act.runOnUiThread {
            isVisible = visible
            val wv = webView ?: return@runOnUiThread
            if (visible) {
                wv.onResume()
                wv.resumeTimers()
                if (currentUrl.isEmpty() && pendingUrl.isEmpty()) {
                    loadUrlInternal(DEFAULT_HOME_URL)
                }
            } else {
                wv.onPause()
            }
        }
    }

    fun loadUrl(rawUrl: String) {
        val act = activityProvider() ?: return
        val normalized = normalizeUrl(rawUrl)
        if (normalized.isEmpty()) return
        act.runOnUiThread {
            if (webView == null) {
                pendingUrl = normalized
                currentUrl = normalized
                onUrlChanged(normalized)
            } else {
                loadUrlInternal(normalized)
            }
        }
    }

    private fun normalizeUrl(raw: String): String {
        val trimmed = raw.trim()
        if (trimmed.isEmpty()) return ""
        if (trimmed.startsWith("http://", true) ||
            trimmed.startsWith("https://", true) ||
            trimmed.startsWith("about:", true) ||
            trimmed.startsWith("file://", true)
        ) {
            return trimmed
        }
        val lower = trimmed.lowercase()
        val isLocal = lower.startsWith("localhost") ||
            lower.startsWith("127.") ||
            lower.startsWith("192.168.") ||
            lower.startsWith("10.") ||
            lower.matches(Regex("^\\d+\\.\\d+\\.\\d+\\.\\d+(:\\d+)?(/.*)?$"))
        return if (isLocal) "http://$trimmed" else "https://$trimmed"
    }

    private fun loadUrlInternal(url: String) {
        currentUrl = url
        onUrlChanged(url)
        webView?.loadUrl(url)
    }

    fun goBack() {
        activityProvider()?.runOnUiThread {
            webView?.let { if (it.canGoBack()) it.goBack() }
        }
    }

    fun goForward() {
        activityProvider()?.runOnUiThread {
            webView?.let { if (it.canGoForward()) it.goForward() }
        }
    }

    fun reload() {
        activityProvider()?.runOnUiThread {
            webView?.reload()
        }
    }

    /**
     * action: 0 = DOWN, 1 = MOVE, 2 = UP, 3 = CANCEL
     */
    fun dispatchTouch(action: Int, x: Float, y: Float) {
        val act = activityProvider() ?: return
        act.runOnUiThread {
            val wv = webView ?: return@runOnUiThread
            val now = SystemClock.uptimeMillis()
            val androidAction = when (action) {
                0 -> {
                    downTimeMs = now
                    MotionEvent.ACTION_DOWN
                }
                1 -> MotionEvent.ACTION_MOVE
                2 -> MotionEvent.ACTION_UP
                else -> MotionEvent.ACTION_CANCEL
            }
            val event = MotionEvent.obtain(downTimeMs, now, androidAction, x, y, 0)
            try {
                event.source = InputDevice.SOURCE_TOUCHSCREEN
                wv.dispatchTouchEvent(event)
            } finally {
                event.recycle()
            }
        }
    }

    fun scrollBy(deltaY: Float, x: Float, y: Float) {
        val act = activityProvider() ?: return
        act.runOnUiThread {
            val wv = webView ?: return@runOnUiThread
            val now = SystemClock.uptimeMillis()
            val props = arrayOf(MotionEvent.PointerProperties().apply {
                id = 0
                toolType = MotionEvent.TOOL_TYPE_MOUSE
            })
            val coords = arrayOf(MotionEvent.PointerCoords().apply {
                this.x = x.coerceIn(0f, wv.width.coerceAtLeast(1).toFloat())
                this.y = y.coerceIn(0f, wv.height.coerceAtLeast(1).toFloat())
                // Positive deltaY means scroll down -> negative AXIS_VSCROLL in Android.
                setAxisValue(MotionEvent.AXIS_VSCROLL, -deltaY / 64f)
            })
            val ev = MotionEvent.obtain(
                now, now, MotionEvent.ACTION_SCROLL,
                1, props, coords,
                0, 0, 1f, 1f, 0, 0,
                InputDevice.SOURCE_MOUSE, 0
            )
            try {
                val handled = wv.dispatchGenericMotionEvent(ev)
                if (!handled) {
                    wv.scrollBy(0, deltaY.toInt())
                }
            } finally {
                ev.recycle()
            }
        }
    }

    private val deepActiveJs = """
        function getDeepActive(doc) {
            var el = doc && doc.activeElement;
            while (el) {
                if (el.shadowRoot && el.shadowRoot.activeElement) {
                    el = el.shadowRoot.activeElement;
                    continue;
                }
                if (el.tagName === 'IFRAME' || el.tagName === 'FRAME') {
                    try {
                        if (el.contentDocument && el.contentDocument.activeElement) {
                            el = el.contentDocument.activeElement;
                            continue;
                        }
                    } catch (e) {}
                }
                break;
            }
            return el;
        }
    """.trimIndent()

    fun injectText(text: String) {
        val act = activityProvider() ?: return
        if (text.isEmpty()) return
        act.runOnUiThread {
            val wv = webView ?: return@runOnUiThread
            wv.requestFocus()
            val quoted = JSONObject.quote(text)
            val js = """
                (function(txt) {
                    $deepActiveJs
                    var el = getDeepActive(document);
                    if (!el) return 'NONE';
                    var doc = el.ownerDocument || document;
                    var win = doc.defaultView || window;
                    var tag = (el.tagName || '').toUpperCase();
                    if (tag === 'INPUT' || tag === 'TEXTAREA') {
                        if (el.disabled || el.readOnly) return 'RO';
                        var val = el.value || '';
                        var s = val.length;
                        var e = val.length;
                        try {
                            if (typeof el.selectionStart === 'number') s = el.selectionStart;
                            if (typeof el.selectionEnd === 'number') e = el.selectionEnd;
                        } catch (err) {}
                        var next = val.slice(0, s) + txt + val.slice(e);
                        var proto = (tag === 'TEXTAREA') ? win.HTMLTextAreaElement.prototype : win.HTMLInputElement.prototype;
                        var desc = Object.getOwnPropertyDescriptor(proto, 'value');
                        if (desc && desc.set) desc.set.call(el, next); else el.value = next;
                        try { el.setSelectionRange(s + txt.length, s + txt.length); } catch (err) {}
                        try {
                            el.dispatchEvent(new win.InputEvent('input', { bubbles: true, cancelable: false, data: txt, inputType: 'insertText' }));
                        } catch (err) {
                            el.dispatchEvent(new win.Event('input', { bubbles: true }));
                        }
                        return 'OK';
                    }
                    if (el.isContentEditable) {
                        doc.execCommand('insertText', false, txt);
                        return 'OK';
                    }
                    return 'NONE';
                })($quoted);
            """.trimIndent()
            wv.evaluateJavascript(js) { res ->
                if (res == null || res.contains("NONE")) {
                    dispatchFallbackTextKeyEvents(wv, text)
                }
            }
        }
    }

    fun injectBackspace() {
        val act = activityProvider() ?: return
        act.runOnUiThread {
            val wv = webView ?: return@runOnUiThread
            wv.requestFocus()
            val js = """
                (function() {
                    $deepActiveJs
                    var el = getDeepActive(document);
                    if (!el) return 'NONE';
                    var doc = el.ownerDocument || document;
                    var win = doc.defaultView || window;
                    var tag = (el.tagName || '').toUpperCase();
                    if (tag === 'INPUT' || tag === 'TEXTAREA') {
                        if (el.disabled || el.readOnly) return 'RO';
                        var val = el.value || '';
                        var s = val.length;
                        var e = val.length;
                        try {
                            if (typeof el.selectionStart === 'number') s = el.selectionStart;
                            if (typeof el.selectionEnd === 'number') e = el.selectionEnd;
                        } catch (err) {}
                        var next = val;
                        var caret = s;
                        if (s !== e) {
                            next = val.slice(0, s) + val.slice(e);
                            caret = s;
                        } else if (s > 0) {
                            next = val.slice(0, s - 1) + val.slice(s);
                            caret = s - 1;
                        } else {
                            return 'OK';
                        }
                        var proto = (tag === 'TEXTAREA') ? win.HTMLTextAreaElement.prototype : win.HTMLInputElement.prototype;
                        var desc = Object.getOwnPropertyDescriptor(proto, 'value');
                        if (desc && desc.set) desc.set.call(el, next); else el.value = next;
                        try { el.setSelectionRange(caret, caret); } catch (err) {}
                        try {
                            el.dispatchEvent(new win.InputEvent('input', { bubbles: true, cancelable: false, inputType: 'deleteContentBackward' }));
                        } catch (err) {
                            el.dispatchEvent(new win.Event('input', { bubbles: true }));
                        }
                        return 'OK';
                    }
                    if (el.isContentEditable) {
                        doc.execCommand('delete', false, null);
                        return 'OK';
                    }
                    return 'NONE';
                })();
            """.trimIndent()
            wv.evaluateJavascript(js) { res ->
                if (res == null || res.contains("NONE")) {
                    dispatchKeyCode(wv, KeyEvent.KEYCODE_DEL)
                }
            }
        }
    }

    fun injectEnter() {
        val act = activityProvider() ?: return
        act.runOnUiThread {
            val wv = webView ?: return@runOnUiThread
            wv.requestFocus()
            val js = """
                (function() {
                    $deepActiveJs
                    var el = getDeepActive(document);
                    if (!el) return 'NONE';
                    var doc = el.ownerDocument || document;
                    var win = doc.defaultView || window;
                    var tag = (el.tagName || '').toUpperCase();
                    var evOpts = { key: 'Enter', code: 'Enter', keyCode: 13, which: 13, bubbles: true, cancelable: true };
                    var kd = new win.KeyboardEvent('keydown', evOpts);
                    var notPrevented = el.dispatchEvent(kd);
                    el.dispatchEvent(new win.KeyboardEvent('keypress', evOpts));
                    if (notPrevented) {
                        if (tag === 'TEXTAREA') {
                            var val = el.value || '';
                            var s = val.length, e = val.length;
                            try {
                                if (typeof el.selectionStart === 'number') s = el.selectionStart;
                                if (typeof el.selectionEnd === 'number') e = el.selectionEnd;
                            } catch (err) {}
                            var next = val.slice(0, s) + '\n' + val.slice(e);
                            var desc = Object.getOwnPropertyDescriptor(win.HTMLTextAreaElement.prototype, 'value');
                            if (desc && desc.set) desc.set.call(el, next); else el.value = next;
                            try { el.setSelectionRange(s + 1, s + 1); } catch (err) {}
                            el.dispatchEvent(new win.Event('input', { bubbles: true }));
                        } else if (tag === 'INPUT' && el.form) {
                            try {
                                if (typeof el.form.requestSubmit === 'function') el.form.requestSubmit();
                                else el.form.submit();
                            } catch (err) {}
                        } else if (el.isContentEditable) {
                            doc.execCommand('insertLineBreak', false, null);
                        }
                    }
                    el.dispatchEvent(new win.KeyboardEvent('keyup', evOpts));
                    return (tag === 'INPUT' || tag === 'TEXTAREA' || el.isContentEditable) ? 'OK' : 'NONE';
                })();
            """.trimIndent()
            wv.evaluateJavascript(js) { res ->
                if (res == null || res.contains("NONE")) {
                    dispatchKeyCode(wv, KeyEvent.KEYCODE_ENTER)
                }
            }
        }
    }

    fun injectArrowKey(direction: Int) {
        val act = activityProvider() ?: return
        val isLeft = direction < 0
        val keyName = if (isLeft) "ArrowLeft" else "ArrowRight"
        val keyCode = if (isLeft) 37 else 39
        val step = if (isLeft) -1 else 1
        val moveDir = if (isLeft) "backward" else "forward"
        act.runOnUiThread {
            val wv = webView ?: return@runOnUiThread
            wv.requestFocus()
            val js = """
                (function() {
                    $deepActiveJs
                    var el = getDeepActive(document) || document.body || document.documentElement;
                    if (!el) return 'NONE';
                    var doc = el.ownerDocument || document;
                    var win = doc.defaultView || window;
                    var tag = (el.tagName || '').toUpperCase();
                    var evOpts = { key: '$keyName', code: '$keyName', keyCode: $keyCode, which: $keyCode, bubbles: true, cancelable: true };
                    var kd = new win.KeyboardEvent('keydown', evOpts);
                    var notPrevented = el.dispatchEvent(kd);
                    if (notPrevented) {
                        if (tag === 'INPUT' || tag === 'TEXTAREA') {
                            var val = el.value || '';
                            try {
                                if (typeof el.selectionStart === 'number') {
                                    var s = el.selectionStart;
                                    var e = (typeof el.selectionEnd === 'number') ? el.selectionEnd : s;
                                    var nextPos = (s !== e) ? ( $step < 0 ? s : e ) : Math.max(0, Math.min(val.length, s + $step));
                                    el.setSelectionRange(nextPos, nextPos);
                                }
                            } catch (err) {}
                        } else if (el.isContentEditable) {
                            try {
                                var sel = win.getSelection();
                                if (sel && typeof sel.modify === 'function') {
                                    sel.modify('move', '$moveDir', 'character');
                                }
                            } catch (err) {}
                        } else if (tag === 'VIDEO') {
                            try {
                                var dur = isFinite(el.duration) ? el.duration : 1e9;
                                el.currentTime = Math.max(0, Math.min(dur, (el.currentTime || 0) + ($step * 5)));
                            } catch (err) {}
                        }
                    }
                    el.dispatchEvent(new win.KeyboardEvent('keyup', evOpts));
                    return 'OK';
                })();
            """.trimIndent()
            wv.evaluateJavascript(js) { res ->
                if (res == null || res.contains("NONE")) {
                    dispatchKeyCode(wv, if (isLeft) KeyEvent.KEYCODE_DPAD_LEFT else KeyEvent.KEYCODE_DPAD_RIGHT)
                }
            }
        }
    }

    fun clearFocusedInput() {
        val act = activityProvider() ?: return
        act.runOnUiThread {
            val wv = webView ?: return@runOnUiThread
            wv.requestFocus()
            val js = """
                (function() {
                    $deepActiveJs
                    var el = getDeepActive(document);
                    if (!el) return;
                    var doc = el.ownerDocument || document;
                    var win = doc.defaultView || window;
                    var tag = (el.tagName || '').toUpperCase();
                    if (tag === 'INPUT' || tag === 'TEXTAREA') {
                        if (el.disabled || el.readOnly) return;
                        var proto = (tag === 'TEXTAREA') ? win.HTMLTextAreaElement.prototype : win.HTMLInputElement.prototype;
                        var desc = Object.getOwnPropertyDescriptor(proto, 'value');
                        if (desc && desc.set) desc.set.call(el, ''); else el.value = '';
                        el.dispatchEvent(new win.Event('input', { bubbles: true }));
                    } else if (el.isContentEditable) {
                        doc.execCommand('selectAll', false, null);
                        doc.execCommand('delete', false, null);
                    }
                })();
            """.trimIndent()
            wv.evaluateJavascript(js, null)
        }
    }

    private fun dispatchFallbackTextKeyEvents(wv: WebView, text: String) {
        try {
            val kcm = KeyCharacterMap.load(KeyCharacterMap.VIRTUAL_KEYBOARD)
            val events = kcm.getEvents(text.toCharArray())
            if (events != null) {
                for (ev in events) {
                    wv.dispatchKeyEvent(ev)
                }
            }
        } catch (e: Exception) {
            Log.w(TAG, "Fallback key dispatch failed: ${e.message}")
        }
    }

    private fun dispatchKeyCode(wv: WebView, keyCode: Int) {
        val now = SystemClock.uptimeMillis()
        wv.dispatchKeyEvent(KeyEvent(now, now, KeyEvent.ACTION_DOWN, keyCode, 0))
        wv.dispatchKeyEvent(KeyEvent(now, now, KeyEvent.ACTION_UP, keyCode, 0))
    }

    fun release() {
        val act = activityProvider()
        val cleanup = {
            try {
                webView?.apply {
                    stopLoading()
                    onPause()
                    destroy()
                }
            } catch (_: Exception) {}
            webView = null
            try {
                presentation?.dismiss()
            } catch (_: Exception) {}
            presentation = null
            try {
                virtualDisplay?.release()
            } catch (_: Exception) {}
            virtualDisplay = null
            boundSurface = null
        }
        if (act != null) {
            act.runOnUiThread(cleanup)
        } else {
            cleanup()
        }
    }
}

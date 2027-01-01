package com.pwplayer.exo

import android.util.Log
import com.hierynomus.msdtyp.AccessMask
import com.hierynomus.msfscc.FileAttributes
import com.hierynomus.mssmb2.SMB2CreateDisposition
import com.hierynomus.mssmb2.SMB2ShareAccess
import com.hierynomus.protocol.commons.EnumWithValue
import com.hierynomus.smbj.SMBClient
import com.hierynomus.smbj.SmbConfig
import com.hierynomus.smbj.auth.AuthenticationContext
import com.hierynomus.smbj.connection.Connection
import com.hierynomus.smbj.session.Session
import com.hierynomus.smbj.share.DiskShare
import com.rapid7.client.dcerpc.mssrvs.ServerService
import com.rapid7.client.dcerpc.transport.SMBTransportFactories
import org.json.JSONArray
import org.json.JSONObject
import java.io.BufferedOutputStream
import java.io.BufferedReader
import java.io.InputStreamReader
import java.net.InetAddress
import java.net.ServerSocket
import java.net.Socket
import java.net.URLEncoder
import java.util.EnumSet
import java.util.Locale
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicInteger

/**
 * SMB2/SMB3 share & directory browser + lightweight loopback HTTP Range proxy so ExoPlayer
 * can stream and seek large 4K/8K VR videos directly over SMB without downloading to disk.
 */
class SmbClientManager {

    companion object {
        private const val TAG = "SmbClientManager"
        private const val CHUNK_SIZE = 256 * 1024
        private val VIDEO_EXTS = setOf("mp4", "mkv", "webm", "mov", "m4v", "avi", "ts", "m2ts", "wmv", "flv")
        private val IMAGE_EXTS = setOf("jpg", "jpeg", "png", "heic", "heif")
        private val SUBTITLE_EXTS = setOf("srt", "vtt", "ass", "ssa")
    }

    data class ParsedTarget(val host: String, val share: String, val relPath: String)

    private val smbConfig: SmbConfig = SmbConfig.builder()
        .withTimeout(15, TimeUnit.SECONDS)
        .withSoTimeout(20, TimeUnit.SECONDS)
        .build()

    private var serverSocket: ServerSocket? = null
    @Volatile private var proxyRunning = false
    @Volatile private var activeHost = ""
    @Volatile private var activeUser = ""
    @Volatile private var activePass = ""
    @Volatile private var activeShare = ""
    @Volatile private var activePath = ""
    private val streamCounter = AtomicInteger(0)

    fun parseTarget(rawInput: String): ParsedTarget {
        var s = rawInput.trim()
        if (s.startsWith("smb://", ignoreCase = true)) {
            s = s.substring(6)
        }
        s = s.replace('\\', '/')
        while (s.startsWith("/")) {
            s = s.substring(1)
        }
        s = s.trimEnd('/')
        val parts = s.split("/").filter { it.isNotEmpty() }
        val host = parts.getOrNull(0) ?: ""
        val share = parts.getOrNull(1) ?: ""
        val relPath = if (parts.size > 2) parts.subList(2, parts.size).joinToString("\\") else ""
        return ParsedTarget(host, share, relPath)
    }

    private fun buildAuth(username: String, password: String): AuthenticationContext {
        val trimmedUser = username.trim()
        if (trimmedUser.isEmpty()) {
            return AuthenticationContext.guest()
        }
        var domain = ""
        var user = trimmedUser
        if (trimmedUser.contains('\\')) {
            domain = trimmedUser.substringBefore('\\')
            user = trimmedUser.substringAfter('\\')
        } else if (trimmedUser.contains('@')) {
            user = trimmedUser.substringBefore('@')
            domain = trimmedUser.substringAfter('@')
        }
        return AuthenticationContext(user, password.toCharArray(), domain)
    }

    fun listDirectory(
        serverInput: String,
        username: String,
        password: String,
        overrideShare: String,
        overridePath: String
    ): String {
        val parsed = parseTarget(serverInput)
        val host = parsed.host
        if (host.isEmpty()) {
            return JSONObject()
                .put("ok", false)
                .put("error", "Please enter an SMB server IP or hostname.")
                .toString()
        }
        val share = if (overrideShare.isNotEmpty()) overrideShare.trim('/', '\\') else parsed.share
        val relPath = if (overrideShare.isNotEmpty()) {
            overridePath.replace('/', '\\').trim('\\')
        } else {
            if (overridePath.isNotEmpty()) overridePath.replace('/', '\\').trim('\\') else parsed.relPath
        }

        val client = SMBClient(smbConfig)
        return try {
            client.connect(host).use { conn ->
                val session = conn.authenticate(buildAuth(username, password))
                session.use { s ->
                    if (share.isEmpty()) {
                        listShares(s, host)
                    } else {
                        listShareFolder(s, host, share, relPath)
                    }
                }
            }
        } catch (e: Exception) {
            Log.e(TAG, "SMB list failed for $host/$share/$relPath", e)
            JSONObject()
                .put("ok", false)
                .put("host", host)
                .put("share", share)
                .put("path", relPath.replace('\\', '/'))
                .put("error", e.message ?: "SMB connection failed")
                .toString()
        } finally {
            try {
                client.close()
            } catch (_: Exception) {
            }
        }
    }

    private fun listShares(session: Session, host: String): String {
        val transport = SMBTransportFactories.SRVSVC.getTransport(session)
        val srv = ServerService(transport)
        val shares = srv.shares0
        val arr = JSONArray()
        shares
            .mapNotNull { it.netName }
            .filter { it.isNotEmpty() && !it.endsWith("$") }
            .sortedBy { it.lowercase(Locale.US) }
            .forEach { shareName ->
                arr.put(
                    JSONObject()
                        .put("name", shareName)
                        .put("share", shareName)
                        .put("path", "")
                        .put("is_dir", true)
                        .put("is_share", true)
                        .put("size", 0L)
                )
            }
        return JSONObject()
            .put("ok", true)
            .put("host", host)
            .put("share", "")
            .put("path", "")
            .put("items", arr)
            .toString()
    }

    private fun listShareFolder(session: Session, host: String, shareName: String, relPath: String): String {
        val diskShare = session.connectShare(shareName) as? DiskShare
            ?: throw RuntimeException("'$shareName' is not a file share")

        val dirs = mutableListOf<JSONObject>()
        val files = mutableListOf<JSONObject>()
        val subStems = HashSet<String>()

        val entries = if (relPath.isEmpty()) diskShare.list("") else diskShare.list(relPath)
        for (info in entries) {
            val name = info.fileName
            if (name == "." || name == "..") continue
            val isDir = EnumWithValue.EnumUtils.isSet(info.fileAttributes, FileAttributes.FILE_ATTRIBUTE_DIRECTORY)
            val childPath = if (relPath.isEmpty()) name else "$relPath\\$name"
            val mtimeSec = try { info.lastWriteTime?.toEpochMillis()?.div(1000L) ?: 0L } catch (_: Exception) { 0L }
            if (isDir) {
                dirs.add(
                    JSONObject()
                        .put("name", name)
                        .put("share", shareName)
                        .put("path", childPath.replace('\\', '/'))
                        .put("is_dir", true)
                        .put("is_share", false)
                        .put("size", 0L)
                        .put("mtime", mtimeSec)
                )
            } else {
                val ext = name.substringAfterLast('.', "").lowercase(Locale.US)
                if (ext in SUBTITLE_EXTS) {
                    subStems.add(name.substringBeforeLast('.', name).lowercase(Locale.US))
                } else if (ext in VIDEO_EXTS || ext in IMAGE_EXTS) {
                    files.add(
                        JSONObject()
                            .put("name", name)
                            .put("share", shareName)
                            .put("path", childPath.replace('\\', '/'))
                            .put("is_dir", false)
                            .put("is_share", false)
                            .put("is_image", ext in IMAGE_EXTS)
                            .put("size", info.endOfFile)
                            .put("mtime", mtimeSec)
                    )
                }
            }
        }

        for (obj in files) {
            val isImg = obj.optBoolean("is_image", false)
            val stem = obj.optString("name").substringBeforeLast('.', "").lowercase(Locale.US)
            obj.put("has_sub", !isImg && stem.isNotEmpty() && subStems.contains(stem))
        }

        dirs.sortBy { it.optString("name").lowercase(Locale.US) }
        files.sortBy { it.optString("name").lowercase(Locale.US) }

        val arr = JSONArray()
        dirs.forEach { arr.put(it) }
        files.forEach { arr.put(it) }

        return JSONObject()
            .put("ok", true)
            .put("host", host)
            .put("share", shareName)
            .put("path", relPath.replace('\\', '/'))
            .put("items", arr)
            .toString()
    }

    fun listSubtitles(
        serverInput: String,
        username: String,
        password: String,
        overrideShare: String,
        overrideDir: String
    ): String {
        val parsed = parseTarget(serverInput)
        val host = parsed.host
        val shareName = overrideShare.ifEmpty { parsed.share }.trim('/', '\\')
        val relDir = overrideDir.replace('/', '\\').trim('\\')
        if (host.isEmpty() || shareName.isEmpty()) {
            return JSONObject().put("ok", false).put("error", "No active SMB folder.").toString()
        }
        val client = SMBClient(smbConfig)
        return try {
            client.connect(host).use { conn ->
                val session = conn.authenticate(buildAuth(username, password))
                session.use { s ->
                    val diskShare = s.connectShare(shareName) as? DiskShare
                        ?: throw RuntimeException("'$shareName' is not a file share")
                    val subs = mutableListOf<JSONObject>()
                    val entries = if (relDir.isEmpty()) diskShare.list("") else diskShare.list(relDir)
                    for (info in entries) {
                        val name = info.fileName
                        if (name == "." || name == "..") continue
                        val isDir = EnumWithValue.EnumUtils.isSet(info.fileAttributes, FileAttributes.FILE_ATTRIBUTE_DIRECTORY)
                        if (isDir) continue
                        val ext = name.substringAfterLast('.', "").lowercase(Locale.US)
                        if (ext in SUBTITLE_EXTS) {
                            val childPath = if (relDir.isEmpty()) name else "$relDir\\$name"
                            subs.add(
                                JSONObject()
                                    .put("name", name)
                                    .put("share", shareName)
                                    .put("path", childPath.replace('\\', '/'))
                                    .put("size", info.endOfFile)
                            )
                        }
                    }
                    subs.sortBy { it.optString("name").lowercase(Locale.US) }
                    val arr = JSONArray()
                    subs.forEach { arr.put(it) }
                    JSONObject().put("ok", true).put("items", arr).toString()
                }
            }
        } catch (e: Exception) {
            Log.e(TAG, "SMB subtitle list failed", e)
            JSONObject().put("ok", false).put("error", e.message ?: "Failed to list subtitles").toString()
        } finally {
            try { client.close() } catch (_: Exception) {}
        }
    }

    private fun readShareTextFile(diskShare: DiskShare, relPath: String): String {
        val maxBytes = 4 * 1024 * 1024 // 4 MB safety cap
        val smbFile = diskShare.openFile(
            relPath,
            EnumSet.of(AccessMask.GENERIC_READ),
            null,
            SMB2ShareAccess.ALL,
            SMB2CreateDisposition.FILE_OPEN,
            null
        )
        return smbFile.use { f ->
            val total = f.fileInformation.standardInformation.endOfFile
            val toLoad = total.coerceAtMost(maxBytes.toLong()).toInt()
            val bytes = ByteArray(toLoad)
            var offset = 0
            while (offset < toLoad) {
                val r = f.read(bytes, offset.toLong(), offset, (toLoad - offset).coerceAtMost(CHUNK_SIZE))
                if (r <= 0) break
                offset += r
            }
            String(bytes, 0, offset, Charsets.UTF_8)
        }
    }

    fun readTextFile(
        serverInput: String,
        username: String,
        password: String,
        overrideShare: String,
        overridePath: String
    ): String {
        val parsed = parseTarget(serverInput)
        val host = parsed.host
        val shareName = overrideShare.ifEmpty { parsed.share }.trim('/', '\\')
        val relPath = overridePath.replace('/', '\\').trim('\\')
        if (host.isEmpty() || shareName.isEmpty() || relPath.isEmpty()) {
            throw IllegalArgumentException("Invalid SMB subtitle path")
        }
        val client = SMBClient(smbConfig)
        return try {
            client.connect(host).use { conn ->
                val session = conn.authenticate(buildAuth(username, password))
                session.use { s ->
                    val diskShare = s.connectShare(shareName) as? DiskShare
                        ?: throw RuntimeException("'$shareName' is not a file share")
                    readShareTextFile(diskShare, relPath)
                }
            }
        } finally {
            try { client.close() } catch (_: Exception) {}
        }
    }

    fun readBinaryFileTo(
        serverInput: String,
        username: String,
        password: String,
        overrideShare: String,
        overridePath: String,
        outFile: java.io.File,
        maxBytes: Long = 64L * 1024L * 1024L
    ) {
        val parsed = parseTarget(serverInput)
        val host = parsed.host
        val shareName = overrideShare.ifEmpty { parsed.share }.trim('/', '\\')
        val relPath = overridePath.replace('/', '\\').trim('\\')
        if (host.isEmpty() || shareName.isEmpty() || relPath.isEmpty()) {
            throw IllegalArgumentException("Invalid SMB image path")
        }
        val client = SMBClient(smbConfig)
        try {
            client.connect(host).use { conn ->
                val session = conn.authenticate(buildAuth(username, password))
                session.use { s ->
                    val diskShare = s.connectShare(shareName) as? DiskShare
                        ?: throw RuntimeException("'$shareName' is not a file share")
                    val smbFile = diskShare.openFile(
                        relPath,
                        EnumSet.of(AccessMask.GENERIC_READ),
                        null,
                        SMB2ShareAccess.ALL,
                        SMB2CreateDisposition.FILE_OPEN,
                        null
                    )
                    smbFile.use { f ->
                        val size = f.fileInformation.standardInformation.endOfFile
                        if (size > maxBytes) {
                            throw RuntimeException("Image file too large (${size / (1024 * 1024)} MB)")
                        }
                        f.inputStream.use { ins ->
                            outFile.outputStream().use { outs ->
                                val buf = ByteArray(64 * 1024)
                                var total = 0L
                                while (true) {
                                    val n = ins.read(buf)
                                    if (n <= 0) break
                                    total += n
                                    if (total > maxBytes) {
                                        throw RuntimeException("Image exceeds maximum size limit")
                                    }
                                    outs.write(buf, 0, n)
                                }
                            }
                        }
                    }
                }
            }
        } finally {
            try { client.close() } catch (_: Exception) {}
        }
    }

    /**
     * Checks the same SMB folder as [videoRelPath] for a matching-basename .srt or .ass subtitle
     * file (case-insensitive, preferring .srt over .ass). Returns Pair(fileName, textContent) if found.
     */
    fun findAndReadMatchingSubtitle(
        serverInput: String,
        username: String,
        password: String,
        overrideShare: String,
        videoRelPath: String
    ): Pair<String, String>? {
        val parsed = parseTarget(serverInput)
        val host = parsed.host
        val shareName = overrideShare.ifEmpty { parsed.share }.trim('/', '\\')
        val effectivePath = videoRelPath.ifEmpty { parsed.relPath }.replace('/', '\\').trim('\\')
        if (host.isEmpty() || shareName.isEmpty() || effectivePath.isEmpty()) {
            return null
        }
        val lastSep = effectivePath.lastIndexOf('\\')
        val relDir = if (lastSep >= 0) effectivePath.substring(0, lastSep) else ""
        val videoName = if (lastSep >= 0) effectivePath.substring(lastSep + 1) else effectivePath
        val baseName = videoName.substringBeforeLast('.', videoName)
        if (baseName.isEmpty()) return null

        val client = SMBClient(smbConfig)
        return try {
            client.connect(host).use { conn ->
                val session = conn.authenticate(buildAuth(username, password))
                session.use { s ->
                    val diskShare = s.connectShare(shareName) as? DiskShare ?: return null
                    val entries = if (relDir.isEmpty()) diskShare.list("") else diskShare.list(relDir)
                    var srtMatch: String? = null
                    var assMatch: String? = null
                    for (info in entries) {
                        val name = info.fileName
                        if (name == "." || name == "..") continue
                        val isDir = EnumWithValue.EnumUtils.isSet(info.fileAttributes, FileAttributes.FILE_ATTRIBUTE_DIRECTORY)
                        if (isDir) continue
                        val dotIdx = name.lastIndexOf('.')
                        if (dotIdx <= 0) continue
                        val entryBase = name.substring(0, dotIdx)
                        if (!entryBase.equals(baseName, ignoreCase = true)) continue
                        val ext = name.substring(dotIdx + 1).lowercase(Locale.US)
                        if (ext == "srt" && srtMatch == null) {
                            srtMatch = name
                        } else if (ext == "ass" && assMatch == null) {
                            assMatch = name
                        }
                    }
                    val chosen = srtMatch ?: assMatch ?: return null
                    val subPath = if (relDir.isEmpty()) chosen else "$relDir\\$chosen"
                    val content = readShareTextFile(diskShare, subPath)
                    Pair(chosen, content)
                }
            }
        } catch (e: Exception) {
            Log.w(TAG, "Auto-subtitle lookup failed for $effectivePath: ${e.message}")
            null
        } finally {
            try { client.close() } catch (_: Exception) {}
        }
    }

    fun prepareStreamUrl(
        serverInput: String,
        username: String,
        password: String,
        share: String,
        relPath: String
    ): String {
        val parsed = parseTarget(serverInput)
        val host = parsed.host
        if (host.isEmpty()) throw IllegalArgumentException("Empty SMB host")
        val effectiveShare = share.ifEmpty { parsed.share }.trim('/', '\\')
        if (effectiveShare.isEmpty()) throw IllegalArgumentException("Missing SMB share name")
        val effectivePath = relPath.ifEmpty { parsed.relPath }.replace('/', '\\').trim('\\')
        if (effectivePath.isEmpty()) throw IllegalArgumentException("Missing SMB file path")

        activeHost = host
        activeUser = username
        activePass = password
        activeShare = effectiveShare
        activePath = effectivePath

        val port = ensureProxyStarted()
        val fileName = effectivePath.substringAfterLast('\\')
        val encoded = URLEncoder.encode(fileName, "UTF-8").replace("+", "%20")
        val token = streamCounter.incrementAndGet()
        return "http://127.0.0.1:$port/smb/$token/$encoded"
    }

    @Synchronized
    private fun ensureProxyStarted(): Int {
        serverSocket?.let {
            if (!it.isClosed) return it.localPort
        }
        val ss = ServerSocket(0, 8, InetAddress.getByName("127.0.0.1"))
        serverSocket = ss
        proxyRunning = true
        Thread({
            while (proxyRunning && !ss.isClosed) {
                try {
                    val clientSock = ss.accept()
                    Thread({ handleHttpClient(clientSock) }, "SmbProxyClient").start()
                } catch (e: Exception) {
                    if (proxyRunning) {
                        Log.w(TAG, "Proxy accept error: ${e.message}")
                    }
                }
            }
        }, "SmbHttpProxy").apply {
            isDaemon = true
            start()
        }
        return ss.localPort
    }

    private fun guessMimeType(name: String): String {
        return when (name.substringAfterLast('.', "").lowercase(Locale.US)) {
            "mp4", "m4v", "mov" -> "video/mp4"
            "mkv" -> "video/x-matroska"
            "webm" -> "video/webm"
            "avi" -> "video/x-msvideo"
            "ts", "m2ts" -> "video/mp2t"
            "wmv" -> "video/x-ms-wmv"
            "flv" -> "video/x-flv"
            else -> "application/octet-stream"
        }
    }

    private fun handleHttpClient(socket: Socket) {
        val host = activeHost
        val user = activeUser
        val pass = activePass
        val shareName = activeShare
        val filePath = activePath

        var smbClient: SMBClient? = null
        var conn: Connection? = null
        var session: Session? = null
        var share: DiskShare? = null
        var smbFile: com.hierynomus.smbj.share.File? = null

        try {
            socket.soTimeout = 20000
            val reader = BufferedReader(InputStreamReader(socket.getInputStream()))
            val requestLine = reader.readLine() ?: return
            val parts = requestLine.split(" ")
            val method = parts.getOrNull(0)?.uppercase(Locale.US) ?: "GET"

            var rangeHeader: String? = null
            while (true) {
                val line = reader.readLine() ?: break
                if (line.isEmpty()) break
                if (line.startsWith("Range:", ignoreCase = true)) {
                    rangeHeader = line.substringAfter(':').trim()
                }
            }

            smbClient = SMBClient(smbConfig)
            conn = smbClient.connect(host)
            session = conn.authenticate(buildAuth(user, pass))
            share = session.connectShare(shareName) as? DiskShare
                ?: throw RuntimeException("Share not accessible: $shareName")

            smbFile = share.openFile(
                filePath,
                EnumSet.of(AccessMask.GENERIC_READ),
                null,
                SMB2ShareAccess.ALL,
                SMB2CreateDisposition.FILE_OPEN,
                null
            )

            val totalLen = smbFile.fileInformation.standardInformation.endOfFile
            var start = 0L
            var end = (totalLen - 1L).coerceAtLeast(0L)
            var isPartial = false

            if (rangeHeader != null && rangeHeader.startsWith("bytes=", ignoreCase = true)) {
                val spec = rangeHeader.substring(6).substringBefore(',').trim()
                val dash = spec.indexOf('-')
                if (dash >= 0) {
                    val sStr = spec.substring(0, dash).trim()
                    val eStr = spec.substring(dash + 1).trim()
                    if (sStr.isNotEmpty()) {
                        start = sStr.toLongOrNull() ?: 0L
                        end = if (eStr.isNotEmpty()) (eStr.toLongOrNull() ?: end) else end
                    } else if (eStr.isNotEmpty()) {
                        val suffix = eStr.toLongOrNull() ?: 0L
                        start = (totalLen - suffix).coerceAtLeast(0L)
                        end = (totalLen - 1L).coerceAtLeast(0L)
                    }
                    isPartial = true
                }
            }

            if (start >= totalLen && totalLen > 0) {
                val out = BufferedOutputStream(socket.getOutputStream())
                out.write("HTTP/1.1 416 Range Not Satisfiable\r\nContent-Range: bytes */$totalLen\r\nConnection: close\r\n\r\n".toByteArray())
                out.flush()
                return
            }
            if (end >= totalLen) end = (totalLen - 1L).coerceAtLeast(0L)
            val contentLen = if (totalLen == 0L) 0L else (end - start + 1L)
            val mime = guessMimeType(filePath)

            val out = BufferedOutputStream(socket.getOutputStream(), CHUNK_SIZE)
            val headers = StringBuilder()
            if (isPartial) {
                headers.append("HTTP/1.1 206 Partial Content\r\n")
                headers.append("Content-Range: bytes $start-$end/$totalLen\r\n")
            } else {
                headers.append("HTTP/1.1 200 OK\r\n")
            }
            headers.append("Content-Type: $mime\r\n")
            headers.append("Accept-Ranges: bytes\r\n")
            headers.append("Content-Length: $contentLen\r\n")
            headers.append("Connection: close\r\n\r\n")
            out.write(headers.toString().toByteArray())
            out.flush()

            if (method == "HEAD" || contentLen <= 0L) {
                return
            }

            val buffer = ByteArray(CHUNK_SIZE)
            var pos = start
            var remaining = contentLen
            while (remaining > 0L && proxyRunning) {
                val toRead = remaining.coerceAtMost(CHUNK_SIZE.toLong()).toInt()
                val read = smbFile.read(buffer, pos, 0, toRead)
                if (read <= 0) break
                out.write(buffer, 0, read)
                pos += read.toLong()
                remaining -= read.toLong()
            }
            out.flush()
        } catch (e: Exception) {
            Log.d(TAG, "SMB proxy client closed: ${e.message}")
        } finally {
            try { smbFile?.close() } catch (_: Exception) {}
            try { share?.close() } catch (_: Exception) {}
            try { session?.close() } catch (_: Exception) {}
            try { conn?.close() } catch (_: Exception) {}
            try { smbClient?.close() } catch (_: Exception) {}
            try { socket.close() } catch (_: Exception) {}
        }
    }

    fun searchDirectory(
        serverInput: String,
        username: String,
        password: String,
        overrideShare: String,
        overridePath: String,
        query: String,
        includeImages: Boolean,
        maxResults: Int = 200,
        maxDepth: Int = 8
    ): String {
        val qLower = query.trim().lowercase(Locale.US)
        val parsed = parseTarget(serverInput)
        val host = parsed.host
        val share = if (overrideShare.isNotEmpty()) overrideShare.trim('/', '\\') else parsed.share
        val relPath = if (overrideShare.isNotEmpty()) {
            overridePath.replace('/', '\\').trim('\\')
        } else {
            if (overridePath.isNotEmpty()) overridePath.replace('/', '\\').trim('\\') else parsed.relPath
        }
        if (host.isEmpty() || share.isEmpty()) {
            return JSONObject()
                .put("ok", false)
                .put("source", "smb")
                .put("query", query)
                .put("error", "Open an SMB share first before searching.")
                .put("items", JSONArray())
                .toString()
        }
        if (qLower.isEmpty()) {
            return JSONObject()
                .put("ok", true)
                .put("source", "smb")
                .put("query", query)
                .put("items", JSONArray())
                .put("truncated", false)
                .toString()
        }

        val client = SMBClient(smbConfig)
        return try {
            client.connect(host).use { conn ->
                val session = conn.authenticate(buildAuth(username, password))
                session.use { s ->
                    val diskShare = s.connectShare(share) as? DiskShare
                        ?: throw RuntimeException("'$share' is not a file share")
                    val matches = mutableListOf<JSONObject>()
                    val truncated = booleanArrayOf(false)
                    searchShareRec(
                        diskShare, host, share, relPath, "", qLower,
                        includeImages, 0, maxDepth, maxResults, matches, truncated
                    )
                    matches.sortBy { it.optString("name").lowercase(Locale.US) }
                    val arr = JSONArray()
                    matches.forEach { arr.put(it) }
                    JSONObject()
                        .put("ok", true)
                        .put("source", "smb")
                        .put("host", host)
                        .put("share", share)
                        .put("query", query)
                        .put("items", arr)
                        .put("truncated", truncated[0])
                        .toString()
                }
            }
        } catch (e: Exception) {
            Log.e(TAG, "SMB search failed for $host/$share/$relPath", e)
            JSONObject()
                .put("ok", false)
                .put("source", "smb")
                .put("query", query)
                .put("error", e.message ?: "SMB search failed")
                .put("items", JSONArray())
                .toString()
        } finally {
            try { client.close() } catch (_: Exception) {}
        }
    }

    private fun searchShareRec(
        diskShare: DiskShare,
        host: String,
        shareName: String,
        curRel: String,
        relFromStart: String,
        qLower: String,
        includeImages: Boolean,
        depth: Int,
        maxDepth: Int,
        maxResults: Int,
        out: MutableList<JSONObject>,
        truncated: BooleanArray
    ) {
        if (out.size >= maxResults) {
            truncated[0] = true
            return
        }
        val entries = try {
            if (curRel.isEmpty()) diskShare.list("") else diskShare.list(curRel)
        } catch (_: Exception) {
            return
        }
        val subDirs = mutableListOf<Pair<String, String>>()
        for (info in entries) {
            val name = info.fileName
            if (name == "." || name == ".." || name.startsWith(".")) continue
            val isDir = EnumWithValue.EnumUtils.isSet(info.fileAttributes, FileAttributes.FILE_ATTRIBUTE_DIRECTORY)
            val childPath = if (curRel.isEmpty()) name else "$curRel\\$name"
            if (isDir) {
                if (depth < maxDepth) {
                    val subDisp = if (relFromStart.isEmpty()) name else "$relFromStart/$name"
                    subDirs.add(childPath to subDisp)
                }
            } else {
                val ext = name.substringAfterLast('.', "").lowercase(Locale.US)
                val isImg = ext in IMAGE_EXTS
                val isVid = ext in VIDEO_EXTS
                if ((isVid || (includeImages && isImg)) && name.lowercase(Locale.US).contains(qLower)) {
                    out.add(
                        JSONObject()
                            .put("name", name)
                            .put("host", host)
                            .put("share", shareName)
                            .put("path", childPath.replace('\\', '/'))
                            .put("parent_rel", curRel.replace('\\', '/'))
                            .put("rel_folder", relFromStart)
                            .put("is_image", isImg)
                            .put("size", info.endOfFile)
                    )
                    if (out.size >= maxResults) {
                        truncated[0] = true
                        return
                    }
                }
            }
        }
        for ((subPath, subDisp) in subDirs) {
            if (out.size >= maxResults) {
                truncated[0] = true
                break
            }
            searchShareRec(
                diskShare, host, shareName, subPath, subDisp, qLower,
                includeImages, depth + 1, maxDepth, maxResults, out, truncated
            )
        }
    }

    private fun smbExists(share: DiskShare, path: String): Boolean {
        return try {
            share.fileExists(path) || share.folderExists(path)
        } catch (_: Exception) {
            false
        }
    }

    private fun uniqueSmbDestPath(share: DiskShare, destDir: String, baseName: String, isDir: Boolean): String {
        val base = if (destDir.isEmpty()) baseName else "$destDir\\$baseName"
        if (!smbExists(share, base)) return base
        val dot = if (isDir) -1 else baseName.lastIndexOf('.')
        val stem = if (dot > 0) baseName.substring(0, dot) else baseName
        val ext = if (dot > 0) baseName.substring(dot) else ""
        for (i in 1..999) {
            val altName = "$stem ($i)$ext"
            val cand = if (destDir.isEmpty()) altName else "$destDir\\$altName"
            if (!smbExists(share, cand)) return cand
        }
        return base
    }

    private fun smbCopyFile(srcShare: DiskShare, srcPath: String, dstShare: DiskShare, dstPath: String) {
        srcShare.openFile(
            srcPath,
            EnumSet.of(AccessMask.GENERIC_READ),
            null,
            SMB2ShareAccess.ALL,
            SMB2CreateDisposition.FILE_OPEN,
            null
        ).use { fin ->
            dstShare.openFile(
                dstPath,
                EnumSet.of(AccessMask.GENERIC_WRITE, AccessMask.GENERIC_READ),
                EnumSet.of(FileAttributes.FILE_ATTRIBUTE_NORMAL),
                SMB2ShareAccess.ALL,
                SMB2CreateDisposition.FILE_OVERWRITE_IF,
                null
            ).use { fout ->
                val buf = ByteArray(CHUNK_SIZE)
                var offset = 0L
                val total = fin.fileInformation.standardInformation.endOfFile
                while (offset < total) {
                    val toRead = (total - offset).coerceAtMost(CHUNK_SIZE.toLong()).toInt()
                    val n = fin.read(buf, offset, 0, toRead)
                    if (n <= 0) break
                    fout.write(buf, offset, 0, n)
                    offset += n.toLong()
                }
            }
        }
    }

    private fun smbCopyRecursive(srcShare: DiskShare, srcPath: String, dstShare: DiskShare, dstPath: String) {
        val srcIsDir = srcShare.folderExists(srcPath)
        if (srcIsDir) {
            if (!dstShare.folderExists(dstPath)) {
                dstShare.mkdir(dstPath)
            }
            for (info in srcShare.list(srcPath)) {
                val name = info.fileName
                if (name == "." || name == "..") continue
                val childSrc = if (srcPath.isEmpty()) name else "$srcPath\\$name"
                val childDst = if (dstPath.isEmpty()) name else "$dstPath\\$name"
                smbCopyRecursive(srcShare, childSrc, dstShare, childDst)
            }
        } else {
            smbCopyFile(srcShare, srcPath, dstShare, dstPath)
        }
    }

    private fun smbDeleteEntry(share: DiskShare, path: String, isDir: Boolean) {
        if (isDir || share.folderExists(path)) {
            share.rmdir(path, true)
        } else {
            share.rm(path)
        }
    }

    fun runFileOp(
        op: String,
        serverInput: String,
        username: String,
        password: String,
        itemsJson: String,
        destShareName: String,
        destRelPath: String
    ): String {
        val action = op.trim().lowercase(Locale.US)
        val parsed = parseTarget(serverInput)
        val host = parsed.host
        if (host.isEmpty()) {
            return JSONObject().put("ok", false).put("op", action).put("source", "smb")
                .put("count", 0).put("error", "Invalid SMB host").toString()
        }
        val items = try { JSONArray(itemsJson) } catch (_: Exception) { JSONArray() }
        val cleanDestShare = destShareName.trim('/', '\\')
        val cleanDestRel = destRelPath.replace('/', '\\').trim('\\')

        val client = SMBClient(smbConfig)
        return try {
            client.connect(host).use { conn ->
                val session = conn.authenticate(buildAuth(username, password))
                session.use { s ->
                    val openShares = HashMap<String, DiskShare>()
                    fun getShare(name: String): DiskShare {
                        return openShares.getOrPut(name) {
                            (s.connectShare(name) as? DiskShare)
                                ?: throw RuntimeException("'$name' is not a file share")
                        }
                    }

                    var succeeded = 0
                    val failed = mutableListOf<String>()
                    try {
                        for (i in 0 until items.length()) {
                            val obj = items.optJSONObject(i) ?: continue
                            val shName = obj.optString("share", cleanDestShare).trim('/', '\\')
                            val rel = obj.optString("path", "").replace('/', '\\').trim('\\')
                            val nm = obj.optString("name", rel.substringAfterLast('\\'))
                            val isDir = obj.optBoolean("is_dir", false)
                            if (shName.isEmpty() || rel.isEmpty()) continue
                            try {
                                val srcShare = getShare(shName)
                                when (action) {
                                    "delete" -> {
                                        smbDeleteEntry(srcShare, rel, isDir)
                                        succeeded++
                                    }
                                    "copy" -> {
                                        if (cleanDestShare.isEmpty()) throw RuntimeException("No destination share")
                                        val dstShare = getShare(cleanDestShare)
                                        val dstPath = uniqueSmbDestPath(dstShare, cleanDestRel, nm, isDir)
                                        val sameShare = shName.equals(cleanDestShare, ignoreCase = true)
                                        if (sameShare && (dstPath.equals(rel, true) || dstPath.lowercase(Locale.US).startsWith(rel.lowercase(Locale.US) + "\\"))) {
                                            throw RuntimeException("Cannot copy folder into itself")
                                        }
                                        smbCopyRecursive(srcShare, rel, dstShare, dstPath)
                                        succeeded++
                                    }
                                    "move" -> {
                                        if (cleanDestShare.isEmpty()) throw RuntimeException("No destination share")
                                        val dstShare = getShare(cleanDestShare)
                                        val sameShare = shName.equals(cleanDestShare, ignoreCase = true)
                                        val exactTarget = if (cleanDestRel.isEmpty()) nm else "$cleanDestRel\\$nm"
                                        if (sameShare && exactTarget.equals(rel, ignoreCase = true)) {
                                            succeeded++
                                        } else {
                                            val dstPath = uniqueSmbDestPath(dstShare, cleanDestRel, nm, isDir)
                                            if (sameShare && (dstPath.equals(rel, true) || dstPath.lowercase(Locale.US).startsWith(rel.lowercase(Locale.US) + "\\"))) {
                                                throw RuntimeException("Cannot move folder into itself")
                                            }
                                            var renamed = false
                                            if (sameShare) {
                                                try {
                                                    val entry = if (isDir || srcShare.folderExists(rel)) {
                                                        srcShare.openDirectory(
                                                            rel,
                                                            EnumSet.of(AccessMask.DELETE, AccessMask.GENERIC_WRITE),
                                                            null,
                                                            SMB2ShareAccess.ALL,
                                                            SMB2CreateDisposition.FILE_OPEN,
                                                            null
                                                        )
                                                    } else {
                                                        srcShare.openFile(
                                                            rel,
                                                            EnumSet.of(AccessMask.DELETE, AccessMask.GENERIC_WRITE),
                                                            null,
                                                            SMB2ShareAccess.ALL,
                                                            SMB2CreateDisposition.FILE_OPEN,
                                                            null
                                                        )
                                                    }
                                                    entry.use { it.rename(dstPath, false) }
                                                    renamed = true
                                                } catch (re: Exception) {
                                                    Log.w(TAG, "SMB rename fallback to copy+delete for $rel -> $dstPath: ${re.message}")
                                                }
                                            }
                                            if (!renamed) {
                                                smbCopyRecursive(srcShare, rel, dstShare, dstPath)
                                                smbDeleteEntry(srcShare, rel, isDir)
                                            }
                                            succeeded++
                                        }
                                    }
                                }
                            } catch (ie: Exception) {
                                Log.e(TAG, "SMB $action failed for $shName/$rel", ie)
                                failed.add(nm)
                            }
                        }
                    } finally {
                        openShares.values.forEach { try { it.close() } catch (_: Exception) {} }
                    }

                    val err = if (failed.isEmpty()) "" else "Failed on ${failed.size} item(s): ${failed.take(3).joinToString(", ")}"
                    JSONObject()
                        .put("ok", failed.isEmpty())
                        .put("op", action)
                        .put("source", "smb")
                        .put("count", succeeded)
                        .put("failed", failed.size)
                        .put("error", err)
                        .toString()
                }
            }
        } catch (e: Exception) {
            Log.e(TAG, "SMB file op $action failed", e)
            JSONObject()
                .put("ok", false)
                .put("op", action)
                .put("source", "smb")
                .put("count", 0)
                .put("error", e.message ?: "SMB operation failed")
                .toString()
        } finally {
            try { client.close() } catch (_: Exception) {}
        }
    }

    fun shutdown() {
        proxyRunning = false
        try { serverSocket?.close() } catch (_: Exception) {}
        serverSocket = null
    }
}

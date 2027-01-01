package com.pwplayer.exo

import android.app.Activity
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.hardware.usb.UsbConstants
import android.hardware.usb.UsbDevice
import android.hardware.usb.UsbDeviceConnection
import android.hardware.usb.UsbEndpoint
import android.hardware.usb.UsbInterface
import android.hardware.usb.UsbManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.storage.StorageManager
import android.util.Log
import androidx.media3.common.C
import androidx.media3.datasource.BaseDataSource
import androidx.media3.datasource.DataSource
import androidx.media3.datasource.DataSpec
import org.json.JSONArray
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileOutputStream
import java.io.IOException
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.Locale
import java.util.concurrent.atomic.AtomicInteger
import kotlin.math.min

/**
 * Bulk-Only Transport (BOT) USB Mass Storage SCSI block device over Android UsbManager,
 * with a synchronized 4 MB LRU block cache for smooth 4K/8K ExoPlayer video streaming.
 */
class UsbBlockDevice private constructor(
    private val connection: UsbDeviceConnection,
    private val usbInterface: UsbInterface,
    private val epIn: UsbEndpoint,
    private val epOut: UsbEndpoint,
    override val blockSize: Int,
    override val blockCount: Long
) : BlockReader {

    companion object {
        private const val TAG = "UsbBlockDevice"
        private const val CBW_SIG = 0x43425355
        private const val CSW_SIG = 0x53425355
        private const val USB_TIMEOUT_MS = 5000
        private const val CACHE_CHUNK_SIZE = 64 * 1024 // 64 KB cached blocks
        private const val CACHE_MAX_CHUNKS = 64        // 4 MB LRU cache

        fun open(usbManager: UsbManager, device: UsbDevice): UsbBlockDevice? {
            var targetIf: UsbInterface? = null
            var inEp: UsbEndpoint? = null
            var outEp: UsbEndpoint? = null

            for (i in 0 until device.interfaceCount) {
                val intf = device.getInterface(i)
                if (intf.interfaceClass == UsbConstants.USB_CLASS_MASS_STORAGE &&
                    (intf.interfaceSubclass == 6 || intf.interfaceSubclass == 5 || intf.interfaceSubclass == 2) &&
                    intf.interfaceProtocol == 0x50
                ) {
                    var epI: UsbEndpoint? = null
                    var epO: UsbEndpoint? = null
                    for (e in 0 until intf.endpointCount) {
                        val ep = intf.getEndpoint(e)
                        if (ep.type == UsbConstants.USB_ENDPOINT_XFER_BULK) {
                            if (ep.direction == UsbConstants.USB_DIR_IN) epI = ep
                            else if (ep.direction == UsbConstants.USB_DIR_OUT) epO = ep
                        }
                    }
                    if (epI != null && epO != null) {
                        targetIf = intf
                        inEp = epI
                        outEp = epO
                        break
                    }
                }
            }
            if (targetIf == null || inEp == null || outEp == null) return null

            val conn = usbManager.openDevice(device) ?: return null
            if (!conn.claimInterface(targetIf, true)) {
                conn.close()
                return null
            }

            val dev = UsbBlockDevice(conn, targetIf, inEp, outEp, 512, 0L)
            return try {
                val cap = dev.initializeScsi()
                if (cap == null || cap.first <= 0 || cap.second <= 0L) {
                    dev.close()
                    null
                } else {
                    UsbBlockDevice(conn, targetIf, inEp, outEp, cap.first, cap.second)
                }
            } catch (e: Exception) {
                Log.w(TAG, "SCSI init failed for ${device.deviceName}: ${e.message}")
                dev.close()
                null
            }
        }
    }

    private val tagGen = AtomicInteger(1)
    private val ioLock = Any()
    @Volatile private var closed = false

    private val cache = object : LinkedHashMap<Long, ByteArray>(CACHE_MAX_CHUNKS + 4, 0.75f, true) {
        override fun removeEldestEntry(eldest: MutableMap.MutableEntry<Long, ByteArray>?): Boolean =
            size > CACHE_MAX_CHUNKS
    }

    private fun clearHalt(endpoint: UsbEndpoint) {
        connection.controlTransfer(0x02, 0x01, 0x00, endpoint.address, null, 0, 1000)
    }

    private fun bulkOnlyReset() {
        connection.controlTransfer(0x21, 0xFF, 0x00, usbInterface.id, null, 0, 2000)
        clearHalt(epIn)
        clearHalt(epOut)
    }

    private fun scsiCommand(cdb: ByteArray, dataBuf: ByteArray?, dataLen: Int, dirIn: Boolean): Int {
        val tag = tagGen.getAndIncrement()
        val cbw = ByteArray(31)
        val bb = ByteBuffer.wrap(cbw).order(ByteOrder.LITTLE_ENDIAN)
        bb.putInt(CBW_SIG)
        bb.putInt(tag)
        bb.putInt(dataLen)
        bb.put(if (dirIn) 0x80.toByte() else 0x00.toByte())
        bb.put(0.toByte()) // LUN 0
        bb.put(cdb.size.toByte())
        System.arraycopy(cdb, 0, cbw, 15, min(cdb.size, 16))

        var sent = connection.bulkTransfer(epOut, cbw, 31, USB_TIMEOUT_MS)
        if (sent != 31) {
            clearHalt(epOut)
            sent = connection.bulkTransfer(epOut, cbw, 31, USB_TIMEOUT_MS)
            if (sent != 31) {
                bulkOnlyReset()
                throw IOException("USB CBW transfer failed ($sent)")
            }
        }

        if (dataBuf != null && dataLen > 0) {
            val ep = if (dirIn) epIn else epOut
            var done = 0
            while (done < dataLen) {
                val chunk = min(dataLen - done, 16384)
                val r = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.JELLY_BEAN_MR2) {
                    connection.bulkTransfer(ep, dataBuf, done, chunk, USB_TIMEOUT_MS)
                } else {
                    val tmp = ByteArray(chunk)
                    val rr = connection.bulkTransfer(ep, tmp, chunk, USB_TIMEOUT_MS)
                    if (rr > 0) System.arraycopy(tmp, 0, dataBuf, done, rr)
                    rr
                }
                if (r < 0) {
                    clearHalt(ep)
                    break
                }
                if (r == 0) break
                done += r
                if (r < chunk) break
            }
        }

        val csw = ByteArray(13)
        var rCsw = connection.bulkTransfer(epIn, csw, 13, USB_TIMEOUT_MS)
        if (rCsw != 13) {
            clearHalt(epIn)
            rCsw = connection.bulkTransfer(epIn, csw, 13, USB_TIMEOUT_MS)
            if (rCsw != 13) {
                bulkOnlyReset()
                throw IOException("USB CSW transfer failed ($rCsw)")
            }
        }
        val cswBb = ByteBuffer.wrap(csw).order(ByteOrder.LITTLE_ENDIAN)
        val sig = cswBb.int
        val rTag = cswBb.int
        cswBb.int // residue
        val status = csw[12].toInt() and 0xFF
        if (sig != CSW_SIG || rTag != tag) {
            bulkOnlyReset()
            throw IOException("USB CSW mismatch (sig=0x${sig.toString(16)}, status=$status)")
        }
        if (status == 2) {
            bulkOnlyReset()
            throw IOException("USB phase error")
        }
        return status
    }

    private fun requestSense() {
        try {
            val cdb = byteArrayOf(0x03, 0, 0, 0, 18, 0)
            val buf = ByteArray(18)
            scsiCommand(cdb, buf, 18, true)
        } catch (_: Exception) {
        }
    }

    private fun initializeScsi(): Pair<Int, Long>? = synchronized(ioLock) {
        // 1. INQUIRY (36 bytes)
        try {
            val inqCdb = byteArrayOf(0x12, 0, 0, 0, 36, 0)
            val inq = ByteArray(36)
            scsiCommand(inqCdb, inq, 36, true)
        } catch (_: Exception) {
        }

        // 2. TEST UNIT READY (retry up to 6 times for Unit Attention / spin-up)
        val turCdb = byteArrayOf(0x00, 0, 0, 0, 0, 0)
        for (attempt in 0 until 6) {
            val st = try { scsiCommand(turCdb, null, 0, true) } catch (_: Exception) { 1 }
            if (st == 0) break
            requestSense()
            try { Thread.sleep(150) } catch (_: InterruptedException) {}
        }

        // 3. READ CAPACITY (10)
        val cap10Cdb = byteArrayOf(0x25, 0, 0, 0, 0, 0, 0, 0, 0, 0)
        val cap10 = ByteArray(8)
        var st = scsiCommand(cap10Cdb, cap10, 8, true)
        if (st != 0) {
            requestSense()
            st = scsiCommand(cap10Cdb, cap10, 8, true)
        }
        if (st != 0) return null

        val bb10 = ByteBuffer.wrap(cap10).order(ByteOrder.BIG_ENDIAN)
        val lastLba10 = bb10.int.toLong() and 0xFFFFFFFFL
        val blkSize10 = bb10.int

        // If disk > 2 TB (lastLba == 0xFFFFFFFF), issue READ CAPACITY (16)
        if (lastLba10 == 0xFFFFFFFFL) {
            val cap16Cdb = ByteArray(16)
            cap16Cdb[0] = 0x9E.toByte()
            cap16Cdb[1] = 0x10.toByte()
            cap16Cdb[13] = 32.toByte()
            val cap16 = ByteArray(32)
            if (scsiCommand(cap16Cdb, cap16, 32, true) == 0) {
                val bb16 = ByteBuffer.wrap(cap16).order(ByteOrder.BIG_ENDIAN)
                val lastLba16 = bb16.long
                val blkSize16 = bb16.int
                if (blkSize16 in listOf(512, 1024, 2048, 4096) && lastLba16 > 0L) {
                    return blkSize16 to (lastLba16 + 1L)
                }
            }
        }
        if (blkSize10 !in listOf(512, 1024, 2048, 4096)) return null
        return blkSize10 to (lastLba10 + 1L)
    }

    private fun readBlocksRaw(startLba: Long, numBlocks: Int, dest: ByteArray): Boolean {
        val byteLen = numBlocks * blockSize
        for (attempt in 0 until 2) {
            val st = try {
                if (startLba <= 0xFFFFFFFFL && numBlocks <= 0xFFFF) {
                    val cdb = ByteArray(10)
                    val bb = ByteBuffer.wrap(cdb).order(ByteOrder.BIG_ENDIAN)
                    bb.put(0x28.toByte()) // READ (10)
                    bb.put(0.toByte())
                    bb.putInt(startLba.toInt())
                    bb.put(0.toByte())
                    bb.putShort(numBlocks.toShort())
                    bb.put(0.toByte())
                    scsiCommand(cdb, dest, byteLen, true)
                } else {
                    val cdb = ByteArray(16)
                    val bb = ByteBuffer.wrap(cdb).order(ByteOrder.BIG_ENDIAN)
                    bb.put(0x88.toByte()) // READ (16)
                    bb.put(0.toByte())
                    bb.putLong(startLba)
                    bb.putInt(numBlocks)
                    bb.put(0.toByte())
                    bb.put(0.toByte())
                    scsiCommand(cdb, dest, byteLen, true)
                }
            } catch (e: Exception) {
                Log.w(TAG, "SCSI READ failed at LBA $startLba (attempt $attempt): ${e.message}")
                1
            }
            if (st == 0) return true
            requestSense()
        }
        return false
    }

    private fun readCacheChunk(chunkIdx: Long): ByteArray? {
        cache[chunkIdx]?.let { return it }
        if (closed) return null
        val blocksPerChunk = (CACHE_CHUNK_SIZE / blockSize).coerceAtLeast(1)
        val startLba = chunkIdx * blocksPerChunk.toLong()
        if (startLba >= blockCount) return null
        val availBlocks = min(blocksPerChunk.toLong(), blockCount - startLba).toInt()
        if (availBlocks <= 0) return null
        val buf = ByteArray(availBlocks * blockSize)
        if (!readBlocksRaw(startLba, availBlocks, buf)) return null
        cache[chunkIdx] = buf
        return buf
    }

    override fun readBytes(byteOffset: Long, dest: ByteArray, destOffset: Int, length: Int): Int {
        if (closed || byteOffset < 0L || length <= 0) return 0
        val totalDiskBytes = blockCount * blockSize.toLong()
        if (byteOffset >= totalDiskBytes) return 0
        val toRead = min(length.toLong(), totalDiskBytes - byteOffset).toInt()
        val blocksPerChunk = (CACHE_CHUNK_SIZE / blockSize).coerceAtLeast(1)
        val chunkByteSize = blocksPerChunk.toLong() * blockSize.toLong()

        synchronized(ioLock) {
            var remaining = toRead
            var curOff = byteOffset
            var outPos = destOffset
            while (remaining > 0 && !closed) {
                val chunkIdx = curOff / chunkByteSize
                val inChunk = (curOff % chunkByteSize).toInt()
                val chunk = readCacheChunk(chunkIdx) ?: break
                if (inChunk >= chunk.size) break
                val copyLen = min(remaining, chunk.size - inChunk)
                System.arraycopy(chunk, inChunk, dest, outPos, copyLen)
                remaining -= copyLen
                curOff += copyLen
                outPos += copyLen
            }
            return outPos - destOffset
        }
    }

    fun close() {
        synchronized(ioLock) {
            if (closed) return
            closed = true
            cache.clear()
            try { connection.releaseInterface(usbInterface) } catch (_: Exception) {}
            try { connection.close() } catch (_: Exception) {}
        }
    }
}

/**
 * Manages BOTH OS-mounted removable USB storage (Pico, Android XR) AND user-space Android USB Host
 * Mass Storage drives (Meta Quest 3 + fallback on any Android headset), including ExoPlayer streaming.
 */
class UsbOtgManager(
    private val activityProvider: () -> Activity?,
    private val onVolumesChanged: (String) -> Unit
) {
    companion object {
        private const val TAG = "UsbOtgManager"
        private const val ACTION_USB_PERMISSION = "com.pwplayer.vr.USB_PERMISSION"
        private const val MAX_SUB_BYTES = 4 * 1024 * 1024

        private val VIDEO_EXTENSIONS = setOf("mp4", "mkv", "webm", "mov", "m4v", "avi", "ts")
        private val IMAGE_EXTENSIONS = setOf("jpg", "jpeg", "png", "heic", "heif")
        private val SUBTITLE_EXTENSIONS = setOf("srt", "vtt", "ass", "ssa")
        private val AUTO_SUB_PRIORITY = listOf("srt", "ass", "vtt", "ssa")

        fun isUsbUri(pathOrUri: String): Boolean =
            pathOrUri.trim().startsWith("usb://", ignoreCase = true)

        fun buildUsbUri(volId: String, relPath: String): String {
            val clean = BinUtil.normPath(relPath)
            if (clean.isEmpty()) return "usb://$volId"
            val encoded = clean.split("/").joinToString("/") { Uri.encode(it) }
            return "usb://$volId/$encoded"
        }

        fun parseUsbUri(uriStr: String): Pair<String, String>? {
            val trimmed = uriStr.trim()
            if (!trimmed.startsWith("usb://", ignoreCase = true)) return null
            val rest = trimmed.substring(6)
            val slash = rest.indexOf('/')
            return if (slash < 0) {
                rest to ""
            } else {
                val volId = rest.substring(0, slash)
                val rawPath = rest.substring(slash + 1)
                val decoded = rawPath.split("/").filter { it.isNotEmpty() }.joinToString("/") { Uri.decode(it) }
                volId to decoded
            }
        }
    }

    private data class MountedUsbVolume(
        val id: String,
        val deviceId: Int,
        val deviceName: String,
        val productName: String,
        val blockDevice: UsbBlockDevice,
        val fs: OtgFilesystem
    )

    private data class PendingUsbDevice(
        val deviceId: Int,
        val deviceName: String,
        val productName: String
    )

    data class OsRemovableVolume(
        val id: String,
        val label: String,
        val rootDir: File
    )

    private val lock = Any()
    private val mountedVolumes = LinkedHashMap<String, MountedUsbVolume>()
    private val openedBlockDevices = HashMap<Int, UsbBlockDevice>()
    private val pendingDevices = LinkedHashMap<Int, PendingUsbDevice>()
    private val ejectedDeviceIds = HashSet<Int>()
    private val osRemovableVolumes = ArrayList<OsRemovableVolume>()
    private var receiverRegistered = false
    private var registeredContext: Context? = null

    private val usbReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            when (intent.action) {
                ACTION_USB_PERMISSION -> {
                    val device = getParcelableDevice(intent)
                    val granted = intent.getBooleanExtra(UsbManager.EXTRA_PERMISSION_GRANTED, false)
                    Log.i(TAG, "USB permission result: granted=$granted device=${device?.deviceName}")
                    if (granted && device != null) {
                        synchronized(lock) { ejectedDeviceIds.remove(device.deviceId) }
                        mountUsbDeviceAsync(device)
                    } else {
                        emitVolumesChanged()
                    }
                }
                UsbManager.ACTION_USB_DEVICE_ATTACHED -> {
                    val device = getParcelableDevice(intent)
                    Log.i(TAG, "USB device attached: ${device?.deviceName}")
                    if (device != null && isMassStorageDevice(device)) {
                        synchronized(lock) { ejectedDeviceIds.remove(device.deviceId) }
                        // Small delay so Android OS / Pico / Android XR has a chance to mount via vold first
                        Thread({
                            try { Thread.sleep(600) } catch (_: InterruptedException) {}
                            scanAllDevices(autoRequestPermission = true)
                        }, "UsbAttachWorker").start()
                    }
                }
                UsbManager.ACTION_USB_DEVICE_DETACHED -> {
                    val device = getParcelableDevice(intent)
                    Log.i(TAG, "USB device detached: ${device?.deviceName}")
                    if (device != null) {
                        synchronized(lock) { ejectedDeviceIds.remove(device.deviceId) }
                        unmountDeviceId(device.deviceId)
                    }
                    Thread({
                        try { Thread.sleep(300) } catch (_: InterruptedException) {}
                        refreshOsRemovableVolumes()
                        emitVolumesChanged()
                    }, "UsbDetachWorker").start()
                }
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun getParcelableDevice(intent: Intent): UsbDevice? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(UsbManager.EXTRA_DEVICE, UsbDevice::class.java)
        } else {
            intent.getParcelableExtra(UsbManager.EXTRA_DEVICE)
        }
    }

    fun start() {
        val act = activityProvider() ?: return
        synchronized(lock) {
            if (!receiverRegistered) {
                val filter = IntentFilter().apply {
                    addAction(ACTION_USB_PERMISSION)
                    addAction(UsbManager.ACTION_USB_DEVICE_ATTACHED)
                    addAction(UsbManager.ACTION_USB_DEVICE_DETACHED)
                }
                try {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        act.applicationContext.registerReceiver(
                            usbReceiver,
                            filter,
                            Context.RECEIVER_NOT_EXPORTED
                        )
                    } else {
                        @Suppress("UnspecifiedRegisterReceiverFlag")
                        act.applicationContext.registerReceiver(usbReceiver, filter)
                    }
                    receiverRegistered = true
                    registeredContext = act.applicationContext
                } catch (e: Exception) {
                    Log.w(TAG, "Failed to register USB receiver: ${e.message}")
                }
            }
        }
        Thread({
            scanAllDevices(autoRequestPermission = false)
        }, "UsbInitScanWorker").start()
    }

    fun shutdown() {
        synchronized(lock) {
            if (receiverRegistered) {
                try { registeredContext?.unregisterReceiver(usbReceiver) } catch (_: Exception) {}
                receiverRegistered = false
                registeredContext = null
            }
            for (bd in openedBlockDevices.values) {
                bd.close()
            }
            openedBlockDevices.clear()
            mountedVolumes.clear()
            pendingDevices.clear()
        }
    }

    private fun isMassStorageDevice(device: UsbDevice): Boolean {
        for (i in 0 until device.interfaceCount) {
            val intf = device.getInterface(i)
            if (intf.interfaceClass == UsbConstants.USB_CLASS_MASS_STORAGE && intf.interfaceProtocol == 0x50) {
                return true
            }
        }
        return false
    }

    private fun refreshOsRemovableVolumes() {
        val act = activityProvider() ?: return
        val found = ArrayList<OsRemovableVolume>()
        val seenPaths = HashSet<String>()
        try {
            val sm = act.getSystemService(Context.STORAGE_SERVICE) as? StorageManager
            if (sm != null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                for (sv in sm.storageVolumes) {
                    if (!sv.isRemovable || sv.isPrimary) continue
                    if (sv.state != Environment.MEDIA_MOUNTED && sv.state != Environment.MEDIA_MOUNTED_READ_ONLY) continue
                    val dir: File? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                        sv.directory
                    } else {
                        try {
                            val m = sv.javaClass.getMethod("getPathFile")
                            m.invoke(sv) as? File
                        } catch (_: Exception) { null }
                    }
                    if (dir != null && dir.exists() && dir.isDirectory) {
                        val canon = try { dir.canonicalPath.trimEnd('/') } catch (_: Exception) { dir.absolutePath.trimEnd('/') }
                        if (seenPaths.add(canon)) {
                            val label = try { sv.getDescription(act) } catch (_: Exception) { null }
                                ?.takeIf { it.isNotBlank() } ?: dir.name
                            found.add(OsRemovableVolume("os_${sv.uuid ?: dir.name}", label, File(canon)))
                        }
                    }
                }
            }
        } catch (e: Exception) {
            Log.w(TAG, "StorageManager scan failed: ${e.message}")
        }
        synchronized(lock) {
            osRemovableVolumes.clear()
            osRemovableVolumes.addAll(found)
        }
    }

    fun getOsRemovableRoots(): List<OsRemovableVolume> = synchronized(lock) {
        osRemovableVolumes.toList()
    }

    fun scanAllDevices(autoRequestPermission: Boolean) {
        val act = activityProvider() ?: return
        refreshOsRemovableVolumes()

        val hasOsRemovable = synchronized(lock) { osRemovableVolumes.isNotEmpty() }
        val usbMgr = act.getSystemService(Context.USB_SERVICE) as? UsbManager
        if (usbMgr == null) {
            emitVolumesChanged()
            return
        }

        val currentDevices = try {
            usbMgr.deviceList.values.filter { isMassStorageDevice(it) }
        } catch (e: Exception) {
            Log.w(TAG, "UsbManager.deviceList failed: ${e.message}")
            emptyList()
        }

        val presentIds = currentDevices.map { it.deviceId }.toSet()
        synchronized(lock) {
            // Unmount any detached devices
            val staleIds = openedBlockDevices.keys.filter { it !in presentIds }
            for (sid in staleIds) {
                unmountDeviceIdLocked(sid)
            }
            pendingDevices.keys.retainAll(presentIds)
        }

        // If Android OS already mounted removable storage natively (e.g. Pico / Android XR),
        // don't hijack the USB interface with user-space SCSI unless the user explicitly asks.
        if (!hasOsRemovable) {
            for (dev in currentDevices) {
                val skipOrMounted = synchronized(lock) {
                    (dev.deviceId in ejectedDeviceIds) || openedBlockDevices.containsKey(dev.deviceId)
                }
                if (skipOrMounted) continue
                if (usbMgr.hasPermission(dev)) {
                    mountUsbDeviceSync(usbMgr, dev)
                } else {
                    val pName = (dev.productName ?: dev.manufacturerName ?: "USB Drive").trim().ifEmpty { "USB Drive" }
                    synchronized(lock) {
                        pendingDevices[dev.deviceId] = PendingUsbDevice(dev.deviceId, dev.deviceName, pName)
                    }
                    if (autoRequestPermission) {
                        requestPermissionForDevice(act, usbMgr, dev)
                    }
                }
            }
        }
        emitVolumesChanged()
    }

    fun requestUsbPermission(deviceId: Int) {
        val act = activityProvider() ?: return
        val usbMgr = act.getSystemService(Context.USB_SERVICE) as? UsbManager ?: return
        val target = usbMgr.deviceList.values.firstOrNull {
            isMassStorageDevice(it) && (deviceId <= 0 || it.deviceId == deviceId)
        }
        if (target == null) {
            Thread({ scanAllDevices(autoRequestPermission = false) }, "UsbRescanWorker").start()
            return
        }
        synchronized(lock) { ejectedDeviceIds.remove(target.deviceId) }
        if (usbMgr.hasPermission(target)) {
            mountUsbDeviceAsync(target)
        } else {
            requestPermissionForDevice(act, usbMgr, target)
        }
    }

    private fun requestPermissionForDevice(act: Activity, usbMgr: UsbManager, device: UsbDevice) {
        try {
            val permIntent = Intent(ACTION_USB_PERMISSION).apply {
                setPackage(act.packageName)
            }
            val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                PendingIntent.FLAG_MUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
            } else {
                PendingIntent.FLAG_UPDATE_CURRENT
            }
            val pi = PendingIntent.getBroadcast(act.applicationContext, device.deviceId, permIntent, flags)
            usbMgr.requestPermission(device, pi)
        } catch (e: Exception) {
            Log.e(TAG, "requestPermission failed: ${e.message}", e)
        }
    }

    private fun mountUsbDeviceAsync(device: UsbDevice) {
        val act = activityProvider() ?: return
        val usbMgr = act.getSystemService(Context.USB_SERVICE) as? UsbManager ?: return
        Thread({
            mountUsbDeviceSync(usbMgr, device)
            emitVolumesChanged()
        }, "UsbMountWorker").start()
    }

    private fun mountUsbDeviceSync(usbMgr: UsbManager, device: UsbDevice) {
        synchronized(lock) {
            if (openedBlockDevices.containsKey(device.deviceId)) return
        }
        val blockDev = UsbBlockDevice.open(usbMgr, device) ?: run {
            Log.w(TAG, "Failed to open USB block device ${device.deviceName}")
            return
        }
        val filesystems = try {
            PartitionTableParser.discoverFilesystems(blockDev)
        } catch (e: Exception) {
            Log.e(TAG, "Partition discovery failed: ${e.message}", e)
            emptyList()
        }
        if (filesystems.isEmpty()) {
            Log.w(TAG, "No supported exFAT/FAT32/NTFS partitions on ${device.deviceName}")
            blockDev.close()
            return
        }
        val prodName = (device.productName ?: device.manufacturerName ?: "USB Drive").trim().ifEmpty { "USB Drive" }
        synchronized(lock) {
            openedBlockDevices[device.deviceId] = blockDev
            pendingDevices.remove(device.deviceId)
            filesystems.forEachIndexed { idx, fs ->
                val volId = "u${device.deviceId}_p$idx"
                mountedVolumes[volId] = MountedUsbVolume(volId, device.deviceId, device.deviceName, prodName, blockDev, fs)
                Log.i(TAG, "Mounted USB OTG volume $volId: label='${fs.volumeLabel}' fs=${fs.fsType}")
            }
        }
    }

    private fun unmountDeviceId(deviceId: Int) {
        synchronized(lock) {
            unmountDeviceIdLocked(deviceId)
        }
    }

    private fun unmountDeviceIdLocked(deviceId: Int) {
        val toRemove = mountedVolumes.values.filter { it.deviceId == deviceId }.map { it.id }
        for (id in toRemove) {
            mountedVolumes.remove(id)
        }
        openedBlockDevices.remove(deviceId)?.close()
        pendingDevices.remove(deviceId)
    }

    fun ejectVolume(volId: String) {
        synchronized(lock) {
            val vol = mountedVolumes[volId] ?: return
            ejectedDeviceIds.add(vol.deviceId)
            unmountDeviceIdLocked(vol.deviceId)
        }
        emitVolumesChanged()
    }

    fun getStorageVolumesJson(): String {
        val arr = JSONArray()
        val extRoot = Environment.getExternalStorageDirectory()
        arr.put(JSONObject().apply {
            put("id", "internal")
            put("label", "Internal")
            put("fs_type", "")
            put("root_path", extRoot.absolutePath)
            put("is_usb", false)
            put("read_only", false)
            put("needs_permission", false)
            put("device_id", 0)
        })

        synchronized(lock) {
            for (ov in osRemovableVolumes) {
                arr.put(JSONObject().apply {
                    put("id", ov.id)
                    put("label", ov.label)
                    put("fs_type", "USB")
                    put("root_path", ov.rootDir.absolutePath)
                    put("is_usb", true)
                    put("read_only", false)
                    put("needs_permission", false)
                    put("device_id", 0)
                })
            }
            for (mv in mountedVolumes.values) {
                val lbl = mv.fs.volumeLabel.takeIf { it.isNotBlank() && it != "USB Drive" } ?: mv.productName
                arr.put(JSONObject().apply {
                    put("id", mv.id)
                    put("label", lbl)
                    put("fs_type", mv.fs.fsType)
                    put("root_path", buildUsbUri(mv.id, ""))
                    put("is_usb", true)
                    put("read_only", true)
                    put("needs_permission", false)
                    put("device_id", mv.deviceId)
                })
            }
            for (pd in pendingDevices.values) {
                arr.put(JSONObject().apply {
                    put("id", "pending_${pd.deviceId}")
                    put("label", pd.productName)
                    put("fs_type", "USB")
                    put("root_path", "")
                    put("is_usb", true)
                    put("read_only", true)
                    put("needs_permission", true)
                    put("device_id", pd.deviceId)
                })
            }
        }
        return arr.toString()
    }

    private fun emitVolumesChanged() {
        onVolumesChanged(getStorageVolumesJson())
    }

    private fun resolveVolume(volId: String): MountedUsbVolume? = synchronized(lock) {
        mountedVolumes[volId]
    }

    fun listDirectoryJson(usbDirUri: String): String {
        val parsed = parseUsbUri(usbDirUri)
        if (parsed == null) {
            return JSONObject().put("ok", false).put("error", "Invalid USB path").toString()
        }
        val (volId, relDir) = parsed
        val vol = resolveVolume(volId)
        if (vol == null) {
            return JSONObject().put("ok", false).put("error", "USB drive disconnected").toString()
        }
        val entries = vol.fs.listDir(relDir)
        val subStems = HashSet<String>()
        for (e in entries) {
            if (!e.isDir) {
                val ext = e.name.substringAfterLast('.', "").lowercase(Locale.US)
                if (ext in SUBTITLE_EXTENSIONS) {
                    subStems.add(e.name.substringBeforeLast('.', e.name).lowercase(Locale.US))
                }
            }
        }

        val dirs = ArrayList<JSONObject>()
        val files = ArrayList<JSONObject>()
        for (e in entries) {
            if (e.isDir) {
                dirs.add(JSONObject().apply {
                    put("name", e.name)
                    put("path", buildUsbUri(volId, e.path))
                    put("is_dir", true)
                    put("size", 0L)
                    put("mtime", e.mtimeSec)
                })
            } else {
                val ext = e.name.substringAfterLast('.', "").lowercase(Locale.US)
                if (ext in VIDEO_EXTENSIONS || ext in IMAGE_EXTENSIONS) {
                    val uri = buildUsbUri(volId, e.path)
                    val isImg = ext in IMAGE_EXTENSIONS
                    val stem = e.name.substringBeforeLast('.', e.name).lowercase(Locale.US)
                    files.add(JSONObject().apply {
                        put("name", e.name)
                        put("uri", uri)
                        put("path", uri)
                        put("file_path", uri)
                        put("folder", relDir)
                        put("is_dir", false)
                        put("is_image", isImg)
                        put("has_sub", !isImg && subStems.contains(stem))
                        put("size", e.size)
                        put("mtime", e.mtimeSec)
                    })
                }
            }
        }
        dirs.sortBy { it.optString("name").lowercase(Locale.US) }
        files.sortBy { it.optString("name").lowercase(Locale.US) }

        val items = JSONArray()
        dirs.forEach { items.put(it) }
        files.forEach { items.put(it) }

        val volLabel = vol.fs.volumeLabel.takeIf { it.isNotBlank() && it != "USB Drive" } ?: vol.productName
        val displayDir = if (relDir.isEmpty()) "USB ($volLabel) [${vol.fs.fsType}]" else "USB ($volLabel)/$relDir"
        val parentDir = if (relDir.isEmpty()) "" else buildUsbUri(volId, relDir.substringBeforeLast('/', ""))

        return JSONObject().apply {
            put("ok", true)
            put("dir", buildUsbUri(volId, relDir))
            put("display_dir", displayDir)
            put("parent", parentDir)
            put("read_only", true)
            put("items", items)
        }.toString()
    }

    fun searchDirectoryJson(usbDirUri: String, query: String, includeImages: Boolean): String {
        val parsed = parseUsbUri(usbDirUri) ?: return JSONObject().put("ok", false).put("source", "local").put("error", "Invalid USB path").toString()
        val (volId, baseRel) = parsed
        val vol = resolveVolume(volId) ?: return JSONObject().put("ok", false).put("source", "local").put("error", "USB drive disconnected").toString()
        val qLower = query.trim().lowercase(Locale.US)
        if (qLower.isEmpty()) {
            return JSONObject().put("ok", true).put("source", "local").put("query", query).put("items", JSONArray()).put("truncated", false).toString()
        }

        val volLabel = vol.fs.volumeLabel.takeIf { it.isNotBlank() && it != "USB Drive" } ?: vol.productName
        val matches = ArrayList<JSONObject>()
        val maxResults = 200
        val maxDepth = 8
        var truncated = false

        fun walk(curRel: String, relFromBase: String, depth: Int) {
            if (matches.size >= maxResults) { truncated = true; return }
            val children = try { vol.fs.listDir(curRel) } catch (_: Exception) { return }
            val subDirs = ArrayList<Pair<String, String>>()
            for (e in children) {
                if (e.isDir) {
                    if (depth < maxDepth) {
                        val nextRelFromBase = if (relFromBase.isEmpty()) e.name else "$relFromBase/${e.name}"
                        subDirs.add(e.path to nextRelFromBase)
                    }
                } else {
                    val ext = e.name.substringAfterLast('.', "").lowercase(Locale.US)
                    val isImg = ext in IMAGE_EXTENSIONS
                    val isVid = ext in VIDEO_EXTENSIONS
                    if ((isVid || (includeImages && isImg)) && e.name.lowercase(Locale.US).contains(qLower)) {
                        val uri = buildUsbUri(volId, e.path)
                        val parentRel = e.path.substringBeforeLast('/', "")
                        val parentUri = buildUsbUri(volId, parentRel)
                        val dispDir = if (parentRel.isEmpty()) "USB ($volLabel)" else "USB ($volLabel)/$parentRel"
                        matches.add(JSONObject().apply {
                            put("name", e.name)
                            put("path", uri)
                            put("uri", uri)
                            put("file_path", uri)
                            put("dir", parentUri)
                            put("display_dir", dispDir)
                            put("rel_folder", relFromBase)
                            put("is_image", isImg)
                            put("size", e.size)
                        })
                        if (matches.size >= maxResults) { truncated = true; return }
                    }
                }
            }
            for ((subPath, subRel) in subDirs) {
                if (matches.size >= maxResults) { truncated = true; break }
                walk(subPath, subRel, depth + 1)
            }
        }

        walk(baseRel, "", 0)
        matches.sortBy { it.optString("name").lowercase(Locale.US) }
        val arr = JSONArray()
        matches.forEach { arr.put(it) }
        return JSONObject().apply {
            put("ok", true)
            put("source", "local")
            put("query", query)
            put("items", arr)
            put("truncated", truncated)
        }.toString()
    }

    fun readFileBytes(usbUri: String, maxBytes: Int): ByteArray {
        val (volId, relPath) = parseUsbUri(usbUri) ?: throw IOException("Invalid USB URI")
        val vol = resolveVolume(volId) ?: throw IOException("USB drive disconnected")
        val entry = vol.fs.findEntry(relPath) ?: throw IOException("USB file not found: $relPath")
        val limit = min(entry.size, maxBytes.toLong()).toInt().coerceAtLeast(0)
        val out = ByteArrayOutputStream(limit)
        val buf = ByteArray(65536)
        var off = 0L
        while (off < limit) {
            val want = min(buf.size.toLong(), limit.toLong() - off).toInt()
            val r = vol.fs.readFile(entry, off, buf, 0, want)
            if (r <= 0) break
            out.write(buf, 0, r)
            off += r
        }
        return out.toByteArray()
    }

    fun copyFileTo(usbUri: String, destFile: File) {
        val (volId, relPath) = parseUsbUri(usbUri) ?: throw IOException("Invalid USB URI")
        val vol = resolveVolume(volId) ?: throw IOException("USB drive disconnected")
        val entry = vol.fs.findEntry(relPath) ?: throw IOException("USB file not found: $relPath")
        FileOutputStream(destFile).use { fos ->
            val buf = ByteArray(65536)
            var off = 0L
            while (off < entry.size) {
                val want = min(buf.size.toLong(), entry.size - off).toInt()
                val r = vol.fs.readFile(entry, off, buf, 0, want)
                if (r <= 0) break
                fos.write(buf, 0, r)
                off += r
            }
        }
    }

    fun listSubtitlesForVideo(videoUsbUri: String): List<Triple<String, String, Long>> {
        val (volId, relPath) = parseUsbUri(videoUsbUri) ?: return emptyList()
        val vol = resolveVolume(volId) ?: return emptyList()
        val parentRel = relPath.substringBeforeLast('/', "")
        return vol.fs.listDir(parentRel)
            .filter { !it.isDir && it.name.substringAfterLast('.', "").lowercase(Locale.US) in SUBTITLE_EXTENSIONS }
            .sortedBy { it.name.lowercase(Locale.US) }
            .map { Triple(it.name, buildUsbUri(volId, it.path), it.size) }
    }

    fun findAndReadAutoSubtitle(videoUsbUri: String): Pair<String, String>? {
        val (volId, relPath) = parseUsbUri(videoUsbUri) ?: return null
        val vol = resolveVolume(volId) ?: return null
        val fileName = relPath.substringAfterLast('/')
        val baseStem = fileName.substringBeforeLast('.', fileName)
        val subs = listSubtitlesForVideo(videoUsbUri)
        if (subs.isEmpty()) return null
        for (ext in AUTO_SUB_PRIORITY) {
            val want = "$baseStem.$ext"
            val hit = subs.firstOrNull { it.first.equals(want, ignoreCase = true) }
            if (hit != null) {
                val bytes = readFileBytes(hit.second, MAX_SUB_BYTES)
                return hit.first to String(bytes, Charsets.UTF_8)
            }
        }
        return null
    }

    fun createDataSourceFactory(): DataSource.Factory = DataSource.Factory {
        UsbOtgDataSource()
    }

    private inner class UsbOtgDataSource : BaseDataSource(/* isNetwork= */ false) {
        private var currentUri: Uri? = null
        private var activeFs: OtgFilesystem? = null
        private var activeEntry: OtgFsEntry? = null
        private var readPos: Long = 0L
        private var bytesRemaining: Long = 0L
        private var opened = false

        override fun open(dataSpec: DataSpec): Long {
            transferInitializing(dataSpec)
            val uriStr = dataSpec.uri.toString()
            val (volId, relPath) = parseUsbUri(uriStr)
                ?: throw IOException("Invalid USB URI: $uriStr")
            val vol = resolveVolume(volId)
                ?: throw IOException("USB drive disconnected")
            val entry = vol.fs.findEntry(relPath)
                ?: throw IOException("USB file not found: $relPath")
            if (entry.isDir) {
                throw IOException("Cannot stream USB directory: $relPath")
            }
            if (dataSpec.position > entry.size) {
                throw IOException("Seek position beyond EOF")
            }
            currentUri = dataSpec.uri
            activeFs = vol.fs
            activeEntry = entry
            readPos = dataSpec.position
            val avail = entry.size - readPos
            bytesRemaining = if (dataSpec.length != C.LENGTH_UNSET.toLong()) {
                min(avail, dataSpec.length)
            } else {
                avail
            }
            opened = true
            transferStarted(dataSpec)
            return bytesRemaining
        }

        override fun read(buffer: ByteArray, offset: Int, length: Int): Int {
            if (length == 0) return 0
            if (bytesRemaining == 0L) return C.RESULT_END_OF_INPUT
            val fs = activeFs ?: return C.RESULT_END_OF_INPUT
            val entry = activeEntry ?: return C.RESULT_END_OF_INPUT
            val toRead = min(length.toLong(), bytesRemaining).toInt()
            val r = fs.readFile(entry, readPos, buffer, offset, toRead)
            if (r <= 0) return C.RESULT_END_OF_INPUT
            readPos += r
            bytesRemaining -= r
            bytesTransferred(r)
            return r
        }

        override fun getUri(): Uri? = currentUri

        override fun close() {
            currentUri = null
            activeFs = null
            activeEntry = null
            if (opened) {
                opened = false
                transferEnded()
            }
        }
    }
}

package com.pwplayer.exo

import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.Calendar
import java.util.Locale
import java.util.TimeZone
import kotlin.math.min

/**
 * Pure-Kotlin read-only block reader & filesystem parsers (MBR/GPT + exFAT + FAT32 + NTFS)
 * for Android USB Host (OTG) mass storage drives on Meta Quest 3, Pico, and Android XR.
 */
interface BlockReader {
    val blockSize: Int
    val blockCount: Long
    fun readBytes(byteOffset: Long, dest: ByteArray, destOffset: Int, length: Int): Int
}

data class OtgFsEntry(
    val name: String,
    val path: String, // normalized relative path without leading/trailing slash
    val isDir: Boolean,
    val size: Long,
    val mtimeSec: Long
)

interface OtgFilesystem {
    val fsType: String
    val volumeLabel: String
    val totalBytes: Long
    fun listDir(dirPath: String): List<OtgFsEntry>
    fun findEntry(filePath: String): OtgFsEntry?
    fun readFile(entry: OtgFsEntry, offset: Long, dest: ByteArray, destOffset: Int, length: Int): Int
}

internal object BinUtil {
    fun u8(b: ByteArray, off: Int): Int = b[off].toInt() and 0xFF
    fun u16(b: ByteArray, off: Int): Int =
        (b[off].toInt() and 0xFF) or ((b[off + 1].toInt() and 0xFF) shl 8)
    fun u32(b: ByteArray, off: Int): Long =
        (b[off].toLong() and 0xFFL) or
        ((b[off + 1].toLong() and 0xFFL) shl 8) or
        ((b[off + 2].toLong() and 0xFFL) shl 16) or
        ((b[off + 3].toLong() and 0xFFL) shl 24)
    fun u64(b: ByteArray, off: Int): Long =
        u32(b, off) or (u32(b, off + 4) shl 32)
    fun s16(b: ByteArray, off: Int): Int = u16(b, off).toShort().toInt()
    fun ascii(b: ByteArray, off: Int, len: Int): String {
        val sb = StringBuilder(len)
        for (i in 0 until len) {
            val c = b[off + i].toInt() and 0xFF
            if (c == 0) break
            sb.append(c.toChar())
        }
        return sb.toString()
    }
    fun utf16Le(b: ByteArray, off: Int, charCount: Int): String {
        val sb = StringBuilder(charCount)
        for (i in 0 until charCount) {
            val pos = off + i * 2
            if (pos + 1 >= b.size) break
            val ch = u16(b, pos)
            if (ch == 0 || ch == 0xFFFF) break
            sb.append(ch.toChar())
        }
        return sb.toString()
    }
    fun dosDateTimeToEpochSec(date: Int, time: Int): Long {
        if (date == 0) return 0L
        val year = 1980 + ((date shr 9) and 0x7F)
        val month = ((date shr 5) and 0x0F).coerceIn(1, 12) - 1
        val day = (date and 0x1F).coerceIn(1, 31)
        val hour = ((time shr 11) and 0x1F).coerceIn(0, 23)
        val minute = ((time shr 5) and 0x3F).coerceIn(0, 59)
        val second = ((time and 0x1F) * 2).coerceIn(0, 59)
        val cal = Calendar.getInstance(TimeZone.getTimeZone("UTC"))
        cal.set(year, month, day, hour, minute, second)
        cal.set(Calendar.MILLISECOND, 0)
        return cal.timeInMillis / 1000L
    }
    fun filetimeToEpochSec(filetime: Long): Long {
        if (filetime <= 0L) return 0L
        // Windows FILETIME: 100-ns intervals since 1601-01-01; Unix epoch offset is 11644473600s
        val sec = filetime / 10_000_000L - 11644473600L
        return if (sec > 0L) sec else 0L
    }
    fun normPath(path: String): String =
        path.replace('\\', '/').trim().trim('/')
}

data class PartitionInfo(val startByte: Long, val lengthBytes: Long)

object PartitionTableParser {
    fun discoverFilesystems(reader: BlockReader): List<OtgFilesystem> {
        val result = mutableListOf<OtgFilesystem>()
        val sectorSize = reader.blockSize.coerceAtLeast(512)
        val totalBytes = reader.blockCount * sectorSize.toLong()

        // 1. Check superfloppy (filesystem directly at LBA 0, common on USB flash drives)
        tryOpenFilesystem(reader, 0L, totalBytes)?.let {
            result.add(it)
            return result
        }

        // 2. Read LBA 0 (MBR / Protective MBR)
        val mbr = ByteArray(512)
        if (reader.readBytes(0L, mbr, 0, 512) < 512) return result
        if (BinUtil.u16(mbr, 510) != 0xAA55) return result

        val partitions = mutableListOf<PartitionInfo>()
        var hasGpt = false
        for (i in 0 until 4) {
            val off = 446 + i * 16
            val pType = BinUtil.u8(mbr, off + 4)
            if (pType == 0xEE) {
                hasGpt = true
                break
            }
        }

        if (hasGpt) {
            parseGpt(reader, sectorSize, partitions)
        }
        if (partitions.isEmpty()) {
            parseMbr(reader, mbr, sectorSize, partitions)
        }

        for (part in partitions) {
            if (part.startByte < 0L || part.lengthBytes <= 0L) continue
            tryOpenFilesystem(reader, part.startByte, part.lengthBytes)?.let {
                result.add(it)
            }
        }
        return result
    }

    private fun parseGpt(reader: BlockReader, sectorSize: Int, out: MutableList<PartitionInfo>) {
        val hdr = ByteArray(sectorSize)
        if (reader.readBytes(sectorSize.toLong(), hdr, 0, sectorSize) < 92) return
        if (BinUtil.ascii(hdr, 0, 8) != "EFI PART") return
        val entriesLba = BinUtil.u64(hdr, 72)
        val numEntries = BinUtil.u32(hdr, 80).toInt().coerceIn(0, 256)
        val entrySize = BinUtil.u32(hdr, 84).toInt().coerceIn(128, 512)
        if (numEntries == 0) return

        val tableBytes = numEntries * entrySize
        val table = ByteArray(tableBytes)
        val read = reader.readBytes(entriesLba * sectorSize.toLong(), table, 0, tableBytes)
        val count = read / entrySize
        for (i in 0 until count) {
            val off = i * entrySize
            // Non-zero type GUID means active partition
            var nonZero = false
            for (g in 0 until 16) {
                if (table[off + g] != 0.toByte()) { nonZero = true; break }
            }
            if (!nonZero) continue
            val firstLba = BinUtil.u64(table, off + 32)
            val lastLba = BinUtil.u64(table, off + 40)
            if (firstLba > 0L && lastLba >= firstLba) {
                out.add(PartitionInfo(firstLba * sectorSize.toLong(), (lastLba - firstLba + 1L) * sectorSize.toLong()))
            }
        }
    }

    private fun parseMbr(reader: BlockReader, mbr: ByteArray, sectorSize: Int, out: MutableList<PartitionInfo>) {
        for (i in 0 until 4) {
            val off = 446 + i * 16
            val pType = BinUtil.u8(mbr, off + 4)
            val startLba = BinUtil.u32(mbr, off + 8)
            val numSectors = BinUtil.u32(mbr, off + 12)
            if (pType == 0 || numSectors == 0L) continue
            if (pType == 0x05 || pType == 0x0F) {
                parseExtendedMbr(reader, startLba, sectorSize, out)
            } else {
                out.add(PartitionInfo(startLba * sectorSize.toLong(), numSectors * sectorSize.toLong()))
            }
        }
    }

    private fun parseExtendedMbr(reader: BlockReader, extBaseLba: Long, sectorSize: Int, out: MutableList<PartitionInfo>) {
        var curLba = extBaseLba
        var guard = 0
        val ebr = ByteArray(512)
        while (guard++ < 32) {
            if (reader.readBytes(curLba * sectorSize.toLong(), ebr, 0, 512) < 512) break
            if (BinUtil.u16(ebr, 510) != 0xAA55) break
            val p1Type = BinUtil.u8(ebr, 446 + 4)
            val p1Rel = BinUtil.u32(ebr, 446 + 8)
            val p1Len = BinUtil.u32(ebr, 446 + 12)
            if (p1Type != 0 && p1Len > 0L) {
                out.add(PartitionInfo((curLba + p1Rel) * sectorSize.toLong(), p1Len * sectorSize.toLong()))
            }
            val p2Type = BinUtil.u8(ebr, 462 + 4)
            val p2Rel = BinUtil.u32(ebr, 462 + 8)
            if ((p2Type == 0x05 || p2Type == 0x0F) && p2Rel > 0L) {
                curLba = extBaseLba + p2Rel
            } else {
                break
            }
        }
    }

    fun tryOpenFilesystem(reader: BlockReader, partOffset: Long, partLen: Long): OtgFilesystem? {
        val boot = ByteArray(512)
        if (reader.readBytes(partOffset, boot, 0, 512) < 512) return null
        val oem = BinUtil.ascii(boot, 3, 8)
        if (oem == "EXFAT   ") {
            return ExFatFilesystem.tryOpen(reader, partOffset, partLen, boot)
        }
        if (oem == "NTFS    ") {
            return NtfsFilesystem.tryOpen(reader, partOffset, partLen, boot)
        }
        return Fat32Filesystem.tryOpen(reader, partOffset, partLen, boot)
    }
}

// ============================================================================
// 1. exFAT Read-Only Filesystem (Microsoft exFAT Specification)
// ============================================================================
class ExFatFilesystem private constructor(
    private val reader: BlockReader,
    private val partOffset: Long,
    override val totalBytes: Long,
    private val bytesPerSector: Int,
    private val sectorsPerCluster: Int,
    private val fatOffsetSectors: Long,
    private val clusterHeapOffsetSectors: Long,
    private val clusterCount: Long,
    private val rootCluster: Long
) : OtgFilesystem {

    override val fsType: String = "exFAT"
    override val volumeLabel: String

    private val clusterSize: Long = bytesPerSector.toLong() * sectorsPerCluster.toLong()
    private val fatStartByte: Long = partOffset + fatOffsetSectors * bytesPerSector.toLong()
    private val heapStartByte: Long = partOffset + clusterHeapOffsetSectors * bytesPerSector.toLong()

    private data class ExFatNode(
        val entry: OtgFsEntry,
        val firstCluster: Long,
        val noFatChain: Boolean,
        @Volatile var cachedChain: LongArray? = null
    )

    private val dirCache = HashMap<String, List<ExFatNode>>()

    init {
        volumeLabel = readVolumeLabel().ifEmpty { "USB Drive" }
    }

    companion object {
        fun tryOpen(reader: BlockReader, partOffset: Long, partLen: Long, boot: ByteArray): ExFatFilesystem? {
            if (BinUtil.ascii(boot, 3, 8) != "EXFAT   ") return null
            if (BinUtil.u16(boot, 510) != 0xAA55) return null
            val bpsShift = BinUtil.u8(boot, 108)
            val spcShift = BinUtil.u8(boot, 109)
            if (bpsShift < 9 || bpsShift > 12 || spcShift > 25 - bpsShift) return null
            val bps = 1 shl bpsShift
            val spc = 1 shl spcShift
            val fatOff = BinUtil.u32(boot, 80)
            val heapOff = BinUtil.u32(boot, 88)
            val clusterCnt = BinUtil.u32(boot, 92)
            val rootCl = BinUtil.u32(boot, 96)
            val volLenSectors = BinUtil.u64(boot, 72)
            if (rootCl < 2L || clusterCnt == 0L) return null
            val total = if (volLenSectors > 0L) volLenSectors * bps.toLong() else partLen
            return ExFatFilesystem(reader, partOffset, total, bps, spc, fatOff, heapOff, clusterCnt, rootCl)
        }
    }

    private fun clusterByteOffset(cluster: Long): Long =
        heapStartByte + (cluster - 2L) * clusterSize

    private fun getClusterChain(firstCluster: Long, noFatChain: Boolean, dataLength: Long): LongArray {
        if (firstCluster < 2L) return LongArray(0)
        if (noFatChain) {
            val count = ((dataLength + clusterSize - 1L) / clusterSize).toInt().coerceAtLeast(1)
            return LongArray(count) { firstCluster + it.toLong() }
        }
        val list = ArrayList<Long>(64)
        var cur = firstCluster
        val fatBuf = ByteArray(4)
        val maxClusters = ((dataLength + clusterSize - 1L) / clusterSize).coerceAtLeast(1L).coerceAtMost(clusterCount + 2L)
        var steps = 0L
        while (cur >= 2L && cur < clusterCount + 2L && steps < maxClusters + 64L) {
            list.add(cur)
            steps++
            if (reader.readBytes(fatStartByte + cur * 4L, fatBuf, 0, 4) < 4) break
            val next = BinUtil.u32(fatBuf, 0)
            if (next >= 0xFFFFFFF8L || next < 2L || next == cur) break
            cur = next
        }
        return list.toLongArray()
    }

    private fun readStreamBytes(firstCluster: Long, noFatChain: Boolean, maxBytes: Long): ByteArray {
        val chain = getClusterChain(firstCluster, noFatChain, maxBytes)
        if (chain.isEmpty()) return ByteArray(0)
        val total = min(maxBytes, chain.size.toLong() * clusterSize).toInt().coerceAtLeast(0)
        val out = ByteArray(total)
        var written = 0
        for (cl in chain) {
            if (written >= total) break
            val want = min(clusterSize, (total - written).toLong()).toInt()
            val r = reader.readBytes(clusterByteOffset(cl), out, written, want)
            if (r <= 0) break
            written += r
        }
        return if (written == out.size) out else out.copyOf(written)
    }

    private fun readVolumeLabel(): String {
        val raw = readStreamBytes(rootCluster, false, 64L * 1024L)
        var pos = 0
        while (pos + 32 <= raw.size) {
            val type = BinUtil.u8(raw, pos)
            if (type == 0x00) break
            if (type == 0x83) {
                val charCount = BinUtil.u8(raw, pos + 1).coerceAtMost(11)
                return BinUtil.utf16Le(raw, pos + 2, charCount).trim()
            }
            pos += 32
        }
        return ""
    }

    private fun parseDirectory(parentPath: String, firstCluster: Long, noFatChain: Boolean, dirByteLen: Long): List<ExFatNode> {
        val readLimit = if (dirByteLen > 0L) min(dirByteLen, 16L * 1024L * 1024L) else 4L * 1024L * 1024L
        val raw = readStreamBytes(firstCluster, noFatChain, readLimit)
        val out = ArrayList<ExFatNode>()
        var pos = 0
        while (pos + 32 <= raw.size) {
            val entryType = BinUtil.u8(raw, pos)
            if (entryType == 0x00) break
            if (entryType == 0x85) {
                val secCount = BinUtil.u8(raw, pos + 1)
                val attr = BinUtil.u16(raw, pos + 4)
                val modTimestamp = BinUtil.u32(raw, pos + 12)
                val dosTime = (modTimestamp and 0xFFFFL).toInt()
                val dosDate = ((modTimestamp shr 16) and 0xFFFFL).toInt()
                val mtime = BinUtil.dosDateTimeToEpochSec(dosDate, dosTime)
                val isDir = (attr and 0x10) != 0
                val isSystemOrHidden = (attr and 0x04) != 0

                if (secCount >= 2 && pos + (1 + secCount) * 32 <= raw.size) {
                    val streamPos = pos + 32
                    if (BinUtil.u8(raw, streamPos) == 0xC0) {
                        val genFlags = BinUtil.u8(raw, streamPos + 1)
                        val entryNoFatChain = (genFlags and 0x02) != 0
                        val nameLen = BinUtil.u8(raw, streamPos + 3)
                        val childCluster = BinUtil.u32(raw, streamPos + 20)
                        val dataLen = BinUtil.u64(raw, streamPos + 24)
                        val nameSb = StringBuilder(nameLen)
                        for (s in 2..secCount) {
                            val nPos = pos + s * 32
                            if (BinUtil.u8(raw, nPos) == 0xC1) {
                                for (c in 0 until 15) {
                                    if (nameSb.length >= nameLen) break
                                    val ch = BinUtil.u16(raw, nPos + 2 + c * 2)
                                    if (ch == 0) break
                                    nameSb.append(ch.toChar())
                                }
                            }
                        }
                        val name = nameSb.toString()
                        if (name.isNotEmpty() && !name.startsWith(".") && !isSystemOrHidden && name != "System Volume Information") {
                            val rel = if (parentPath.isEmpty()) name else "$parentPath/$name"
                            out.add(
                                ExFatNode(
                                    entry = OtgFsEntry(name, rel, isDir, if (isDir) 0L else dataLen, mtime),
                                    firstCluster = childCluster,
                                    noFatChain = entryNoFatChain
                                )
                            )
                        }
                    }
                    pos += (1 + secCount) * 32
                    continue
                }
            }
            pos += 32
        }
        return out
    }

    @Synchronized
    private fun getDirNodes(dirPath: String): List<ExFatNode> {
        val norm = BinUtil.normPath(dirPath)
        dirCache[norm]?.let { return it }
        if (norm.isEmpty()) {
            val rootNodes = parseDirectory("", rootCluster, false, 0L)
            dirCache[""] = rootNodes
            return rootNodes
        }
        val parentPath = norm.substringBeforeLast('/', "")
        val name = norm.substringAfterLast('/')
        val parentNodes = getDirNodes(parentPath)
        val node = parentNodes.firstOrNull { it.entry.isDir && it.entry.name.equals(name, ignoreCase = true) }
            ?: return emptyList()
        val children = parseDirectory(norm, node.firstCluster, node.noFatChain, if (node.noFatChain) clusterSize * 64L else 0L)
        dirCache[norm] = children
        return children
    }

    override fun listDir(dirPath: String): List<OtgFsEntry> =
        getDirNodes(dirPath).map { it.entry }

    override fun findEntry(filePath: String): OtgFsEntry? =
        findNode(filePath)?.entry

    private fun findNode(filePath: String): ExFatNode? {
        val norm = BinUtil.normPath(filePath)
        if (norm.isEmpty()) return null
        val parentPath = norm.substringBeforeLast('/', "")
        val name = norm.substringAfterLast('/')
        return getDirNodes(parentPath).firstOrNull { it.entry.name.equals(name, ignoreCase = true) }
    }

    override fun readFile(entry: OtgFsEntry, offset: Long, dest: ByteArray, destOffset: Int, length: Int): Int {
        if (entry.isDir || offset >= entry.size || length <= 0) return -1
        val node = findNode(entry.path) ?: return -1
        if (node.firstCluster < 2L) return -1

        val toRead = min(length.toLong(), entry.size - offset).toInt()
        if (toRead <= 0) return -1

        if (node.noFatChain) {
            val absOff = clusterByteOffset(node.firstCluster) + offset
            return reader.readBytes(absOff, dest, destOffset, toRead)
        }

        var chain = node.cachedChain
        if (chain == null) {
            chain = getClusterChain(node.firstCluster, false, entry.size)
            node.cachedChain = chain
        }
        if (chain.isEmpty()) return -1

        var remaining = toRead
        var curOff = offset
        var outPos = destOffset
        while (remaining > 0) {
            val clIdx = (curOff / clusterSize).toInt()
            if (clIdx < 0 || clIdx >= chain.size) break
            val inCl = curOff % clusterSize
            val chunk = min(remaining.toLong(), clusterSize - inCl).toInt()
            val r = reader.readBytes(clusterByteOffset(chain[clIdx]) + inCl, dest, outPos, chunk)
            if (r <= 0) break
            remaining -= r
            curOff += r
            outPos += r
        }
        val totalRead = outPos - destOffset
        return if (totalRead > 0) totalRead else -1
    }
}

// ============================================================================
// 2. FAT32 Read-Only Filesystem (with full Long File Name support)
// ============================================================================
class Fat32Filesystem private constructor(
    private val reader: BlockReader,
    private val partOffset: Long,
    override val totalBytes: Long,
    private val bytesPerSector: Int,
    private val sectorsPerCluster: Int,
    private val fatStartByte: Long,
    private val dataStartByte: Long,
    private val rootCluster: Long,
    private val bpbLabel: String
) : OtgFilesystem {

    override val fsType: String = "FAT32"
    override val volumeLabel: String

    private val clusterSize: Long = bytesPerSector.toLong() * sectorsPerCluster.toLong()

    private data class FatNode(
        val entry: OtgFsEntry,
        val firstCluster: Long,
        @Volatile var cachedChain: LongArray? = null
    )

    private val dirCache = HashMap<String, List<FatNode>>()

    init {
        val rootLbl = readRootVolumeLabel()
        volumeLabel = rootLbl.ifEmpty { bpbLabel }.ifEmpty { "USB Drive" }
    }

    companion object {
        fun tryOpen(reader: BlockReader, partOffset: Long, partLen: Long, boot: ByteArray): Fat32Filesystem? {
            if (BinUtil.u16(boot, 510) != 0xAA55) return null
            val bps = BinUtil.u16(boot, 11)
            val spc = BinUtil.u8(boot, 13)
            val reserved = BinUtil.u16(boot, 14)
            val numFats = BinUtil.u8(boot, 16)
            val rootEntryCnt = BinUtil.u16(boot, 17)
            val fatSize16 = BinUtil.u16(boot, 22)
            val fatSize32 = BinUtil.u32(boot, 36)
            val rootCluster = BinUtil.u32(boot, 44)
            val totalSectors32 = BinUtil.u32(boot, 32)
            if (bps !in listOf(512, 1024, 2048, 4096)) return null
            if (spc == 0 || (spc and (spc - 1)) != 0) return null
            if (reserved == 0 || numFats == 0 || rootEntryCnt != 0 || fatSize16 != 0) return null
            if (fatSize32 == 0L || rootCluster < 2L) return null
            val fatStart = partOffset + reserved.toLong() * bps.toLong()
            val dataStart = fatStart + numFats.toLong() * fatSize32 * bps.toLong()
            val lbl = BinUtil.ascii(boot, 71, 11).trim().let { if (it == "NO NAME") "" else it }
            val total = if (totalSectors32 > 0L) totalSectors32 * bps.toLong() else partLen
            return Fat32Filesystem(reader, partOffset, total, bps, spc, fatStart, dataStart, rootCluster, lbl)
        }
    }

    private fun clusterByteOffset(cluster: Long): Long =
        dataStartByte + (cluster - 2L) * clusterSize

    private fun getClusterChain(firstCluster: Long, maxClusters: Int = 2_000_000): LongArray {
        if (firstCluster < 2L) return LongArray(0)
        val list = ArrayList<Long>(64)
        var cur = firstCluster
        val buf = ByteArray(4)
        while (cur >= 2L && list.size < maxClusters) {
            list.add(cur)
            if (reader.readBytes(fatStartByte + cur * 4L, buf, 0, 4) < 4) break
            val next = BinUtil.u32(buf, 0) and 0x0FFFFFFFL
            if (next >= 0x0FFFFFF8L || next < 2L || next == cur) break
            cur = next
        }
        return list.toLongArray()
    }

    private fun readClusterStream(firstCluster: Long, maxBytes: Long): ByteArray {
        val maxCl = ((maxBytes + clusterSize - 1L) / clusterSize).toInt().coerceAtLeast(1)
        val chain = getClusterChain(firstCluster, maxCl)
        if (chain.isEmpty()) return ByteArray(0)
        val total = min(maxBytes, chain.size.toLong() * clusterSize).toInt()
        val out = ByteArray(total)
        var written = 0
        for (cl in chain) {
            if (written >= total) break
            val want = min(clusterSize, (total - written).toLong()).toInt()
            val r = reader.readBytes(clusterByteOffset(cl), out, written, want)
            if (r <= 0) break
            written += r
        }
        return if (written == out.size) out else out.copyOf(written)
    }

    private fun readRootVolumeLabel(): String {
        val raw = readClusterStream(rootCluster, 64L * 1024L)
        var pos = 0
        while (pos + 32 <= raw.size) {
            val first = BinUtil.u8(raw, pos)
            if (first == 0x00) break
            if (first != 0xE5) {
                val attr = BinUtil.u8(raw, pos + 11)
                if ((attr and 0x0F) != 0x0F && (attr and 0x08) != 0) {
                    return BinUtil.ascii(raw, pos, 11).trim()
                }
            }
            pos += 32
        }
        return ""
    }

    private fun shortNameChecksum(raw: ByteArray, off: Int): Int {
        var sum = 0
        for (i in 0 until 11) {
            sum = (((sum and 1) shl 7) + (sum shr 1) + (raw[off + i].toInt() and 0xFF)) and 0xFF
        }
        return sum
    }

    private fun extractLfnPart(raw: ByteArray, off: Int): String {
        val sb = StringBuilder(13)
        val offsets = intArrayOf(1, 3, 5, 7, 9, 14, 16, 18, 20, 22, 24, 28, 30)
        for (o in offsets) {
            val ch = BinUtil.u16(raw, off + o)
            if (ch == 0x0000 || ch == 0xFFFF) break
            sb.append(ch.toChar())
        }
        return sb.toString()
    }

    private fun parseDirectory(parentPath: String, dirCluster: Long): List<FatNode> {
        val raw = readClusterStream(dirCluster, 4L * 1024L * 1024L)
        val out = ArrayList<FatNode>()
        val lfnParts = ArrayList<Pair<Int, String>>()
        var lfnChecksum = -1

        var pos = 0
        while (pos + 32 <= raw.size) {
            val first = BinUtil.u8(raw, pos)
            if (first == 0x00) break
            if (first == 0xE5) {
                lfnParts.clear()
                lfnChecksum = -1
                pos += 32
                continue
            }
            val attr = BinUtil.u8(raw, pos + 11)
            if ((attr and 0x0F) == 0x0F) {
                val seq = first and 0x1F
                val csum = BinUtil.u8(raw, pos + 13)
                if ((first and 0x40) != 0) {
                    lfnParts.clear()
                    lfnChecksum = csum
                }
                if (csum == lfnChecksum) {
                    lfnParts.add(seq to extractLfnPart(raw, pos))
                } else {
                    lfnParts.clear()
                    lfnChecksum = -1
                }
                pos += 32
                continue
            }
            if ((attr and 0x08) != 0) {
                lfnParts.clear()
                lfnChecksum = -1
                pos += 32
                continue
            }

            val csum = shortNameChecksum(raw, pos)
            val name = if (lfnParts.isNotEmpty() && lfnChecksum == csum) {
                lfnParts.sortedBy { it.first }.joinToString("") { it.second }.trim()
            } else {
                val base = BinUtil.ascii(raw, pos, 8).trimEnd()
                val ext = BinUtil.ascii(raw, pos + 8, 3).trimEnd()
                val ntFlags = BinUtil.u8(raw, pos + 12)
                val bStr = if ((ntFlags and 0x08) != 0) base.lowercase(Locale.US) else base
                val eStr = if ((ntFlags and 0x10) != 0) ext.lowercase(Locale.US) else ext
                if (eStr.isEmpty()) bStr else "$bStr.$eStr"
            }
            lfnParts.clear()
            lfnChecksum = -1

            val isDir = (attr and 0x10) != 0
            val isSys = (attr and 0x04) != 0
            val clHi = BinUtil.u16(raw, pos + 20).toLong()
            val clLo = BinUtil.u16(raw, pos + 26).toLong()
            val firstCl = ((clHi shl 16) or clLo) and 0x0FFFFFFFL
            val fileSize = BinUtil.u32(raw, pos + 28)
            val modTime = BinUtil.u16(raw, pos + 22)
            val modDate = BinUtil.u16(raw, pos + 24)
            val mtime = BinUtil.dosDateTimeToEpochSec(modDate, modTime)

            if (name.isNotEmpty() && name != "." && name != ".." && !name.startsWith(".") && !isSys && name != "System Volume Information") {
                val rel = if (parentPath.isEmpty()) name else "$parentPath/$name"
                out.add(FatNode(OtgFsEntry(name, rel, isDir, if (isDir) 0L else fileSize, mtime), firstCl))
            }
            pos += 32
        }
        return out
    }

    @Synchronized
    private fun getDirNodes(dirPath: String): List<FatNode> {
        val norm = BinUtil.normPath(dirPath)
        dirCache[norm]?.let { return it }
        if (norm.isEmpty()) {
            val rootNodes = parseDirectory("", rootCluster)
            dirCache[""] = rootNodes
            return rootNodes
        }
        val parentPath = norm.substringBeforeLast('/', "")
        val name = norm.substringAfterLast('/')
        val parentNodes = getDirNodes(parentPath)
        val node = parentNodes.firstOrNull { it.entry.isDir && it.entry.name.equals(name, ignoreCase = true) }
            ?: return emptyList()
        val children = parseDirectory(norm, node.firstCluster)
        dirCache[norm] = children
        return children
    }

    override fun listDir(dirPath: String): List<OtgFsEntry> =
        getDirNodes(dirPath).map { it.entry }

    override fun findEntry(filePath: String): OtgFsEntry? =
        findNode(filePath)?.entry

    private fun findNode(filePath: String): FatNode? {
        val norm = BinUtil.normPath(filePath)
        if (norm.isEmpty()) return null
        val parentPath = norm.substringBeforeLast('/', "")
        val name = norm.substringAfterLast('/')
        return getDirNodes(parentPath).firstOrNull { it.entry.name.equals(name, ignoreCase = true) }
    }

    override fun readFile(entry: OtgFsEntry, offset: Long, dest: ByteArray, destOffset: Int, length: Int): Int {
        if (entry.isDir || offset >= entry.size || length <= 0) return -1
        val node = findNode(entry.path) ?: return -1
        if (node.firstCluster < 2L) return -1
        val toRead = min(length.toLong(), entry.size - offset).toInt()
        if (toRead <= 0) return -1

        var chain = node.cachedChain
        if (chain == null) {
            chain = getClusterChain(node.firstCluster)
            node.cachedChain = chain
        }
        if (chain.isEmpty()) return -1

        var remaining = toRead
        var curOff = offset
        var outPos = destOffset
        while (remaining > 0) {
            val clIdx = (curOff / clusterSize).toInt()
            if (clIdx < 0 || clIdx >= chain.size) break
            val inCl = curOff % clusterSize
            val chunk = min(remaining.toLong(), clusterSize - inCl).toInt()
            val r = reader.readBytes(clusterByteOffset(chain[clIdx]) + inCl, dest, outPos, chunk)
            if (r <= 0) break
            remaining -= r
            curOff += r
            outPos += r
        }
        val totalRead = outPos - destOffset
        return if (totalRead > 0) totalRead else -1
    }
}

// ============================================================================
// 3. NTFS Read-Only Filesystem (MFT + USA fixup + Data Runs + INDX B-tree + $ATTRIBUTE_LIST)
// ============================================================================
class NtfsFilesystem private constructor(
    private val reader: BlockReader,
    private val partOffset: Long,
    override val totalBytes: Long,
    private val bytesPerSector: Int,
    private val clusterSize: Long,
    private val mftStartCluster: Long,
    private val mftRecordSize: Int,
    private val indexBlockSize: Int
) : OtgFilesystem {

    override val fsType: String = "NTFS"
    override val volumeLabel: String

    private data class DataRun(val startVcn: Long, val lcn: Long, val clusterCount: Long) // lcn < 0 means sparse

    private data class NtfsDataSource(
        val residentBytes: ByteArray?,
        val runs: List<DataRun>,
        val realSize: Long
    )

    private data class NtfsNode(
        val entry: OtgFsEntry,
        val mftIndex: Long,
        @Volatile var dataSource: NtfsDataSource? = null
    )

    private val mftRuns: List<DataRun>
    private val dirCache = HashMap<String, List<NtfsNode>>()

    init {
        // Read MFT record 0 ($MFT) directly to support fragmented MFT tables
        val rec0 = ByteArray(mftRecordSize)
        val ok0 = reader.readBytes(partOffset + mftStartCluster * clusterSize, rec0, 0, mftRecordSize) == mftRecordSize &&
            applyFixup(rec0)
        mftRuns = if (ok0) {
            extractDataRunsFromRecord(rec0, 0x80, "").ifEmpty {
                listOf(DataRun(0L, mftStartCluster, 1_000_000L))
            }
        } else {
            listOf(DataRun(0L, mftStartCluster, 1_000_000L))
        }
        volumeLabel = readVolumeName().ifEmpty { "USB Drive" }
    }

    companion object {
        private const val ATTR_ATTR_LIST = 0x20
        private const val ATTR_FILE_NAME = 0x30
        private const val ATTR_VOLUME_NAME = 0x60
        private const val ATTR_DATA = 0x80
        private const val ATTR_INDEX_ROOT = 0x90
        private const val ATTR_INDEX_ALLOCATION = 0xA0

        fun tryOpen(reader: BlockReader, partOffset: Long, partLen: Long, boot: ByteArray): NtfsFilesystem? {
            if (BinUtil.ascii(boot, 3, 8) != "NTFS    ") return null
            if (BinUtil.u16(boot, 510) != 0xAA55) return null
            val bps = BinUtil.u16(boot, 11)
            val spc = BinUtil.u8(boot, 13)
            if (bps !in listOf(512, 1024, 2048, 4096)) return null
            if (spc == 0 || (spc and (spc - 1)) != 0) return null
            val clSize = bps.toLong() * spc.toLong()
            val totalSectors = BinUtil.u64(boot, 40)
            val mftCl = BinUtil.u64(boot, 48)
            val rawMftRec = boot[64].toInt() // signed byte
            val mftRecSize = if (rawMftRec < 0) (1 shl (-rawMftRec)) else (rawMftRec * clSize.toInt())
            val rawIdxBlk = boot[68].toInt() // signed byte
            val idxBlkSize = if (rawIdxBlk < 0) (1 shl (-rawIdxBlk)) else (rawIdxBlk * clSize.toInt())
            if (mftRecSize < 512 || mftRecSize > 16384 || idxBlkSize < 512 || idxBlkSize > 65536) return null
            val total = if (totalSectors > 0L) totalSectors * bps.toLong() else partLen
            return NtfsFilesystem(reader, partOffset, total, bps, clSize, mftCl, mftRecSize, idxBlkSize)
        }
    }

    private fun applyFixup(buf: ByteArray): Boolean {
        if (buf.size < 48) return false
        val usaOff = BinUtil.u16(buf, 4)
        val usaCount = BinUtil.u16(buf, 6)
        if (usaCount < 2 || usaOff + usaCount * 2 > buf.size) return false
        val usnLo = buf[usaOff]
        val usnHi = buf[usaOff + 1]
        for (i in 1 until usaCount) {
            val secEnd = i * bytesPerSector - 2
            if (secEnd + 1 >= buf.size) break
            // Restore original last 2 bytes of each sector
            if (buf[secEnd] == usnLo && buf[secEnd + 1] == usnHi) {
                buf[secEnd] = buf[usaOff + i * 2]
                buf[secEnd + 1] = buf[usaOff + i * 2 + 1]
            }
        }
        return true
    }

    private fun parseDataRuns(buf: ByteArray, startOff: Int, endOff: Int, baseVcn: Long = 0L): List<DataRun> {
        val runs = ArrayList<DataRun>()
        var pos = startOff
        var curLcn = 0L
        var curVcn = baseVcn
        while (pos < endOff) {
            val header = BinUtil.u8(buf, pos)
            if (header == 0) break
            pos++
            val lenBytes = header and 0x0F
            val offBytes = (header shr 4) and 0x0F
            if (lenBytes == 0 || pos + lenBytes + offBytes > endOff) break
            var count = 0L
            for (i in 0 until lenBytes) {
                count = count or ((buf[pos + i].toLong() and 0xFFL) shl (i * 8))
            }
            pos += lenBytes
            if (offBytes == 0) {
                // Sparse run
                runs.add(DataRun(curVcn, -1L, count))
            } else {
                var delta = 0L
                for (i in 0 until offBytes) {
                    delta = delta or ((buf[pos + i].toLong() and 0xFFL) shl (i * 8))
                }
                // Sign-extend delta
                val signBit = 1L shl (offBytes * 8 - 1)
                if ((delta and signBit) != 0L) {
                    delta = delta or ((-1L) shl (offBytes * 8))
                }
                pos += offBytes
                curLcn += delta
                runs.add(DataRun(curVcn, curLcn, count))
            }
            curVcn += count
        }
        return runs
    }

    private fun readFromRuns(runs: List<DataRun>, offset: Long, dest: ByteArray, destOffset: Int, length: Int): Int {
        if (length <= 0 || runs.isEmpty()) return 0
        var remaining = length
        var curOff = offset
        var outPos = destOffset
        while (remaining > 0) {
            val vcn = curOff / clusterSize
            val inCl = curOff % clusterSize
            // Find run containing vcn
            var target: DataRun? = null
            for (run in runs) {
                if (vcn >= run.startVcn && vcn < run.startVcn + run.clusterCount) {
                    target = run
                    break
                }
            }
            if (target == null) break
            val runOffsetInClusters = vcn - target.startVcn
            val availBytes = (target.clusterCount - runOffsetInClusters) * clusterSize - inCl
            val chunk = min(remaining.toLong(), availBytes).toInt()
            if (chunk <= 0) break
            if (target.lcn < 0L) {
                // Sparse run -> zero fill
                java.util.Arrays.fill(dest, outPos, outPos + chunk, 0.toByte())
                remaining -= chunk
                curOff += chunk
                outPos += chunk
            } else {
                val diskOff = partOffset + (target.lcn + runOffsetInClusters) * clusterSize + inCl
                val r = reader.readBytes(diskOff, dest, outPos, chunk)
                if (r <= 0) break
                remaining -= r
                curOff += r
                outPos += r
            }
        }
        return outPos - destOffset
    }

    private fun readMftRecord(mftIndex: Long): ByteArray? {
        val buf = ByteArray(mftRecordSize)
        val r = readFromRuns(mftRuns, mftIndex * mftRecordSize.toLong(), buf, 0, mftRecordSize)
        if (r < mftRecordSize) return null
        if (BinUtil.ascii(buf, 0, 4) != "FILE") return null
        if (!applyFixup(buf)) return null
        return buf
    }

    private fun attrName(rec: ByteArray, attrOff: Int): String {
        val nameLen = BinUtil.u8(rec, attrOff + 9)
        if (nameLen == 0) return ""
        val nameOff = BinUtil.u16(rec, attrOff + 10)
        return BinUtil.utf16Le(rec, attrOff + nameOff, nameLen)
    }

    private fun extractDataRunsFromRecord(rec: ByteArray, targetType: Int, targetName: String): List<DataRun> {
        val runs = ArrayList<DataRun>()
        var pos = BinUtil.u16(rec, 20)
        while (pos + 16 <= rec.size) {
            val type = BinUtil.u32(rec, pos).toInt()
            if (type == -1 || type == 0) break
            val len = BinUtil.u32(rec, pos + 4).toInt()
            if (len <= 0 || pos + len > rec.size) break
            val nonRes = BinUtil.u8(rec, pos + 8) != 0
            if (type == targetType && nonRes && attrName(rec, pos) == targetName) {
                val startVcn = BinUtil.u64(rec, pos + 16)
                val runOff = BinUtil.u16(rec, pos + 32)
                runs.addAll(parseDataRuns(rec, pos + runOff, pos + len, startVcn))
            }
            pos += len
        }
        return runs
    }

    private fun readAttributeList(rec: ByteArray): ByteArray? {
        var pos = BinUtil.u16(rec, 20)
        while (pos + 16 <= rec.size) {
            val type = BinUtil.u32(rec, pos).toInt()
            if (type == -1 || type == 0) break
            val len = BinUtil.u32(rec, pos + 4).toInt()
            if (len <= 0 || pos + len > rec.size) break
            if (type == ATTR_ATTR_LIST) {
                val nonRes = BinUtil.u8(rec, pos + 8) != 0
                return if (!nonRes) {
                    val valLen = BinUtil.u32(rec, pos + 16).toInt()
                    val valOff = BinUtil.u16(rec, pos + 20)
                    rec.copyOfRange(pos + valOff, min(rec.size, pos + valOff + valLen))
                } else {
                    val realSize = BinUtil.u64(rec, pos + 48).toInt().coerceAtMost(1024 * 1024)
                    val runOff = BinUtil.u16(rec, pos + 32)
                    val runs = parseDataRuns(rec, pos + runOff, pos + len, BinUtil.u64(rec, pos + 16))
                    val out = ByteArray(realSize)
                    readFromRuns(runs, 0L, out, 0, realSize)
                    out
                }
            }
            pos += len
        }
        return null
    }

    private fun collectExtensionMftIndices(baseRec: ByteArray, baseIndex: Long, targetAttrType: Int): List<Long> {
        val listBytes = readAttributeList(baseRec) ?: return emptyList()
        val extIds = LinkedHashSet<Long>()
        var pos = 0
        while (pos + 26 <= listBytes.size) {
            val attrType = BinUtil.u32(listBytes, pos).toInt()
            val entryLen = BinUtil.u16(listBytes, pos + 4)
            if (entryLen < 26 || pos + entryLen > listBytes.size) break
            if (attrType == targetAttrType) {
                val mftRef = BinUtil.u64(listBytes, pos + 16) and 0x0000FFFFFFFFFFFFL
                if (mftRef != baseIndex) {
                    extIds.add(mftRef)
                }
            }
            pos += entryLen
        }
        return extIds.toList()
    }

    private fun resolveDataSource(mftIndex: Long): NtfsDataSource? {
        val baseRec = readMftRecord(mftIndex) ?: return null
        val allRecs = ArrayList<ByteArray>()
        allRecs.add(baseRec)
        for (extId in collectExtensionMftIndices(baseRec, mftIndex, ATTR_DATA)) {
            readMftRecord(extId)?.let { allRecs.add(it) }
        }

        val allRuns = ArrayList<DataRun>()
        var realSize = -1L
        for (rec in allRecs) {
            var pos = BinUtil.u16(rec, 20)
            while (pos + 16 <= rec.size) {
                val type = BinUtil.u32(rec, pos).toInt()
                if (type == -1 || type == 0) break
                val len = BinUtil.u32(rec, pos + 4).toInt()
                if (len <= 0 || pos + len > rec.size) break
                if (type == ATTR_DATA && attrName(rec, pos).isEmpty()) {
                    val nonRes = BinUtil.u8(rec, pos + 8) != 0
                    if (!nonRes) {
                        val valLen = BinUtil.u32(rec, pos + 16).toInt()
                        val valOff = BinUtil.u16(rec, pos + 20)
                        val bytes = rec.copyOfRange(pos + valOff, min(rec.size, pos + valOff + valLen))
                        return NtfsDataSource(bytes, emptyList(), bytes.size.toLong())
                    } else {
                        val startVcn = BinUtil.u64(rec, pos + 16)
                        if (startVcn == 0L && realSize < 0L) {
                            realSize = BinUtil.u64(rec, pos + 48)
                        }
                        val runOff = BinUtil.u16(rec, pos + 32)
                        allRuns.addAll(parseDataRuns(rec, pos + runOff, pos + len, startVcn))
                    }
                }
                pos += len
            }
        }
        if (realSize < 0L) return null
        allRuns.sortBy { it.startVcn }
        return NtfsDataSource(null, allRuns, realSize)
    }

    private fun readVolumeName(): String {
        val rec = readMftRecord(3L) ?: return ""
        var pos = BinUtil.u16(rec, 20)
        while (pos + 16 <= rec.size) {
            val type = BinUtil.u32(rec, pos).toInt()
            if (type == -1 || type == 0) break
            val len = BinUtil.u32(rec, pos + 4).toInt()
            if (len <= 0 || pos + len > rec.size) break
            if (type == ATTR_VOLUME_NAME && BinUtil.u8(rec, pos + 8) == 0) {
                val valLen = BinUtil.u32(rec, pos + 16).toInt()
                val valOff = BinUtil.u16(rec, pos + 20)
                return BinUtil.utf16Le(rec, pos + valOff, valLen / 2).trim()
            }
            pos += len
        }
        return ""
    }

    private data class RawIndexEntry(
        val mftIndex: Long,
        val name: String,
        val namespace: Int,
        val isDir: Boolean,
        val size: Long,
        val mtimeSec: Long
    )

    private fun parseIndexEntries(buf: ByteArray, startOff: Int, endOff: Int, out: MutableList<RawIndexEntry>) {
        var pos = startOff
        while (pos + 16 <= endOff) {
            val mftRef = BinUtil.u64(buf, pos) and 0x0000FFFFFFFFFFFFL
            val entryLen = BinUtil.u16(buf, pos + 8)
            val keyLen = BinUtil.u16(buf, pos + 10)
            val flags = BinUtil.u32(buf, pos + 12).toInt()
            if (entryLen < 16 || pos + entryLen > endOff) break
            val isLast = (flags and 0x02) != 0
            if (isLast) break
            if (keyLen >= 66 && pos + 16 + keyLen <= endOff) {
                val fnOff = pos + 16
                val modTime = BinUtil.u64(buf, fnOff + 16)
                val realSize = BinUtil.u64(buf, fnOff + 48)
                val fileFlags = BinUtil.u32(buf, fnOff + 56)
                val nameLen = BinUtil.u8(buf, fnOff + 64)
                val ns = BinUtil.u8(buf, fnOff + 65)
                if (66 + nameLen * 2 <= keyLen) {
                    val name = BinUtil.utf16Le(buf, fnOff + 66, nameLen)
                    val isDir = (fileFlags and 0x10000000L) != 0L
                    val isSystem = (fileFlags and 0x04L) != 0L
                    if (!isSystem && mftRef >= 16L && name.isNotEmpty() && !name.startsWith("$") && !name.startsWith(".") && name != "System Volume Information") {
                        out.add(RawIndexEntry(mftRef, name, ns, isDir, realSize, BinUtil.filetimeToEpochSec(modTime)))
                    }
                }
            }
            pos += entryLen
        }
    }

    private fun parseDirectory(parentPath: String, dirMftIndex: Long): List<NtfsNode> {
        val baseRec = readMftRecord(dirMftIndex) ?: return emptyList()
        val allRecs = ArrayList<ByteArray>()
        allRecs.add(baseRec)
        val extIds = LinkedHashSet<Long>()
        extIds.addAll(collectExtensionMftIndices(baseRec, dirMftIndex, ATTR_INDEX_ROOT))
        extIds.addAll(collectExtensionMftIndices(baseRec, dirMftIndex, ATTR_INDEX_ALLOCATION))
        for (extId in extIds) {
            readMftRecord(extId)?.let { allRecs.add(it) }
        }

        val rawEntries = ArrayList<RawIndexEntry>()
        val allocRuns = ArrayList<DataRun>()
        var allocSize = 0L

        for (rec in allRecs) {
            var pos = BinUtil.u16(rec, 20)
            while (pos + 16 <= rec.size) {
                val type = BinUtil.u32(rec, pos).toInt()
                if (type == -1 || type == 0) break
                val len = BinUtil.u32(rec, pos + 4).toInt()
                if (len <= 0 || pos + len > rec.size) break
                val name = attrName(rec, pos)
                if (type == ATTR_INDEX_ROOT && name == "\$I30" && BinUtil.u8(rec, pos + 8) == 0) {
                    val valOff = BinUtil.u16(rec, pos + 20)
                    val valLen = BinUtil.u32(rec, pos + 16).toInt()
                    val rootOff = pos + valOff
                    if (valLen >= 32 && rootOff + valLen <= rec.size) {
                        // Index Root header is 16 bytes, followed by Index Node header (entriesOffset at +0, totalSize at +4)
                        val nodeOff = rootOff + 16
                        val entriesOff = BinUtil.u32(rec, nodeOff).toInt()
                        val totalSize = BinUtil.u32(rec, nodeOff + 4).toInt()
                        parseIndexEntries(rec, nodeOff + entriesOff, min(rootOff + valLen, nodeOff + totalSize), rawEntries)
                    }
                } else if (type == ATTR_INDEX_ALLOCATION && name == "\$I30" && BinUtil.u8(rec, pos + 8) != 0) {
                    val startVcn = BinUtil.u64(rec, pos + 16)
                    if (startVcn == 0L) {
                        allocSize = BinUtil.u64(rec, pos + 48)
                    }
                    val runOff = BinUtil.u16(rec, pos + 32)
                    allocRuns.addAll(parseDataRuns(rec, pos + runOff, pos + len, startVcn))
                }
                pos += len
            }
        }

        if (allocRuns.isNotEmpty() && allocSize > 0L) {
            allocRuns.sortBy { it.startVcn }
            val maxAlloc = min(allocSize, 16L * 1024L * 1024L)
            val blk = ByteArray(indexBlockSize)
            var off = 0L
            while (off + indexBlockSize <= maxAlloc) {
                val r = readFromRuns(allocRuns, off, blk, 0, indexBlockSize)
                if (r < indexBlockSize) break
                if (BinUtil.ascii(blk, 0, 4) == "INDX" && applyFixup(blk)) {
                    // INDX header is 24 bytes, followed by Index Node header at offset 24
                    val nodeOff = 24
                    val entriesOff = BinUtil.u32(blk, nodeOff).toInt()
                    val totalSize = BinUtil.u32(blk, nodeOff + 4).toInt()
                    parseIndexEntries(blk, nodeOff + entriesOff, min(indexBlockSize, nodeOff + totalSize), rawEntries)
                }
                off += indexBlockSize.toLong()
            }
        }

        // Deduplicate by MFT index, preferring Win32/POSIX/Win32+DOS over DOS-only (namespace == 2)
        val bestByMft = LinkedHashMap<Long, RawIndexEntry>()
        for (e in rawEntries) {
            val prev = bestByMft[e.mftIndex]
            if (prev == null || (prev.namespace == 2 && e.namespace != 2)) {
                bestByMft[e.mftIndex] = e
            }
        }

        val result = ArrayList<NtfsNode>(bestByMft.size)
        for (e in bestByMft.values) {
            val rel = if (parentPath.isEmpty()) e.name else "$parentPath/${e.name}"
            // If file size in $FILE_NAME is 0 (common on NTFS when written without updating index), check MFT $DATA
            var fileSize = if (e.isDir) 0L else e.size
            var preloadedDs: NtfsDataSource? = null
            if (!e.isDir && fileSize == 0L) {
                preloadedDs = resolveDataSource(e.mftIndex)
                if (preloadedDs != null) {
                    fileSize = preloadedDs.realSize
                }
            }
            result.add(NtfsNode(OtgFsEntry(e.name, rel, e.isDir, fileSize, e.mtimeSec), e.mftIndex, preloadedDs))
        }
        return result
    }

    @Synchronized
    private fun getDirNodes(dirPath: String): List<NtfsNode> {
        val norm = BinUtil.normPath(dirPath)
        dirCache[norm]?.let { return it }
        if (norm.isEmpty()) {
            val rootNodes = parseDirectory("", 5L) // MFT record 5 is always root "."
            dirCache[""] = rootNodes
            return rootNodes
        }
        val parentPath = norm.substringBeforeLast('/', "")
        val name = norm.substringAfterLast('/')
        val parentNodes = getDirNodes(parentPath)
        val node = parentNodes.firstOrNull { it.entry.isDir && it.entry.name.equals(name, ignoreCase = true) }
            ?: return emptyList()
        val children = parseDirectory(norm, node.mftIndex)
        dirCache[norm] = children
        return children
    }

    override fun listDir(dirPath: String): List<OtgFsEntry> =
        getDirNodes(dirPath).map { it.entry }

    override fun findEntry(filePath: String): OtgFsEntry? =
        findNode(filePath)?.entry

    private fun findNode(filePath: String): NtfsNode? {
        val norm = BinUtil.normPath(filePath)
        if (norm.isEmpty()) return null
        val parentPath = norm.substringBeforeLast('/', "")
        val name = norm.substringAfterLast('/')
        return getDirNodes(parentPath).firstOrNull { it.entry.name.equals(name, ignoreCase = true) }
    }

    override fun readFile(entry: OtgFsEntry, offset: Long, dest: ByteArray, destOffset: Int, length: Int): Int {
        if (entry.isDir || length <= 0) return -1
        val node = findNode(entry.path) ?: return -1
        var ds = node.dataSource
        if (ds == null) {
            ds = resolveDataSource(node.mftIndex) ?: return -1
            node.dataSource = ds
        }
        if (offset >= ds.realSize) return -1
        val toRead = min(length.toLong(), ds.realSize - offset).toInt()
        if (toRead <= 0) return -1
        if (ds.residentBytes != null) {
            System.arraycopy(ds.residentBytes, offset.toInt(), dest, destOffset, toRead)
            return toRead
        }
        val r = readFromRuns(ds.runs, offset, dest, destOffset, toRead)
        return if (r > 0) r else -1
    }
}

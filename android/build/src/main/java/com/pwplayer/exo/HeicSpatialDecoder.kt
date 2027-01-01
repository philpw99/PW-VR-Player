package com.pwplayer.exo

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.ImageDecoder
import android.os.Build
import android.util.Log
import java.io.File
import java.io.FileOutputStream
import java.nio.ByteBuffer
import java.util.Locale

/**
 * Pure-Kotlin Apple Spatial Photo (.heic / .heif) & regular HEIC decoder for Android 9+ (API 28+).
 *
 * Parses the ISOBMFF `meta` box to locate:
 *   - `pitm` (Primary Item Box: 2-byte v0 or 4-byte v1 item ID)
 *   - `grpl` -> `ster` (Stereo Pair EntityToGroupBox listing left/right item IDs)
 *   - `iprp` -> `ipco` (`stri` Stereo View Info) + `ipma` (to verify left vs. right eye order)
 *
 * Uses Android's built-in hardware HEIF ImageDecoder by patching `pitm` in-memory for each eye,
 * then stitches Left + Right side-by-side for VR stereoscopic display with zero native dependencies.
 */
object HeicSpatialDecoder {
    private const val TAG = "HeicSpatialDecoder"

    data class SpatialMeta(
        val pitmOffset: Int,
        val pitmSize: Int,
        val primaryId: Int,
        val leftId: Int,
        val rightId: Int
    ) {
        val isSpatial: Boolean get() = pitmOffset >= 0 && leftId > 0 && rightId > 0 && leftId != rightId
    }

    data class DecodedResult(
        val outFile: File,
        val isSpatial: Boolean,
        val width: Int,
        val height: Int
    )

    private val HEIC_BRANDS = setOf("heic", "heix", "hevc", "hevx", "mif1", "msf1", "heim", "heis")

    fun isHeicExt(ext: String): Boolean {
        val e = ext.trim().lowercase(Locale.US)
        return e == "heic" || e == "heif"
    }

    fun isHeicBytes(bytes: ByteArray, extHint: String = ""): Boolean {
        if (bytes.size >= 12 && readFourCC(bytes, 4) == "ftyp") {
            val major = readFourCC(bytes, 8).lowercase(Locale.US)
            if (major in HEIC_BRANDS) return true
            val ftypEnd = minOf(bytes.size, readU32(bytes, 0).toInt().coerceAtLeast(12))
            var off = 16
            while (off + 4 <= ftypEnd) {
                if (readFourCC(bytes, off).lowercase(Locale.US) in HEIC_BRANDS) return true
                off += 4
            }
        }
        return isHeicExt(extHint)
    }

    fun parseSpatialMeta(bytes: ByteArray): SpatialMeta {
        var pitmOffset = -1
        var pitmSize = 0
        var primaryId = -1
        var sterIds = IntArray(0)
        // 1-indexed property index -> eye flags (bit0 = left, bit1 = right)
        val striPropFlags = HashMap<Int, Int>()
        // item_id -> list of 1-indexed property indices
        val itemProps = HashMap<Int, MutableList<Int>>()

        val len = bytes.size
        var pos = 0
        while (pos + 8 <= len) {
            val box = readBoxHeader(bytes, pos, len) ?: break
            if (box.type == "meta" && box.bodyStart + 4 <= box.end) {
                // `meta` is a FullBox (4-byte version + flags precede child boxes).
                var mpos = box.bodyStart + 4
                while (mpos + 8 <= box.end) {
                    val child = readBoxHeader(bytes, mpos, box.end) ?: break
                    when (child.type) {
                        "pitm" -> {
                            if (child.bodyStart + 6 <= child.end) {
                                val ver = bytes[child.bodyStart].toInt() and 0xFF
                                if (ver == 0) {
                                    pitmOffset = child.bodyStart + 4
                                    pitmSize = 2
                                    primaryId = readU16(bytes, pitmOffset)
                                } else if (child.bodyStart + 8 <= child.end) {
                                    pitmOffset = child.bodyStart + 4
                                    pitmSize = 4
                                    primaryId = readU32(bytes, pitmOffset).toInt()
                                }
                            }
                        }
                        "grpl" -> {
                            var gpos = child.bodyStart
                            while (gpos + 8 <= child.end) {
                                val gbox = readBoxHeader(bytes, gpos, child.end) ?: break
                                if (gbox.type == "ster" && gbox.bodyStart + 12 <= gbox.end) {
                                    // EntityToGroupBox (FullBox): version+flags (4), group_id (4), num_entities (4), entity_ids (4 each)
                                    val numEntities = readU32(bytes, gbox.bodyStart + 8).toInt()
                                    if (numEntities >= 2 && gbox.bodyStart + 12 + numEntities * 4 <= gbox.end) {
                                        val ids = IntArray(numEntities)
                                        for (i in 0 until numEntities) {
                                            ids[i] = readU32(bytes, gbox.bodyStart + 12 + i * 4).toInt()
                                        }
                                        if (sterIds.isEmpty()) {
                                            sterIds = ids
                                        }
                                    }
                                }
                                gpos = gbox.end
                            }
                        }
                        "iprp" -> {
                            var ipos = child.bodyStart
                            while (ipos + 8 <= child.end) {
                                val ibox = readBoxHeader(bytes, ipos, child.end) ?: break
                                if (ibox.type == "ipco") {
                                    var ppos = ibox.bodyStart
                                    var propIdx = 1
                                    while (ppos + 8 <= ibox.end) {
                                        val pbox = readBoxHeader(bytes, ppos, ibox.end) ?: break
                                        if (pbox.type == "stri" && pbox.bodyStart + 5 <= pbox.end) {
                                            // FullBox: version+flags (4), eye_views bitfield byte (bit0=left, bit1=right)
                                            val eyeBits = bytes[pbox.bodyStart + 4].toInt() and 0xFF
                                            striPropFlags[propIdx] = eyeBits
                                        }
                                        propIdx++
                                        ppos = pbox.end
                                    }
                                } else if (ibox.type == "ipma" && ibox.bodyStart + 8 <= ibox.end) {
                                    parseIpmaBox(bytes, ibox.bodyStart, ibox.end, itemProps)
                                }
                                ipos = ibox.end
                            }
                        }
                    }
                    mpos = child.end
                }
                break
            }
            pos = box.end
        }

        if (pitmOffset < 0 || sterIds.size < 2) {
            return SpatialMeta(pitmOffset, pitmSize, primaryId, -1, -1)
        }

        var leftId = sterIds[0]
        var rightId = sterIds[1]
        if (striPropFlags.isNotEmpty() && itemProps.isNotEmpty()) {
            var detectedLeft = -1
            var detectedRight = -1
            for (eid in sterIds) {
                val props = itemProps[eid] ?: continue
                for (pidx in props) {
                    val bits = striPropFlags[pidx] ?: continue
                    val hasL = (bits and 0x01) != 0
                    val hasR = (bits and 0x02) != 0
                    if (hasL && !hasR && detectedLeft < 0) detectedLeft = eid
                    if (hasR && !hasL && detectedRight < 0) detectedRight = eid
                }
            }
            if (detectedLeft > 0 && detectedRight > 0 && detectedLeft != detectedRight) {
                leftId = detectedLeft
                rightId = detectedRight
            }
        }
        return SpatialMeta(pitmOffset, pitmSize, primaryId, leftId, rightId)
    }

    fun patchPitm(bytes: ByteArray, offset: Int, size: Int, newId: Int): ByteArray {
        val copy = bytes.copyOf()
        if (size == 2 && offset >= 0 && offset + 2 <= copy.size) {
            copy[offset] = ((newId ushr 8) and 0xFF).toByte()
            copy[offset + 1] = (newId and 0xFF).toByte()
        } else if (size == 4 && offset >= 0 && offset + 4 <= copy.size) {
            copy[offset] = ((newId ushr 24) and 0xFF).toByte()
            copy[offset + 1] = ((newId ushr 16) and 0xFF).toByte()
            copy[offset + 2] = ((newId ushr 8) and 0xFF).toByte()
            copy[offset + 3] = (newId and 0xFF).toByte()
        }
        return copy
    }

    fun decodeToCacheFile(bytes: ByteArray, cacheDir: File, seq: Long, maxDim: Int = 4096): DecodedResult {
        val meta = parseSpatialMeta(bytes)
        if (meta.isSpatial) {
            val perEyeMax = (maxDim / 2).coerceAtLeast(1024)
            var leftBmp: Bitmap? = null
            var rightBmp: Bitmap? = null
            var sbsBmp: Bitmap? = null
            try {
                val leftBytes = patchPitm(bytes, meta.pitmOffset, meta.pitmSize, meta.leftId)
                val rightBytes = patchPitm(bytes, meta.pitmOffset, meta.pitmSize, meta.rightId)
                leftBmp = decodeHeicBitmap(leftBytes, perEyeMax)
                rightBmp = decodeHeicBitmap(rightBytes, perEyeMax)
                if (leftBmp != null && rightBmp != null) {
                    val outW = leftBmp.width + rightBmp.width
                    val outH = maxOf(leftBmp.height, rightBmp.height)
                    sbsBmp = Bitmap.createBitmap(outW, outH, Bitmap.Config.ARGB_8888)
                    val canvas = Canvas(sbsBmp)
                    canvas.drawBitmap(leftBmp, 0f, ((outH - leftBmp.height) / 2).toFloat(), null)
                    canvas.drawBitmap(rightBmp, leftBmp.width.toFloat(), ((outH - rightBmp.height) / 2).toFloat(), null)
                    val outFile = File(cacheDir, "pw_img_${seq}_spatial.jpg")
                    FileOutputStream(outFile).use { fos ->
                        sbsBmp.compress(Bitmap.CompressFormat.JPEG, 95, fos)
                    }
                    Log.i(TAG, "Decoded HEIC Spatial Photo: ${leftBmp.width}x${leftBmp.height} + ${rightBmp.width}x${rightBmp.height} -> SBS ${outW}x${outH}")
                    return DecodedResult(outFile, true, outW, outH)
                }
            } catch (e: Exception) {
                Log.w(TAG, "Spatial dual-eye HEIC decode failed, falling back to primary 2D image: ${e.message}")
            } finally {
                sbsBmp?.recycle()
                leftBmp?.recycle()
                rightBmp?.recycle()
            }
        }

        // Regular 2D HEIC or fallback to primary image
        val bmp = decodeHeicBitmap(bytes, maxDim)
            ?: throw RuntimeException("Failed to decode HEIC image on this Android device")
        try {
            val outFile = File(cacheDir, "pw_img_${seq}_heic.jpg")
            FileOutputStream(outFile).use { fos ->
                bmp.compress(Bitmap.CompressFormat.JPEG, 95, fos)
            }
            return DecodedResult(outFile, false, bmp.width, bmp.height)
        } finally {
            bmp.recycle()
        }
    }

    private fun decodeHeicBitmap(bytes: ByteArray, maxDim: Int): Bitmap? {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            val source = ImageDecoder.createSource(ByteBuffer.wrap(bytes))
            return ImageDecoder.decodeBitmap(source) { decoder, info, _ ->
                decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
                val sz = info.size
                val m = maxOf(sz.width, sz.height)
                if (maxDim > 0 && m > maxDim) {
                    val scale = maxDim.toFloat() / m.toFloat()
                    val tw = (sz.width * scale).toInt().coerceAtLeast(2)
                    val th = (sz.height * scale).toInt().coerceAtLeast(2)
                    decoder.setTargetSize(tw, th)
                }
            }
        }
        val opts = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, opts)
        val m = maxOf(opts.outWidth, opts.outHeight)
        var sample = 1
        while (maxDim > 0 && m / sample > maxDim) sample *= 2
        val decOpts = BitmapFactory.Options().apply { inSampleSize = sample }
        return BitmapFactory.decodeByteArray(bytes, 0, bytes.size, decOpts)
    }

    private data class BoxHeader(val type: String, val bodyStart: Int, val end: Int)

    private fun readBoxHeader(bytes: ByteArray, pos: Int, limit: Int): BoxHeader? {
        if (pos + 8 > limit) return null
        val size32 = readU32(bytes, pos)
        val type = readFourCC(bytes, pos + 4)
        var headerSize = 8
        val end: Int
        if (size32 == 1L) {
            if (pos + 16 > limit) return null
            headerSize = 16
            val size64 = readU64(bytes, pos + 8)
            if (size64 < 16L || pos + size64 > limit.toLong()) return null
            end = (pos + size64).toInt()
        } else if (size32 == 0L) {
            end = limit
        } else {
            if (size32 < 8L || pos + size32 > limit.toLong()) return null
            end = (pos + size32).toInt()
        }
        return BoxHeader(type, pos + headerSize, end)
    }

    private fun parseIpmaBox(bytes: ByteArray, bodyStart: Int, end: Int, out: MutableMap<Int, MutableList<Int>>) {
        val ver = bytes[bodyStart].toInt() and 0xFF
        val flags = ((bytes[bodyStart + 1].toInt() and 0xFF) shl 16) or
            ((bytes[bodyStart + 2].toInt() and 0xFF) shl 8) or
            (bytes[bodyStart + 3].toInt() and 0xFF)
        val widePropIdx = (flags and 0x01) != 0
        val entryCount = readU32(bytes, bodyStart + 4).toInt()
        var p = bodyStart + 8
        for (i in 0 until entryCount) {
            val itemId: Int
            if (ver < 1) {
                if (p + 2 > end) break
                itemId = readU16(bytes, p)
                p += 2
            } else {
                if (p + 4 > end) break
                itemId = readU32(bytes, p).toInt()
                p += 4
            }
            if (p + 1 > end) break
            val assocCount = bytes[p].toInt() and 0xFF
            p += 1
            val list = out.getOrPut(itemId) { mutableListOf() }
            for (j in 0 until assocCount) {
                if (widePropIdx) {
                    if (p + 2 > end) return
                    val v = readU16(bytes, p)
                    list.add(v and 0x7FFF)
                    p += 2
                } else {
                    if (p + 1 > end) return
                    val v = bytes[p].toInt() and 0xFF
                    list.add(v and 0x7F)
                    p += 1
                }
            }
        }
    }

    private fun readFourCC(bytes: ByteArray, off: Int): String {
        return String(bytes, off, 4, Charsets.ISO_8859_1)
    }

    private fun readU16(bytes: ByteArray, off: Int): Int {
        return ((bytes[off].toInt() and 0xFF) shl 8) or (bytes[off + 1].toInt() and 0xFF)
    }

    private fun readU32(bytes: ByteArray, off: Int): Long {
        return ((bytes[off].toLong() and 0xFFL) shl 24) or
            ((bytes[off + 1].toLong() and 0xFFL) shl 16) or
            ((bytes[off + 2].toLong() and 0xFFL) shl 8) or
            (bytes[off + 3].toLong() and 0xFFL)
    }

    private fun readU64(bytes: ByteArray, off: Int): Long {
        val hi = readU32(bytes, off)
        val lo = readU32(bytes, off + 4)
        return (hi shl 32) or lo
    }
}

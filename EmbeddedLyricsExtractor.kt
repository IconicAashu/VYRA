package com.vyra.music.data.local

import java.io.File
import java.io.RandomAccessFile
import java.nio.charset.Charset
import java.nio.charset.StandardCharsets
import java.util.Locale

data class EmbeddedLyricsResult(
    val syncedLrc: String? = null,
    val plainText: String? = null
)

/**
 * Read-only, bounded metadata extractor for embedded lyrics in local audio files:
 * - ID3v2 (MP3): USLT (unsynchronized lyrics, including embedded LRC) and SYLT (synchronized lyrics)
 * - MP4/M4A: ©lyr atom
 *
 * Never modifies the source audio file.
 */
object EmbeddedLyricsExtractor {

    private const val MAX_TAG_READ_BYTES = 2 * 1024 * 1024 // 2 MB cap

    fun extract(filePath: String): EmbeddedLyricsResult? {
        if (filePath.isBlank()) return null
        val file = File(filePath)
        if (!file.exists() || !file.canRead() || !file.isFile) return null
        return runCatching {
            when (file.extension.lowercase(Locale.ROOT)) {
                "mp3" -> extractFromId3v2(file)
                "m4a", "mp4", "aac" -> extractFromMp4(file)
                else -> extractFromId3v2(file)
            }
        }.getOrNull()
    }

    private fun extractFromId3v2(file: File): EmbeddedLyricsResult? {
        RandomAccessFile(file, "r").use { raf ->
            if (raf.length() < 10) return null
            val header = ByteArray(10)
            raf.readFully(header)
            if (header[0] != 'I'.code.toByte() || header[1] != 'D'.code.toByte() || header[2] != '3'.code.toByte()) {
                return null
            }
            val majorVersion = header[3].toInt() and 0xFF
            if (majorVersion < 2 || majorVersion > 4) return null
            val tagSize = syncSafeInt(header, 6).coerceAtMost(MAX_TAG_READ_BYTES)
            if (tagSize <= 0) return null

            val payload = ByteArray(tagSize)
            val bytesRead = raf.read(payload)
            if (bytesRead <= 0) return null

            var offset = 0
            // Skip extended header if present (bit 6 of flags)
            val flags = header[5].toInt() and 0xFF
            if ((flags and 0x40) != 0 && bytesRead >= 4) {
                val extSize = if (majorVersion == 4) syncSafeInt(payload, 0) else bigEndianInt(payload, 0)
                offset += extSize.coerceAtLeast(0)
            }

            var plainUslt: String? = null
            var syncedSylt: String? = null

            val headerSize = if (majorVersion == 2) 6 else 10
            while (offset + headerSize <= bytesRead) {
                val frameId = if (majorVersion == 2) {
                    String(payload, offset, 3, StandardCharsets.ISO_8859_1)
                } else {
                    String(payload, offset, 4, StandardCharsets.ISO_8859_1)
                }
                if (frameId.all { it == '\u0000' }) break

                val frameSize = when (majorVersion) {
                    2 -> ((payload[offset + 3].toInt() and 0xFF) shl 16) or
                        ((payload[offset + 4].toInt() and 0xFF) shl 8) or
                        (payload[offset + 5].toInt() and 0xFF)
                    4 -> syncSafeInt(payload, offset + 4)
                    else -> bigEndianInt(payload, offset + 4)
                }
                offset += headerSize
                if (frameSize <= 0 || offset + frameSize > bytesRead) break

                when (frameId) {
                    "USLT", "ULT" -> {
                        val parsed = parseUsltFrame(payload, offset, frameSize)
                        if (!parsed.isNullOrBlank() && plainUslt == null) {
                            plainUslt = parsed
                        }
                    }
                    "SYLT", "SLT" -> {
                        val parsed = parseSyltFrame(payload, offset, frameSize)
                        if (!parsed.isNullOrBlank() && syncedSylt == null) {
                            syncedSylt = parsed
                        }
                    }
                }
                offset += frameSize
            }

            return if (syncedSylt != null || plainUslt != null) {
                EmbeddedLyricsResult(syncedLrc = syncedSylt, plainText = plainUslt)
            } else {
                null
            }
        }
    }

    private fun parseUsltFrame(data: ByteArray, start: Int, length: Int): String? {
        if (length < 5) return null
        val encoding = data[start].toInt() and 0xFF
        // Skip 1 byte encoding + 3 bytes language
        val contentStart = start + 4
        val end = start + length
        val charset = id3Charset(encoding)
        val descEnd = findNullTerminator(data, contentStart, end, encoding)
        val textStart = if (descEnd >= 0) descEnd else contentStart
        if (textStart >= end) return null
        return decodeId3Text(data, textStart, end - textStart, charset).trim().takeIf { it.isNotEmpty() }
    }

    private fun parseSyltFrame(data: ByteArray, start: Int, length: Int): String? {
        if (length < 7) return null
        val encoding = data[start].toInt() and 0xFF
        val timestampFormat = data[start + 4].toInt() and 0xFF
        // Only milliseconds format (2) is directly convertible to LRC timestamps
        if (timestampFormat != 2) return null
        val charset = id3Charset(encoding)
        val end = start + length
        val descEnd = findNullTerminator(data, start + 6, end, encoding)
        var pos = if (descEnd >= 0) descEnd else return null

        val builder = StringBuilder()
        while (pos < end) {
            val textEnd = findNullTerminator(data, pos, end, encoding)
            if (textEnd < 0) break
            val termSize = if (encoding == 1 || encoding == 2) 2 else 1
            val rawLen = (textEnd - termSize - pos).coerceAtLeast(0)
            val lineText = decodeId3Text(data, pos, rawLen, charset).replace("\r", "").replace("\n", " ").trim()
            pos = textEnd
            if (pos + 4 > end) break
            val ms = bigEndianInt(data, pos).toLong() and 0xFFFFFFFFL
            pos += 4
            if (lineText.isNotEmpty()) {
                val mins = ms / 60_000L
                val secs = (ms % 60_000L) / 1000L
                val centis = (ms % 1000L) / 10L
                builder.append(String.format(Locale.US, "[%02d:%02d.%02d]%s\n", mins, secs, centis, lineText))
            }
        }
        return builder.toString().trim().takeIf { it.isNotEmpty() }
    }

    private fun extractFromMp4(file: File): EmbeddedLyricsResult? {
        val size = file.length().coerceAtMost(MAX_TAG_READ_BYTES.toLong()).toInt()
        if (size < 16) return null
        val bytes = ByteArray(size)
        RandomAccessFile(file, "r").use { it.readFully(bytes) }
        // Search for '©lyr' atom (0xA9 'l' 'y' 'r') followed by 'data' sub-atom
        val marker = byteArrayOf(0xA9.toByte(), 'l'.code.toByte(), 'y'.code.toByte(), 'r'.code.toByte())
        for (i in 0 until bytes.size - 24) {
            if (bytes[i] == marker[0] && bytes[i + 1] == marker[1] && bytes[i + 2] == marker[2] && bytes[i + 3] == marker[3]) {
                val boxSize = bigEndianInt(bytes, (i - 4).coerceAtLeast(0))
                if (boxSize in 16..524288 && i - 4 + boxSize <= bytes.size) {
                    val dataPos = indexOfAscii(bytes, "data", i + 4, i - 4 + boxSize)
                    if (dataPos >= 0 && dataPos + 12 < i - 4 + boxSize) {
                        val textStart = dataPos + 12
                        val textLen = (i - 4 + boxSize) - textStart
                        if (textLen > 0) {
                            val text = String(bytes, textStart, textLen, StandardCharsets.UTF_8).trim()
                            if (text.isNotEmpty()) {
                                return EmbeddedLyricsResult(plainText = text)
                            }
                        }
                    }
                }
            }
        }
        return null
    }

    private fun indexOfAscii(data: ByteArray, target: String, from: Int, to: Int): Int {
        val bytes = target.toByteArray(StandardCharsets.ISO_8859_1)
        for (i in from..(to - bytes.size)) {
            var match = true
            for (j in bytes.indices) {
                if (data[i + j] != bytes[j]) {
                    match = false
                    break
                }
            }
            if (match) return i
        }
        return -1
    }

    private fun id3Charset(encoding: Int): Charset = when (encoding) {
        1 -> StandardCharsets.UTF_16
        2 -> StandardCharsets.UTF_16BE
        3 -> StandardCharsets.UTF_8
        else -> StandardCharsets.ISO_8859_1
    }

    private fun decodeId3Text(data: ByteArray, offset: Int, length: Int, charset: Charset): String {
        if (length <= 0) return ""
        return String(data, offset, length, charset).trim('\u0000', '\uFEFF')
    }

    private fun findNullTerminator(data: ByteArray, start: Int, end: Int, encoding: Int): Int {
        val isTwoByte = encoding == 1 || encoding == 2
        var i = start
        if (isTwoByte) {
            while (i + 1 < end) {
                if (data[i] == 0.toByte() && data[i + 1] == 0.toByte()) return i + 2
                i += 2
            }
        } else {
            while (i < end) {
                if (data[i] == 0.toByte()) return i + 1
                i++
            }
        }
        return -1
    }

    private fun syncSafeInt(data: ByteArray, offset: Int): Int {
        if (offset + 4 > data.size) return 0
        return ((data[offset].toInt() and 0x7F) shl 21) or
            ((data[offset + 1].toInt() and 0x7F) shl 14) or
            ((data[offset + 2].toInt() and 0x7F) shl 7) or
            (data[offset + 3].toInt() and 0x7F)
    }

    private fun bigEndianInt(data: ByteArray, offset: Int): Int {
        if (offset + 4 > data.size) return 0
        return ((data[offset].toInt() and 0xFF) shl 24) or
            ((data[offset + 1].toInt() and 0xFF) shl 16) or
            ((data[offset + 2].toInt() and 0xFF) shl 8) or
            (data[offset + 3].toInt() and 0xFF)
    }
}

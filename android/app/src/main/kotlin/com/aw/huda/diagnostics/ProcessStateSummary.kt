package com.aw.huda.diagnostics

import java.util.concurrent.atomic.AtomicReference

/**
 * `ActivityManager.setProcessStateSummary` payload (plan Phase 4 item 6):
 * `v1|<versionCode>|<session id, base64url, 22 chars>|<fg 0/1>|<route>`, at
 * most [MAX_BYTES] bytes. Empty fields are unknown (`null`). The drain
 * thread's build-only baseline is `v1|<versionCode>|||`, or with the route
 * [STARTED_LOCKED] when its process started before the first unlock (no
 * Flutter UI can run then; routes always start with `/`). It survives the process's death inside its
 * `ApplicationExitInfo`, which is what attributes a crash read after an update
 * to the build that crashed (principle 7) and matches it to its session.
 */
internal object ProcessStateSummary {
    const val MAX_BYTES = 128
    const val MAX_ROUTE_CHARS = 84
    const val STARTED_LOCKED = "!locked"

    data class Decoded(
        val build: Long?,
        val sessionId: String?,
        val foreground: Boolean?,
        val route: String?,
        val startedLocked: Boolean = false,
    ) {
        fun toMap(): Map<String, Any?> = linkedMapOf<String, Any?>(
            "build" to build,
            "session_id" to sessionId,
            "foreground" to foreground,
            "route" to route,
        ).also { if (startedLocked) it["started_locked"] = true }
    }

    /**
     * An unknown [versionCode] or [foreground] is an empty field, which
     * decodes to `null` (never `0` or `false`).
     */
    fun encode(versionCode: Long?, sessionId: String?, foreground: Boolean?, route: String?): ByteArray {
        val session = sessionId?.let { uuidToBase64Url(it) } ?: ""
        val fg = when (foreground) {
            true -> "1"
            false -> "0"
            null -> ""
        }
        val prefix = "v1|${versionCode ?: ""}|$session|$fg|"
        val prefixBytes = prefix.toByteArray(Charsets.UTF_8)
        val budget = (MAX_BYTES - prefixBytes.size).coerceAtLeast(0)
        val clean = sanitizeRoute(route)
        val routeBytes = fitUtf8(clean, budget)
        return prefixBytes + routeBytes
    }

    fun decode(bytes: ByteArray?): Decoded? {
        if (bytes == null || bytes.isEmpty() || bytes.size > MAX_BYTES * 2) return null
        val text = try {
            String(bytes, Charsets.UTF_8)
        } catch (_: Throwable) {
            return null
        }
        val parts = text.split('|', limit = 5)
        if (parts.size < 4 || parts[0] != "v1") return null
        val build = parts[1].toLongOrNull()
        val session = if (parts[2].isEmpty()) null else base64UrlToUuid(parts[2])
        val foreground = when (parts[3]) {
            "1" -> true
            "0" -> false
            else -> null
        }
        val route = parts.getOrNull(4)?.takeIf { it.isNotEmpty() }
        if (route == STARTED_LOCKED) return Decoded(build, session, foreground, null, startedLocked = true)
        return Decoded(build, session, foreground, route)
    }

    /** `|` and control characters would break the format; routes are names. */
    private fun sanitizeRoute(route: String?): String {
        if (route.isNullOrEmpty()) return ""
        val out = StringBuilder(minOf(route.length, MAX_ROUTE_CHARS))
        for (c in route) {
            if (out.length >= MAX_ROUTE_CHARS) break
            out.append(if (c == '|' || c < ' ' || c == '\u007f') '_' else c)
        }
        // Don't leave half a surrogate pair at the cut.
        if (out.isNotEmpty() && Character.isHighSurrogate(out[out.length - 1])) out.setLength(out.length - 1)
        return out.toString()
    }

    /** The longest prefix of [text] whose UTF-8 encoding fits in [budget]. */
    private fun fitUtf8(text: String, budget: Int): ByteArray {
        var bytes = text.toByteArray(Charsets.UTF_8)
        if (bytes.size <= budget) return bytes
        var end = text.length
        while (end > 0) {
            end -= 1
            if (end > 0 && Character.isLowSurrogate(text[end]) && Character.isHighSurrogate(text[end - 1])) end -= 1
            bytes = text.substring(0, end).toByteArray(Charsets.UTF_8)
            if (bytes.size <= budget) return bytes
        }
        return ByteArray(0)
    }

    private const val ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
    private val HEX_UUID = Regex("^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$")

    /** 16 UUID bytes as unpadded base64url (22 chars), or `null` for a non-UUID. */
    fun uuidToBase64Url(uuid: String): String? {
        if (!HEX_UUID.matches(uuid)) return null
        val hex = uuid.replace("-", "")
        val bytes = ByteArray(16) { i -> hex.substring(i * 2, i * 2 + 2).toInt(16).toByte() }
        val out = StringBuilder(22)
        var i = 0
        while (i < 16) {
            val b0 = bytes[i].toInt() and 0xFF
            val b1 = if (i + 1 < 16) bytes[i + 1].toInt() and 0xFF else 0
            val b2 = if (i + 2 < 16) bytes[i + 2].toInt() and 0xFF else 0
            val chunk = (b0 shl 16) or (b1 shl 8) or b2
            val chars = when (16 - i) {
                1 -> 2
                2 -> 3
                else -> 4
            }
            for (k in 0 until chars) out.append(ALPHABET[(chunk shr (18 - 6 * k)) and 0x3F])
            i += 3
        }
        return out.toString()
    }

    /** The inverse of [uuidToBase64Url]; `null` for anything malformed. */
    fun base64UrlToUuid(text: String): String? {
        if (text.length != 22) return null
        val bytes = ByteArray(16)
        var bits = 0
        var bitCount = 0
        var index = 0
        for (c in text) {
            val value = ALPHABET.indexOf(c)
            if (value < 0) return null
            bits = (bits shl 6) or value
            bitCount += 6
            if (bitCount >= 8) {
                bitCount -= 8
                if (index < 16) bytes[index++] = ((bits shr bitCount) and 0xFF).toByte()
            }
        }
        if (index != 16) return null
        val digits = "0123456789abcdef"
        val hex = buildString(32) {
            for (b in bytes) {
                append(digits[(b.toInt() shr 4) and 0xF])
                append(digits[b.toInt() and 0xF])
            }
        }
        return "${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-" +
            "${hex.substring(16, 20)}-${hex.substring(20)}"
    }
}

/**
 * The summary this process set last, kept in memory too: JVM and handled
 * records carry it on every API level (the OS keeps it only from API 30).
 *
 * Two writers: Dart (session, foreground, route; after the first frame) and
 * the drain thread's baseline (build only, for background-only and
 * pre-first-frame processes). The baseline is a compare-and-set against
 * "nothing set yet", and both writers apply their bytes to the OS under one
 * lock, so a Dart value set later always wins, in memory and in the OS.
 */
internal object ProcessState {
    private val ref = AtomicReference<ProcessStateSummary.Decoded?>(null)
    private val apply = Any()

    val current: ProcessStateSummary.Decoded? get() = ref.get()

    /** Dart's value: always replaces what is there. */
    fun set(bytes: ByteArray, toOs: (ByteArray) -> Unit) {
        synchronized(apply) {
            ref.set(ProcessStateSummary.decode(bytes))
            toOs(bytes)
        }
    }

    /** The build-only baseline: only while nothing is set. Returns whether it was applied. */
    fun setBaseline(bytes: ByteArray, toOs: (ByteArray) -> Unit): Boolean {
        synchronized(apply) {
            if (!ref.compareAndSet(null, ProcessStateSummary.decode(bytes))) return false
            toOs(bytes)
            return true
        }
    }

    fun clear(fromOs: () -> Unit) {
        synchronized(apply) {
            ref.set(null)
            try {
                fromOs()
            } catch (_: Exception) {
            }
        }
    }

    internal fun resetForTest() = ref.set(null)
}

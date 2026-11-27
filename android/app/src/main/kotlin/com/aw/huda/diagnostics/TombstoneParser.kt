package com.aw.huda.diagnostics

/**
 * Reduces an Android protobuf tombstone (`ApplicationExitInfo.getTraceInputStream()`
 * for `REASON_CRASH_NATIVE`, API 31+) to compact JSON (plan Phase 4 item 4).
 *
 * Field numbers are from AOSP `system/core/debuggerd/proto/tombstone.proto` at
 * commit `a3b721a32242006b59cb12bd62c9133632af3a2d`:
 * https://android.googlesource.com/platform/system/core/+/a3b721a32242006b59cb12bd62c9133632af3a2d/debuggerd/proto/tombstone.proto
 * (the same file as `refs/heads/main` on 2026-11-28, sha1 of the text
 * `76c9958be41cc46f2bf28ecc27d7599dc6c5b74c`).
 *
 * Kept: arch, build_fingerprint, revision, pid, tid, process_uptime,
 * signal_info (without its memory dump), abort_message, causes
 * (human_readable), threads (the crashing one with registers and up to 64
 * frames; up to 31 others with 16 frames each), and only the memory mappings
 * whose build id a kept frame references.
 * **Dropped, never decoded:** selinux_label, command_line, log_buffers
 * (logcat), open_fds, every memory dump, crash_details, stack history,
 * guest threads, the sender's uid/pid.
 *
 * [parse] never throws. Malformed or truncated input gives `null`, or what was
 * read before the damage with `"truncated_input": true` when that already
 * holds the signal or a thread.
 */
internal object TombstoneParser {
    const val MAX_INPUT_BYTES = 8 * 1024 * 1024
    const val MAX_CRASHING_FRAMES = 64
    const val MAX_OTHER_FRAMES = 16
    const val MAX_THREADS = 32
    const val MAX_MAPPINGS = 32
    const val MAX_ABORT_CHARS = 512

    // Tombstone
    private const val T_ARCH = 1
    private const val T_BUILD_FINGERPRINT = 2
    private const val T_REVISION = 3
    private const val T_PID = 5
    private const val T_TID = 6
    private const val T_SIGNAL_INFO = 10
    private const val T_ABORT_MESSAGE = 14
    private const val T_CAUSES = 15
    private const val T_THREADS = 16
    private const val T_MEMORY_MAPPINGS = 17
    private const val T_PROCESS_UPTIME = 20

    // Signal
    private const val S_NUMBER = 1
    private const val S_NAME = 2
    private const val S_CODE = 3
    private const val S_CODE_NAME = 4
    private const val S_HAS_SENDER = 5
    private const val S_HAS_FAULT_ADDRESS = 8
    private const val S_FAULT_ADDRESS = 9

    // Cause
    private const val C_HUMAN_READABLE = 1

    // map<uint32, Thread> entry
    private const val E_KEY = 1
    private const val E_VALUE = 2

    // Thread
    private const val TH_ID = 1
    private const val TH_NAME = 2
    private const val TH_REGISTERS = 3
    private const val TH_CURRENT_BACKTRACE = 4

    // Register
    private const val R_NAME = 1
    private const val R_U64 = 2

    // BacktraceFrame
    private const val F_REL_PC = 1
    private const val F_FUNCTION_NAME = 4
    private const val F_FUNCTION_OFFSET = 5
    private const val F_FILE_NAME = 6
    private const val F_BUILD_ID = 8

    // MemoryMapping
    private const val M_BEGIN = 1
    private const val M_END = 2
    private const val M_OFFSET = 3
    private const val M_EXECUTE = 6
    private const val M_MAPPING_NAME = 7
    private const val M_BUILD_ID = 8
    private const val M_LOAD_BIAS = 9

    private val ARCH_NAMES = arrayOf("arm32", "arm64", "x86", "x86_64", "riscv64", "none")

    private class Frame(
        var relPc: Long = 0,
        var function: String? = null,
        var offset: Long = 0,
        var fileName: String? = null,
        var buildId: String? = null,
    )

    private class ThreadInfo(
        var id: Long = 0,
        var name: String? = null,
        val registers: MutableList<Pair<String, Long>> = ArrayList(),
        val frames: MutableList<Frame> = ArrayList(),
        var framesTotal: Int = 0,
    )

    private class Mapping(
        var begin: Long = 0,
        var end: Long = 0,
        var offset: Long = 0,
        var execute: Boolean = false,
        var name: String? = null,
        var buildId: String? = null,
        var loadBias: Long = 0,
    )

    private class Signal(
        var number: Long = 0,
        var name: String? = null,
        var code: Long = 0,
        var codeName: String? = null,
        var hasSender: Boolean = false,
        var hasFaultAddress: Boolean = false,
        var faultAddress: Long = 0,
    )

    fun parse(bytes: ByteArray): Map<String, Any?>? = try {
        parseInner(bytes)
    } catch (_: Throwable) {
        null
    }

    private fun parseInner(bytes: ByteArray): Map<String, Any?>? {
        if (bytes.isEmpty() || bytes.size > MAX_INPUT_BYTES) return null
        var arch: Long? = null
        var fingerprint: String? = null
        var revision: String? = null
        var pid: Long? = null
        var tid: Long? = null
        var uptime: Long? = null
        var signal: Signal? = null
        var abort: String? = null
        val causes = ArrayList<String>()
        val threads = ArrayList<ThreadInfo>()
        val mappings = ArrayList<Mapping>()
        var truncated = false

        val reader = ProtoReader(bytes)
        try {
            while (!reader.atEnd()) {
                val tag = reader.readTag()
                val field = tag ushr 3
                val wire = tag and 7
                when {
                    field == T_ARCH && wire == 0 -> arch = reader.readVarint()
                    field == T_BUILD_FINGERPRINT && wire == 2 -> fingerprint = reader.readString(256)
                    field == T_REVISION && wire == 2 -> revision = reader.readString(64)
                    field == T_PID && wire == 0 -> pid = reader.readVarint()
                    field == T_TID && wire == 0 -> tid = reader.readVarint()
                    field == T_PROCESS_UPTIME && wire == 0 -> uptime = reader.readVarint()
                    field == T_SIGNAL_INFO && wire == 2 -> signal = readSignal(reader.readMessage())
                    field == T_ABORT_MESSAGE && wire == 2 -> abort = reader.readString(MAX_ABORT_CHARS)
                    field == T_CAUSES && wire == 2 -> {
                        val cause = readCause(reader.readMessage())
                        if (cause != null && causes.size < 8) causes.add(cause)
                    }
                    field == T_THREADS && wire == 2 -> {
                        val thread = readThreadEntry(reader.readMessage())
                        if (thread != null && threads.size < 1024) threads.add(thread)
                    }
                    field == T_MEMORY_MAPPINGS && wire == 2 -> {
                        val sub = reader.readMessage()
                        if (mappings.size < 8192) mappings.add(readMapping(sub))
                    }
                    else -> reader.skip(wire)
                }
            }
        } catch (_: ProtoReader.Malformed) {
            truncated = true
        }
        if (truncated && signal == null && threads.isEmpty()) return null
        if (signal == null && threads.isEmpty() && pid == null) return null

        val crashingId = tid
        val crashing = threads.firstOrNull { crashingId != null && it.id == crashingId }
        val ordered = ArrayList<ThreadInfo>()
        if (crashing != null) ordered.add(crashing)
        for (thread in threads.sortedBy { it.id }) {
            if (ordered.size >= MAX_THREADS) break
            if (thread !== crashing) ordered.add(thread)
        }

        val keptBuildIds = LinkedHashMap<String, String?>()
        val threadMaps = ordered.map { thread ->
            val isCrashing = thread === crashing
            val limit = if (isCrashing) MAX_CRASHING_FRAMES else MAX_OTHER_FRAMES
            val frames = thread.frames.take(limit).map { frame ->
                val module = moduleName(frame.fileName)
                frame.buildId?.takeIf { it.isNotEmpty() }?.let { id ->
                    if (!keptBuildIds.containsKey(id)) keptBuildIds[id] = module
                }
                linkedMapOf<String, Any?>(
                    "rel_pc" to hex(frame.relPc),
                    "function" to frame.function?.takeIf { it.isNotEmpty() },
                    "offset" to frame.offset,
                    "module" to module,
                    "build_id" to frame.buildId?.takeIf { it.isNotEmpty() },
                )
            }
            linkedMapOf<String, Any?>(
                "id" to thread.id,
                "name" to thread.name,
                "crashed" to isCrashing,
                "frames" to frames,
                "frames_total" to thread.framesTotal,
            ).also { map ->
                if (isCrashing && thread.registers.isNotEmpty()) {
                    map["registers"] = linkedMapOf<String, Any?>().apply {
                        for ((name, value) in thread.registers) put(name, hex(value))
                    }
                }
            }
        }

        val mappingMaps = ArrayList<Map<String, Any?>>()
        for ((buildId, module) in keptBuildIds) {
            if (mappingMaps.size >= MAX_MAPPINGS) break
            val candidates = mappings.filter { it.buildId == buildId }
            val mapping = candidates.firstOrNull { it.execute } ?: candidates.firstOrNull() ?: continue
            mappingMaps.add(
                linkedMapOf(
                    "module" to (module ?: moduleName(mapping.name)),
                    "build_id" to buildId,
                    "begin" to hex(mapping.begin),
                    "end" to hex(mapping.end),
                    "offset" to hex(mapping.offset),
                    "load_bias" to hex(mapping.loadBias),
                ),
            )
        }

        return linkedMapOf(
            // proto3 leaves out a default enum: no field 1 means ARM32 (= 0).
            "arch" to (arch ?: 0L).let { ARCH_NAMES.getOrNull(it.toInt()) ?: "arch_$it" },
            "build_fingerprint" to fingerprint,
            "revision" to revision,
            "pid" to pid,
            "tid" to tid,
            "process_uptime_s" to uptime,
            "signal" to signal?.let {
                linkedMapOf(
                    "number" to it.number.toInt(),
                    "name" to it.name,
                    "code" to it.code.toInt(),
                    "code_name" to it.codeName,
                    "has_sender" to it.hasSender,
                    "fault_address" to if (it.hasFaultAddress) hex(it.faultAddress) else null,
                )
            },
            "abort_message" to abort?.takeIf { it.isNotEmpty() },
            "causes" to causes,
            "threads" to threadMaps,
            "threads_total" to threads.size,
            "mappings" to mappingMaps,
            "truncated_input" to truncated,
        )
    }

    private fun readSignal(reader: ProtoReader): Signal {
        val signal = Signal()
        while (!reader.atEnd()) {
            val tag = reader.readTag()
            val field = tag ushr 3
            val wire = tag and 7
            when {
                field == S_NUMBER && wire == 0 -> signal.number = reader.readVarint()
                field == S_NAME && wire == 2 -> signal.name = reader.readString(32)
                field == S_CODE && wire == 0 -> signal.code = reader.readVarint()
                field == S_CODE_NAME && wire == 2 -> signal.codeName = reader.readString(48)
                field == S_HAS_SENDER && wire == 0 -> signal.hasSender = reader.readVarint() != 0L
                field == S_HAS_FAULT_ADDRESS && wire == 0 -> signal.hasFaultAddress = reader.readVarint() != 0L
                field == S_FAULT_ADDRESS && wire == 0 -> signal.faultAddress = reader.readVarint()
                else -> reader.skip(wire)
            }
        }
        return signal
    }

    private fun readCause(reader: ProtoReader): String? {
        var text: String? = null
        while (!reader.atEnd()) {
            val tag = reader.readTag()
            if (tag ushr 3 == C_HUMAN_READABLE && tag and 7 == 2) text = reader.readString(500)
            else reader.skip(tag and 7)
        }
        return text?.takeIf { it.isNotEmpty() }
    }

    private fun readThreadEntry(reader: ProtoReader): ThreadInfo? {
        var key: Long? = null
        var thread: ThreadInfo? = null
        while (!reader.atEnd()) {
            val tag = reader.readTag()
            val field = tag ushr 3
            val wire = tag and 7
            when {
                field == E_KEY && wire == 0 -> key = reader.readVarint()
                field == E_VALUE && wire == 2 -> thread = readThread(reader.readMessage())
                else -> reader.skip(wire)
            }
        }
        val result = thread ?: return null
        if (result.id == 0L && key != null) result.id = key
        return result
    }

    private fun readThread(reader: ProtoReader): ThreadInfo {
        val thread = ThreadInfo()
        while (!reader.atEnd()) {
            val tag = reader.readTag()
            val field = tag ushr 3
            val wire = tag and 7
            when {
                field == TH_ID && wire == 0 -> thread.id = reader.readVarint().toInt().toLong()
                field == TH_NAME && wire == 2 -> thread.name = reader.readString(64)
                field == TH_REGISTERS && wire == 2 -> {
                    val register = readRegister(reader.readMessage())
                    if (register != null && thread.registers.size < 64) thread.registers.add(register)
                }
                field == TH_CURRENT_BACKTRACE && wire == 2 -> {
                    val sub = reader.readMessage()
                    thread.framesTotal += 1
                    if (thread.frames.size < MAX_CRASHING_FRAMES) thread.frames.add(readFrame(sub))
                }
                else -> reader.skip(wire)
            }
        }
        return thread
    }

    private fun readRegister(reader: ProtoReader): Pair<String, Long>? {
        var name: String? = null
        var value = 0L
        while (!reader.atEnd()) {
            val tag = reader.readTag()
            val field = tag ushr 3
            val wire = tag and 7
            when {
                field == R_NAME && wire == 2 -> name = reader.readString(16)
                field == R_U64 && wire == 0 -> value = reader.readVarint()
                else -> reader.skip(wire)
            }
        }
        return name?.let { it to value }
    }

    private fun readFrame(reader: ProtoReader): Frame {
        val frame = Frame()
        while (!reader.atEnd()) {
            val tag = reader.readTag()
            val field = tag ushr 3
            val wire = tag and 7
            when {
                field == F_REL_PC && wire == 0 -> frame.relPc = reader.readVarint()
                field == F_FUNCTION_NAME && wire == 2 -> frame.function = reader.readString(256)
                field == F_FUNCTION_OFFSET && wire == 0 -> frame.offset = reader.readVarint()
                field == F_FILE_NAME && wire == 2 -> frame.fileName = reader.readString(512)
                field == F_BUILD_ID && wire == 2 -> frame.buildId = reader.readString(80)
                else -> reader.skip(wire)
            }
        }
        return frame
    }

    private fun readMapping(reader: ProtoReader): Mapping {
        val mapping = Mapping()
        while (!reader.atEnd()) {
            val tag = reader.readTag()
            val field = tag ushr 3
            val wire = tag and 7
            when {
                field == M_BEGIN && wire == 0 -> mapping.begin = reader.readVarint()
                field == M_END && wire == 0 -> mapping.end = reader.readVarint()
                field == M_OFFSET && wire == 0 -> mapping.offset = reader.readVarint()
                field == M_EXECUTE && wire == 0 -> mapping.execute = reader.readVarint() != 0L
                field == M_MAPPING_NAME && wire == 2 -> mapping.name = reader.readString(512)
                field == M_BUILD_ID && wire == 2 -> mapping.buildId = reader.readString(80)
                field == M_LOAD_BIAS && wire == 0 -> mapping.loadBias = reader.readVarint()
                else -> reader.skip(wire)
            }
        }
        return mapping
    }

    /**
     * `libflutter.so` for `/data/app/~~x/com.aw.huda-y/base.apk!libflutter.so`,
     * `libc.so` for `/apex/.../libc.so`. The folders can name the install, so
     * only the module name crosses to Dart.
     */
    fun moduleName(path: String?): String? {
        if (path.isNullOrEmpty()) return null
        val inApk = path.substringAfterLast('!', "")
        if (inApk.isNotEmpty()) return inApk.substringAfterLast('/')
        if (path.startsWith("[")) return path
        return path.substringAfterLast('/').takeIf { it.isNotEmpty() }
    }

    private fun hex(value: Long): String = "0x" + java.lang.Long.toHexString(value)
}

/**
 * A minimal protobuf wire-format reader (varint, fixed64, length-delimited,
 * fixed32; unknown fields skipped). Every read is bounds-checked and throws
 * [Malformed] instead of reading past its window.
 */
internal class ProtoReader(
    private val buffer: ByteArray,
    start: Int = 0,
    private val limit: Int = buffer.size,
) {
    class Malformed(message: String) : Exception(message)

    private var position = start

    init {
        if (start < 0 || limit > buffer.size || start > limit) throw Malformed("window")
    }

    fun atEnd(): Boolean = position >= limit

    fun readTag(): Int {
        val tag = readVarint()
        if (tag <= 0 || tag > Int.MAX_VALUE || (tag ushr 3) == 0L) throw Malformed("tag")
        return tag.toInt()
    }

    fun readVarint(): Long {
        var result = 0L
        var shift = 0
        while (shift < 64) {
            if (position >= limit) throw Malformed("varint")
            val b = buffer[position++].toInt()
            result = result or ((b and 0x7F).toLong() shl shift)
            if (b and 0x80 == 0) return result
            shift += 7
        }
        throw Malformed("varint too long")
    }

    private fun need(count: Int) {
        if (count < 0 || limit - position < count) throw Malformed("short")
    }

    private fun readLength(): Int {
        val length = readVarint()
        if (length < 0 || length > (limit - position).toLong()) throw Malformed("length")
        return length.toInt()
    }

    fun readMessage(): ProtoReader {
        val length = readLength()
        val sub = ProtoReader(buffer, position, position + length)
        position += length
        return sub
    }

    /** At most [maxChars] characters; longer strings are cut (not an error). */
    fun readString(maxChars: Int): String {
        val length = readLength()
        val take = minOf(length, maxChars * 4)
        val text = String(buffer, position, take, Charsets.UTF_8)
        position += length
        return if (text.length > maxChars) text.substring(0, maxChars) else text
    }

    fun skip(wire: Int) {
        when (wire) {
            0 -> readVarint()
            1 -> {
                need(8)
                position += 8
            }
            2 -> {
                // Read the length first: `position += readLength()` would add
                // to the position from before the length's own bytes.
                val length = readLength()
                position += length
            }
            5 -> {
                need(4)
                position += 4
            }
            else -> throw Malformed("wire type $wire")
        }
    }
}

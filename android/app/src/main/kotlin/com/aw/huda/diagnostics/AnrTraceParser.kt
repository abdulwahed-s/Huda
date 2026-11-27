package com.aw.huda.diagnostics

/**
 * Trims an ANR trace (`ApplicationExitInfo.getTraceInputStream()` for
 * `REASON_ANR`, plain text) for the envelope (plan Phase 4 item 5).
 *
 * Keeps the `----- pid … at … -----` header, the `"main"` thread block in full,
 * and up to 10 other threads that hold or wait on a lock or run `com.aw.huda`
 * code. Drops everything else, including `Cmd line:` and every line that looks
 * like an environment or build property, and caps the text at [MAX_CHARS].
 * The main thread's frames are also returned as structured data (for the
 * fingerprint: `anr` + the top 3 main-thread frames).
 *
 * [parse] never throws.
 */
internal object AnrTraceParser {
    const val MAX_CHARS = 64 * 1024
    const val MAX_INPUT_CHARS = 4 * 1024 * 1024
    const val MAX_OTHER_THREADS = 10
    const val MAX_MAIN_FRAMES = 64

    private val HEADER = Regex("^----- pid \\d+ at .* -----$")
    private val THREAD_START = Regex("^\"(.*)\"(?: daemon)? prio=.*$|^\"(.*)\" .*\\(not attached\\)$|^\"([^\"]*)\".*$")
    private val JAVA_FRAME = Regex("^\\s+at (.+)\\.([^.(]+)\\((.*)\\)\\s*$")
    private val NATIVE_FRAME = Regex("^\\s+native: #\\d+ pc ([0-9a-fA-F]+)\\s+(\\S+)(.*)$")
    private val BUILD_ID = Regex("\\(BuildId: ([0-9a-fA-F]+)\\)")
    private val MAP_OFFSET = Regex("\\(offset 0x[0-9a-fA-F]+\\)")
    private val LOCK_LINE = Regex("^\\s+- (locked|waiting to lock|waiting on|sleeping on|parking to wait for) ")
    private val APP_FRAME = Regex("^\\s+at com\\.aw\\.huda[.$]")

    /** An installed APK's folder: `/data/app/~~<random>==/com.aw.huda-<random>==/…`. */
    private val INSTALL_PATH = Regex("/data/app/[^\\s)]+")

    private val DROPPED_PREFIXES = listOf(
        "Cmd line:", "Build fingerprint:", "ABI:", "Build type:", "Debug info:", "Zygote loaded classes",
        "Dumping ", "Intern table:", "JNI:", "Heap:", "Total ", "suspend all histogram", "DALVIK THREADS",
        "Process memory", "Classes initialized", "Registered native bytes",
    )

    fun parse(trace: String?): Map<String, Any?>? = try {
        if (trace.isNullOrEmpty()) null else parseInner(trace)
    } catch (_: Throwable) {
        null
    }

    private class Block(val name: String, val lines: MutableList<String> = ArrayList())

    private fun parseInner(input: String): Map<String, Any?> {
        val text = if (input.length > MAX_INPUT_CHARS) input.substring(0, MAX_INPUT_CHARS) else input
        var header: String? = null
        val blocks = ArrayList<Block>()
        var current: Block? = null
        var threadsTotal = 0
        for (raw in text.lineSequence()) {
            val line = raw.trimEnd('\r')
            if (header == null && HEADER.matches(line)) {
                header = line
                continue
            }
            if (line.startsWith("----- end ")) {
                current = null
                continue
            }
            if (line.startsWith("\"")) {
                val match = THREAD_START.matchEntire(line)
                val name = match?.groupValues?.drop(1)?.firstOrNull { it.isNotEmpty() }
                if (name != null) {
                    threadsTotal += 1
                    current = Block(name).also { it.lines.add(withoutInstallPaths(line)) }
                    blocks.add(current)
                    continue
                }
            }
            if (line.isBlank()) {
                current = null
                continue
            }
            val block = current ?: continue
            if (DROPPED_PREFIXES.any { line.startsWith(it) }) continue
            if (block.lines.size < 400) block.lines.add(withoutInstallPaths(line))
        }

        val main = blocks.firstOrNull { it.name == "main" }
        val others = blocks.filter { it !== main && isInteresting(it) }.take(MAX_OTHER_THREADS)

        val out = StringBuilder()
        header?.let { out.append(it).append('\n') }
        var truncated = false
        for (block in listOfNotNull(main) + others) {
            if (out.isNotEmpty()) out.append('\n')
            for (line in block.lines) {
                if (out.length + line.length + 1 > MAX_CHARS) {
                    truncated = true
                    break
                }
                out.append(line).append('\n')
            }
            if (truncated) break
        }

        return linkedMapOf(
            "text" to out.toString(),
            "main_frames" to (main?.let { frames(it) } ?: emptyList<Map<String, Any?>>()),
            "main_state" to main?.lines?.firstOrNull()?.let { stateOf(it) },
            "threads_total" to threadsTotal,
            "threads_kept" to (if (main != null) 1 else 0) + others.size,
            "truncated" to truncated,
        )
    }

    /**
     * Holds or waits on a lock, or runs Huda's own Java code. A native frame
     * in Huda's APK (`…/com.aw.huda-…/base.apk`) doesn't count: every Flutter
     * thread has those.
     */
    private fun isInteresting(block: Block): Boolean = block.lines.any { line ->
        LOCK_LINE.containsMatchIn(line) || APP_FRAME.containsMatchIn(line) || line.contains(" held by thread ")
    }

    /**
     * The install folder names are random per install: only the module name
     * stays (`/data/app/~~x==/com.aw.huda-y==/base.apk!libflutter.so` →
     * `libflutter.so`).
     */
    fun withoutInstallPaths(line: String): String =
        if (!line.contains("/data/app/")) line
        else INSTALL_PATH.replace(line) { match -> TombstoneParser.moduleName(match.value) ?: "<app>" }

    /** `Sleeping`, `Blocked`, `Native`, ... (the word after `tid=N`). */
    private fun stateOf(threadLine: String): String? =
        Regex("tid=\\d+ (\\w+)").find(threadLine)?.groupValues?.get(1)

    private fun frames(block: Block): List<Map<String, Any?>> {
        val out = ArrayList<Map<String, Any?>>()
        for (line in block.lines) {
            if (out.size >= MAX_MAIN_FRAMES) break
            val java = JAVA_FRAME.matchEntire(line)
            if (java != null) {
                val location = java.groupValues[3]
                val file = location.substringBefore(':').takeIf { it.isNotEmpty() && it != "Native method" && it != "Unknown Source" }
                val lineNumber = location.substringAfter(':', "").toIntOrNull()
                out.add(
                    linkedMapOf(
                        "class" to java.groupValues[1],
                        "method" to java.groupValues[2],
                        "file" to file,
                        "line" to lineNumber,
                        "native_method" to (location == "Native method"),
                    ),
                )
                continue
            }
            val native = NATIVE_FRAME.matchEntire(line)
            if (native != null) {
                // `(offset 0x…)` (mapping offset), `(function+12)`, `(BuildId: …)`, in that order, each optional.
                val rest = native.groupValues[3]
                val symbol = rest.replace(BUILD_ID, "").replace(MAP_OFFSET, "").trim()
                val function = if (symbol.startsWith("(") && symbol.endsWith(")")) {
                    symbol.substring(1, symbol.length - 1).substringBeforeLast('+').takeIf { it.isNotEmpty() }
                } else {
                    null
                }
                out.add(
                    linkedMapOf(
                        "rel_pc" to "0x" + native.groupValues[1].trimStart('0').ifEmpty { "0" }.lowercase(),
                        "module" to TombstoneParser.moduleName(native.groupValues[2]),
                        "function" to function,
                        "build_id" to BUILD_ID.find(rest)?.groupValues?.get(1),
                    ),
                )
            }
        }
        return out
    }
}

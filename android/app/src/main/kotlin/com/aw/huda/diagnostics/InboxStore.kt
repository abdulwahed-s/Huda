package com.aw.huda.diagnostics

import java.io.File
import java.io.FileOutputStream
import java.io.IOException

internal data class InboxEntry(
    val name: String,
    val type: String,
    val pid: Int,
    val timestamp: Long,
    val tags: Map<Char, Long>,
    val bytes: Long,
    val file: File,
) {
    val reason: Int? get() = tags['r']?.toInt()
    val importance: Int? get() = tags['i']?.toInt()
    val uptimeMs: Long? get() = tags['u']

    companion object {
        private val PATTERN = Regex("^(jvm|exit|handled)-(\\d{1,10})-(\\d{1,16})((?:-[a-z]\\d{1,16})*)\\.json$")
        private val TAG = Regex("-([a-z])(\\d{1,16})")

        fun parse(name: String, bytes: Long = 0, file: File = File(name)): InboxEntry? {
            val match = PATTERN.matchEntire(name) ?: return null
            val pid = match.groupValues[2].toIntOrNull() ?: return null
            val timestamp = match.groupValues[3].toLongOrNull() ?: return null
            val tags = HashMap<Char, Long>()
            for (tag in TAG.findAll(match.groupValues[4])) {
                tag.groupValues[2].toLongOrNull()?.let { tags[tag.groupValues[1][0]] = it }
            }
            return InboxEntry(name, match.groupValues[1], pid, timestamp, tags, bytes, file)
        }

        fun jvmName(pid: Int, timestamp: Long, uptimeMs: Long?): String =
            "jvm-$pid-$timestamp${uptimeMs?.let { "-u${it.coerceAtLeast(0)}" } ?: ""}.json"

        fun exitName(pid: Int, timestamp: Long, reason: Int, importance: Int, uptimeMs: Long?): String =
            "exit-$pid-$timestamp-r${reason.coerceAtLeast(0)}-i${importance.coerceAtLeast(0)}" +
                "${uptimeMs?.let { "-u${it.coerceAtLeast(0)}" } ?: ""}.json"

        fun handledName(pid: Int, timestamp: Long, seq: Int): String = "handled-$pid-$timestamp-n$seq.json"
    }
}

internal class InboxStore(val root: File) {
    val inbox = File(root, "inbox")
    private val stateFile = File(root, "state")

    fun write(name: String, text: String): Boolean = try {
        writeAtomic(File(inbox, name), text.toByteArray(Charsets.UTF_8))
        true
    } catch (_: Throwable) {
        false
    }

    fun files(): List<InboxEntry> = try {
        (inbox.listFiles() ?: emptyArray()).mapNotNull { file ->
            if (!file.isFile) null else InboxEntry.parse(file.name, file.length(), file)
        }.sortedWith(compareBy({ it.timestamp }, { it.name }))
    } catch (_: Throwable) {
        emptyList()
    }

    fun collectable(selfPid: Int): List<InboxEntry> = files().filter { it.pid != selfPid || it.type == "handled" }

    fun read(entry: InboxEntry, maxBytes: Long = MAX_READ_BYTES): Read = try {
        if (entry.file.length() > maxBytes) Read.TooLarge else Read.Text(entry.file.readText(Charsets.UTF_8))
    } catch (_: Throwable) {
        Read.Failed
    }

    sealed class Read {
        class Text(val text: String) : Read()
        object TooLarge : Read()
        object Failed : Read()
    }

    fun delete(names: Collection<String>): Int {
        var deleted = 0
        for (name in names) {
            if (InboxEntry.parse(name) == null) continue
            try {
                val file = File(inbox, name)
                if (file.exists() && file.delete()) deleted += 1
            } catch (_: Throwable) {
            }
        }
        return deleted
    }

    fun discardInbox(): Boolean = try {
        val entries = inbox.listFiles()
        if (entries == null) {
            root.list()?.none { it == inbox.name } == true
        } else {
            val results = entries.map { entry -> entry.delete() }
            results.all { it } && inbox.list()?.isEmpty() == true
        }
    } catch (_: Throwable) {
        false
    }

    fun enforceCaps(
        maxFiles: Int = MAX_FILES,
        maxBytes: Long = MAX_BYTES,
        now: Long = System.currentTimeMillis(),
    ): Int {
        sweepTemps(now)
        val all = files()
        var count = all.size
        var bytes = all.sumOf { it.bytes }
        if (count <= maxFiles && bytes <= maxBytes) return 0
        val order = all.sortedWith(compareBy({ if (it.type == "handled") 0 else 1 }, { it.timestamp }))
        var evicted = 0
        for (entry in order) {
            if (count <= maxFiles && bytes <= maxBytes) break
            try {
                if (entry.file.delete()) {
                    evicted += 1
                    count -= 1
                    bytes -= entry.bytes
                }
            } catch (_: Throwable) {
            }
        }
        return evicted
    }

    private fun sweepTemps(now: Long) {
        try {
            for (file in inbox.listFiles() ?: emptyArray()) {
                if (file.name.endsWith(".tmp") && now - file.lastModified() > STALE_TEMP_MS) file.delete()
            }
        } catch (_: Throwable) {
        }
    }

    fun loadState(): NativeState = try {
        if (stateFile.isFile) NativeState.decode(stateFile.readText(Charsets.UTF_8)) else NativeState()
    } catch (_: Throwable) {
        NativeState()
    }

    fun saveState(state: NativeState): Boolean = try {
        writeAtomic(stateFile, state.encode().toByteArray(Charsets.UTF_8))
        true
    } catch (_: Throwable) {
        false
    }

    companion object {
        const val MAX_FILES = 50
        const val MAX_BYTES = 2L * 1024 * 1024
        const val MAX_READ_BYTES = 1L * 1024 * 1024
        private const val STALE_TEMP_MS = 60 * 60 * 1000L

        @Throws(IOException::class)
        fun writeAtomic(target: File, bytes: ByteArray) {
            val dir = target.parentFile ?: throw IOException("no parent")
            if (!dir.isDirectory && !dir.mkdirs() && !dir.isDirectory) throw IOException("mkdirs failed")
            val temp = File(dir, ".${target.name}.tmp")
            try {
                FileOutputStream(temp).use { out ->
                    out.write(bytes)
                    out.flush()
                    out.fd.sync()
                }
                if (!temp.renameTo(target)) throw IOException("rename failed")
            } catch (error: IOException) {
                temp.delete()
                throw error
            }
        }
    }
}

internal class NativeState(
    var cursor: Long? = null,
    var seen: MutableSet<String> = LinkedHashSet(),
    var drainAt: Long = 0,
    val counts: MutableMap<String, Int> = LinkedHashMap(),
    val stats: MutableMap<String, Int> = LinkedHashMap(),
    var countBatch: Long = System.currentTimeMillis(),
) {
    fun add(map: MutableMap<String, Int>, name: String, by: Int = 1) {
        if (by <= 0 || !NAME.matches(name)) return
        map[name] = ((map[name] ?: 0).toLong() + by).coerceAtMost(Int.MAX_VALUE.toLong()).toInt()
    }

    fun acknowledgeBatch(takenCounts: Map<String, Int>, takenStats: Map<String, Int>, batch: Long?): Boolean {
        if ((takenCounts.isEmpty() && takenStats.isEmpty()) || batch != countBatch) return false
        subtract(counts, takenCounts)
        subtract(stats, takenStats)
        countBatch += 1
        return true
    }

    fun subtract(map: MutableMap<String, Int>, taken: Map<String, Int>) {
        for ((name, amount) in taken) {
            val left = (map[name] ?: continue) - amount
            if (left > 0) map[name] = left else map.remove(name)
        }
    }

    fun encode(): String {
        val out = StringBuilder()
        out.append("v=1\n")
        cursor?.let { out.append("cursor=").append(it).append('\n') }
        if (seen.isNotEmpty()) out.append("seen=").append(seen.joinToString(",")).append('\n')
        out.append("drain_at=").append(drainAt).append('\n')
        out.append("count_batch=").append(countBatch).append('\n')
        for ((name, value) in counts) out.append("count.").append(name).append('=').append(value).append('\n')
        for ((name, value) in stats) out.append("stat.").append(name).append('=').append(value).append('\n')
        return out.toString()
    }

    companion object {
        private val NAME = Regex("^[A-Za-z0-9_]{1,48}(@\\d{1,19})?$")
        private val SEEN = Regex("^\\d{1,10}:\\d{1,16}$")
        const val MAX_SEEN = 64

        fun decode(text: String): NativeState {
            val state = NativeState()
            for (line in text.lineSequence()) {
                val split = line.indexOf('=')
                if (split <= 0) continue
                val key = line.substring(0, split)
                val value = line.substring(split + 1)
                when {
                    key == "cursor" -> state.cursor = value.toLongOrNull()
                    key == "seen" -> value.split(',').filter { SEEN.matches(it) }.take(MAX_SEEN)
                        .forEach { state.seen.add(it) }
                    key == "drain_at" -> state.drainAt = value.toLongOrNull() ?: 0
                    key == "count_batch" -> value.toLongOrNull()?.takeIf { it > 0 }?.let { state.countBatch = it }
                    key.startsWith("count.") -> value.toIntOrNull()?.let { state.add(state.counts, key.removePrefix("count."), it) }
                    key.startsWith("stat.") -> value.toIntOrNull()?.let { state.add(state.stats, key.removePrefix("stat."), it) }
                }
            }
            return state
        }
    }
}

internal object ExitCursor {
    data class Key(val pid: Int, val timestamp: Long) {
        val id: String get() = "$pid:$timestamp"
    }

    fun isNew(key: Key, cursor: Long, seen: Set<String>): Boolean =
        key.timestamp > cursor || (key.timestamp == cursor && key.id !in seen)

    class Selection(val firstRun: Boolean, val fresh: List<Key>)

    fun firstRunCursor(lastUpdateTime: Long?, now: Long): Long =
        lastUpdateTime?.takeIf { it in 1..now } ?: now

    fun countKey(name: String, build: Long?): String = if (build != null && build >= 0) "$name@$build" else name

    fun select(cursor: Long?, seen: Set<String>, keys: Collection<Key>): Selection =
        if (cursor == null) Selection(true, emptyList())
        else Selection(false, keys.filter { isNew(it, cursor, seen) }.sortedBy { it.timestamp })

    fun advance(cursor: Long, seen: Set<String>, processed: Collection<Key>): Pair<Long, MutableSet<String>> {
        var next = cursor
        var nextSeen: MutableSet<String> = LinkedHashSet(seen)
        for (key in processed.sortedBy { it.timestamp }) {
            if (key.timestamp > next) {
                next = key.timestamp
                nextSeen = linkedSetOf(key.id)
            } else if (key.timestamp == next) {
                nextSeen.add(key.id)
            }
        }
        while (nextSeen.size > NativeState.MAX_SEEN) nextSeen.remove(nextSeen.first())
        return next to nextSeen
    }
}

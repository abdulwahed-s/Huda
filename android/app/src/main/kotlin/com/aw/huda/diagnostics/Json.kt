package com.aw.huda.diagnostics

internal object Json {
    fun write(value: Any?): String {
        val out = StringBuilder(256)
        append(out, value, 0)
        return out.toString()
    }

    private const val MAX_DEPTH = 32

    private fun append(out: StringBuilder, value: Any?, depth: Int) {
        if (depth > MAX_DEPTH) {
            out.append("null")
            return
        }
        when (value) {
            null -> out.append("null")
            is String -> quote(out, value)
            is Boolean -> out.append(if (value) "true" else "false")
            is Int, is Long, is Short, is Byte -> out.append(value.toString())
            is Double -> if (value.isFinite()) out.append(value.toString()) else out.append("null")
            is Float -> if (value.isFinite()) out.append(value.toString()) else out.append("null")
            is Map<*, *> -> {
                out.append('{')
                var first = true
                for ((key, item) in value) {
                    if (!first) out.append(',')
                    first = false
                    quote(out, key.toString())
                    out.append(':')
                    append(out, item, depth + 1)
                }
                out.append('}')
            }
            is Iterable<*> -> {
                out.append('[')
                var first = true
                for (item in value) {
                    if (!first) out.append(',')
                    first = false
                    append(out, item, depth + 1)
                }
                out.append(']')
            }
            is Array<*> -> append(out, value.asList(), depth)
            else -> quote(out, value.toString())
        }
    }

    private const val HEX = "0123456789abcdef"

    fun quote(out: StringBuilder, text: String) {
        out.append('"')
        for (c in text) {
            when {
                c == '"' -> out.append("\\\"")
                c == '\\' -> out.append("\\\\")
                c == '\n' -> out.append("\\n")
                c == '\r' -> out.append("\\r")
                c == '\t' -> out.append("\\t")
                c < ' ' || c == ' ' || c == ' ' -> {
                    val code = c.code
                    out.append("\\u")
                    out.append(HEX[(code shr 12) and 0xF])
                    out.append(HEX[(code shr 8) and 0xF])
                    out.append(HEX[(code shr 4) and 0xF])
                    out.append(HEX[code and 0xF])
                }
                else -> out.append(c)
            }
        }
        out.append('"')
    }
}

internal fun capText(text: String?, max: Int): String? {
    if (text == null) return null
    if (text.length <= max) return text
    var end = max - 1
    if (end > 0 && Character.isHighSurrogate(text[end - 1])) end -= 1
    return text.substring(0, end.coerceAtLeast(0)) + "…"
}

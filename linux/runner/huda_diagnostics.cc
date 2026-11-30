#include "huda_diagnostics.h"

#include <flutter_linux/flutter_linux.h>
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <gnu/libc-version.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/statvfs.h>
#include <unistd.h>

namespace {
GMutex watch_mutex;
GCond watch_cond;
GThread* watchdog;
bool stopping, ping_outstanding;
guint ping_source;
bool primary;
gchar* session;
gchar* route;
bool foreground;

FlValue* field(FlValue* args, const char* key, FlValueType type) {
  if (!args || fl_value_get_type(args) != FL_VALUE_TYPE_MAP) return nullptr;
  FlValue* value = fl_value_lookup_string(args, key);
  return value && fl_value_get_type(value) == type ? value : nullptr;
}
void text_value(FlValue* map, const char* key, const char* value) {
  if (value && *value && g_utf8_validate(value, -1, nullptr))
    fl_value_set_string_take(map, key, fl_value_new_string(value));
}
void integer(FlValue* map, const char* key, int64_t value) {
  fl_value_set_string_take(map, key, fl_value_new_int(value));
}
bool save_json(const char* path, FlValue* value) {
  g_autoptr(FlJsonMessageCodec) codec = fl_json_message_codec_new();
  g_autofree gchar* data = fl_json_message_codec_encode(codec, value, nullptr);
  return data && huda_write_atomic(path, data, strlen(data));
}

bool process_state(bool clean) {
  if (!primary || !*huda_root()) return false;
  g_autoptr(FlValue) state = fl_value_new_map();
  integer(state, "pid", getpid());
  integer(state, "started_ms", huda_started_ms());
  integer(state, "updated_ms", huda_wall_ms());
  integer(state, "build", strtol(HUDA_BUILD, nullptr, 10));
  text_value(state, "version", HUDA_VERSION);
  text_value(state, "session_id", session);
  text_value(state, "route", route);
  fl_value_set_string_take(state, "foreground", fl_value_new_bool(foreground));
  fl_value_set_string_take(state, "clean_exit", fl_value_new_bool(clean));
  g_autofree gchar* run = g_build_filename(huda_run_dir(), "process_state", nullptr);
  g_autofree gchar* root = g_build_filename(huda_root(), "process_state", nullptr);
  return save_json(run, state) && save_json(root, state);
}

void write_hang(int64_t began, int64_t duration) {
  g_autoptr(FlValue) value = fl_value_new_map();
  text_value(value, "type", "linux_hang");
  integer(value, "pid", getpid());
  integer(value, "started_at", huda_started_ms());
  integer(value, "timestamp", began);
  integer(value, "duration_ms", duration);
  integer(value, "build", strtol(HUDA_BUILD, nullptr, 10));
  text_value(value, "version", HUDA_VERSION);
  g_autofree gchar* path = g_build_filename(huda_run_dir(), "process_state", nullptr);
  g_autofree gchar* state = nullptr;
  if (g_file_get_contents(path, &state, nullptr, nullptr)) text_value(value, "state_json", state);
  g_autofree gchar* file = g_strdup_printf("%s/hang-%d-%" G_GINT64_FORMAT "-%" G_GINT64_FORMAT
      ".json", huda_inbox(), getpid(), huda_started_ms(), began);
  const int lock = huda_lock_inbox();
  if (lock >= 0) { if (save_json(file, value)) huda_trim_inbox(); close(lock); }
}

gboolean ping(gpointer) {
  g_mutex_lock(&watch_mutex);
  ping_outstanding = false;
  ping_source = 0;
  g_mutex_unlock(&watch_mutex);
  return G_SOURCE_REMOVE;
}

gpointer watch(gpointer) {
  gint64 sent = 0, wall = 0;
  bool reported = false;
  g_mutex_lock(&watch_mutex);
  while (!stopping) {
    const gint64 now = g_get_monotonic_time();
    if (!ping_outstanding) {
      sent = now;
      wall = huda_wall_ms();
      reported = false;
      ping_outstanding = true;
      // Default priority avoids starvation by a continuously busy GTK loop.
      ping_source = g_idle_add_full(G_PRIORITY_DEFAULT, ping, nullptr, nullptr);
    } else if (!reported && now - sent >= 5 * G_USEC_PER_SEC) {
      reported = true;
      g_mutex_unlock(&watch_mutex);
      write_hang(wall, (now - sent) / 1000);
      g_mutex_lock(&watch_mutex);
    }
    if (!stopping) g_cond_wait_until(&watch_cond, &watch_mutex, now + G_USEC_PER_SEC);
  }
  g_mutex_unlock(&watch_mutex);
  return nullptr;
}

FlValue* device() {
  g_autoptr(FlValue) linux_info = fl_value_new_map();
  // os-release(5): read only public ID/VERSION_ID. An inaccessible host
  // inside a strict snap has unknown distro; the base image is misleading.
  const char* os = g_getenv("SNAP") ? "/var/lib/snapd/hostfs/etc/os-release" : "/etc/os-release";
  gchar* contents = nullptr;
  if (g_file_get_contents(os, &contents, nullptr, nullptr)) {
    g_auto(GStrv) lines = g_strsplit(contents, "\n", -1);
    for (gchar** line = lines; *line; ++line) {
      const char* key = g_str_has_prefix(*line, "ID=") ? "distro" :
          g_str_has_prefix(*line, "VERSION_ID=") ? "distro_version" : nullptr;
      if (key) {
        const char* raw = strchr(*line, '=') + 1;
        g_autofree gchar* val = g_shell_unquote(raw, nullptr);
        text_value(linux_info, key, val);
      }
    }
    g_free(contents);
  }
  text_value(linux_info, "desktop", g_getenv("XDG_CURRENT_DESKTOP"));
  text_value(linux_info, "session", g_getenv("XDG_SESSION_TYPE"));
  text_value(linux_info, "snap_revision", g_getenv("SNAP_REVISION"));
  text_value(linux_info, "glibc", gnu_get_libc_version());
  FlValue* value = fl_value_new_map();
  fl_value_set_string(value, "linux", linux_info);
  FILE* mem = fopen("/proc/meminfo", "r");
  if (mem) {
    char line[192];
    long long kib;
    while (fgets(line, sizeof(line), mem)) {
      if (sscanf(line, "MemTotal: %lld kB", &kib) == 1) integer(value, "ram_total_mb", kib / 1024);
      if (sscanf(line, "MemAvailable: %lld kB", &kib) == 1) integer(value, "mem_avail_mb", kib / 1024);
    }
    fclose(mem);
  }
  struct statvfs disk;
  if (statvfs(huda_root(), &disk) == 0)
    integer(value, "disk_free_mb", static_cast<uint64_t>(disk.f_bavail) * disk.f_frsize / (1024 * 1024));
  return value;
}

FlValue* process_info() {
  FlValue* value = fl_value_new_map();
  const char* paths[] = {"/proc/stat", "/proc/self/status"};
  for (const char* path : paths) {
    FILE* in = fopen(path, "r");
    if (!in) continue;
    char line[256];
    long long n;
    while (fgets(line, sizeof(line), in)) {
      if (sscanf(line, "btime %lld", &n) == 1) integer(value, "boot_time_ms", n * 1000);
      if (sscanf(line, "TracerPid: %lld", &n) == 1)
        fl_value_set_string_take(value, "debugger_attached", fl_value_new_bool(n != 0));
    }
    fclose(in);
  }
  return value;
}

// Only immutable committed files are visible. Retry transient I/O failures;
// deliver a null JSON for invalid bytes/oversize so Dart can count and ack.
FlValue* read_record(int dir, const char* name) {
  const int fd = openat(dir, name, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC);
  if (fd < 0) return nullptr;
  struct stat st;
  if (fstat(fd, &st) || !S_ISREG(st.st_mode)) { close(fd); return nullptr; }
  FlValue* item = fl_value_new_map();
  text_value(item, "file", name);
  if (st.st_size >= 0 && st.st_size <= 256 * 1024) {
    const size_t size = static_cast<size_t>(st.st_size);
    g_autofree gchar* bytes = static_cast<gchar*>(g_malloc(size + 1));
    size_t n = 0;
    while (n < size) {
      const ssize_t got = read(fd, bytes + n, size - n);
      if (got < 0 && errno == EINTR) continue;
      if (got <= 0) { fl_value_unref(item); close(fd); return nullptr; }
      n += got;
    }
    bytes[n] = 0;
    if (!memchr(bytes, 0, n) && g_utf8_validate(bytes, n, nullptr))
      fl_value_set_string_take(item, "json", fl_value_new_string(bytes));
  }
  close(fd);
  return item;
}

FlValue* inbox_call(const char* method, FlValue* args) {
  const int lock = huda_lock_inbox();
  if (lock < 0) return nullptr;
  DIR* dir = opendir(huda_inbox());
  if (!dir) { close(lock); return nullptr; }
  g_autoptr(FlValue) result = nullptr;
  auto counts = huda_counts();
  if (!strcmp(method, "ack")) {
    FlValue* files = field(args, "files", FL_VALUE_TYPE_LIST);
    bool ok = files != nullptr;
    for (size_t i = 0; files && i < fl_value_get_length(files); ++i) {
      FlValue* file = fl_value_get_list_value(files, i);
      const char* name = fl_value_get_type(file) == FL_VALUE_TYPE_STRING ? fl_value_get_string(file) : "";
      if (!huda_record_name(name) || (unlinkat(dirfd(dir), name, 0) && errno != ENOENT)) ok = false;
    }
    FlValue* batch = field(args, "count_batch", FL_VALUE_TYPE_INT);
    if (ok && batch && fl_value_get_int(batch) == counts.batch) {
      counts.pending = 0;
      ok = huda_save_counts(counts);
    }
    result = fl_value_new_bool(ok);
  } else {
    const bool discard = !strcmp(method, "discardPending");
    const bool hints = !strcmp(method, "crashLoopHint");
    bool ok = true;
    if (!hints) huda_prune_runs();
    if (!discard && !hints) huda_trim_inbox();
    g_autoptr(FlValue) list = fl_value_new_list();
    while (auto* entry = readdir(dir)) {
      const char* name = entry->d_name;
      if (!huda_record_name(name)) continue;
      if (discard) {
        if (unlinkat(dirfd(dir), name, 0) && errno != ENOENT) ok = false;
        continue;
      }
      if (hints && !g_str_has_prefix(name, "exit-")) continue;
      g_autoptr(FlValue) item = read_record(dirfd(dir), name);
      if (!item) continue;
      if (!hints) { fl_value_append(list, item); continue; }
      FlValue* json = field(item, "json", FL_VALUE_TYPE_STRING);
      if (!json) continue;
      g_autoptr(FlJsonMessageCodec) codec = fl_json_message_codec_new();
      g_autoptr(FlValue) raw = fl_json_message_codec_decode(codec, fl_value_get_string(json), nullptr);
      FlValue* pid = field(raw, "pid", FL_VALUE_TYPE_INT);
      FlValue* ended = field(raw, "ended_at", FL_VALUE_TYPE_INT);
      FlValue* uptime = field(raw, "uptime_ms", FL_VALUE_TYPE_INT);
      if (!pid || !ended || !uptime) continue;
      g_autoptr(FlValue) hint = fl_value_new_map();
      text_value(hint, "file", name);
      text_value(hint, "type", "linux_exit");
      fl_value_set_string(hint, "pid", pid);
      fl_value_set_string(hint, "timestamp", ended);
      fl_value_set_string(hint, "uptime_ms", uptime);
      fl_value_append(list, hint);
    }
    if (discard) {
      counts.pending = counts.fresh = 0;
      result = fl_value_new_bool(ok && huda_save_counts(counts));
    } else if (hints) {
      result = fl_value_ref(list);
    } else {
      counts = huda_counts();
      if (!counts.pending && counts.fresh > 0) {
        counts.pending = counts.fresh;
        counts.fresh = 0;
        counts.batch = MAX(counts.batch + 1, huda_wall_ms());
        ok = huda_save_counts(counts);
      }
      result = fl_value_new_map();
      fl_value_set_string(result, "records", list);
      if (ok && counts.pending > 0) {
        g_autoptr(FlValue) stats = fl_value_new_map();
        integer(stats, "native_evicted", counts.pending);
        integer(result, "count_batch", counts.batch);
        fl_value_set_string(result, "stats", stats);
      }
    }
  }
  closedir(dir);
  close(lock);
  return fl_value_ref(result);
}

void work(GTask* task, gpointer object, gpointer, GCancellable*) {
  auto* call = FL_METHOD_CALL(object);
  FlValue* result = inbox_call(fl_method_call_get_name(call), fl_method_call_get_args(call));
  g_task_return_pointer(task, result, [](gpointer p) { if (p) fl_value_unref(static_cast<FlValue*>(p)); });
}
void reply(GObject* object, GAsyncResult* result, gpointer) {
  g_autoptr(FlValue) value = static_cast<FlValue*>(g_task_propagate_pointer(G_TASK(result), nullptr));
  if (value) fl_method_call_respond_success(FL_METHOD_CALL(object), value, nullptr);
  else fl_method_call_respond_error(FL_METHOD_CALL(object), "io", "Diagnostics inbox unavailable", nullptr, nullptr);
}
#ifdef HUDA_LAB
__attribute__((noinline)) void lab_write(volatile int* address) { *address = 1; }
#endif
void method(FlMethodChannel*, FlMethodCall* call, gpointer) {
  const char* name = fl_method_call_get_name(call);
  FlValue* args = fl_method_call_get_args(call);
  g_autoptr(FlValue) value = nullptr;
  if (!strcmp(name, "restartApp")) {
    // proc_pid_exe(5): when an updater replaces the running binary, Linux
    // appends " (deleted)" to the link. Restart the executable at its path.
    g_autofree gchar* path = g_file_read_link("/proc/self/exe", nullptr);
    const char suffix[] = " (deleted)";
    if (path) {
      if (g_str_has_suffix(path, suffix)) path[strlen(path) - strlen(suffix)] = 0;
      huda_exec_restart(path);
    }
    value = fl_value_new_bool(false);  // A successful exec never returns.
  } else if (!strcmp(name, "diagnosticsDir")) {
    value = *huda_root() ? fl_value_new_string(huda_root()) : fl_value_new_null();
  } else if (!strcmp(name, "setProcessState")) {
    FlValue* id = field(args, "session_id", FL_VALUE_TYPE_STRING);
    FlValue* page = field(args, "route", FL_VALUE_TYPE_STRING);
    FlValue* fg = field(args, "foreground", FL_VALUE_TYPE_BOOL);
    if (id && fg) {
      g_free(session); session = g_utf8_substring(fl_value_get_string(id), 0, MIN(128, g_utf8_strlen(fl_value_get_string(id), -1)));
      g_free(route); route = nullptr;
      if (page) route = g_utf8_substring(fl_value_get_string(page), 0, MIN(192, g_utf8_strlen(fl_value_get_string(page), -1)));
      foreground = fl_value_get_bool(fg);
    }
    value = fl_value_new_int(id && fg && process_state(false) ? 1 : 0);
  } else if (!strcmp(name, "deviceSnapshot")) value = device();
  else if (!strcmp(name, "processInfo")) value = process_info();
  else if (!strcmp(name, "collectPending") || !strcmp(name, "ack") ||
           !strcmp(name, "discardPending") || !strcmp(name, "crashLoopHint")) {
    g_autoptr(GTask) task = g_task_new(call, nullptr, reply, nullptr);
    g_task_run_in_thread(task, work);
    return;
#ifdef HUDA_LAB
  } else if (!strcmp(name, "labTrigger")) {
    FlValue* mode = field(args, "mode", FL_VALUE_TYPE_STRING);
    const char* which = mode ? fl_value_get_string(mode) : "";
    if (!strcmp(which, "linuxNullWrite")) {
      volatile uintptr_t address = 0;
      lab_write(reinterpret_cast<volatile int*>(address));
    } else if (!strcmp(which, "linuxAbort")) abort();
    else if (!strcmp(which, "linuxBlockGtk")) g_usleep(10 * G_USEC_PER_SEC);
    else { fl_method_call_respond_not_implemented(call, nullptr); return; }
    value = fl_value_new_bool(true);
#endif
  } else { fl_method_call_respond_not_implemented(call, nullptr); return; }
  fl_method_call_respond_success(call, value, nullptr);
}
}  // namespace

FlMethodChannel* huda_diagnostics_channel(FlView* view) {
  if (!primary) {
    primary = true;
    huda_install_signal_handler();
    if (*huda_root()) {
      process_state(false);
      watchdog = g_thread_try_new("huda-watchdog", watch, nullptr, nullptr);
    }
  }
  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  FlMethodChannel* channel = fl_method_channel_new(fl_engine_get_binary_messenger(fl_view_get_engine(view)),
      "com.aw.huda/diagnostics", FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(channel, method, nullptr, nullptr);
  return channel;
}

void huda_diagnostics_shutdown() {
  if (!primary) return;  // A forwarding GApplication never owned the active session.
  process_state(true);
  g_mutex_lock(&watch_mutex);
  stopping = true;
  g_cond_signal(&watch_cond);
  g_mutex_unlock(&watch_mutex);
  if (watchdog) g_thread_join(watchdog);
  if (ping_source) g_source_remove(ping_source);
  g_clear_pointer(&session, g_free);
  g_clear_pointer(&route, g_free);
  primary = false;
}

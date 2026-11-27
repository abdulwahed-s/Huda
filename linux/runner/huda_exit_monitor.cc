#include "huda_diagnostics.h"

#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/file.h>
#include <sys/prctl.h>
#include <sys/shm.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

namespace {
char root[PATH_MAX - 256], inbox[PATH_MAX - 192], run[PATH_MAX - 128];
int64_t started;
volatile sig_atomic_t watched_child;
constexpr int forwarded[] = {SIGTERM, SIGINT, SIGHUP};

int64_t milliseconds(clockid_t clock) {
  struct timespec ts;
  if (clock_gettime(clock, &ts) != 0) return 0;
  return static_cast<int64_t>(ts.tv_sec) * 1000 + ts.tv_nsec / 1000000;
}

bool directory(const char* path) {
  char copy[PATH_MAX];
  if (!path || path[0] != '/' || strlen(path) >= sizeof(copy)) return false;
  strcpy(copy, path);
  for (char* p = copy + 1;; ++p) {
    if (*p && *p != '/') continue;
    const bool end = !*p;
    *p = 0;
    if (mkdir(copy, 0700) != 0 && errno != EEXIST) return false;
    if (end) return true;
    *p = '/';
  }
}

void paths(pid_t pid) {
  const char* base = getenv("SNAP_USER_COMMON");
  const char* suffix = "/diagnostics";
  if (!base || !*base) {
    base = getenv("XDG_DATA_HOME");
    suffix = "/huda/diagnostics";
    if (!base || !*base) {
      base = getenv("HOME");
      suffix = "/.local/share/huda/diagnostics";
    }
  }
  if (!base || *base != '/' || strlen(base) + strlen(suffix) >= sizeof(root)) return;
  snprintf(root, sizeof(root), "%s%s", base, suffix);
  snprintf(inbox, sizeof(inbox), "%s/inbox", root);
  snprintf(run, sizeof(run), "%s/.linux-%d-%lld", root, pid, static_cast<long long>(started));
}

// A FIFO holds the current image in kernel memory. The monitor keeps it open
// until waitid confirms death. Each runner opens it by name with CLOEXEC:
// unrelated child programs inherit no descriptors, and a full/read-only disk
// cannot prevent an already-running image from invalidating its identity.
constexpr char monitor_key[] = "HUDA_MONITORED_PROCESS";
int image_fd = -1;
struct Image {
  int64_t start, monotonic, build, previous;
  char version[96];
};
// Fixed-width wire format shared by successive runner builds.
static_assert(sizeof(Image) == 128, "image FIFO v1 ABI");
static_assert(2 * sizeof(Image) <= _POSIX_PIPE_BUF, "one atomic pipe(7) write");

// A restart can outlive the FIFO name. This private segment carries only the
// start clocks and scratch generation, never build/session/handler metadata.
// shmat(2): Linux allows attachment by id after IPC_RMID while the monitor
// remains attached. The kernel drops it automatically on the last detach.
struct Restart {
  int64_t start, monotonic, previous;
};
struct RestartClock {
  Restart slots[2];
  uint32_t active, reserved;
};
static_assert(sizeof(RestartClock) == 56, "restart clock v1 ABI");
constexpr char clock_key[] = "HUDA_RESTART_CLOCK_V1";
RestartClock* restart_clock;

int create_restart_clock() {
  const int id = shmget(IPC_PRIVATE, sizeof(RestartClock), 0600);
  if (id < 0) return -1;
  void* memory = shmat(id, nullptr, 0);
  if (shmctl(id, IPC_RMID, nullptr) < 0 || memory == reinterpret_cast<void*>(-1)) {
    if (memory != reinterpret_cast<void*>(-1)) shmdt(memory);
    return -1;
  }
  restart_clock = static_cast<RestartClock*>(memory);  // shmget(2): zero-filled.
  return id;
}

void attach_restart_clock(pid_t parent) {
  const char* text = getenv(clock_key);
  if (!text || !*text) return;
  char* end;
  const long id = strtol(text, &end, 10);
  struct shmid_ds st;
  if (id < 0 || id > INT_MAX || *end || shmctl(id, IPC_STAT, &st) ||
      st.shm_cpid != parent || st.shm_segsz != sizeof(RestartClock)) return;
  void* memory = shmat(id, nullptr, 0);
  if (memory != reinterpret_cast<void*>(-1)) restart_clock = static_cast<RestartClock*>(memory);
}

// Only the application child publishes, synchronously from its restart
// channel. A release store commits all three fields, even if the child dies
// between any two instructions. The monitor reads only after WNOWAIT.
static_assert(__atomic_always_lock_free(sizeof(uint32_t), nullptr), "atomic restart generation");
unsigned clock_slot() {
  return __atomic_load_n(&restart_clock->active, __ATOMIC_ACQUIRE) & 1;
}

bool newest_restart(Image* image, bool selected) {
  if (!restart_clock) return selected;
  const Restart& restart = restart_clock->slots[clock_slot()];
  if (restart.start <= 0 || (selected && image->start >= restart.start)) return selected;
  *image = {};
  image->start = restart.start;
  image->monotonic = restart.monotonic;
  image->previous = restart.previous;
  image->build = -1;
  return true;
}

int open_image(const char* control, bool create) {
  char path[PATH_MAX];
  snprintf(path, sizeof(path), "%s/image-fifo", control);
  if (create && mkfifo(path, 0600) < 0) return -1;
  // fifo(7): Linux permits O_RDWR. A reader therefore exists during every
  // write, including a fork-failure fallback and immediate monitor death.
  const int fd = open(path, O_RDWR | O_NONBLOCK | O_CLOEXEC | O_NOFOLLOW);
  if (fd < 0) return -1;
  struct stat st;
  if (fstat(fd, &st) == 0 && S_ISFIFO(st.st_mode)) return fd;
  close(fd);
  return -1;
}

bool take_image(Image* image) {
  if (image_fd < 0) return false;
  ssize_t count;
  do { count = read(image_fd, image, sizeof(*image)); } while (count < 0 && errno == EINTR);
  if (count != sizeof(*image) || image->start <= 0 || image->monotonic < 0 ||
      image->build < -1 || (image->build == -1 && image->previous <= 0)) return false;
  // The control directory is private. Still bound and validate the version
  // before embedding a record from a different executable in JSON.
  const size_t len = strnlen(image->version, sizeof(image->version));
  return len < sizeof(image->version) && strspn(image->version,
      "0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ.+-") == len;
}

// Each publication leaves two copies. The sole child reader takes one to
// inspect the old state. The other survives interruption until this atomic
// write publishes both copies of its successor. waitid pins the dead child
// before the parent reads the last complete record.
void replace_image(const Image* image, bool had_previous) {
  if (image_fd < 0) return;
  if (image) {
    const Image copies[] = {*image, *image};
    ssize_t count;
    do { count = write(image_fd, copies, sizeof(copies)); } while (count < 0 && errno == EINTR);
    // A failed nonblocking write <= PIPE_BUF publishes nothing. Removing the
    // last previous copy still makes this transition fail closed on identity.
  }
  Image ignored;
  if (had_previous) take_image(&ignored);
}

int64_t next_start(int64_t last) {
  const int64_t now = huda_wall_ms();
  return now > last ? now : last + 1;
}

// Under the inbox lock, replace unconfirmed raw bytes by a small statistic,
// then *move* that same file to the inbox. A retry after either operation
// never replays a statistic that was already collected and acknowledged.
bool retire_handler(const char* scratch, pid_t pid, long long stamp) {
  char source[PATH_MAX], target[PATH_MAX], witnessed[PATH_MAX];
  snprintf(source, sizeof(source), "%s/handler", scratch);
  struct stat st;
  if (lstat(source, &st) != 0) return errno == ENOENT;
  if (!S_ISREG(st.st_mode)) return false;
  snprintf(witnessed, sizeof(witnessed), "%s/exit-%d-%lld.json", inbox, pid, stamp);
  if (!st.st_size || access(witnessed, F_OK) == 0) return unlink(source) == 0;
  char data[144];
  const int n = snprintf(data, sizeof(data),
      "{\"type\":\"linux_unconfirmed\",\"pid\":%d,\"started_at\":%lld}", pid, stamp);
  snprintf(target, sizeof(target), "%s/handler-%d-%lld.json", inbox, pid, stamp);
  return huda_write_atomic(source, data, n) && rename(source, target) == 0;
}

void remove_sidecars(const char* scratch, pid_t pid) {
  char path[PATH_MAX];
  snprintf(path, sizeof(path), "%s/modules-%d.json", scratch, pid);
  unlink(path);
  snprintf(path, sizeof(path), "%s/process_state", scratch);
  unlink(path);
}

void retire_image(pid_t pid, int64_t stamp, int64_t original) {
  char previous_run[sizeof(run)];
  snprintf(previous_run, sizeof(previous_run), "%s/.linux-%d-%lld", root, pid,
           static_cast<long long>(stamp));
  const int lock = huda_lock_inbox();
  if (lock >= 0) {
    if (retire_handler(previous_run, pid, stamp)) {
      remove_sidecars(previous_run, pid);
      if (stamp != original) rmdir(previous_run);
      huda_trim_inbox();
    }
    close(lock);
  }
}

void begin_image(pid_t pid, int64_t original, bool restarted) {
  started = original;
  paths(pid);
  if (!*root) return;
  image_fd = open_image(run, false);
  Image prior = {};
  const bool had_fifo = take_image(&prior);
  const bool had_prior = newest_restart(&prior, had_fifo);
  const bool pending = had_prior && prior.build < 0;
  if (restarted) {
    started = pending ? prior.start : next_start(had_prior ? prior.start : original);
    paths(pid);
  }
  Image current = {};
  current.start = started;
  current.monotonic = pending ? prior.monotonic : milliseconds(CLOCK_MONOTONIC);
  current.build = strtol(HUDA_BUILD, nullptr, 10);
  snprintf(current.version, sizeof(current.version), "%s", HUDA_VERSION);
  replace_image(&current, had_fifo);
  directory(inbox);
  directory(run);
  if (restarted && had_prior) retire_image(pid, pending ? prior.previous : prior.start, original);
}

void forward(int sig) {
  const int saved = errno;
  if (watched_child > 0) kill(watched_child, sig);  // signal-safety(7).
  errno = saved;
}

// Embed a bounded sidecar as a JSON *string*. A torn handler write cannot
// corrupt the independently witnessed wait status. The Dart mapper decodes it.
void append_sidecar(FILE* out, const char* key, const char* name, size_t cap) {
  char path[PATH_MAX];
  snprintf(path, sizeof(path), "%s/%s", run, name);
  FILE* in = fopen(path, "rb");
  if (!in) return;
  struct stat st;
  if (fstat(fileno(in), &st) == 0 && st.st_size > 0) {
    fprintf(out, ",\"%s\":\"", key);
    if (static_cast<uint64_t>(st.st_size) <= cap) {
      int c;
      while (cap-- && (c = fgetc(in)) != EOF) {
        if (c == '"' || c == '\\') fputc('\\', out);
        if (c < 32) fprintf(out, "\\u%04x", c);
        else fputc(c, out);
      }
    }
    fputc('"', out);
  }
  fclose(in);
}

bool finish_run(pid_t pid, int status, int64_t elapsed, int64_t ended, const Image* image) {
  const int sig = WIFSIGNALED(status) ? WTERMSIG(status) : 0;
  const int code = WIFEXITED(status) ? WEXITSTATUS(status) : 0;
  const bool report_exit = sig || (code != 0 && elapsed < 10000);
  char handler[PATH_MAX];
  snprintf(handler, sizeof(handler), "%s/handler", run);
  if (report_exit) {
    if (!directory(inbox)) return false;
    char path[PATH_MAX - 8], temp[PATH_MAX];
    // Only the plain name witnesses this scratch handler for retire_handler.
    // An unattributed exit must leave any handler eligible for stat-only retry.
    snprintf(path, sizeof(path), "%s/exit-%d-%lld%s.json", inbox, pid,
             static_cast<long long>(started), image ? "" : "-unknown");
    snprintf(temp, sizeof(temp), "%s.XXXXXX", path);
    const int fd = mkstemp(temp);
    if (fd < 0) return false;
    FILE* out = fdopen(fd, "w");
    if (!out) { close(fd); unlink(temp); return false; }
    fprintf(out, "{\"type\":\"linux_exit\",\"pid\":%d,\"started_at\":%lld,\"ended_at\":%lld,"
            "\"uptime_ms\":%lld,\"signal\":%d,\"core_dumped\":%s,\"exit_code\":%d,"
            "\"build\":%ld,\"version\":\"%s\"",
            pid,
            static_cast<long long>(started), static_cast<long long>(ended),
            static_cast<long long>(elapsed), sig,
            WIFSIGNALED(status) && WCOREDUMP(status) ? "true" : "false", code,
            image ? static_cast<long>(image->build) : 0L, image ? image->version : "");
    if (!image) fputs(",\"image_confirmed\":false", out);
    if (image) append_sidecar(out, "handler_json", "handler", 48 * 1024);
    char name[64];
    snprintf(name, sizeof(name), "modules-%d.json", pid);
    if (image) append_sidecar(out, "modules_json", name, 80 * 1024);
    if (image) append_sidecar(out, "state_json", "process_state", 4096);
    fputc('}', out);
    const bool wrote = !ferror(out);
    if (fclose(out) || !wrote) { unlink(temp); return false; }
    const int lock = huda_lock_inbox();
    if (rename(temp, path)) { if (lock >= 0) close(lock); unlink(temp); return false; }
    // Keep the lock through scratch consumption, before collect can ack.
    if (image) unlink(handler);
    else if (lock >= 0) retire_handler(run, pid, started);
    if (lock >= 0) { huda_trim_inbox(); close(lock); }
  } else {
    const int lock = huda_lock_inbox();
    if (lock < 0) return false;
    const bool retired = retire_handler(run, pid, started);
    huda_trim_inbox();
    close(lock);
    if (!retired) return false;
  }
  remove_sidecars(run, pid);
  rmdir(run);
  return true;
}

void propagate(int status) {
  if (WIFEXITED(status)) _exit(WEXITSTATUS(status));
  const int sig = WTERMSIG(status);
  if (!WCOREDUMP(status)) prctl(PR_SET_DUMPABLE, 0);
  struct sigaction def = {};
  def.sa_handler = SIG_DFL;
  sigemptyset(&def.sa_mask);
  if (sig != SIGKILL) sigaction(sig, &def, nullptr);
  sigset_t one;
  sigemptyset(&one);
  sigaddset(&one, sig);
  sigprocmask(SIG_UNBLOCK, &one, nullptr);
  kill(getpid(), sig);  // wait(2): parent of monitor sees WIFSIGNALED, even for SIGKILL.
  _exit(128 + sig);
}
}  // namespace

int64_t huda_wall_ms() { return milliseconds(CLOCK_REALTIME); }
int64_t huda_started_ms() { return started; }
const char* huda_root() { return root; }
const char* huda_inbox() { return inbox; }
const char* huda_run_dir() { return run; }

void huda_exec_restart(const char* executable) {
  // execve(2) only returns when the running image survived. Publish unknown
  // identity and fresh timing before entering the loader. On ordinary exec
  // failure restore the current image, including its still-live sidecars.
  Image pending = {};
  pending.start = next_start(started);
  pending.monotonic = milliseconds(CLOCK_MONOTONIC);
  pending.previous = started;
  pending.build = -1;
  Image old = {};
  const bool had_old = take_image(&old);
  unsigned slot = 0;
  if (restart_clock) {
    slot = clock_slot();
    restart_clock->slots[1 - slot] = {pending.start, pending.monotonic, pending.previous};
    __atomic_store_n(&restart_clock->active, 1 - slot, __ATOMIC_RELEASE);
  }
  replace_image(&pending, had_old);
  char* args[] = {const_cast<char*>(executable), nullptr};
  execv(executable, args);
  const int saved = errno;
  Image unused;
  const bool had_pending = take_image(&unused);
  replace_image(had_old ? &old : nullptr, had_pending);
  if (restart_clock) __atomic_store_n(&restart_clock->active, slot, __ATOMIC_RELEASE);
  errno = saved;
}

bool huda_write_atomic(const char* path, const char* bytes, size_t size) {
  if (!*root || strlen(path) + 8 >= PATH_MAX) return false;
  char temp[PATH_MAX];
  snprintf(temp, sizeof(temp), "%s.XXXXXX", path);
  const int fd = mkstemp(temp);
  if (fd < 0) return false;
  while (size) {
    const ssize_t n = write(fd, bytes, size);
    if (n < 0 && errno == EINTR) continue;
    if (n <= 0) break;
    size -= n;
    bytes += n;
  }
  const bool closed = close(fd) == 0;
  if (closed && !size && rename(temp, path) == 0) return true;
  unlink(temp);
  return false;
}

bool huda_record_name(const char* name) {
  size_t n = strlen(name);
  if (n < 8 || n > 192 || strcmp(name + n - 5, ".json") != 0) return false;
  if (strncmp(name, "exit-", 5) && strncmp(name, "handler-", 8) &&
      strncmp(name, "hang-", 5) && strncmp(name, "dotnet-", 7)) return false;
  for (size_t i = 0; i < n - 5; ++i) {
    const char c = name[i];
    if (!(c >= 'a' && c <= 'z') && !(c >= 'A' && c <= 'Z') &&
        !(c >= '0' && c <= '9') && c != '-' && c != '_') return false;
  }
  return true;
}

int huda_lock_inbox() {
  if (!*root) return -1;
  char path[PATH_MAX];
  snprintf(path, sizeof(path), "%s/.linux-inbox-lock", root);
  const int fd = open(path, O_CREAT | O_NOFOLLOW | O_RDWR | O_CLOEXEC, 0600);
  if (fd < 0) return -1;
  while (flock(fd, LOCK_EX) < 0) {
    if (errno == EINTR) continue;
    close(fd); return -1;
  }
  return fd;
}

HudaCounts huda_counts() {
  HudaCounts counts = {};
  char path[PATH_MAX];
  snprintf(path, sizeof(path), "%s/linux_counts", root);
  FILE* in = fopen(path, "r");
  if (in) {
    if (fscanf(in, "%lld %lld %lld", &counts.batch, &counts.pending, &counts.fresh) != 3)
      counts = {};
    fclose(in);
  }
  return counts;
}
bool huda_save_counts(HudaCounts counts) {
  char path[PATH_MAX], data[96];
  snprintf(path, sizeof(path), "%s/linux_counts", root);
  const int n = snprintf(data, sizeof(data), "%lld %lld %lld", counts.batch, counts.pending, counts.fresh);
  return n > 0 && huda_write_atomic(path, data, n);
}

void huda_trim_inbox() {
  // Bounded memory even for a pre-existing oversize inbox. In an ordinary
  // write at most one oldest record needs removing.
  int evicted = 0;
  for (;;) {
    DIR* dir = opendir(inbox);
    if (!dir) break;
    int count = 0;
    int64_t bytes = 0;
    char oldest[193] = {};
    struct timespec oldest_time = {};
    while (auto* entry = readdir(dir)) {
      if (!huda_record_name(entry->d_name)) continue;
      struct stat st;
      if (fstatat(dirfd(dir), entry->d_name, &st, AT_SYMLINK_NOFOLLOW) || !S_ISREG(st.st_mode)) continue;
      ++count;
      bytes += st.st_size;
      if (!oldest[0] || st.st_mtim.tv_sec < oldest_time.tv_sec ||
          (st.st_mtim.tv_sec == oldest_time.tv_sec && st.st_mtim.tv_nsec < oldest_time.tv_nsec)) {
        strcpy(oldest, entry->d_name);
        oldest_time = st.st_mtim;
      }
    }
    const bool trimmed = (count > 50 || bytes > 2 * 1024 * 1024) &&
                         oldest[0] && unlinkat(dirfd(dir), oldest, 0) == 0;
    closedir(dir);
    if (!trimmed) break;
    ++evicted;
  }
  if (evicted) {
    auto counts = huda_counts();
    counts.fresh += evicted;
    huda_save_counts(counts);
  }
}

void huda_prune_runs() {
  DIR* dir = *root ? opendir(root) : nullptr;
  if (!dir) return;
  while (auto* entry = readdir(dir)) {
    int pid = 0, end = 0;
    long long stamp = 0;
    if (sscanf(entry->d_name, ".linux-%d-%lld%n", &pid, &stamp, &end) != 2 ||
        entry->d_name[end] || pid <= 0 || stamp <= 0 || huda_wall_ms() - stamp < 60000) continue;
    // A fork-failure fallback may still be using this directory. A real
    // monitor holds a shared lock from before waitid until commit/cleanup.
    if (kill(pid, 0) == 0 || errno != ESRCH) continue;
    const int fd = openat(dirfd(dir), entry->d_name, O_DIRECTORY | O_NOFOLLOW | O_RDONLY | O_CLOEXEC);
    if (fd < 0) continue;
    if (flock(fd, LOCK_EX | LOCK_NB) != 0) { close(fd); continue; }
    DIR* scratch = fdopendir(fd);
    if (!scratch) { close(fd); continue; }
    char modules[64];
    snprintf(modules, sizeof(modules), "modules-%d.json", pid);
    char scratch_path[PATH_MAX];
    snprintf(scratch_path, sizeof(scratch_path), "%s/%s", root, entry->d_name);
    if (!retire_handler(scratch_path, pid, stamp)) { closedir(scratch); continue; }
    while (auto* item = readdir(scratch)) {
      const char* name = item->d_name;
      if (!strcmp(name, "image-fifo")) {
        struct stat st;
        if (!fstatat(fd, name, &st, AT_SYMLINK_NOFOLLOW) && S_ISFIFO(st.st_mode))
          unlinkat(fd, name, 0);
        continue;
      }
      if (strcmp(name, "image") && strncmp(name, "image.", 6) && strcmp(name, modules) &&
          strcmp(name, "process_state") && strncmp(name, "process_state.", 14) &&
          strncmp(name, "handler.", 8)) continue;
      struct stat st;
      if (fstatat(fd, name, &st, AT_SYMLINK_NOFOLLOW) != 0 || !S_ISREG(st.st_mode)) continue;
      unlinkat(fd, name, 0);
    }
    unlinkat(dirfd(dir), entry->d_name, AT_REMOVEDIR);
    closedir(scratch);
  }
  closedir(dir);
}

void huda_exit_monitor() {
  // execv(3) retains pid, parent and environment. A newly launched Huda
  // inheriting this token has a different pid and forks its own monitor.
  const char* marker = getenv(monitor_key);
  int child_id, parent_id, consumed = 0;
  long long original;
  if (marker && sscanf(marker, "%d:%d:%lld%n", &child_id, &parent_id, &original, &consumed) == 3 &&
      !marker[consumed] && child_id == getpid() && parent_id == getppid() && original > 0) {
    attach_restart_clock(parent_id);
    begin_image(child_id, original, true);
    return;
  }
  // Block before fork to close the interval in which a launcher SIGTERM
  // could kill the monitor before it has a child to forward to (signal(7)).
  // No GTK, threads, heap objects with dynamic constructors or plugins here.
  sigset_t blocked, old_mask;
  sigemptyset(&blocked);
  for (int sig : forwarded) sigaddset(&blocked, sig);
  sigaddset(&blocked, SIGCHLD);
  sigprocmask(SIG_BLOCK, &blocked, &old_mask);
  struct sigaction def = {}, old_chld = {};
  def.sa_handler = SIG_DFL;
  sigemptyset(&def.sa_mask);
  // SIG_IGN / SA_NOCLDWAIT would discard an immediately exiting child.
  sigaction(SIGCHLD, &def, &old_chld);
  const pid_t parent = getpid();
  started = huda_wall_ms();
  const int64_t mono = milliseconds(CLOCK_MONOTONIC);
  // The parent must own a FIFO descriptor before the child can publish and
  // exit. EOF on this ordinary pipe releases the child even if the parent
  // dies in setup. Failure leaves identity unknown and the app still runs.
  int ready[2] = {-1, -1};
  const bool synchronize = pipe(ready) == 0;
  const int clock_id = create_restart_clock();
  const pid_t child = fork();
  if (child <= 0) {
    if (child == 0) {
      // PR_SET_PDEATHSIG(2): close the race if our monitor already died.
      if (prctl(PR_SET_PDEATHSIG, SIGKILL) == 0 && getppid() != parent) _exit(1);
      char token[80];
      snprintf(token, sizeof(token), "%d:%d:%lld", getpid(), parent, static_cast<long long>(started));
      setenv(monitor_key, token, 1);
      snprintf(token, sizeof(token), "%d", clock_id);
      setenv(clock_key, token, 1);
    }
    if (synchronize) {
      close(ready[1]);
      if (child == 0) {
        char unused;
        while (read(ready[0], &unused, 1) < 0 && errno == EINTR) {}
      }
      close(ready[0]);
    }
    sigaction(SIGCHLD, &old_chld, nullptr);
    sigprocmask(SIG_SETMASK, &old_mask, nullptr);
    begin_image(getpid(), started, false);
    return;
  }
  watched_child = child;
  struct sigaction action = {};
  action.sa_handler = forward;
  sigemptyset(&action.sa_mask);
  for (int sig : forwarded) sigaction(sig, &action, nullptr);
  sigset_t monitor_mask = old_mask;
  for (int sig : forwarded) sigdelset(&monitor_mask, sig);
  sigprocmask(SIG_SETMASK, &monitor_mask, nullptr);
  paths(child);
  int run_lock = -1;
  if (*run && directory(run)) {
    run_lock = open(run, O_DIRECTORY | O_NOFOLLOW | O_RDONLY | O_CLOEXEC);
    if (run_lock >= 0) flock(run_lock, LOCK_SH);
  }
  if (synchronize) {
    if (run_lock >= 0) image_fd = open_image(run, true);
    close(ready[0]);
    close(ready[1]);
  }
  // waitid(2) WNOWAIT pins the child's PID until forwarding is disabled.
  // This avoids signaling a recycled PID between waitpid and handler removal.
  siginfo_t info = {};
  int seen;
  do { seen = waitid(P_PID, child, &info, WEXITED | WNOWAIT); }
  while (seen < 0 && errno == EINTR);
  watched_child = 0;
  const int64_t ended = huda_wall_ms();
  const int64_t stopped = milliseconds(CLOCK_MONOTONIC);
  char control[sizeof(run)];
  strcpy(control, run);
  Image active = {};
  const int64_t control_start = started;
  bool selected = false;
  Image candidate;
  // At most three copies exist if the child died between write and consume.
  for (int i = 0; i < 3 && take_image(&candidate); ++i) {
    active = candidate;
    selected = true;
  }
  selected = newest_restart(&active, selected);
  const bool known = selected && active.build >= 0;
  int active_lock = -1;
  if (selected && active.start != started) {
    started = active.start;
    paths(child);
    // The zombie still pins its pid while acquiring the new image's lock.
    active_lock = open(run, O_DIRECTORY | O_NOFOLLOW | O_RDONLY | O_CLOEXEC);
    if (active_lock >= 0) flock(active_lock, LOCK_SH);
  }
  int status = 0;
  pid_t reaped;
  do { reaped = waitpid(child, &status, 0); } while (reaped < 0 && errno == EINTR);
  if (reaped != child) _exit(1);
  if (selected && !known) retire_image(child, active.previous, control_start);
  const auto elapsed = stopped - (selected ? active.monotonic : mono);
  if (*root && finish_run(child, status, elapsed, ended, known ? &active : nullptr)) {
    char selector[PATH_MAX];
    snprintf(selector, sizeof(selector), "%s/image-fifo", control);
    unlink(selector);
    rmdir(control);
  }
  if (image_fd >= 0) close(image_fd);
  if (active_lock >= 0) close(active_lock);
  if (run_lock >= 0) close(run_lock);
  propagate(status);
}

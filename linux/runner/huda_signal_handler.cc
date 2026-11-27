#include "huda_diagnostics.h"

#include <atomic>
#include <elf.h>
#include <errno.h>
#include <execinfo.h>
#include <fcntl.h>
#include <inttypes.h>
#include <limits.h>
#include <link.h>
#include <signal.h>
#include <stdio.h>
#include <string.h>
#include <sys/syscall.h>
#include <time.h>
#include <ucontext.h>
#include <unistd.h>

namespace {
constexpr int signals[] = {SIGSEGV, SIGBUS, SIGILL, SIGFPE, SIGABRT};
constexpr size_t signal_count = sizeof(signals) / sizeof(signals[0]);
struct sigaction previous[signal_count];
std::atomic_flag claimed = ATOMIC_FLAG_INIT;
int record_fd = -1;
alignas(16) char alternate[128 * 1024];  // sigaltstack(2), main thread only.
void* trace[64];
char buffer[32 * 1024], maps_chunk[2048], maps_line[1024];
size_t used;

// Signal-context helpers below only read/write fixed storage or perform
// integer arithmetic. Reserve space so a truncated maps section still closes.
void byte(char c) {
  if (used < sizeof(buffer)) buffer[used++] = c;
}
void literal(const char* s) { while (*s) byte(*s++); }
void number(uint64_t n, unsigned base) {
  char scratch[32];
  size_t i = sizeof(scratch);
  do { scratch[--i] = "0123456789abcdef"[n % base]; n /= base; } while (n);
  while (i < sizeof(scratch)) byte(scratch[i++]);
}
void hex(uintptr_t n) { literal("\"0x"); number(n, 16); byte('"'); }
void quoted(const char* s, size_t n) {
  byte('"');
  for (size_t i = 0; i < n; ++i) {
    const unsigned char c = s[i];
    if (c == '"' || c == '\\') { byte('\\'); byte(c); }
    else if (c >= 32 && c < 127) byte(c);
    else { literal("\\u00"); byte("0123456789abcdef"[c >> 4]); byte("0123456789abcdef"[c & 15]); }
  }
  byte('"');
}

void executable_maps() {
  // proc_pid_maps(5): select the x permission, never emit an unterminated
  // line or join a truncated pathname onto the next mapping.
  const int fd = open("/proc/self/maps", O_RDONLY | O_CLOEXEC);
  if (fd < 0) return;
  size_t length = 0, scanned = 0;
  bool overflow = false, first = true;
  while (scanned < 512 * 1024 && used + sizeof(maps_line) * 6 + 8 < sizeof(buffer)) {
    const ssize_t got = read(fd, maps_chunk, sizeof(maps_chunk));
    if (got < 0 && errno == EINTR) continue;
    if (got <= 0) break;
    scanned += got;
    for (ssize_t i = 0; i < got; ++i) {
      const char c = maps_chunk[i];
      if (c != '\n') {
        if (length < sizeof(maps_line)) maps_line[length++] = c;
        else overflow = true;
        continue;
      }
      size_t space = 0;
      while (space < length && maps_line[space] != ' ') ++space;
      if (!overflow && space + 3 < length && maps_line[space + 3] == 'x' &&
          used + length * 6 + 8 < sizeof(buffer)) {
        if (!first) byte(',');
        quoted(maps_line, length);
        first = false;
      }
      length = 0;
      overflow = false;
    }
  }
  close(fd);
}

// signal-safety(7): open, read, close, write, clock_gettime, getpid,
// sigemptyset, sigaction and raise are POSIX async-signal-safe. We restore
// errno before chaining. The prior SIGBUS callback runs in signal context,
// with the same signal-safety obligations it had when installed.
// syscall(SYS_gettid) is a single Linux system-call wrapper with no libc
// state (gettid(2)); atomic_flag::test_and_set is always lock-free.
// backtrace(3) is the explicit exception: warmed at install to load libgcc,
// best effort only (unwinding itself has no POSIX safety guarantee).
void capture(int sig, siginfo_t* info, void* context) {
  const int saved_errno = errno;
  size_t index = 0;
  while (index < signal_count && signals[index] != sig) ++index;
  if (index == signal_count) return;
  if (!claimed.test_and_set(std::memory_order_relaxed)) {
    struct timespec ts = {};
    clock_gettime(CLOCK_REALTIME, &ts);
    literal("{\"pid\":"); number(getpid(), 10);
    literal(",\"signal\":"); number(sig, 10);
    literal(",\"timestamp\":"); number(static_cast<uint64_t>(ts.tv_sec)*1000 + ts.tv_nsec/1000000, 10);
    literal(",\"si_code\":");
    const int code = info ? info->si_code : 0;
    if (code < 0) byte('-');
    number(code < 0 ? -static_cast<int64_t>(code) : code, 10);
    // siginfo_t uses a union; si_addr is meaningful only for hardware faults.
    if (info && code > 0 && sig != SIGABRT) {
      literal(",\"si_addr\":"); hex(reinterpret_cast<uintptr_t>(info->si_addr));
    }
    literal(",\"tid\":"); number(syscall(SYS_gettid), 10);
    char name[16];
    const int fd = open("/proc/thread-self/comm", O_RDONLY | O_CLOEXEC);
    if (fd >= 0) {
      ssize_t n;
      do { n = read(fd, name, sizeof(name)); } while (n < 0 && errno == EINTR);
      if (n > 0) {
        if (name[n - 1] == '\n') --n;
        literal(",\"thread\":"); quoted(name, n);
      }
      close(fd);
    }
    auto* uc = static_cast<ucontext_t*>(context);
#if defined(__x86_64__)
    literal(",\"pc\":"); hex(uc->uc_mcontext.gregs[REG_RIP]);
    literal(",\"sp\":"); hex(uc->uc_mcontext.gregs[REG_RSP]);
#elif defined(__aarch64__)
    literal(",\"pc\":"); hex(uc->uc_mcontext.pc);
    literal(",\"sp\":"); hex(uc->uc_mcontext.sp);
#else
    (void)uc;
#endif
    literal(",\"backtrace\":[");
    const int n = backtrace(trace, 64);
    for (int i = 0; i < n; ++i) {
      if (i) byte(',');
      hex(reinterpret_cast<uintptr_t>(trace[i]));
    }
    literal("],\"maps\":[");
    executable_maps();
    literal("]}");
    size_t offset = 0;
    while (offset < used) {
      const ssize_t written = write(record_fd, buffer + offset, used - offset);
      if (written < 0 && errno == EINTR) continue;
      if (written <= 0) break;
      offset += written;
    }
  }
  // Linux hwpoison early-kill SIGBUS is asynchronous. No instruction will
  // recreate its si_addr or si_addr_lsb. Give the prior handler this actual
  // kernel frame. The SIGBUS wrapper inherited its mask and delivery flags.
  const struct sigaction& prior = previous[index];
  const bool early_bus = sig == SIGBUS && info && info->si_code == BUS_MCEERR_AO;
  const bool custom = prior.sa_handler != SIG_IGN && prior.sa_handler != SIG_DFL;
  if (early_bus && custom && (prior.sa_flags & SA_RESETHAND)) {
    struct sigaction def = {};
    def.sa_handler = SIG_DFL;
    sigemptyset(&def.sa_mask);
    sigaction(sig, &def, nullptr);
  } else {
    sigaction(sig, &prior, nullptr);
  }
  errno = saved_errno;
  if (early_bus && custom) {
    if (prior.sa_flags & SA_SIGINFO) prior.sa_sigaction(sig, info, context);
    else prior.sa_handler(sig);
    return;
  }
  // Other hardware faults retry the interrupted instruction and regenerate
  // their original siginfo. For an asynchronous default action or raise,
  // queue on this thread (signal(7)); an ignored early notification is done.
  if (!info || info->si_code <= 0 || sig == SIGABRT ||
      (early_bus && prior.sa_handler == SIG_DFL)) raise(sig);
  errno = saved_errno;
}

struct Modules { FILE* out; unsigned count; };
int module(dl_phdr_info* info, size_t, void* userdata) {
  auto* result = static_cast<Modules*>(userdata);
  if (result->count >= 192) return 1;
  const char* path = info->dlpi_name;
  if (!path || !*path) path = "huda";
  const char* slash = strrchr(path, '/');
  const char* name = slash ? slash + 1 : path;
  // Retain ASCII basenames. Raw maps can still locate late-loaded modules.
  const size_t len = strnlen(name, 128);
  if (!len || len == 128) return 0;
  for (size_t i = 0; i < len; ++i)
    if (static_cast<unsigned char>(name[i]) < 32 || static_cast<unsigned char>(name[i]) > 126 ||
        name[i] == '"' || name[i] == '\\') return 0;

  // dl_iterate_phdr(3), elf(5): only dereference notes wholly contained in
  // a readable PT_LOAD. GNU notes use a 4-byte padded name and descriptor.
  const uintptr_t bias = info->dlpi_addr;
  uintptr_t lo = UINTPTR_MAX, hi = 0;
  char id[129] = {};
  for (size_t i = 0; i < info->dlpi_phnum; ++i) {
    const auto& p = info->dlpi_phdr[i];
    if (p.p_vaddr > UINTPTR_MAX - bias || p.p_memsz > UINTPTR_MAX - bias - p.p_vaddr) continue;
    const uintptr_t begin = bias + p.p_vaddr, end = begin + p.p_memsz;
    if (p.p_type == PT_LOAD && (p.p_flags & PF_X)) {
      if (begin < lo) lo = begin;
      if (end > hi) hi = end;
    }
    if (p.p_type != PT_NOTE || id[0] || p.p_memsz > 1024 * 1024) continue;
    bool mapped = false;
    for (size_t j = 0; j < info->dlpi_phnum; ++j) {
      const auto& load = info->dlpi_phdr[j];
      if (load.p_type == PT_LOAD && (load.p_flags & PF_R) && p.p_vaddr >= load.p_vaddr &&
          p.p_vaddr - load.p_vaddr <= load.p_memsz &&
          p.p_memsz <= load.p_memsz - (p.p_vaddr - load.p_vaddr)) { mapped = true; break; }
    }
    if (!mapped) continue;
    for (uintptr_t pos = begin; end - pos >= sizeof(ElfW(Nhdr));) {
      ElfW(Nhdr) header;
      memcpy(&header, reinterpret_cast<const void*>(pos), sizeof(header));
      pos += sizeof(header);
      const uint64_t namesz = (static_cast<uint64_t>(header.n_namesz) + 3) & ~uint64_t(3);
      const uint64_t descsz = (static_cast<uint64_t>(header.n_descsz) + 3) & ~uint64_t(3);
      if (namesz > end - pos || descsz > end - pos - namesz) break;
      if (header.n_type == NT_GNU_BUILD_ID && header.n_namesz == 4 &&
          memcmp(reinterpret_cast<const void*>(pos), "GNU", 4) == 0 &&
          header.n_descsz > 0 && header.n_descsz <= 64) {
        const auto* desc = reinterpret_cast<const unsigned char*>(pos + namesz);
        for (size_t k = 0; k < header.n_descsz; ++k) snprintf(id + 2*k, 3, "%02x", desc[k]);
        break;
      }
      pos += namesz + descsz;
    }
  }
  if (hi <= lo) return 0;
  fprintf(result->out, "%s{\"name\":\"%s\",\"base\":\"0x%" PRIxPTR "\",\"lo\":\"0x%" PRIxPTR
          "\",\"hi\":\"0x%" PRIxPTR "\",\"build_id\":\"%s\"}",
          result->count++ ? "," : "", name, bias, lo, hi, id);
  return 0;
}
}  // namespace

void huda_install_signal_handler() {
  static bool installed;
  if (installed || !*huda_run_dir()) return;
  installed = true;
  char path[PATH_MAX];
  snprintf(path, sizeof(path), "%s/handler", huda_run_dir());
  record_fd = open(path, O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC, 0600);
  if (record_fd < 0) return;
  backtrace(trace, 1);
  stack_t old_stack = {};
  if (sigaltstack(nullptr, &old_stack) == 0 &&
      ((old_stack.ss_flags & SS_DISABLE) || old_stack.ss_size < sizeof(alternate))) {
    stack_t stack = {};
    stack.ss_sp = alternate;
    stack.ss_size = sizeof(alternate);
    if (sigaltstack(&stack, nullptr) < 0) return;
  }

  snprintf(path, sizeof(path), "%s/modules-%d.json", huda_run_dir(), getpid());
  FILE* out = fopen(path, "w");
  if (out) {
    fputs("{\"images\":[", out);
    Modules modules = {out, 0};
    dl_iterate_phdr(module, &modules);
    fputs("],\"previous_handlers\":{", out);
  }
  for (size_t i = 0; i < signal_count; ++i) {
    struct sigaction action = {};
    action.sa_sigaction = capture;
    action.sa_flags = SA_SIGINFO | SA_ONSTACK;
    sigemptyset(&action.sa_mask);
    // Save the prior action before exposing the first wrapper to other
    // threads. The engine has already initialized its signal handlers.
    const bool queried = sigaction(signals[i], nullptr, &previous[i]) == 0;
    const char* mode = !queried ? "unavailable" : previous[i].sa_handler == SIG_DFL ? "default" :
        previous[i].sa_handler == SIG_IGN ? "ignored" : "custom";
    if (out) fprintf(out, "%s\"%d\":\"%s\"", i ? "," : "", signals[i], mode);
    if (queried) {
      if (signals[i] == SIGBUS) {
        action.sa_mask = previous[i].sa_mask;
        action.sa_flags |= previous[i].sa_flags & (SA_RESETHAND | SA_NODEFER | SA_RESTART);
      }
      sigaction(signals[i], &action, nullptr);
    }
  }
  if (out) { fputs("}}", out); fclose(out); }
}

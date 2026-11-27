#ifndef RUNNER_HUDA_DIAGNOSTICS_H_
#define RUNNER_HUDA_DIAGNOSTICS_H_

#include <stddef.h>
#include <stdint.h>

// Called before entering GLib or the dynamic plugin loader. Only the application
// child returns (or the original process if fork is unavailable).
void huda_exit_monitor();
// Returns only if execv fails, preserving errno.
void huda_exec_restart(const char* executable);
int64_t huda_started_ms();
int64_t huda_wall_ms();
const char* huda_root();
const char* huda_inbox();
const char* huda_run_dir();
bool huda_write_atomic(const char* path, const char* bytes, size_t size);
// Owns the advisory inbox lock until close(fd). Writers use the same guard
// when pruning; immutable companion files can be published by atomic rename.
int huda_lock_inbox();
bool huda_record_name(const char* name);
void huda_trim_inbox();
void huda_prune_runs();
struct HudaCounts { long long batch, pending, fresh; };
HudaCounts huda_counts();
bool huda_save_counts(HudaCounts counts);
void huda_install_signal_handler();

struct _FlMethodChannel;
struct _FlView;
_FlMethodChannel* huda_diagnostics_channel(_FlView* view);
void huda_diagnostics_shutdown();

#endif

#ifndef RUNNER_HUDA_DIAGNOSTICS_H_
#define RUNNER_HUDA_DIAGNOSTICS_H_

#include <stddef.h>
#include <stdint.h>

void huda_exit_monitor();
void huda_exec_restart(const char* executable);
int64_t huda_started_ms();
int64_t huda_wall_ms();
const char* huda_root();
const char* huda_inbox();
const char* huda_run_dir();
bool huda_write_atomic(const char* path, const char* bytes, size_t size);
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

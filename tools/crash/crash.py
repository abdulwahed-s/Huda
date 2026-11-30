#!/usr/bin/env python3
"""Inspect and triage Huda crashes through service-role RPCs."""

import argparse
from collections import defaultdict
from datetime import datetime, timedelta, timezone
from decimal import Decimal
import json
import os
from pathlib import Path
import re
import sys
import tempfile
import unicodedata
from urllib.error import HTTPError, URLError
from urllib.parse import urlsplit
from urllib.request import HTTPRedirectHandler, Request, build_opener
from uuid import UUID

from symbolicate import (
    MalformedEvent, Symbols, captured_threads, frame_offset, module_name, retain_saved_symbols,
    saved_threads, symbolic_fingerprint, symbolicate_payload,
)

PLATFORMS = ("android", "ios", "macos", "windows", "linux", "web")
SEVERITIES = ("fatal", "ui", "error", "hang", "handled", "benign")
STATE_DIR = Path(os.environ.get("HUDA_CRASH_STATE_DIR", Path.home() / ".cache/huda-crash"))
SYMBOL_CACHE = Path(os.environ.get("HUDA_SYMBOL_CACHE", Path.home() / ".cache/huda-symbols"))
ALL_BUILDS = object()


class CrashError(Exception):
    pass


class RejectRedirect(HTTPRedirectHandler):
    def redirect_request(self, request, response, code, message, headers, new_url):
        return None


def printable(value):
    key = os.environ.get("HUDA_SUPABASE_SERVICE_KEY")
    value = str(value)
    if key:
        value = value.replace(key, "<redacted>")
    return "".join(char for char in value if char in "\t\n" or unicodedata.category(char) not in ("Cc", "Cf"))


def out(value="", *, file=None):
    print(printable(value), file=file)


def warning(value):
    out(f"Warning: {value}", file=sys.stderr)


class CrashParser(argparse.ArgumentParser):
    def _print_message(self, message, file=None):
        super()._print_message(printable(message) if message else message, file)


class RPC:
    def __init__(self):
        self.url = os.environ.get("HUDA_SUPABASE_URL", "").rstrip("/")
        self.key = os.environ.get("HUDA_SUPABASE_SERVICE_KEY", "")
        if not self.url or not self.key:
            raise CrashError("Set HUDA_SUPABASE_URL and HUDA_SUPABASE_SERVICE_KEY.")
        try:
            parts = urlsplit(self.url)
            local = parts.hostname in {"localhost", "127.0.0.1", "::1"}
            valid_scheme = parts.scheme == "https" or (local and parts.scheme == "http")
            if not valid_scheme or not parts.hostname or parts.username or parts.password:
                raise ValueError
            if parts.path or parts.query or parts.fragment:
                raise ValueError
        except ValueError:
            raise CrashError("HUDA_SUPABASE_URL must be an HTTPS project origin or a local stub.") from None
        self.opener = build_opener(RejectRedirect)

    def call(self, name, parameters):
        request = Request(
            f"{self.url}/rest/v1/rpc/{name}",
            data=json.dumps({"p": parameters}).encode("utf-8"),
            headers={
                "apikey": self.key, "Authorization": f"Bearer {self.key}",
                "Content-Type": "application/json", "Accept": "application/json",
            },
            method="POST",
        )
        try:
            with self.opener.open(request, timeout=30) as response:
                result = json.load(response)
        except HTTPError as error:
            error.close()
            hint = ""
            if error.code == 404 and name in {
                "crash_symbolication_queue", "crash_symbolic_matches", "crash_write_symbolicated_checked",
                "crash_pipeline_summary",
            }:
                hint = " The Phase 6 read RPC addendum must be applied first."
            raise CrashError(f"{name} returned HTTP {error.code}.{hint}") from None
        except (URLError, TimeoutError, ValueError, OSError):
            raise CrashError(f"Could not read a JSON response from {name}.") from None
        if isinstance(result, dict) and result.get("error"):
            code = result["error"]
            if not isinstance(code, str) or not re.fullmatch(r"[a-z_]{1,64}", code):
                code = "unexpected_error"
            raise CrashError(f"{name}: {code}")
        return result


def now():
    return datetime.now(timezone.utc)


def iso(value):
    return value.isoformat(timespec="seconds").replace("+00:00", "Z")


def since(value):
    if match := re.fullmatch(r"(\d{1,5})([dhm])", value):
        units = {"d": "days", "h": "hours", "m": "minutes"}
        return now() - timedelta(**{units[match[2]]: int(match[1])})
    try:
        parsed = datetime.fromisoformat(value.replace("Z", "+00:00"))
    except ValueError:
        raise argparse.ArgumentTypeError("Use a duration such as 7d, or an ISO timestamp.") from None
    return parsed.replace(tzinfo=timezone.utc) if parsed.tzinfo is None else parsed.astimezone(timezone.utc)


def identifier(value):
    try:
        return str(UUID(value))
    except ValueError:
        raise argparse.ArgumentTypeError("Expected an event UUID.") from None


def positive_int(value):
    try:
        number = int(value)
    except ValueError:
        number = 0
    if number < 1:
        raise argparse.ArgumentTypeError("Expected a positive integer.")
    return number


def build_number(value):
    return 0 if value == "0" else positive_int(value)


def target(value):
    if value.isdecimal():
        return {"issue_id": positive_int(value)}
    return {"event_id": identifier(value)}


def severities(value):
    names = value.split(",")
    if set(names) - set(SEVERITIES):
        raise argparse.ArgumentTypeError(f"Use comma-separated values from {', '.join(SEVERITIES)}.")
    return names


def show_value(value):
    if value is None:
        return "unknown"
    if isinstance(value, (dict, list)):
        return json.dumps(value, ensure_ascii=False)
    return str(value)


def field(label, value):
    out(f"- {label} — {show_value(value)}")


def section(title, value):
    rendered = json.dumps(value, indent=2, ensure_ascii=False)
    fence = "`" * (1 + max([2, *map(len, re.findall(r"`+", rendered))]))
    out(f"\n### {title}\n")
    out(f"{fence}json\n{rendered}\n{fence}")


def crash_list(args, rpc):
    selected = args.severity or (SEVERITIES if args.tag else SEVERITIES[:-1])
    filter_min = min(selected, key=lambda value: -SEVERITIES.index(value))
    options = {
        "status": args.status, "min_severity": filter_min, "platform": args.platform,
        "include_benign": "benign" in selected or args.tag is not None, "tag": args.tag,
        "kind": args.kind, "limit": 500,
    }
    rows = rpc.call("crash_list", options)
    cutoff = args.since
    count = 0
    for row in rows:
        if args.severity and row["max_severity"] not in selected:
            continue
        if cutoff and since(row["last_seen"]) < cutoff:
            continue
        field(
            f"#{row['id']} {row['max_severity']} {row['status']}",
            f"{row['title']} ({row['events_24h']} / {row['events_7d']} events at 24h / 7d, "
            f"{row['installs_7d']} installs)",
        )
        count += 1
        if count == args.limit:
            break
    if not count:
        out("No matching issues.")
    if len(rows) == 500 and count < args.limit:
        warning("The server's 500-row limit was reached before local filters were applied.")


def thread_lines(threads, platform):
    for index, thread in enumerate(threads, 1):
        thread_id = f" (tid {thread['tid']})" if thread.get("tid") is not None else ""
        yield f"{thread.get('name') or f'Thread {index}'}{thread_id}" + (" [crashed]" if thread.get("crashed") else "")
        for frame in thread.get("frames") or []:
            module = module_name(frame)
            offset = frame_offset(frame, platform)
            function = frame.get("symbol") or frame.get("function")
            if module and function:
                text = f"{module}!{function}"
            elif offset is not None:
                text = f"{module or '?'}+{hex(offset)}"
            else:
                text = show_value(function or frame.get("address") or frame.get("raw") or frame)
            if frame.get("symbol_location"):
                text += f" ({frame['symbol_location']})"
            yield f"  {text}"
        if thread.get("frames_total", 0) > len(thread.get("frames") or []):
            yield f"  … {thread['frames_total']} frames in capture"


def repro_threads(event, payload):
    try:
        threads = captured_threads(payload.get("threads"))
    except MalformedEvent:
        field("Captured stack", "Malformed stack skipped.")
        threads = []
    try:
        saved = saved_threads(event.get("symbolicated"))
    except MalformedEvent:
        field("Stored symbolication", "Malformed stack skipped.")
        saved = []
    return threads, retain_saved_symbols(threads, saved, event.get("platform"))


def reproduce(payload):
    device = payload.get("device") or {}
    state = payload.get("app_state") or {}
    runtime = payload.get("runtime") or {}
    process = payload.get("process") or {}
    app = payload.get("app") or {}
    navigation = [
        crumb.get("msg") for crumb in sorted(payload.get("breadcrumbs") or [], key=lambda item: item.get("t_ms") or 0)
        if crumb.get("cat") == "nav" and crumb.get("msg")
    ]
    out("\n### Reproduce\n")
    for title, value in (
        ("Use the captured platform, device and OS", {
            key: value for key, value in device.items()
            if key in ("platform", "os_version", "os_build", "model", "model_identifier", "abi", "arch", "emulator")
        }),
        ("Use this release build and channel", {key: app[key] for key in ("version", "build", "channel") if key in app}),
        ("Set the captured app settings and language", {"settings": state, "locales": runtime.get("locales")}),
        ("Launch from the recorded source", runtime.get("launch_source")),
        ("Follow the navigation sequence", navigation or state.get("route_stack") or state.get("route")),
        ("Match the lifecycle, start and foreground state", {
            key: runtime.get(key) for key in ("lifecycle", "cold_start", "foreground", "uptime_ms")
        }),
        ("Match captured memory, thermal, power and disk conditions", {
            key: value for snapshot in (process, runtime, device) for key, value in snapshot.items()
            if any(word in key for word in ("ram", "mem", "thermal", "power", "disk", "battery"))
        }),
    ):
        out(f"- [ ] {title} — {show_value(value or (False if value is False else None))}")


def show(args, rpc):
    data = rpc.call("crash_show", {**args.target, "events": 50, "with_payload": True})
    issue = data["issue"]
    summary = data.get("overview") or {}
    events = data.get("events") or []
    out(f"# Issue #{issue['id']} — {issue.get('title') or 'Untitled'}\n")
    for title, value in (
        ("Culprit", issue.get("culprit")), ("Severity", issue.get("max_severity")),
        ("Status", issue.get("status")), ("Kind", issue.get("kind")),
        ("Occurrences in 24h / 7d", f"{summary.get('events_24h', 0)} / {summary.get('events_7d', 0)}"),
        ("Affected installs in 7d", summary.get("installs_7d")),
        ("User-perceptible event rows in 7d", summary.get("user_perceptible_7d")),
        ("Total occurrences", issue.get("event_count")), ("First build", issue.get("first_build")),
        ("Last build", issue.get("last_build")), ("Regression", issue.get("status") == "regressed"),
        ("Resolved in build", issue.get("resolved_in_build")),
        ("First seen", issue.get("first_seen")), ("Last seen", issue.get("last_seen")),
        ("Tags", issue.get("tags")),
    ):
        field(title, value)
    section("Daily counts", data.get("daily", []))
    out("\n### Distribution in the returned event sample\n")
    for label, path in (
        ("Devices", ("device_model",)), ("OS versions", ("os_version",)),
        ("Channels", ("channel",)), ("Locales", ("payload", "runtime", "locales")),
    ):
        counts = defaultdict(int)
        for event in events:
            value = event
            for key in path:
                value = (value or {}).get(key)
            values = value if isinstance(value, list) else [value]
            for item in set(values):
                if item:
                    counts[item] += event.get("occurrences") or 1
        field(label, dict(sorted(counts.items(), key=lambda item: (-item[1], item[0]))[:5]))
    requested = args.target.get("event_id")
    event = next((row for row in events if requested and row.get("event_id") == requested), None)
    if requested and event is None:
        out("\nThe requested event has no stored metadata. Showing the latest available payload for its issue.")
    event = event or next((row for row in events if row.get("payload")), None)
    if event:
        out(f"\n### Event {event['event_id']}\n")
        for name in ("occurred_at", "received_at", "app_version", "build", "build_source", "platform",
                     "channel", "user_perceptible", "severity"):
            field(name.replace("_", " ").capitalize(), event.get(name))
        payload = event.get("payload") or {}
        if payload:
            for title, key in (
                ("Exception / signal", "exception"), ("Device", "device"),
                ("App", "app"), ("Runtime", "runtime"), ("App state", "app_state"),
                ("Process", "process"), ("Attachments", "attachments"),
            ):
                if payload.get(key):
                    section(title, payload[key])
            for name in ("occurred_at_precision", "sources", "truncated"):
                if payload.get(name) is not None:
                    field(name.replace("_", " ").capitalize(), payload[name])
            threads, symbolized = repro_threads(event, payload)
            if threads:
                ordered = sorted(threads, key=lambda thread: bool(thread.get("crashed")), reverse=True)
                culprit = next((frame for thread in ordered for frame in thread.get("frames") or []
                                if frame.get("in_app") and (frame.get("symbol") or frame.get("function"))), None)
                if culprit:
                    field("Top in-app frame", f"{module_name(culprit)}!{culprit.get('symbol') or culprit['function']}")
                out(f"\n### {'Symbolicated' if symbolized else 'Captured'} threads\n")
                for line in thread_lines(threads, event.get("platform")):
                    out("    " + line)
            if payload.get("dart_stack"):
                section("Dart stack", payload["dart_stack"])
            if payload.get("breadcrumbs"):
                out("\n### Breadcrumb timeline\n")
                for crumb in sorted(payload["breadcrumbs"], key=lambda item: item.get("t_ms") or 0):
                    field(f"{crumb.get('t_ms')} ms · {crumb.get('cat') or 'event'}", crumb.get("msg"))
            reproduce(payload)
        else:
            out("The event metadata remains available. Its payload is missing.")
    else:
        out("\nNo stored events were returned.")
    if data.get("feedback"):
        section("User feedback", [
            {"created_at": item.get("created_at"), "event_id": item.get("event_id"), "message": item.get("message")}
            for item in data["feedback"]
        ])
    else:
        out("\n### User feedback\n\nNo feedback was returned.")
    if event and event.get("platform") and event.get("channel"):
        scope = {"platform": event["platform"], "channel": event["channel"], "window_days": 7}
        health = rpc.call("crash_health", scope)
        pipeline = rpc.call("crash_pipeline_summary", {**scope, "build": event.get("build")})
        out("\n### Release health and reporting pipeline\n")
        render_health(health, event.get("build"), event["platform"], event["channel"])
        render_pipeline(pipeline)


def health_rows(rows):
    groups = defaultdict(list)
    for row in rows:
        groups[row["platform"], row["channel"], row["window_days"]].append(row)
    for group in sorted(groups):
        ordered = sorted(groups[group], key=lambda row: (row["build"] is not None, row["build"] or 0), reverse=True)
        for index, row in enumerate(ordered):
            previous = ordered[index + 1] if index + 1 < len(ordered) and row["build"] is not None else {}
            if previous.get("build") is None:
                previous = {}
            yield row, previous


def difference(row, previous, key):
    after, before = row.get(key), previous.get(key)
    return Decimal(str(after)) - Decimal(str(before)) if after is not None and before is not None else None


def percent(value):
    return "unknown" if value is None else f"{value}%"


def render_health(data, build=ALL_BUILDS, platform=None, channel=None):
    field("Ingest paused", data.get("paused"))
    matching = [(row, prev) for row, prev in health_rows(data.get("release_health", []))
                if build is ALL_BUILDS or row["build"] == build]
    if not matching:
        out("No release health rows in this window.")
    for row, previous in matching:
        label = f"{row['platform']}/{row['channel']} build {show_value(row['build'])}, {row['window_days']}d"
        metrics = (("Crash-free sessions", "crash_free_sessions_pct"),
                   ("Crash-free installs", "crash_free_installs_pct"), ("Adoption", "adoption_pct"))
        values = []
        for name, key in metrics:
            delta = difference(row, previous, key)
            values.append(f"{name} {percent(row.get(key))}" + (f" ({delta:+.2f} pt)" if delta is not None else ""))
        field(label, " · ".join(values) + f" · {row['sessions']} sessions · {row['installs']} installs")
    for label, key in (("Installs with rising send failures", "failing_installs"),
                       ("Installs with stale last success", "stale_installs")):
        rows = [row for row in data.get(key, [])
                if (build is ALL_BUILDS or build == row["build"]) and (not platform or row["platform"] == platform)
                and (not channel or row["channel"] == channel)]
        if rows:
            section(label, rows)
        else:
            field(label, 0)
    if data.get("ingest"):
        section("Ingest counters (all builds)", data["ingest"])
    for name, label in (("breaker", "Ingest breaker"), ("storage", "Storage estimate"), ("rollup", "Rollup")):
        if data.get(name) and (build is ALL_BUILDS or name != "rollup"):
            section(label, data[name])


def render_pipeline(data):
    out("\n### Client pipeline heartbeat counters\n")
    if not data.get("rows"):
        out("No client pipeline heartbeats in this scope.")
    for row in data.get("rows", []):
        label = f"{row['platform']}/{row['channel']} build {show_value(row['build'])}"
        counters = row.get("counters") or {}
        details = ", ".join(f"{key}={value}" for key, value in sorted(counters.items()))
        field(label, f"{row['heartbeat_rows']} heartbeat rows · last success {show_value(row.get('last_success_at'))}"
              + (f" · {details}" if details else " · no counters recorded"))
    if data.get("truncated"):
        warning("The client pipeline lists at most 100 build/platform/channel groups. Narrow the scope.")


def health(args, rpc):
    filters = {"platform": args.platform, "channel": args.channel, "window_days": args.window}
    data = rpc.call("crash_health", filters)
    if args.build is not None:
        filters = {**filters, "build": args.build}
    pipeline = rpc.call("crash_pipeline_summary", filters)
    render_health(data, args.build if args.build is not None else ALL_BUILDS, args.platform, args.channel)
    render_pipeline(pipeline)


def digest(args, rpc):
    path = STATE_DIR / "last-digest"
    started = now()
    if args.since == "last":
        try:
            cutoff = since(path.read_text(encoding="utf-8").strip())
        except FileNotFoundError:
            cutoff = started - timedelta(days=1)
        except argparse.ArgumentTypeError:
            raise CrashError("The digest timestamp is invalid. Use --since with a duration or timestamp.") from None
    else:
        cutoff = since(args.since)
    data = rpc.call("crash_digest", {"since": iso(cutoff)})
    release = rpc.call("crash_health", {"window_days": 7})
    out(f"# Crash digest since {data['since']}\n")
    field("Ingest paused", data.get("paused"))
    field("Totals", data.get("totals"))
    for key, heading in (("new", "New issues"), ("regressed", "Regressions"), ("spiking", "Spikes")):
        out(f"\n### {heading}\n")
        if not data.get(key):
            out("None.")
        for row in data.get(key, []):
            detail = f"{row['title']} ({row['max_severity']})"
            if key == "spiking":
                detail += f" · {row['recent']} in 24h against {row['daily_baseline']} per day"
            field(f"Issue #{row['id']}", detail)
    out("\n### Crash-free session drops greater than 0.5 pt\n")
    drops = 0
    for row, previous in health_rows(release.get("release_health", [])):
        delta = difference(row, previous, "crash_free_sessions_pct")
        if delta is not None and delta < Decimal("-0.5"):
            field(f"{row['platform']}/{row['channel']} build {row['build']}",
                  f"{delta:+.2f} pt versus build {previous['build']}")
            drops += 1
    if not drops:
        out("None.")
    if args.since == "last":
        path.parent.mkdir(parents=True, exist_ok=True)
        with tempfile.NamedTemporaryFile(dir=path.parent, mode="w", encoding="utf-8", delete=False) as output:
            temporary = Path(output.name)
            try:
                output.write(iso(started) + "\n")
                output.close()
                temporary.replace(path)
            finally:
                temporary.unlink(missing_ok=True)


def confirm(prompt):
    out(f"{prompt} [y/N]", file=sys.stderr)
    if sys.stdin.readline().strip().lower() not in ("y", "yes"):
        out("Cancelled.")
        return False
    return True


def triage(args, rpc):
    name, options = args.operation(args)
    if args.command in ("merge", "forget-feedback") and not confirm(args.confirmation(args)):
        return
    result = rpc.call(name, options)
    out(json.dumps(result, indent=2))
    if any(result.get("error") for result in result.get("results", [])):
        raise CrashError("One or more requested merges failed.")


def event_rows(args, rpc):
    if args.event:
        payload = json.loads(args.event.read_text(encoding="utf-8"))
        if not isinstance(payload, dict):
            raise CrashError("The event file must contain a JSON object.")
        yield {"event_id": payload.get("event_id", args.event.name), "payload": payload}
    elif args.pending:
        after = until = None
        while True:
            page = rpc.call("crash_symbolication_queue", {"after": after, "until": until, "limit": 25})
            yield from page["events"]
            if not page.get("next"):
                break
            if page["next"] == after or not page.get("until"):
                raise CrashError("The symbolication queue returned an invalid continuation.")
            after, until = page["next"], page["until"]
    else:
        data = rpc.call("crash_show", {"event_id": args.event_id, "events": 1, "with_payload": True})
        row = next((row for row in data["events"] if row["event_id"] == args.event_id), None)
        if row is None:
            raise CrashError("That exact event is no longer stored.")
        yield {**row, "issue_id": data["issue"]["id"],
               "catch_all": data["issue"].get("catch_all"),
               "symbolic_fingerprint": data["issue"].get("symbolic_fingerprint")}


def preview_merges(rpc, fingerprints, conflicts):
    proposed = defaultdict(set)
    for issue_id, hashes in fingerprints.items():
        fingerprint = next(iter(hashes))
        proposed[fingerprint].add(issue_id)
    known = {fingerprint: set() for fingerprint in proposed}
    hashes = sorted(proposed)
    for start in range(0, len(hashes), 100):
        rows = rpc.call("crash_symbolic_matches", {"fingerprints": hashes[start:start + 100]})
        for row in rows:
            known[row["symbolic_fingerprint"]].add(row["issue_id"])
    out("\n### Automatic merge preview\n")
    for issue_id in sorted(conflicts):
        field(f"Issue #{issue_id}", "Multiple symbolic fingerprints. Write frames only.")
    proposals = [sorted(issues | known[fingerprint]) for fingerprint, issues in proposed.items()]
    mergers = [group for group in proposals if len(group) > 1]
    if not mergers:
        out("No matching issues.")
    for oldest, *others in sorted(mergers):
        field(f"Keep issue #{oldest}", "Merge " + ", ".join(f"#{issue_id}" for issue_id in others))
    targets = {fingerprint: min(issues | known[fingerprint]) for fingerprint, issues in proposed.items()}
    return known, targets


def symbolication_row(row, offline):
    if not isinstance(row, dict):
        raise MalformedEvent("event row")
    event_id = row.get("event_id")
    if not isinstance(event_id, str):
        raise MalformedEvent("event ID")
    if not offline:
        try:
            if identifier(event_id) != event_id or type(row.get("issue_id")) is not int or row["issue_id"] < 1:
                raise MalformedEvent("event identity")
            if "symbolicated" not in row:
                raise MalformedEvent("missing symbolication snapshot")
        except argparse.ArgumentTypeError:
            raise MalformedEvent("event identity") from None
    return event_id, row.get("payload")


def reviewed_writes(staged, conflicts, targets):
    # Seed any proposed oldest issue before assignments on its approved sources.
    for seed_pass in (True, False):
        staged.seek(0)
        for line in staged:
            issue_id, write = json.loads(line)
            if issue_id in conflicts:
                write.pop("symbolic_fingerprint", None)
            fingerprint = write.get("symbolic_fingerprint")
            is_seed = fingerprint is not None and issue_id == targets[fingerprint]
            if is_seed == seed_pass:
                yield issue_id, write


def write_reviewed_symbols(rpc, staged, conflicts, known, targets):
    redirected = {}
    blocked = set()
    accepted = 0
    for initial_issue, write in reviewed_writes(staged, conflicts, targets):
        issue_id = initial_issue
        while issue_id in redirected:
            issue_id = redirected[issue_id]
        write["expected_issue_id"] = issue_id
        fingerprint = write.get("symbolic_fingerprint")
        target, sources = issue_id, set()
        if fingerprint:
            if fingerprint in blocked:
                continue
            members = known[fingerprint]
            write["expected_matches"] = sorted(members)
            target = targets[fingerprint]
            write["expected_target_id"] = target
            sources = (members | {issue_id}) - {target}
        try:
            result = rpc.call("crash_write_symbolicated_checked", write)
        except CrashError as error:
            warning(f"{write['event_id']} — {error}")
            if fingerprint:
                blocked.add(fingerprint)
            continue
        if result.get("status") != "accepted":
            warning(f"{write['event_id']} — {result.get('status', 'unexpected response')}")
            if fingerprint:
                blocked.add(fingerprint)
            continue
        merges = result.get("merged", [])
        effective_sources = {row.get("source") for row in merges
                             if row.get("status") == "merged" and row.get("issue_id") == target}
        if result.get("issue_id") != target or len(merges) != len(sources) or effective_sources != sources:
            raise CrashError("The checked write returned an unexpected issue or merge membership. Review the result before retrying.")
        if fingerprint:
            known[fingerprint] = {target}
        for source in sorted(sources):
            redirected[source] = target
            field(f"Merged issue #{source}", f"Issue #{target}")
        if result.get("regressed"):
            field(f"Issue #{target}", "Regressed")
        accepted += 1
    return accepted


def symbolicate(args, rpc):
    symbols = Symbols(args.symbols_dir, args.cache_dir, args.online or (not args.event and not args.offline), warning)
    issue_fingerprints = defaultdict(set)
    conflicts = set()
    examined = writes = malformed = 0
    with tempfile.TemporaryFile(mode="w+t", encoding="utf-8") as staged:
        for row in event_rows(args, rpc):
            examined += 1
            try:
                event_id, payload = symbolication_row(row, bool(args.event))
                if payload is None:
                    out(f"{event_id} — 0 matching frame(s), no stored payload")
                    continue
                threads, count, fingerprint = symbolicate_payload(payload, symbols, warning)
                platform = payload["device"]["platform"]
                if row.get("platform") is not None and row["platform"] != platform:
                    raise MalformedEvent("mismatched platform")
            except MalformedEvent as error:
                malformed += 1
                warning(f"Skipping malformed event row {examined} ({error}).")
                continue
            try:
                previous = saved_threads(row.get("symbolicated"))
            except MalformedEvent:
                warning(f"{event_id} — malformed stored symbolication ignored.")
                previous = []
            if retain_saved_symbols(threads, previous, platform):
                fingerprint = symbolic_fingerprint(payload, threads, platform)
            out(f"{event_id} — {count} matching frame(s)")
            if not args.pending:
                for line in thread_lines(threads, platform):
                    out(line)
            if not count:
                continue
            issue_id = row.get("issue_id")
            if fingerprint and issue_id and not row.get("catch_all"):
                prior_hash = row.get("symbolic_fingerprint")
                if prior_hash and prior_hash != fingerprint:
                    conflicts.add(issue_id)
                issue_fingerprints[issue_id].add(fingerprint)
            if row.get("catch_all"):
                field(f"Issue #{issue_id}", "Write frames only for this catch-all event.")
                fingerprint = None
            write = {
                "event_id": event_id, "expected_symbolicated": row.get("symbolicated"),
                "symbolicated": {"fingerprint_version": 2, "threads": threads},
            }
            if fingerprint:
                write["symbolic_fingerprint"] = fingerprint
            staged.write(json.dumps([issue_id, write]) + "\n")
            writes += 1
        out(f"\n{examined} event(s) inspected, {writes} event(s) with matched symbols.")
        if malformed:
            field("Malformed events skipped", malformed)
        conflicts.update(issue_id for issue_id, hashes in issue_fingerprints.items() if len(hashes) > 1)
        for issue_id in conflicts:
            issue_fingerprints.pop(issue_id, None)
        known, targets = preview_merges(rpc, issue_fingerprints, conflicts) if (issue_fingerprints or conflicts) else ({}, {})
        if not args.write or not writes or not confirm(f"Write symbolication for {writes} event(s) and apply automatic merges?"):
            return
        accepted = write_reviewed_symbols(rpc, staged, conflicts, known, targets)
        out(f"\nProcessed {accepted} of {writes} symbolication writes successfully.")
        if accepted != writes:
            raise CrashError("Some writes were refused or skipped. Rerun symbolication to review the current membership.")


def parser():
    root = CrashParser(description=__doc__)
    commands = root.add_subparsers(dest="command", required=True)
    listing = commands.add_parser("list", help="List issues by severity and recent activity.")
    listing.add_argument("--since", type=since, default="7d")
    listing.add_argument("--severity", type=severities)
    listing.add_argument("--platform", choices=PLATFORMS)
    listing.add_argument("--status", choices=("active", "open", "resolved", "ignored", "regressed", "all"), default="active")
    listing.add_argument("--tag")
    listing.add_argument("--kind")
    listing.add_argument("--limit", type=positive_int, default=50)
    listing.set_defaults(run=crash_list)

    sheet = commands.add_parser("show", help="Render the reproduction sheet for an issue or event.")
    sheet.add_argument("target", metavar="ISSUE_ID_OR_EVENT_ID", type=target)
    sheet.set_defaults(run=show)

    releases = commands.add_parser("health", help="Show crash-free rates, adoption and pipeline signals.")
    releases.add_argument("--build", type=build_number)
    releases.add_argument("--platform", choices=PLATFORMS)
    releases.add_argument("--channel")
    releases.add_argument("--window", type=int, choices=(1, 7, 30), default=7)
    releases.set_defaults(run=health)

    summary = commands.add_parser("digest", help="Summarize new, regressed and spiking issues.")
    summary.add_argument("--since", default="last", metavar="LAST_OR_DURATION_OR_TIMESTAMP")
    summary.set_defaults(run=digest)

    sym = commands.add_parser("symbolicate", help="Resolve native frames by exact binary identifiers.")
    sym.add_argument("event_id", nargs="?", type=identifier)
    origin = sym.add_mutually_exclusive_group()
    origin.add_argument("--event", type=Path, help="Read an offline JSON envelope.")
    origin.add_argument("--pending", action="store_true", help="Page all native events awaiting symbols.")
    sym.add_argument("--write", action="store_true", help="Confirm RPC writes and automatic merges.")
    sym.add_argument("--symbols-dir", type=Path, action="append", default=[], help="Search local files and manifests.")
    sym.add_argument("--cache-dir", type=Path, default=SYMBOL_CACHE)
    network = sym.add_mutually_exclusive_group()
    network.add_argument("--offline", action="store_true", help="Use only files already on disk for symbols.")
    network.add_argument("--online", action="store_true", help="Allow public symbol downloads for an offline envelope.")
    sym.set_defaults(run=symbolicate)

    resolve = commands.add_parser("resolve", help="Mark an issue resolved in a build.")
    resolve.add_argument("issue", type=positive_int)
    resolve.add_argument("--in", dest="build", metavar="BUILD", type=build_number, required=True)
    resolve.add_argument("--notes")
    resolve.set_defaults(run=triage, operation=lambda args: (
        "crash_set_status", {"issue_id": args.issue, "status": "resolved", "resolved_in_build": args.build,
                             "notes": args.notes},
    ))

    ignore = commands.add_parser("ignore", help="Mark an issue ignored.")
    ignore.add_argument("issue", type=positive_int)
    ignore.add_argument("--notes")
    ignore.set_defaults(run=triage, operation=lambda args: (
        "crash_set_status", {"issue_id": args.issue, "status": "ignored", "notes": args.notes},
    ))

    merge = commands.add_parser("merge", help="Merge one issue into another after confirmation.")
    merge.add_argument("source", type=positive_int)
    merge.add_argument("into", type=positive_int)
    merge.set_defaults(
        run=triage,
        operation=lambda args: ("crash_merge", {"source_id": args.source, "target_id": args.into}),
        confirmation=lambda args: f"Merge issue #{args.source} into #{args.into}?",
    )

    forget = commands.add_parser("forget-feedback", help="Erase feedback matching an event UUID or email.")
    forget.add_argument("match", metavar="EVENT_ID_OR_EMAIL")
    forget.set_defaults(
        run=triage,
        operation=lambda args: ("crash_forget_feedback", forget_filter(args.match)),
        confirmation=lambda _: "Permanently erase matching feedback?",
    )
    return root


def forget_filter(value):
    if re.fullmatch(r"[^@\s]+@[^@\s.]+(?:\.[^@\s.]+)+", value):
        return {"email": value}
    return {"event_id": identifier(value)}


def main(argv=None):
    root = parser()
    args = root.parse_args(argv)
    if args.command == "symbolicate":
        if sum(bool(choice) for choice in (args.event_id, args.event, args.pending)) != 1:
            root.error("symbolicate needs one event UUID, --event FILE, or --pending")
        if args.event and args.write:
            root.error("--write requires a stored event UUID or --pending")
    try:
        rpc = None if args.command == "symbolicate" and args.event else RPC()
        args.run(args, rpc)
    except (CrashError, argparse.ArgumentTypeError, OSError, ValueError, KeyError, TypeError) as error:
        if not isinstance(error, (CrashError, argparse.ArgumentTypeError)):
            error = CrashError(f"Could not complete {args.command}: {type(error).__name__}")
        out(error, file=sys.stderr)
        return 1
    except KeyboardInterrupt:
        out("Interrupted.", file=sys.stderr)
        return 130
    return 0


if __name__ == "__main__":
    sys.exit(main())

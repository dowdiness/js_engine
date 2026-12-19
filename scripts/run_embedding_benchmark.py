#!/usr/bin/env python3
"""Reproducible cross-target embedding benchmark, artifact footprint, and memory harness.

Covers Issue #1137:
  - Existing baselines (benchmarks/embedding_baseline.mbt)
  - Startup, script loading (1 KB / 100 KB / 1 MB), interop, and pinned Hono 4.12.31
    (benchmarks/embedding_footprint_wbtest.mbt)
  - Release artifact size delta (matched minimal.mbtx vs embedded moon.work probes,
    resolved via `moon build --output-json`)
  - Process startup and live-Realm memory (0 / 1 / 10 Realms where measurable)
  - Mechanical Markdown report rendering from the JSON report (single source of truth)

Usage:
  python3 scripts/run_embedding_benchmark.py \
    --output target/embedding_benchmark_report.json \
    --markdown target/EMBEDDING_BENCHMARKS.md

  # Re-render docs/EMBEDDING_BENCHMARKS.md from an existing JSON report:
  python3 scripts/run_embedding_benchmark.py \
    --render-only benchmarks/embedding_benchmark_report.json \
    --markdown docs/EMBEDDING_BENCHMARKS.md
"""

from __future__ import annotations

import argparse
import datetime
import gzip
import json
import os
import platform
import re
import statistics
import subprocess
import sys
import tempfile
import time
from pathlib import Path
from typing import Any

TARGETS = ("native", "js", "wasm", "wasm-gc")
BENCH_FILES = ("embedding_baseline.mbt", "embedding_footprint_wbtest.mbt")

UNIT_TO_NS = {
    "ns": 1.0,
    "µs": 1_000.0,
    "us": 1_000.0,
    "ms": 1_000_000.0,
    "s": 1_000_000_000.0,
}

BENCH_HEADER_RE = re.compile(r'bench\s+\S+\s+\("([^"]+)"\)\s+ok')
BENCH_STATS_RE = re.compile(
    r"^\s*([0-9.]+)\s*(ns|µs|us|ms|s)\s*±\s*([0-9.]+)\s*(ns|µs|us|ms|s)\s+"
    r"([0-9.]+)\s*(ns|µs|us|ms|s)\s*…\s*([0-9.]+)\s*(ns|µs|us|ms|s)\s+"
    r"in\s+(\d+)\s*×\s*(\d+)\s+runs"
)

RSS_HELPER_C = """
#include <stdio.h>
#include <sys/resource.h>
#include <sys/wait.h>
#include <unistd.h>
int main(int argc, char **argv) {
  if (argc < 2) return 2;
  pid_t pid = fork();
  if (pid == 0) {
    execv(argv[1], &argv[1]);
    _exit(127);
  }
  int status = 0;
  struct rusage ru;
  if (wait4(pid, &status, 0, &ru) < 0) return 3;
  fprintf(stderr, "__RSS__=%ld\\n", ru.ru_maxrss);
  return WIFEXITED(status) ? WEXITSTATUS(status) : 1;
}
"""


def run_cmd(
    cmd: list[str],
    cwd: Path | None = None,
    check: bool = True,
) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        cmd,
        cwd=str(cwd) if cwd else None,
        text=True,
        capture_output=True,
        check=check,
    )


def to_ns(value: str, unit: str) -> float:
    return float(value) * UNIT_TO_NS[unit]


def parse_moon_bench_output(output: str) -> dict[str, dict[str, Any]]:
    rows: dict[str, dict[str, Any]] = {}
    current_name: str | None = None
    for line in output.splitlines():
        m_hdr = BENCH_HEADER_RE.search(line)
        if m_hdr:
            current_name = m_hdr.group(1)
            continue
        if current_name is not None:
            m_stats = BENCH_STATS_RE.match(line)
            if m_stats:
                mean_ns = to_ns(m_stats.group(1), m_stats.group(2))
                sigma_ns = to_ns(m_stats.group(3), m_stats.group(4))
                min_ns = to_ns(m_stats.group(5), m_stats.group(6))
                max_ns = to_ns(m_stats.group(7), m_stats.group(8))
                rows[current_name] = {
                    "mean_ns": round(mean_ns, 2),
                    "sigma_ns": round(sigma_ns, 2),
                    "min_ns": round(min_ns, 2),
                    "max_ns": round(max_ns, 2),
                    "outer_runs": int(m_stats.group(9)),
                    "inner_runs": int(m_stats.group(10)),
                    "display": f"{m_stats.group(1)} {m_stats.group(2)} ± {m_stats.group(3)} {m_stats.group(4)}",
                }
                current_name = None
    return rows


def json_payload_bytes(item_count: int) -> int:
    """Compute exact UTF-8 byte length matching make_json_payload(item_count)."""
    items = [
        {
            "id": i,
            "role": "member" if i % 2 == 0 else "admin",
            "action": "read",
            "active": (i % 3 != 0),
            "tag": f"item-{i}-payload-v1",
        }
        for i in range(item_count)
    ]
    return len(
        json.dumps(
            {"version": 1, "count": item_count, "items": items},
            separators=(",", ":"),
        ).encode("utf-8")
    )


def parse_hono_provenance(repo_root: Path) -> dict[str, Any]:
    bundle_file = repo_root / "benchmarks" / "embedding_hono_bundle_wbtest.mbt"
    header = "\n".join(bundle_file.read_text(encoding="utf-8").splitlines()[:10])
    m_ver = re.search(r"hono-([0-9]+\.[0-9]+\.[0-9]+)\.tgz", header)
    m_bytes = re.search(r"Bundle bytes:\s*(\d+)", header)
    m_sha = re.search(r"Bundle SHA-256:\s*([0-9a-f]+)", header)
    return {
        "hono_version": m_ver.group(1) if m_ver else "unknown",
        "hono_bundle_bytes": int(m_bytes.group(1)) if m_bytes else 0,
        "hono_bundle_sha256": m_sha.group(1) if m_sha else "unknown",
    }


def collect_metadata(repo_root: Path, targets: list[str]) -> dict[str, Any]:
    def first_line(cmd: list[str]) -> str:
        res = run_cmd(cmd, cwd=repo_root, check=False)
        out = (res.stdout or res.stderr).strip()
        return out.splitlines()[0] if out else "unavailable"

    cpu_model = platform.processor() or "unknown"
    if Path("/proc/cpuinfo").exists():
        for line in Path("/proc/cpuinfo").read_text(encoding="utf-8").splitlines():
            if line.startswith("model name"):
                cpu_model = line.split(":", 1)[1].strip()
                break

    hono = parse_hono_provenance(repo_root)
    return {
        "date_utc": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "git_commit": first_line(["git", "rev-parse", "HEAD"]),
        "git_commit_short": first_line(["git", "rev-parse", "--short", "HEAD"]),
        "moon_version": first_line(["moon", "version"]),
        "moonc_version": first_line(["moonc", "-v"]),
        "node_version": first_line(["node", "--version"]),
        "os": f"{platform.system()} {platform.release()}",
        "arch": platform.machine(),
        "cpu_model": cpu_model,
        "cpu_count": os.cpu_count(),
        "build_flags": ["--release"],
        "targets": targets,
        "sampling_policy": {
            "micro_and_medium": "10 outer runs, auto-calibrated inner runs (moon bench --release)",
            "large_1mb_and_hono_cold": "5 outer runs, auto-calibrated inner runs (moon bench --release)",
            "warmup": "@bench.T automatic calibration + pre-timing correctness assertion per row",
            "process_startup": "10 sequential invocations, median + min/max wall-clock",
        },
        "workloads": {
            "load_1kb_bytes": 1024,
            "load_100kb_bytes": 102400,
            "load_1mb_bytes": 1048576,
            "json_small_bytes": json_payload_bytes(1),
            "json_medium_bytes": json_payload_bytes(40),
            "json_large_bytes": json_payload_bytes(640),
            **hono,
        },
    }


def run_moon_benchmarks(repo_root: Path, targets: list[str]) -> dict[str, Any]:
    results: dict[str, Any] = {}
    for target in targets:
        print(f"[bench] Running moon bench ({target}, --release)...", file=sys.stderr)
        merged: dict[str, dict[str, Any]] = {}
        failed_err: str | None = None
        for bench_file in BENCH_FILES:
            cmd = [
                "moon",
                "bench",
                "-p",
                "dowdiness/js_engine/benchmarks",
                "-f",
                bench_file,
                "--target",
                target,
                "--release",
            ]
            res = run_cmd(cmd, cwd=repo_root, check=False)
            if res.returncode != 0:
                failed_err = f"{bench_file}: {(res.stderr or res.stdout).strip()[-1000:]}"
                break
            merged.update(parse_moon_bench_output(res.stdout + "\n" + res.stderr))
        if failed_err is not None:
            results[target] = {"status": "failed", "error": failed_err}
        else:
            results[target] = {
                "status": "ok",
                "row_count": len(merged),
                "rows": merged,
            }
    return results


def read_engine_version(repo_root: Path) -> str:
    mod_text = (repo_root / "moon.mod").read_text(encoding="utf-8")
    m = re.search(r'^version\s*=\s*"([^"]+)"', mod_text, re.MULTILINE)
    if not m:
        raise RuntimeError("Could not parse version from moon.mod")
    return m.group(1)


def create_embedded_probe(
    base_dir: Path,
    name: str,
    engine_version: str,
    main_code: str,
) -> Path:
    proj = base_dir / name
    proj.mkdir(parents=True, exist_ok=True)
    (proj / "moon.mod").write_text(
        f'name = "probe/{name}"\n\nversion = "0.1.0"\n\nimport {{\n  "dowdiness/js_engine@{engine_version}",\n}}\n',
        encoding="utf-8",
    )
    (proj / "moon.pkg").write_text(
        'import {\n  "dowdiness/js_engine",\n}\n\npkgtype(kind: "executable")\n',
        encoding="utf-8",
    )
    (proj / "main.mbt").write_text(main_code, encoding="utf-8")
    return proj


def build_and_resolve_artifact(cmd: list[str], cwd: Path) -> tuple[Path | None, str | None]:
    """Run `moon build ... --output-json` and extract the built executable path."""
    res = run_cmd(cmd + ["--output-json"], cwd=cwd, check=False)
    if res.returncode != 0:
        return None, (res.stderr or res.stdout).strip()[-500:]
    for line in res.stdout.splitlines():
        line = line.strip()
        if not line.startswith("{"):
            continue
        try:
            msg = json.loads(line)
        except json.JSONDecodeError:
            continue
        if msg.get("$message_type") == "artifact" and "path" in msg:
            return Path(msg["path"]), None
    return None, f"No artifact JSON message returned by {' '.join(cmd)}"


def gzip_size(path: Path) -> int:
    return len(gzip.compress(path.read_bytes(), compresslevel=9))


def build_rss_helper(base_dir: Path) -> Path | None:
    src = base_dir / "rss_helper.c"
    exe = base_dir / "rss_helper"
    src.write_text(RSS_HELPER_C, encoding="utf-8")
    res = run_cmd(["cc", "-O2", str(src), "-o", str(exe)], check=False)
    return exe if res.returncode == 0 else None


def measure_native_process(
    binary: Path,
    expected_stdout: str,
    rss_helper: Path | None,
    runs: int = 10,
) -> dict[str, Any]:
    times_ms: list[float] = []
    for _ in range(runs):
        t0 = time.perf_counter()
        res = run_cmd([str(binary)])
        elapsed_ms = (time.perf_counter() - t0) * 1000.0
        if res.stdout.strip() != expected_stdout:
            raise RuntimeError(
                f"Native probe {binary} output mismatch: expected {expected_stdout!r}, got {res.stdout.strip()!r}"
            )
        times_ms.append(elapsed_ms)

    out: dict[str, Any] = {
        "status": "ok",
        "runs": runs,
        "startup_median_ms": round(statistics.median(times_ms), 3),
        "startup_min_ms": round(min(times_ms), 3),
        "startup_max_ms": round(max(times_ms), 3),
    }

    if rss_helper is not None:
        is_darwin = platform.system() == "Darwin"
        peak_rss_kib: list[int] = []
        for _ in range(5):
            res = run_cmd([str(rss_helper), str(binary)])
            for line in res.stderr.splitlines():
                if line.startswith("__RSS__="):
                    raw = int(line.split("=", 1)[1])
                    peak_rss_kib.append(raw // 1024 if is_darwin else raw)
        if peak_rss_kib:
            out["peak_rss_kib_median"] = int(statistics.median(peak_rss_kib))
            out["peak_rss_mib_median"] = round(statistics.median(peak_rss_kib) / 1024.0, 2)
            out["memory_metric"] = "Tiny C wait4() rusage.ru_maxrss helper (per-process peak RSS)"
    else:
        out["memory_metric"] = "unavailable (no C compiler found for wait4 RSS helper)"
    return out


def measure_js_process(script: Path, expected_stdout: str, runs: int = 10) -> dict[str, Any]:
    times_ms: list[float] = []
    for _ in range(runs):
        t0 = time.perf_counter()
        res = run_cmd(["node", str(script)])
        elapsed_ms = (time.perf_counter() - t0) * 1000.0
        if res.stdout.strip() != expected_stdout:
            raise RuntimeError(
                f"JS probe {script} output mismatch: expected {expected_stdout!r}, got {res.stdout.strip()!r}"
            )
        times_ms.append(elapsed_ms)

    rss_bytes: list[int] = []
    heap_used_bytes: list[int] = []
    heap_total_bytes: list[int] = []
    with tempfile.NamedTemporaryFile("w", suffix=".cjs", delete=False) as tf:
        tf.write(
            'process.on("beforeExit", () => {\n'
            '  const m = process.memoryUsage();\n'
            '  process.stderr.write("__MEM__" + JSON.stringify(m) + "\\n");\n'
            "});\n"
        )
        preload_path = Path(tf.name)
    try:
        for _ in range(5):
            res = run_cmd(["node", "-r", str(preload_path), str(script)])
            for line in res.stderr.splitlines():
                if line.startswith("__MEM__"):
                    m = json.loads(line[len("__MEM__") :])
                    rss_bytes.append(m["rss"])
                    heap_used_bytes.append(m["heapUsed"])
                    heap_total_bytes.append(m["heapTotal"])
    finally:
        preload_path.unlink(missing_ok=True)

    return {
        "status": "ok",
        "runs": runs,
        "startup_median_ms": round(statistics.median(times_ms), 3),
        "startup_min_ms": round(min(times_ms), 3),
        "startup_max_ms": round(max(times_ms), 3),
        "rss_mib_median": round(statistics.median(rss_bytes) / (1024 * 1024), 2) if rss_bytes else None,
        "heap_used_mib_median": round(statistics.median(heap_used_bytes) / (1024 * 1024), 2) if heap_used_bytes else None,
        "heap_total_mib_median": round(statistics.median(heap_total_bytes) / (1024 * 1024), 2) if heap_total_bytes else None,
        "memory_metric": "Node.js process.memoryUsage() at beforeExit (rss, heapUsed, heapTotal)",
    }


def measure_footprint_and_memory(repo_root: Path, targets: list[str]) -> tuple[dict[str, Any], dict[str, Any]]:
    minimal_mbtx_code = 'fn main {\n  println("ok:3")\n}\n'
    embedded_1_code = (
        "///|\n"
        "fn main {\n"
        "  try {\n"
        "    let agent = @js_engine.Agent()\n"
        "    let realm = agent.create_realm()\n"
        '    let n = realm.eval("1 + 2").as_int()\n'
        '    println("ok:\\{n}")\n'
        "  } catch {\n"
        '    err => abort("probe failed: \\{err}")\n'
        "  }\n"
        "}\n"
    )
    embedded_10_code = (
        "///|\n"
        "fn main {\n"
        "  try {\n"
        "    let agent = @js_engine.Agent()\n"
        "    let realms : Array[@js_engine.Realm] = []\n"
        "    let mut total = 0\n"
        "    for _ in 0..<10 {\n"
        "      let realm = agent.create_realm()\n"
        '      total = total + realm.eval("1 + 2").as_int()\n'
        "      realms.push(realm)\n"
        "    }\n"
        '    println("ok:\\{total}:\\{realms.length()}")\n'
        "  } catch {\n"
        '    err => abort("probe failed: \\{err}")\n'
        "  }\n"
        "}\n"
    )

    footprint: dict[str, Any] = {}
    process_memory: dict[str, Any] = {}
    engine_version = read_engine_version(repo_root)

    with tempfile.TemporaryDirectory(prefix="js_engine_footprint_") as tmp:
        base = Path(tmp)
        # Standalone .mbtx for the zero-dependency minimal baseline (no moon.mod / moon.pkg needed)
        minimal_mbtx = base / "minimal.mbtx"
        minimal_mbtx.write_text(minimal_mbtx_code, encoding="utf-8")

        # Workspace probes referencing the local uncommitted checkout via moon.work
        ws = base / "ws"
        ws.mkdir()
        emb1_dir = create_embedded_probe(ws, "embedded_1realm", engine_version, embedded_1_code)
        emb10_dir = create_embedded_probe(ws, "embedded_10realms", engine_version, embedded_10_code)
        (ws / "moon.work").write_text(
            "members = [\n"
            f'  "{repo_root.resolve()}",\n'
            '  "./embedded_1realm",\n'
            '  "./embedded_10realms",\n'
            "]\n",
            encoding="utf-8",
        )

        probe_specs = [
            ("minimal", ["moon", "build", str(minimal_mbtx)], base, "ok:3"),
            ("embedded_1realm", ["moon", "build", str(emb1_dir)], ws, "ok:3"),
            ("embedded_10realms", ["moon", "build", str(emb10_dir)], ws, "ok:30:10"),
        ]

        for target in targets:
            print(f"[footprint] Building release probes for {target}...", file=sys.stderr)
            artifacts: dict[str, Path] = {}
            expected: dict[str, str] = {}
            build_error: str | None = None
            for pname, base_cmd, cwd, exp_out in probe_specs:
                art, err = build_and_resolve_artifact(
                    base_cmd + ["--target", target, "--release"], cwd=cwd
                )
                if err or art is None:
                    build_error = f"{pname}: {err}"
                    break
                artifacts[pname] = art
                expected[pname] = exp_out

            if build_error:
                footprint[target] = {"status": "failed", "error": build_error}
                process_memory[target] = {"status": "failed", "error": build_error}
                continue

            min_size = artifacts["minimal"].stat().st_size
            emb_size = artifacts["embedded_1realm"].stat().st_size
            min_gz = gzip_size(artifacts["minimal"])
            emb_gz = gzip_size(artifacts["embedded_1realm"])
            footprint[target] = {
                "status": "ok",
                "artifact_ext": artifacts["embedded_1realm"].suffix,
                "minimal_bytes": min_size,
                "embedded_bytes": emb_size,
                "delta_bytes": emb_size - min_size,
                "minimal_gzip_bytes": min_gz,
                "embedded_gzip_bytes": emb_gz,
                "delta_gzip_bytes": emb_gz - min_gz,
            }

            if target == "native":
                rss_helper = build_rss_helper(base)
                process_memory[target] = {
                    "status": "ok",
                    "minimal": measure_native_process(artifacts["minimal"], expected["minimal"], rss_helper),
                    "embedded_1realm": measure_native_process(
                        artifacts["embedded_1realm"], expected["embedded_1realm"], rss_helper
                    ),
                    "embedded_10realms": measure_native_process(
                        artifacts["embedded_10realms"], expected["embedded_10realms"], rss_helper
                    ),
                }
            elif target == "js":
                process_memory[target] = {
                    "status": "ok",
                    "minimal": measure_js_process(artifacts["minimal"], expected["minimal"]),
                    "embedded_1realm": measure_js_process(
                        artifacts["embedded_1realm"], expected["embedded_1realm"]
                    ),
                    "embedded_10realms": measure_js_process(
                        artifacts["embedded_10realms"], expected["embedded_10realms"]
                    ),
                }
            else:
                process_memory[target] = {
                    "status": "unavailable",
                    "reason": (
                        f"Standalone {target} process startup and host-isolated memory require an external "
                        "Wasm/Wasm-GC runtime CLI (e.g. wasmtime or browser/Node host harness with spectest/WASI "
                        "imports); moon run includes toolchain wrapper overhead and is omitted to avoid misleading numbers."
                    ),
                }

    return footprint, process_memory


def fmt_bytes(n: int) -> str:
    sign = "+" if n < 0 else ""
    abs_n = abs(n)
    if abs_n >= 1024 * 1024:
        return f"{n:,} B ({sign}{abs_n / (1024 * 1024):.2f} MiB)"
    if abs_n >= 1024:
        return f"{n:,} B ({sign}{abs_n / 1024:.0f} KiB)"
    return f"{n:,} B"


def fmt_delta_bytes(n: int) -> str:
    abs_n = abs(n)
    if abs_n >= 1024 * 1024:
        return f"**+{n:,} B (+{abs_n / (1024 * 1024):.2f} MiB)**"
    if abs_n >= 1024:
        return f"**+{n:,} B (+{abs_n / 1024:.0f} KiB)**"
    return f"**+{n:,} B**"


def render_markdown(report: dict[str, Any]) -> str:
    meta = report["metadata"]
    wl = meta["workloads"]
    benches = report.get("benchmarks", {})
    fp = report.get("footprint", {})
    pm = report.get("process_and_memory", {})
    date_day = meta["date_utc"][:10]

    def cell(target: str, row: str) -> str:
        t = benches.get(target, {})
        if t.get("status") != "ok":
            return "N/A"
        r = t.get("rows", {}).get(row)
        return r["display"] if r else "N/A"

    lines: list[str] = [
        "<!-- Generated by scripts/run_embedding_benchmark.py from benchmarks/embedding_benchmark_report.json; do not hand-edit numbers. -->",
        "# Embedding Benchmarks & Deployment Footprint",
        "",
        "This report measures the cost of embedding `dowdiness/js_engine` into a MoonBit",
        "application across all four MoonBit targets (`native`, `js`, `wasm`, `wasm-gc`):",
        "in-process startup, script loading (parse vs. evaluate), host-guest interop,",
        f"a pinned real-world application (Hono {wl['hono_version']}), release deployment artifact",
        "size deltas, process startup, and live-`Realm` memory.",
        "",
        "Scope: this is an evidence-gathering baseline. Optimization work, cross-engine",
        "rankings, and CI regression thresholds are intentionally deferred until repeated",
        "runs establish comparability and noise floors.",
        "",
        "## Run Metadata",
        "",
        f"- **Date (UTC):** `{date_day}`",
        f"- **Commit:** `{meta['git_commit_short']}` (`{meta['git_commit']}`)",
        f"- **Toolchain:** `{meta['moon_version']}`, `moonc {meta['moonc_version']}`",
        f"- **JS Runtime:** Node.js `{meta['node_version']}`",
        f"- **Host:** {meta['os']} (`{meta['arch']}`), {meta['cpu_model']} ({meta['cpu_count']} vCPUs)",
        f"- **Build Flags:** `{' '.join(meta['build_flags'])}`",
        "- **Machine-Readable Report:** [`benchmarks/embedding_benchmark_report.json`](../benchmarks/embedding_benchmark_report.json)",
        "",
        "## Reproducing",
        "",
        "Run the full four-target timing, artifact-footprint, and memory harness:",
        "",
        "```sh",
        "make embedding-benchmark",
        "# Refresh committed report and Markdown from a fresh run:",
        "python3 scripts/run_embedding_benchmark.py \\",
        "  --output benchmarks/embedding_benchmark_report.json \\",
        "  --markdown docs/EMBEDDING_BENCHMARKS.md",
        "```",
        "",
        "For a quick single-target timing check on the JS backend (existing 2-row baseline):",
        "",
        "```sh",
        "make embedding-baseline",
        "```",
        "",
        "### Sampling & Warm-Up Policy",
        "",
        "- **Timing (`moon bench --release`):** 10 outer runs (`count=10`) with",
        "  auto-calibrated inner runs for micro/medium workloads; 5 outer runs",
        "  (`count=5`) for 1 MB script loading and cold Hono initialization. Every row",
        "  executes a pre-timing correctness assertion before `@bench.T` calibration and",
        "  warm-up.",
        "- **Process startup & memory:** 10 sequential invocations for median wall-clock",
        "  startup (min/max recorded in JSON) and 5 invocations for median memory.",
        "- **Separation of concerns:** OS/VM process startup is reported separately from",
        "  in-process `Agent`/`Realm` initialization; cold load is separated from",
        "  steady-state calls; `x => x` JSON round-trips isolate data conversion from",
        "  guest logic; `one_shot` and `persistent` rows measure different usage",
        "  envelopes and must not be divided to claim a speedup.",
        "",
        "## 1. Existing Usage Baselines",
        "",
        "Preserved from `benchmarks/embedding_baseline.mbt`. Do not divide one row by the",
        "other: `one_shot/run_rule` creates a fresh runtime, parses, evaluates, and",
        "formats to string; `persistent/call_json_rule` reuses a loaded `Realm` and",
        "measures one synchronous call plus strict `Json` conversion in both directions.",
        "",
        "| Row | `native` | `js` | `wasm` | `wasm-gc` |",
        "|---|---:|---:|---:|---:|",
    ]
    for row in ("embedding/one_shot/run_rule", "embedding/persistent/call_json_rule"):
        lines.append(
            f"| `{row}` | {cell('native', row)} | {cell('js', row)} | {cell('wasm', row)} | {cell('wasm-gc', row)} |"
        )

    lines.extend([
        "",
        "## 2. Startup (In-Process Engine Initialization)",
        "",
        "Excludes OS or VM process startup (see Section 7 for process startup).",
        "",
        "| Row | What it measures | `native` | `js` | `wasm` | `wasm-gc` |",
        "|---|---|---:|---:|---:|---:|",
    ])
    startup_rows = [
        ("embedding/startup/agent_new", "`@js_engine.Agent()`"),
        ("embedding/startup/first_realm", "`Agent()` + first `create_realm()`"),
        ("embedding/startup/additional_realm", "`create_realm()` on existing `Agent`"),
        ("embedding/startup/first_usable_result", '`Agent()` + `create_realm()` + `eval("1 + 2").as_int()`'),
    ]
    for row, desc in startup_rows:
        lines.append(
            f"| `{row}` | {desc} | {cell('native', row)} | {cell('js', row)} | {cell('wasm', row)} | {cell('wasm-gc', row)} |"
        )

    lines.extend([
        "",
        "## 3. Script Loading (Parse vs. Evaluate)",
        "",
        f"Deterministic pure-ASCII JavaScript IIFE sources constructed to exact byte lengths: **1 KB (`{wl['load_1kb_bytes']:,} B`)**, **100 KB (`{wl['load_100kb_bytes']:,} B`)**, and **1 MB (`{wl['load_1mb_bytes']:,} B`)**. Each chunk invokes a small arrow closure that allocates a config object and increments a checksum. `parse_*` times `Realm::parse_script`; `eval_*` times `Realm::evaluate_script` on the pre-parsed `Script` handle.",
        "",
        "| Row | Exact size | `native` | `js` | `wasm` | `wasm-gc` |",
        "|---|---:|---:|---:|---:|---:|",
    ])
    load_rows = [
        ("embedding/load/parse_1kb", f"{wl['load_1kb_bytes']:,} B"),
        ("embedding/load/eval_1kb", f"{wl['load_1kb_bytes']:,} B"),
        ("embedding/load/parse_100kb", f"{wl['load_100kb_bytes']:,} B"),
        ("embedding/load/eval_100kb", f"{wl['load_100kb_bytes']:,} B"),
        ("embedding/load/parse_1mb", f"{wl['load_1mb_bytes']:,} B"),
        ("embedding/load/eval_1mb", f"{wl['load_1mb_bytes']:,} B"),
    ]
    for row, sz in load_rows:
        lines.append(
            f"| `{row}` | {sz} | {cell('native', row)} | {cell('js', row)} | {cell('wasm', row)} | {cell('wasm-gc', row)} |"
        )

    lines.extend([
        "",
        "## 4. Interop (Calls, Host Callbacks, and JSON Round-Trips)",
        "",
        f"`json_roundtrip_*` invokes a JS identity function (`x => x`) to isolate `IntoValue for Json` + `Value::to_json()` marshalling overhead from guest computation. Comparing `json_roundtrip_small` (`{wl['json_small_bytes']} B`) against `call_retained_int` and `persistent/call_json_rule` separates marshalling from JS execution.",
        "",
        "| Row | Payload / Work | `native` | `js` | `wasm` | `wasm-gc` |",
        "|---|---|---:|---:|---:|---:|",
    ])
    interop_rows = [
        ("embedding/interop/call_retained_int", "`(a, b) => a + b` (`Int32`)"),
        ("embedding/interop/host_callback", "`() => hostAdd(20, 22)` (`define_function`)"),
        ("embedding/interop/json_roundtrip_small", f"`x => x` (`{wl['json_small_bytes']:,} B`, 1 item)"),
        ("embedding/interop/json_roundtrip_medium", f"`x => x` (`{wl['json_medium_bytes']:,} B`, 40 items)"),
        ("embedding/interop/json_roundtrip_large", f"`x => x` (`{wl['json_large_bytes']:,} B`, 640 items)"),
    ]
    for row, desc in interop_rows:
        lines.append(
            f"| `{row}` | {desc} | {cell('native', row)} | {cell('js', row)} | {cell('wasm', row)} | {cell('wasm-gc', row)} |"
        )

    lines.extend([
        "",
        f"## 5. Application Workload (Pinned Hono {wl['hono_version']})",
        "",
        f"Pinned `hono@{wl['hono_version']}` IIFE bundle (`{wl['hono_bundle_bytes']:,} B`, SHA-256 `{wl['hono_bundle_sha256']}`, built with `esbuild 0.27.7 --bundle --format=iife --platform=neutral --target=esnext`) with minimal `Headers`, `Request`, and `Response` test shims. A Marked workload will be added once `#571` provides a passing four-target scenario.",
        "",
        "| Row | What it measures | `native` | `js` | `wasm` | `wasm-gc` |",
        "|---|---|---:|---:|---:|---:|",
    ])
    app_rows = [
        ("embedding/app/hono_cold_load", "Fresh `Agent` + `Realm` + shims + 65 KB Hono bundle + route setup"),
        ("embedding/app/hono_request", "Warm `app.request(...)` + `drain_jobs()` + `PromiseState` + `response.text()`"),
    ]
    for row, desc in app_rows:
        lines.append(
            f"| `{row}` | {desc} | {cell('native', row)} | {cell('js', row)} | {cell('wasm', row)} | {cell('wasm-gc', row)} |"
        )

    lines.extend([
        "",
        "## 6. Deployment Artifact Footprint (`--release`)",
        "",
        "Compares two matched standalone MoonBit executables built in `--release` mode:",
        "a zero-dependency `minimal.mbtx` printing `\"ok:3\"` vs. an embedded app creating",
        "an `Agent` and `Realm` and evaluating `\"1 + 2\"` (resolved via `moon build --output-json`).",
        "",
        "| Target | Artifact | Minimal (raw) | Embedded (raw) | Delta (raw) | Minimal (gzip -9) | Embedded (gzip -9) | Delta (gzip -9) |",
        "|---|---|---:|---:|---:|---:|---:|---:|",
    ])
    for t in TARGETS:
        f = fp.get(t, {})
        if f.get("status") != "ok":
            lines.append(f"| `{t}` | N/A | N/A | N/A | N/A | N/A | N/A | N/A |")
        else:
            lines.append(
                f"| `{t}` | `{f['artifact_ext']}` | {fmt_bytes(f['minimal_bytes'])} | {fmt_bytes(f['embedded_bytes'])} | "
                f"{fmt_delta_bytes(f['delta_bytes'])} | {fmt_bytes(f['minimal_gzip_bytes'])} | "
                f"{fmt_bytes(f['embedded_gzip_bytes'])} | {fmt_delta_bytes(f['delta_gzip_bytes'])} |"
            )

    lines.extend([
        "",
        "## 7. Process Startup & Live-Realm Memory",
        "",
        "Measures full process execution (startup + work + exit) and memory across three",
        "matched executables: `minimal` (0 Realms, no `js_engine`), `embedded_1realm`",
        "(1 live `Realm`), and `embedded_10realms` (10 live `Realm`s retained in an `Array[Realm]`).",
        "",
        "| Target | Memory Metric & Method | `minimal` (0 Realms) | `embedded_1realm` (1 Realm) | `embedded_10realms` (10 Realms) | Marginal cost / extra Realm |",
        "|---|---|---:|---:|---:|---:|",
    ])

    nat = pm.get("native", {})
    if nat.get("status") == "ok":
        m0, m1, m10 = nat["minimal"], nat["embedded_1realm"], nat["embedded_10realms"]
        dt = (m10["startup_median_ms"] - m1["startup_median_ms"]) / 9.0
        dm = (m10["peak_rss_mib_median"] - m1["peak_rss_mib_median"]) / 9.0
        lines.append(
            f"| `native` | Startup (median of {m0['runs']}) / Peak RSS via tiny C `wait4()` `ru_maxrss` helper | "
            f"{m0['startup_median_ms']:.2f} ms / **{m0['peak_rss_mib_median']:.2f} MiB** ({m0['peak_rss_kib_median']:,} KiB) | "
            f"{m1['startup_median_ms']:.2f} ms / **{m1['peak_rss_mib_median']:.2f} MiB** ({m1['peak_rss_kib_median']:,} KiB) | "
            f"{m10['startup_median_ms']:.2f} ms / **{m10['peak_rss_mib_median']:.2f} MiB** ({m10['peak_rss_kib_median']:,} KiB) | "
            f"~{dt:.2f} ms / **~{dm:.2f} MiB** |"
        )
    else:
        lines.append("| `native` | Unavailable | N/A | N/A | N/A | N/A |")

    jsm = pm.get("js", {})
    if jsm.get("status") == "ok":
        m0, m1, m10 = jsm["minimal"], jsm["embedded_1realm"], jsm["embedded_10realms"]
        dt = (m10["startup_median_ms"] - m1["startup_median_ms"]) / 9.0
        dh = (m10["heap_used_mib_median"] - m1["heap_used_mib_median"]) / 9.0
        dr = (m10["rss_mib_median"] - m1["rss_mib_median"]) / 9.0
        lines.append(
            f"| `js` (Node.js `{meta['node_version']}`) | Startup (median of {m0['runs']}) / `process.memoryUsage()` at `beforeExit` (`rss` / `heapUsed`) | "
            f"{m0['startup_median_ms']:.2f} ms / {m0['rss_mib_median']:.2f} MiB RSS ({m0['heap_used_mib_median']:.2f} MiB heap) | "
            f"{m1['startup_median_ms']:.2f} ms / {m1['rss_mib_median']:.2f} MiB RSS ({m1['heap_used_mib_median']:.2f} MiB heap) | "
            f"{m10['startup_median_ms']:.2f} ms / {m10['rss_mib_median']:.2f} MiB RSS ({m10['heap_used_mib_median']:.2f} MiB heap) | "
            f"~{dt:.1f} ms / **~{dh:.2f} MiB heap** (~{dr:.2f} MiB RSS) |"
        )
    else:
        lines.append("| `js` | Unavailable | N/A | N/A | N/A | N/A |")

    for wt in ("wasm", "wasm-gc"):
        lines.append(f"| `{wt}` | Unavailable on this host | N/A | N/A | N/A | N/A — see note below |")

    lines.extend([
        "",
        "**Why `wasm` and `wasm-gc` process/memory cells are `N/A`:** No standalone",
        "Wasm/Wasm-GC CLI runtime (such as `wasmtime` or a dedicated browser/Node",
        "instantiation harness for MoonBit's `spectest` imports) is installed on the",
        "measurement host. Measuring via `moon run` would mix MoonBit toolchain startup",
        "and runner overhead into the result and produce misleading numbers.",
        "",
        "## Workload Limits & Variation Notes",
        "",
        "- **V8 JIT/GC variance on `js` and `wasm-gc`:** Higher relative standard",
        "  deviation on `js` and `wasm-gc` reflects V8 tiered compilation and GC cycles",
        "  during short outer runs; `native` and `wasm` exhibit tighter variance (1–5%).",
        "- **Synthetic 1 MB script structure:** `make_deterministic_script` executes",
        "  ~6,500 short arrow-closure allocations inside one IIFE; real 1 MB bundles",
        "  that mostly define unused functions at load time will spend proportionally",
        "  less time in `eval` relative to `parse` (compare `hono_cold_load` at 65 KB).",
        "- **Native artifact size:** The `native` `.exe` is an unstripped release binary",
        "  linked with the MoonBit C runtime and standard library; `--strip` reduces raw",
        "  size further depending on platform toolchain flags.",
        "",
    ])
    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser(description="Run cross-target embedding benchmarks and footprint probes.")
    parser.add_argument(
        "--targets",
        nargs="+",
        choices=TARGETS,
        default=list(TARGETS),
        help="Targets to measure (default: all four targets)",
    )
    parser.add_argument(
        "--skip-bench",
        action="store_true",
        help="Skip moon bench timing runs (measure footprint/memory only)",
    )
    parser.add_argument(
        "--skip-footprint",
        action="store_true",
        help="Skip release artifact footprint and memory probes",
    )
    parser.add_argument(
        "--render-only",
        type=Path,
        help="Render --markdown from an existing JSON report without running benchmarks",
    )
    parser.add_argument(
        "--output",
        type=Path,
        default=Path("target/embedding_benchmark_report.json"),
        help="Path to write machine-readable JSON report",
    )
    parser.add_argument(
        "--markdown",
        type=Path,
        help="Optional path to render Markdown report from the JSON data",
    )
    args = parser.parse_args()

    repo_root = Path(__file__).resolve().parent.parent

    if args.render_only is not None:
        src = args.render_only if args.render_only.is_absolute() else (repo_root / args.render_only)
        report = json.loads(src.read_text(encoding="utf-8"))
        md = render_markdown(report)
        if args.markdown is not None:
            md_path = args.markdown if args.markdown.is_absolute() else (repo_root / args.markdown)
            md_path.parent.mkdir(parents=True, exist_ok=True)
            md_path.write_text(md, encoding="utf-8")
            print(f"[done] Rendered Markdown to {md_path}", file=sys.stderr)
        else:
            sys.stdout.write(md)
        return 0

    report = {
        "schema_version": 1,
        "metadata": collect_metadata(repo_root, args.targets),
    }

    if not args.skip_bench:
        report["benchmarks"] = run_moon_benchmarks(repo_root, args.targets)
    if not args.skip_footprint:
        footprint, proc_mem = measure_footprint_and_memory(repo_root, args.targets)
        report["footprint"] = footprint
        report["process_and_memory"] = proc_mem

    out_path = args.output if args.output.is_absolute() else (repo_root / args.output)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(f"[done] Wrote report to {out_path}", file=sys.stderr)

    if args.markdown is not None:
        md_path = args.markdown if args.markdown.is_absolute() else (repo_root / args.markdown)
        md_path.parent.mkdir(parents=True, exist_ok=True)
        md_path.write_text(render_markdown(report), encoding="utf-8")
        print(f"[done] Rendered Markdown to {md_path}", file=sys.stderr)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

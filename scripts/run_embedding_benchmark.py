#!/usr/bin/env python3
"""Reproducible cross-target embedding benchmark, artifact footprint, and memory harness.

Covers Issue #1137:
  - Existing baselines (benchmarks/embedding_baseline.mbt)
  - Startup, script loading (1 KB / 100 KB / 1 MB), interop, and pinned Hono 4.12.31
    (integration/external_consumer/embedding_footprint_test.mbt)
  - Release artifact size delta (matched minimal vs embedded moon.work probes,
    resolved via `moon build --output-json`)
  - Process startup and live-Realm memory (0 / 1 / 10 Realms where measurable)

Usage:
  python3 scripts/run_embedding_benchmark.py \
    --output target/embedding_benchmark_report.json \
    --markdown target/EMBEDDING_BENCHMARKS.md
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

from render_embedding_benchmark_report import TARGETS, render_markdown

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

MINIMAL_PROBE_CODE = '///|\nfn main {\n  println("ok:3")\n}\n'
EMBEDDED_1REALM_CODE = (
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
EMBEDDED_10REALMS_CODE = (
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
                rows[current_name] = {
                    "mean_ns": round(to_ns(m_stats.group(1), m_stats.group(2)), 2),
                    "sigma_ns": round(to_ns(m_stats.group(3), m_stats.group(4)), 2),
                    "min_ns": round(to_ns(m_stats.group(5), m_stats.group(6)), 2),
                    "max_ns": round(to_ns(m_stats.group(7), m_stats.group(8)), 2),
                    "outer_runs": int(m_stats.group(9)),
                    "inner_runs": int(m_stats.group(10)),
                    "display": f"{m_stats.group(1)} {m_stats.group(2)} ± {m_stats.group(3)} {m_stats.group(4)}",
                }
                current_name = None
    return rows


def parse_hono_provenance(repo_root: Path) -> dict[str, Any]:
    bundle_file = repo_root / "integration" / "external_consumer" / "hono_4_12_31_bundle_test.mbt"
    header = "\n".join(bundle_file.read_text(encoding="utf-8").splitlines()[:10])
    m_ver = re.search(r"hono-([0-9]+\.[0-9]+\.[0-9]+)\.tgz", header)
    m_bytes = re.search(r"Bundle bytes:\s*(\d+)", header)
    m_sha = re.search(r"Bundle SHA-256:\s*([0-9a-f]+)", header)
    if not (m_ver and m_bytes and m_sha):
        raise RuntimeError(f"Could not parse Hono provenance header from {bundle_file}")
    return {
        "hono_version": m_ver.group(1),
        "hono_bundle_bytes": int(m_bytes.group(1)),
        "hono_bundle_sha256": m_sha.group(1),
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
            "json_small_bytes": 115,
            "json_medium_bytes": 3328,
            "json_large_bytes": 54109,
            **hono,
        },
    }


def run_moon_benchmarks(repo_root: Path, targets: list[str]) -> dict[str, Any]:
    suites = [
        (repo_root, ["-p", "dowdiness/js_engine/benchmarks", "-f", "embedding_baseline.mbt"]),
        (repo_root / "integration" / "external_consumer", ["-p", "dowdiness/js_engine_external_consumer", "-f", "embedding_footprint_test.mbt"]),
    ]
    results: dict[str, Any] = {}
    for target in targets:
        print(f"[bench] Running moon bench ({target}, --release)...", file=sys.stderr)
        merged: dict[str, dict[str, Any]] = {}
        failed_err: str | None = None
        for cwd, suite_args in suites:
            cmd = ["moon", "bench", *suite_args, "--target", target, "--release"]
            res = run_cmd(cmd, cwd=cwd, check=False)
            if res.returncode != 0:
                failed_err = f"{suite_args[-1]}: {(res.stderr or res.stdout).strip()[-1000:]}"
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


def create_probe(
    ws: Path,
    name: str,
    main_code: str,
    engine_version: str | None = None,
) -> Path:
    proj = ws / name
    proj.mkdir(parents=True, exist_ok=True)
    if engine_version is not None:
        mod_content = (
            f'name = "probe/{name}"\n\nversion = "0.1.0"\n\n'
            f'import {{\n  "dowdiness/js_engine@{engine_version}",\n}}\n'
        )
        pkg_content = 'import {\n  "dowdiness/js_engine",\n}\n\npkgtype(kind: "executable")\n'
    else:
        mod_content = f'name = "probe/{name}"\n\nversion = "0.1.0"\n'
        pkg_content = 'pkgtype(kind: "executable")\n'
    (proj / "moon.mod").write_text(mod_content, encoding="utf-8")
    (proj / "moon.pkg").write_text(pkg_content, encoding="utf-8")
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


def build_rss_helper(base_dir: Path) -> Path:
    src = base_dir / "rss_helper.c"
    exe = base_dir / "rss_helper"
    src.write_text(RSS_HELPER_C, encoding="utf-8")
    res = run_cmd(["cc", "-O2", str(src), "-o", str(exe)], check=False)
    if res.returncode != 0:
        raise RuntimeError(f"Failed to compile wait4 RSS helper: {(res.stderr or res.stdout).strip()}")
    return exe


def measure_native_process(
    binary: Path,
    expected_stdout: str,
    rss_helper: Path,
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

    is_darwin = platform.system() == "Darwin"
    peak_rss_kib: list[int] = []
    for _ in range(5):
        res = run_cmd([str(rss_helper), str(binary)])
        for line in res.stderr.splitlines():
            if line.startswith("__RSS__="):
                raw = int(line.split("=", 1)[1])
                peak_rss_kib.append(raw // 1024 if is_darwin else raw)
    if not peak_rss_kib:
        raise RuntimeError(f"wait4 RSS helper returned no __RSS__ metric for {binary}")

    med_kib = statistics.median(peak_rss_kib)
    return {
        "status": "ok",
        "runs": runs,
        "startup_median_ms": round(statistics.median(times_ms), 3),
        "startup_min_ms": round(min(times_ms), 3),
        "startup_max_ms": round(max(times_ms), 3),
        "peak_rss_kib_median": int(med_kib),
        "peak_rss_mib_median": round(med_kib / 1024.0, 2),
        "memory_metric": "Tiny C wait4() rusage.ru_maxrss helper (per-process peak RSS)",
    }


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
        "rss_mib_median": round(statistics.median(rss_bytes) / (1024 * 1024), 2),
        "heap_used_mib_median": round(statistics.median(heap_used_bytes) / (1024 * 1024), 2),
        "heap_total_mib_median": round(statistics.median(heap_total_bytes) / (1024 * 1024), 2),
        "memory_metric": "Node.js process.memoryUsage() at beforeExit (rss, heapUsed, heapTotal)",
    }


def measure_footprint_and_memory(repo_root: Path, targets: list[str]) -> tuple[dict[str, Any], dict[str, Any]]:
    footprint: dict[str, Any] = {}
    process_memory: dict[str, Any] = {}
    engine_version = read_engine_version(repo_root)

    with tempfile.TemporaryDirectory(prefix="js_engine_footprint_") as tmp:
        ws = Path(tmp)
        min_dir = create_probe(ws, "minimal", MINIMAL_PROBE_CODE, engine_version=None)
        emb1_dir = create_probe(ws, "embedded_1realm", EMBEDDED_1REALM_CODE, engine_version=engine_version)
        emb10_dir = create_probe(ws, "embedded_10realms", EMBEDDED_10REALMS_CODE, engine_version=engine_version)
        (ws / "moon.work").write_text(
            "members = [\n"
            f'  "{repo_root.resolve()}",\n'
            '  "./minimal",\n'
            '  "./embedded_1realm",\n'
            '  "./embedded_10realms",\n'
            "]\n",
            encoding="utf-8",
        )

        probe_specs = [
            ("minimal", min_dir, "ok:3"),
            ("embedded_1realm", emb1_dir, "ok:3"),
            ("embedded_10realms", emb10_dir, "ok:30:10"),
        ]

        for target in targets:
            print(f"[footprint] Building release probes for {target}...", file=sys.stderr)
            artifacts: dict[str, Path] = {}
            expected: dict[str, str] = {}
            build_error: str | None = None
            for pname, pdir, exp_out in probe_specs:
                art, err = build_and_resolve_artifact(
                    ["moon", "build", str(pdir), "--target", target, "--release"], cwd=ws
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
                rss_helper = build_rss_helper(ws)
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
    report: dict[str, Any] = {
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

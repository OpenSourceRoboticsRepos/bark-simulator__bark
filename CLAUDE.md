# CLAUDE.md

## What this is

BARK (Bernhard, Esterle, Hart, Kessler, IROS 2020: "BARK: Open Behavior Benchmarking in
Multi-Agent Environments") is a semantic multi-agent simulator for autonomous driving built
around behavior models. A C++17 core (geometry, OpenDRIVE maps, world/agents, behavior models,
evaluators) is exposed to Python through a pybind11 extension `bark.core` (`core.so`); the Python
side provides the runtime, scenario generation, viewers and the benchmark runner that runs
behavior models over scenario sets of a benchmark database and collects evaluator results.
The project is no longer maintained upstream (last code changes 2021).

## Build

Bazel workspace (`WORKSPACE`, deps in `tools/deps.bzl`). No `.bazelversion`; the upstream CI
image `barksim/bark:latest` uses Bazel 4.1.0 with Python 3.7. External repos fetched at build
time: pybind11_bazel, rules_boost (boost 1.76), eigen, gtest, glog/gflags, rules_rss,
rule-monitoring, planner-rules-mcts, benchmark-database (+ its v2.0 release), bark-ml,
barkscape (master, pulls rules_nodejs).

```
bazel build //bark:generate_core          # builds bark/python_wrapper:core.so
bazel test //bark/...                      # C++ gtests + python tests
bazel run //bark/examples:merging          # examples (need a display unless MPLBACKEND=Agg)
```

`bazel` must see Python 3.7 as `python3`/`python` (pybind11 `python_configure`).
Requires Python packages from `tools/installers/requirements.txt`.

## Architecture

- `bark/geometry`, `bark/commons`: geometry (boost::geometry), params, transformations.
- `bark/world`: `World`, `ObservedWorld`, agents, OpenDRIVE map + roadgraph, goal definitions,
  evaluators (`world/evaluation`: goal reached, collision, drivable area, step count, safe
  distances, LTL rule monitors, RSS).
- `bark/models`: behavior models (IDM, MOBIL, lane-change rule based, constant acceleration,
  motion primitives, static trajectory, RSS/safety wrappers), dynamic and execution models.
- `bark/python_wrapper`: pybind11 bindings -> `core.so` (imported as `bark.core`).
- `bark/runtime`: Python runtime, scenario generation (`config_with_ease`, ...), viewers
  (matplotlib / pygame / video), parameter server.
- `bark/benchmark`: `BenchmarkRunner` (+ Ray-based `BenchmarkRunnerMP`), `BenchmarkResult`,
  `BenchmarkAnalyzer` - the benchmarking workflow of the paper.
- `bark/examples`: highway, merging, intersection, interaction-dataset, benchmark examples.

## Docker (replication)

Files added for the replication (untracked): `Dockerfile`, `.dockerignore`, `CLAUDE.md`, `docker/`.

```
docker build --progress=plain -t osrr/bark-simulator__bark:demo .
docker run --rm --name osrr_bark osrr/bark-simulator__bark:demo         # demo, prints [demo] RESULT
docker run --rm osrr/bark-simulator__bark:demo bash docker/run_tests.sh # bazel test subset
```

- Ubuntu 18.04 + python3.7 (bionic ships python3.7), Bazel 4.1.0 binary.
- `docker/bazel.bazelrc` -> `/etc/bazel.bazelrc`: `--jobs=8`, RAM limit, python path,
  `--distdir=/opt/distdir`.
- Fix: boost 1.76 URL in rules_boost (`boostorg.jfrog.io`) is dead -> tarball pre-fetched from
  `archives.boost.io` into the distdir (same sha256).
- Fix: `protobuf==3.20.3` pinned (ray 0.8.5's generated `_pb2` modules fail with protobuf >= 4;
  broke `py_benchmark_runner_tests` / `py_benchmark_process_tests`).
- The released benchmark database v2.0 (`@benchmark_database_release`) cannot be loaded: its
  pickles reference the pre-2020 `modules.*` package layout. The demo therefore serializes the
  scenario sets from `@benchmark_database//data/database1` with the current build.
- `docker/BUILD` + `docker/demo_benchmark.py`: `//docker:demo_benchmark` benchmarks 5 behavior
  models on freshly serialized highway-merging scenario sets with goal/collision/drivable-area
  evaluators and prints per-behavior rates.
- `docker/run_demo.sh`: default command (test subset + benchmark demo).
- The upstream `tools/Dockerfile` is broken (Bazel apt repo key expired / latest Bazel).

<!-- osrr-prebuilt-image -->
- Prebuilt image (instead of building): the fork's GitHub Actions workflow (`.github/workflows/osrr-docker.yml`)
  builds this Dockerfile on every push to `osrr-replication` and publishes it as a public package (linux/amd64):
  `docker pull ghcr.io/opensourceroboticsrepos/bark-simulator__bark:demo`
  `docker tag ghcr.io/opensourceroboticsrepos/bark-simulator__bark:demo osrr/bark-simulator__bark:demo`
  then use the same `docker run` command as above. The demo itself still runs locally (data/GPU as noted above).

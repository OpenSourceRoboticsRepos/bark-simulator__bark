---
venue: IROS
year: 2020
repo: bark-simulator__bark
url: https://github.com/bark-simulator/bark
commit: bc4d92c
paper: "BARK: Open Behavior Benchmarking in Multi-Agent Environments"
languages: C++, Python (Bazel)
ros: none
upstream_docker: "Dockerfile broken (tools/Dockerfile: Bazel apt repo key no longer valid, NO_PUBKEY 3D5919B448457EE0); prebuilt CI image barksim/bark:latest still pullable (Bazel 4.1.0, Py 3.7)"
replication_files: CLAUDE.md, Dockerfile, .dockerignore, docker/BUILD, docker/demo_benchmark.py, docker/run_demo.sh, docker/run_tests.sh, docker/bazel.bazelrc, docker/requirements.docker.txt
base_image: ubuntu:18.04
gpu_required: "no"
data: bundled (benchmark-database repo scenario-set params + OpenDRIVE map, fetched by Bazel; scenarios serialized at run time)
demo: bazel test subset (geometry + benchmark) and a behavior benchmark of 5 BARK behavior models on 2 highway-merging scenario sets (10 scenarios each) with goal/collision/drivable-area/step evaluators
run_command: docker build --progress=plain -t osrr/bark-simulator__bark:demo . && docker run --rm --name osrr_bark osrr/bark-simulator__bark:demo
result: success
result_detail: "bazel test //bark/... 62/62 pass (after protobuf pin); demo: 7/7 tests pass, 100 benchmark configs (5 behaviors x 2 sets x 10 scenarios) evaluated in 45 s, 0 exceptions; MOBIL/lane-change 10% collisions, 0% goal reached for all (merge task)"
fixes: Bazel pinned to 4.1.0 binary (no .bazelversion, apt repo broken); boost 1.76 URL boostorg.jfrog.io dead -> tarball from archives.boost.io via --distdir; protobuf==3.20.3 for ray 0.8.5; build --action_env=GTEST_COLOR=1 to avoid full rebuild between bazel build and bazel test; released benchmark DB v2.0 unloadable (pickles reference old modules.* layout) -> scenario sets re-serialized from database1
image_size: 3.32 GB
build_minutes: 6 (cold Bazel build inside docker ~5 min with 8 jobs; first dev build incl. fetch ~15 min)
work_minutes: 90
date: "2026-12-05"
---

## Summary

BARK (fortiss, IROS 2020) is a Bazel-built C++17/pybind11 multi-agent driving simulator for
behavior benchmarking. It builds from source in an Ubuntu 18.04 / Python 3.7 / Bazel 4.1.0
image. The full upstream test suite (`bazel test //bark/...`, 62 C++ and Python tests) passes
after one Python pin. The default container runs a 7-test subset and then a benchmark that
follows the paper's workflow: scenario-set parameter files are turned into serialized scenario
sets and a database release, then a `BenchmarkRunner` runs five behavior models with the standard
evaluators and prints per-behavior success, collision and off-road rates. It runs headless on
CPU in about 2 minutes.

## Repository

- HEAD `bc4d92c` (Feb 2024 merge; code is from 2020-2021). The upstream says BARK is no longer maintained.
- `bark/` C++ core (geometry, world, OpenDRIVE map, behavior models, evaluators) + pybind11
  wrapper `core.so`; Python runtime, scenario generation, viewers, `bark/benchmark` runner.
- External Bazel deps fetched from GitHub at build time: rules_boost (boost 1.76), eigen,
  pybind11, gtest, glog/gflags, rules_rss, rule-monitoring, planner-rules-mcts,
  benchmark-database, bark-ml, barkscape (+ rules_nodejs).
- Upstream Docker: `tools/Dockerfile` (python:3.7 + Bazel from apt) and the CI image `barksim/bark:latest`.

## Steps

1. Tried upstream `tools/Dockerfile`: fails at `install_bazel.sh`:
   `W: GPG error: http://storage.googleapis.com/bazel-apt stable InRelease: ... NO_PUBKEY 3D5919B448457EE0`
   (also it would install the latest Bazel, which cannot load this WORKSPACE). Pulled the CI image
   `barksim/bark:latest` (2021-06, Debian buster, Bazel 4.1.0, Python 3.7.10) to learn the pins.
2. Wrote `Dockerfile`: ubuntu:18.04, python3.7 from bionic, pip for 3.7, pinned requirements
   (subset of tools/installers/requirements.txt), Bazel 4.1.0 binary, `/etc/bazel.bazelrc`
   (`--jobs=8`, `--local_ram_resources=16384`, python path). First pip attempt: resolver conflict
   `ray 0.8.5 depends on redis<3.5.0` -> dropped my redis pin.
3. Iterated in a dev container with the Bazel cache bind-mounted from the scratch dir.
   `bazel build //bark:generate_core` failed:
   `Error downloading [https://boostorg.jfrog.io/.../boost_1_76_0.tar.gz] ... Checksum was ddc2a7... but wanted 7bd7dd...`
   -> fetched the same tarball (sha256 verified) from archives.boost.io into `/opt/distdir`,
   `common --distdir=/opt/distdir`. Then the core built (gcc 7.5).
4. Demo, first attempt: the paper's `bark/examples/benchmark_database.py` setup with the released
   database `@benchmark_database_release//:v2.0` -> `ModuleNotFoundError: No module named 'modules'`
   (the release pickles predate the `modules/` -> `bark/` rename). The example itself also needs
   the private/optional UCT planner. I switched to the workflow used in the benchmark-database tests:
   `DatabaseSerializer` on `@benchmark_database//data/database1` (highway merging, 20%/40%
   parameter variation, `city_highway_straight.xodr`) -> local release zip -> `BenchmarkDatabase`
   -> `BenchmarkRunner`. Added `docker/BUILD` (`//docker:demo_benchmark`) + `docker/demo_benchmark.py`.
5. `bazel test //bark/... --keep_going`: 60/62 pass. `py_benchmark_runner_tests` and
   `py_benchmark_process_tests` fail on `import ray`: `TypeError: Descriptors cannot not be created
   directly` -> pinned `protobuf==3.20.3`. Both then pass (62/62).
6. Final image build (5 min Bazel step). First default run recompiled everything during `bazel run`,
   because the upstream `.bazelrc` has `test --action_env=GTEST_COLOR=1` (build and test actions
   then have different environments). Added `build --action_env=GTEST_COLOR=1` to the system
   bazelrc and made `run_demo.sh` invoke the built binary directly. Now the default run takes about 2 min with no recompilation.

## Result

```
[demo] === bazel test (geometry, benchmark runner/analyzer/result/process/dumper) ===
//bark/benchmark/tests:py_benchmark_analyzer_tests                       PASSED in 0.5s
//bark/benchmark/tests:py_benchmark_process_tests                        PASSED in 26.9s
//bark/benchmark/tests:py_benchmark_result_tests                         PASSED in 23.9s
//bark/benchmark/tests:py_benchmark_runner_tests                         PASSED in 56.7s
//bark/benchmark/tests:py_scenario_dumper_tests                          PASSED in 1.1s
//bark/geometry/tests:geometry_test                                      PASSED in 0.1s
//bark/geometry/tests:py_geometry_tests                                  PASSED in 0.6s
Executed 7 out of 7 tests: 7 tests pass.
[demo] === behavior benchmark (//docker:demo_benchmark) ===
[demo] released database: data/benchmark_database_demo.zip
[demo] 100 benchmark configs (5 behaviors x scenario sets x <= 10 scenarios)
[demo] scenario sets: ['20per_variation', '40per_variation']
[demo] per-behavior results:
                     runs  success_rate  collision_rate  offroad_rate  mean_steps
ConstantAccel          20           0.0             0.0           1.0       66.10
IDMClassic             20           0.0             0.0           1.0       64.30
IDMLaneTracking        20           0.0             0.0           1.0       64.35
LaneChangeRuleBased    20           0.0             0.1           0.9       59.00
MobilRuleBased         20           0.0             0.1           0.9       59.00
[demo] exceptions caught: 0
[demo] 100 configs evaluated in 44.6 s
[demo] RESULT: PASS
[demo] FINAL RESULT: PASS
```

Full suite (dev container, same image recipe): `Executed 62 out of 62 tests: 62 tests pass` after the
protobuf pin (60/62 before).

In these scenario sets the ego vehicle has to merge into a crowded left lane. With the default
parameters, the lane-keeping models (IDM, constant acceleration) never reach the goal and leave
the map at the end of the straight road (counted as off-road). MOBIL and the rule-based
lane-change model collide in 10% of scenarios. These numbers come from the BARK baseline
models in a 10-scenario-per-set test database. They are not the paper's benchmark tables, which
used the larger released databases and planners outside this repo.

## How to reproduce

```
git clone -b osrr-replication https://github.com/OpenSourceRoboticsRepos/bark-simulator__bark.git
cd bark-simulator__bark
docker build --progress=plain -t osrr/bark-simulator__bark:demo .
docker run --rm --name osrr_bark osrr/bark-simulator__bark:demo
# options: -e DEMO_NUM_SCENARIOS=20 -e DEMO_MAX_STEPS=200
docker run --rm osrr/bark-simulator__bark:demo bash docker/run_tests.sh   # larger bazel test set (compiles more)
```

## Limitations / notes

- The released benchmark database v2.0 (`@benchmark_database_release`) cannot be unpickled with this
  BARK version. The demo regenerates scenario sets from the bundled parameter files instead.
- `bark/examples/benchmark_database.py` needs the UCT planner (`--define planner_uct=true`, not in the
  public WORKSPACE). It was not run. Interactive examples (merging, highway) need a display or video
  renderer and were not run. Their scenario/runtime code is covered by the tests.
- The WORKSPACE fetches several repos at `branch = "master"` (barkscape, and through it bark/bark-ml).
  This depends on GitHub availability; it works as of 2026-12.
- CPU only; no GPU path is relevant. `run_tests.sh` in the final image was not re-run. The full
  62-test run used the dev container built from the same Dockerfile, with the same fixes applied.
- Build logs: /data/ecervera/replication_scratch/bark-simulator__bark/{upstream_build,env_build,build,build2}.log,
  demo output: demo_run.log; dev Bazel cache: bazel_cache/.

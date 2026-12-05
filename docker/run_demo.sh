#!/bin/bash
# Default container command: quick bazel test subset + behavior benchmark demo.
cd /bark
echo "[demo] === bazel test (geometry, benchmark runner/analyzer/result/process/dumper) ==="
bazel test //bark/geometry/tests/... //bark/benchmark/tests/... > /tmp/bazel_test.log 2>&1
T=$?
grep -aE "PASSED|FAILED|NO STATUS|TIMEOUT|Executed" /tmp/bazel_test.log | sed 's/\x1b\[[0-9;]*m//g'
echo "[demo] tests exit code: $T"
echo "[demo] === behavior benchmark (//docker:demo_benchmark) ==="
bazel build //docker:demo_benchmark > /tmp/bazel_build.log 2>&1 || { tail -30 /tmp/bazel_build.log; exit 1; }
# run from the runfiles tree like `bazel run`; python logging (stderr) goes to a file
cd bazel-bin/docker/demo_benchmark.runfiles/bark_project
../../demo_benchmark 2> /tmp/demo_stderr.log
B=$?
[ "$B" -ne 0 ] && tail -30 /tmp/demo_stderr.log
if [ "$T" -eq 0 ] && [ "$B" -eq 0 ]; then echo "[demo] FINAL RESULT: PASS"; else echo "[demo] FINAL RESULT: FAIL (tests=$T benchmark=$B)"; exit 1; fi

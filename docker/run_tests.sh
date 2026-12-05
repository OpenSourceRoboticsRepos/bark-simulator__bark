#!/bin/bash
# Representative BARK test subset (C++ gtests + Python tests incl. benchmark runner).
# Usage: bash docker/run_tests.sh [extra bazel targets/flags]; default runs the targets below.
cd /bark
TARGETS=${*:-"//bark/geometry/tests/... //bark/commons/tests/... //bark/world/tests/... //bark/models/tests/... //bark/runtime/tests/... //bark/benchmark/tests/... //bark/python_wrapper/tests/..."}
bazel test --keep_going $TARGETS 2>&1 | grep -E "PASSED|FAILED|NO STATUS|TIMEOUT|Executed|ERROR" | sed 's/\x1b\[[0-9;]*m//g'
exit ${PIPESTATUS[0]}

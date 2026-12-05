# BARK (IROS 2020) - behavior benchmarking simulator, built from source with Bazel.
#
# Build (from the repository root; ~30-40 min, Bazel limited to 8 jobs):
#   docker build --progress=plain -t osrr/bark-simulator__bark:demo .
#
# Run the headless demo (bazel test subset + benchmark of 5 behavior models on the
# highway-merging scenario sets of the BARK benchmark database; prints per-behavior
# success/collision/off-road rates and "[demo] FINAL RESULT: PASS|FAIL"):
#   docker run --rm --name osrr_bark osrr/bark-simulator__bark:demo
#
# Other entry points:
#   docker run --rm osrr/bark-simulator__bark:demo bash docker/run_tests.sh      # larger bazel test set
#   docker run --rm -it osrr/bark-simulator__bark:demo bash                       # shell (bazel ready)
#
# Era pins: Ubuntu 18.04 (gcc 7), Python 3.7, Bazel 4.1.0 (the repo has no .bazelversion;
# 4.1.0 is what the upstream CI image barksim/bark:latest ships). The upstream tools/Dockerfile
# fails: the Bazel apt repository key it fetches is no longer valid (NO_PUBKEY 3D5919B448457EE0).
# Demo knobs: -e DEMO_NUM_SCENARIOS=10 (per scenario set), -e DEMO_MAX_STEPS=200.

FROM ubuntu:18.04

ENV DEBIAN_FRONTEND=noninteractive LANG=C.UTF-8 LC_ALL=C.UTF-8 \
    MPLBACKEND=Agg SDL_VIDEODRIVER=dummy

RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential g++ git curl ca-certificates unzip zip patch \
        python3.7 python3.7-dev python3.7-tk python3-distutils \
        libsqlite3-dev sqlite3 xvfb \
    && rm -rf /var/lib/apt/lists/*

# python / python3 -> 3.7 (Bazel py_runtime autodetection and pybind11 python_configure use them)
RUN ln -sf /usr/bin/python3.7 /usr/local/bin/python3 && ln -sf /usr/bin/python3.7 /usr/local/bin/python \
    && curl -fsSL https://bootstrap.pypa.io/pip/3.7/get-pip.py -o /tmp/get-pip.py \
    && python3.7 /tmp/get-pip.py "pip<24" "setuptools<60" wheel && rm /tmp/get-pip.py

COPY docker/requirements.docker.txt /tmp/requirements.docker.txt
RUN python3.7 -m pip install --no-cache-dir -r /tmp/requirements.docker.txt

ARG BAZEL_VERSION=4.1.0
RUN curl -fsSL -o /usr/local/bin/bazel \
      https://github.com/bazelbuild/bazel/releases/download/${BAZEL_VERSION}/bazel-${BAZEL_VERSION}-linux-x86_64 \
    && chmod +x /usr/local/bin/bazel && bazel version | head -1

# System bazelrc: resource limits + python for pybind11_bazel's python_configure
COPY docker/bazel.bazelrc /etc/bazel.bazelrc

# rules_boost points boost 1.76 at boostorg.jfrog.io (dead, serves HTML -> checksum error).
# Same tarball (identical sha256) from archives.boost.io, served to Bazel via --distdir.
RUN mkdir -p /opt/distdir && curl -fsSL -o /opt/distdir/boost_1_76_0.tar.gz \
      https://archives.boost.io/release/1.76.0/source/boost_1_76_0.tar.gz \
    && echo "7bd7ddceec1a1dfdcbdb3e609b60d01739c38390a5f956385a12f3122049f0ca  /opt/distdir/boost_1_76_0.tar.gz" | sha256sum -c -

WORKDIR /bark
COPY . /bark

# Build the pybind11 core, the demo and the default test subset at image build time.
RUN bazel build //bark:generate_core //docker:demo_benchmark \
    && bazel build //bark/geometry/tests/... //bark/benchmark/tests/... \
    && bazel shutdown

CMD ["bash", "/bark/docker/run_demo.sh"]

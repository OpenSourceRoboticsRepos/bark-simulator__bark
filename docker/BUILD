# Replication demo targets (not part of upstream BARK).
package(default_visibility = ["//visibility:public"])

py_binary(
  name = "demo_benchmark",
  srcs = ["demo_benchmark.py"],
  python_version = "PY3",
  data = ["//bark:generate_core",
          "@benchmark_database//data/database1:database1"],
  deps = [
      "//bark/benchmark:benchmark_runner",
      "//bark/benchmark:benchmark_result",
      "@benchmark_database//load:benchmark_database",
      "@benchmark_database//serialization:database_serializer",
      "//bark/runtime/commons:parameters",
      ],
)

# Replication demo: BARK behavior benchmark (IROS 2020 paper, Sec. "Benchmarking").
# Serializes the highway-merging scenario sets of the BARK benchmark database
# (ego must merge into a crowded left lane), runs several BARK behavior models on
# them with the standard evaluators, prints per-behavior
# success / collision / drivable-area / step statistics and a RESULT line.
import os, sys, time, logging
logging.basicConfig(level=logging.WARNING)

from load.benchmark_database import BenchmarkDatabase
from bark.benchmark.benchmark_runner import BenchmarkRunner
from bark.runtime.commons.parameters import ParameterServer
from bark.core.models.behavior import BehaviorIDMClassic, BehaviorMobilRuleBased, \
  BehaviorConstantAcceleration, BehaviorIDMLaneTracking, BehaviorLaneChangeRuleBased

NUM_SCENARIOS = int(os.environ.get("DEMO_NUM_SCENARIOS", "10"))
MAX_STEPS = int(os.environ.get("DEMO_MAX_STEPS", "200"))

from serialization.database_serializer import DatabaseSerializer
# Same workflow as the BARK benchmark database: scenario-set parameter files
# (highway merging, 20% / 40% parameter variation) -> serialized scenario sets
# (generated, test-simulated and pickled with this BARK build) -> release zip.
os.chdir("../benchmark_database/")
print("[demo] serializing scenario sets from", os.path.abspath("data/database1"))
dbs = DatabaseSerializer(test_scenarios=2, test_world_steps=5,
                         num_serialize_scenarios=NUM_SCENARIOS)
dbs.process("data/database1")
db_root = dbs.release(version="demo")
print("[demo] released database:", db_root)
db = BenchmarkDatabase(database_root=db_root)

evaluators = {"success": "EvaluatorGoalReached",
              "collision": "EvaluatorCollisionEgoAgent",
              "drivable_area": "EvaluatorDrivableArea",
              "max_steps": "EvaluatorStepCount"}
terminal_when = {"collision": lambda x: x,
                 "drivable_area": lambda x: x,
                 "success": lambda x: x,
                 "max_steps": lambda x: x > MAX_STEPS}

params = ParameterServer()
behaviors = {"IDMClassic": BehaviorIDMClassic(params),
             "IDMLaneTracking": BehaviorIDMLaneTracking(params),
             "MobilRuleBased": BehaviorMobilRuleBased(params),
             "LaneChangeRuleBased": BehaviorLaneChangeRuleBased(params),
             "ConstantAccel": BehaviorConstantAcceleration(params)}

runner = BenchmarkRunner(benchmark_database=db, evaluators=evaluators,
                         terminal_when=terminal_when, behaviors=behaviors,
                         num_scenarios=NUM_SCENARIOS, log_eval_avg_every=None,
                         checkpoint_dir="/tmp/bark_demo_checkpoints")
runner.clear_checkpoint_dir()
n_cfg = len(runner.benchmark_configs)
print("[demo] {} benchmark configs ({} behaviors x scenario sets x <= {} scenarios)".format(
  n_cfg, len(behaviors), NUM_SCENARIOS))
t0 = time.time()
result = runner.run()
dt = time.time() - t0
df = result.get_data_frame()

import pandas as pd
pd.set_option("display.width", 200)
pd.set_option("display.max_columns", 20)
print("[demo] scenario sets:", sorted(df["scen_set"].unique()))
for col in ["success", "collision", "drivable_area"]:
  df[col] = df[col].astype(float)
summary = df.groupby("behavior").agg(runs=("success", "size"),
                                     success_rate=("success", "mean"),
                                     collision_rate=("collision", "mean"),
                                     offroad_rate=("drivable_area", "mean"),
                                     mean_steps=("max_steps", "mean"))
print("[demo] per-behavior results:")
print(summary.to_string())
per_set = df.groupby(["scen_set", "behavior"])[["success", "collision"]].mean()
print("[demo] per scenario set:")
print(per_set.to_string())
print("[demo] exceptions caught: {}".format(len(runner.exceptions_caught)))
print("[demo] {} configs evaluated in {:.1f} s".format(len(df.index), dt))
ok = len(df.index) == n_cfg and n_cfg > 0 and len(runner.exceptions_caught) == 0
print("[demo] RESULT: {}".format("PASS" if ok else "FAIL"))
sys.exit(0 if ok else 1)

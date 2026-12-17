import CpsatScheduler

import Std.Time

open CpsatScheduler

def costTable := Constraints.CostDemand.Table.ofPERT {
  optimistic := int (2 * StandardUnits.fifteen_minute)
  expected := int (3 * StandardUnits.fifteen_minute)
  pessimistic := int (4 * StandardUnits.fifteen_minute)
  totalCost := int 1000
  points := 3
  range_valid := by native_decide
  points_valid := by native_decide
}

#eval costTable.points[2]? |>.map
  (fun x => Prod.mk x.encodedCost.val x.timeDemanded.val)

def zeroDur := Std.Time.Duration.ofSeconds 0
def fifteenMinute : Std.Time.Duration := zeroDur.addMinutes 15

def epoch : Std.Time.Timestamp := 0
def horizonEnd : Std.Time.Timestamp := Std.Time.Timestamp.ofDurationSinceUnixEpoch
  (zeroDur.addHours 48)

def buildTask (m : Model α) (startCfg : StartVarConfig m)
  (costCfg : Constraints.CostDemand.Table) :=
  let startModel := m.startVar startCfg
  fun (start_in_horizon : m.horizon.contains_interval
    startModel.result.intVar.domainHull) =>
    let start := startModel.result
    let m := startModel.costDemandVars costCfg
    let ⟨cost, demand⟩ := m.result
    m.addTask .none start demand cost start_in_horizon

def model : Model Unit :=
  let m := Model.empty {
    horizon := Horizon.ofStandardTime
      epoch horizonEnd StandardUnits.atomicDuration
    units := StandardUnits.units
  }
  let m := buildTask m {
    startAfter := .none
    startBefore := .none
    label := .some "task 1"
    unit := StandardUnits.atomic
    left_lt_right := by native_decide
  } costTable (by native_decide)
  let t1 := m.result
  let m := buildTask m {
    startAfter := .none
    startBefore := .none
    label := .some "task 2"
    unit := StandardUnits.atomic
    left_lt_right := by native_decide
  } costTable (by native_decide)
  let t2 := m.result
  m.withResult ()

def main : IO Unit := do
  let py ← Python.DaemonProcess.spawn { path := "./.venv/bin/python3" } #[]

-- TODO planning:
-- 1. WIP features: objective fn
-- 2. begin use, discover gaps



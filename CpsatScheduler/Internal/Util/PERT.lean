module

public import Mathlib.Data.Nat.Notation

import Aesop.BuiltinRules
import Mathlib.Tactic.Attr.Core
import Mathlib.Tactic.ToAdditive
import Mathlib.Tactic.ToDual

namespace Stats.PERT

public structure Distr where
  opt : Float
  exp : Float
  pes : Float
  valid : opt ≤ exp ∧ exp ≤ pes := by native_decide
deriving DecidableEq

public def Distr.mean (d : Distr) : Float :=
  (d.opt + 4 * d.exp + d.pes) / 6

def Distr.a (d : Distr) : Float := d.opt
def Distr.b (d : Distr) : Float := d.pes
def Distr.c (d : Distr) : Float := d.mean

def Distr.pdf (d : Distr) (x : Float) : Float :=
  let a := d.opt
  let b := d.pes
  let c := d.mean
  if x < a then
    0
  else if x < c then
    2 * (x - a) / ((b - a) * (c - a))
  else if x = c then
    2 / (b-a)
  else if x ≤ b then
    2 * (b - x) / ((b - a) * (b - c))
  else
    0

def Distr.cdf (d : Distr) (x : Float) : Float :=
  let a := d.opt
  let b := d.pes
  let c := d.mean
  if x ≤ a then
    0
  else if x ≤ c then
    1 - (b - x)^2/((b - a)*(b - c))
  else
    1

public def Distr.ppf (d : Distr) (p : Float) : Float :=
  let a := d.opt
  let b := d.pes
  let c := d.mean
  let p0 := (c - a)/(b - a)
  if p < 0 then
    Float.nan
  else if p ≤ p0 then
    a + Float.sqrt (p * (b - a) * (c - a))
  else if p ≤ 1 then
    b - Float.sqrt ((1 - p) * (b - a) * (b - c))
  else
    Float.nan

end Stats.PERT

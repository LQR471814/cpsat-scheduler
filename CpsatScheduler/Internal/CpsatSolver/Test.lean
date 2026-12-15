module

import Mathlib

structure Entity where
  id : ℕ
  val : ℕ

structure Model (α : Type) where
  counter : ℕ
  entities : List Entity
  result : α

def Model.nextID (cur : Model α) : ℕ :=
  cur.counter + 1

def Model.nextEntity (cur : Model α) (val : ℕ) : Entity :=
  let id := cur.nextID
  { id := id, val := val }

def Model.newEntity (cur : Model α) (val : ℕ) : Model Entity :=
  let entity := cur.nextEntity val
  {
    counter := cur.nextID
    entities := cur.entities ++ [ entity ]
    result := entity
  }

theorem Model.newEntity_def (cur : Model α) (val : ℕ) :
    (cur.newEntity val).result = cur.nextEntity val := by
  unfold Model.newEntity
  simp

def Model.withResult (m : Model α) (res : β) : Model β :=
  { m with result := res }

def Model.newEntities (count : ℕ) (cur : Model α) : Model α :=
  match count with
  | 0 => cur
  | Nat.succ n =>
    let newModel :=
      Model.newEntity cur (n * 2)
      |> (Model.withResult · cur.result)
    Model.newEntities n newModel

def m : Model Unit := {
  counter := 0
  entities := []
  result := ()
}

#eval
  -- task 1
  let m := m.newEntity 3
  let e1 := m.result
  -- task 2
  let m := m.newEntity 4
  let e2 := m.result
  let m := m.newEntities 3
  -- proof
  have : e1.val * 2 > e2.val := by
    decide
  let res := m.withResult ()
  res.counter


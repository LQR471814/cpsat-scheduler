import CpsatScheduler

open CpsatSolver CpsatScheduler

def table := Constraints.CostDemand.Table.ofPERT 3
  (int 2)
  (int 3)
  (int 5)
  (int 1000)

#eval table.points[2]? |>.map (fun x => Prod.mk x.encodedCost.val x.timeDemanded.val)


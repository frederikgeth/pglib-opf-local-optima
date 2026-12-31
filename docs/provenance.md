# Provenance of a point

For a point added from now on, `points/<instance>/<X>.json.gz` should say how it was found, so that someone else can find it again. Put it in a `provenance`
object next to the existing fields. `polish.jl` keeps fields it does not know, so it survives a re-polish. Points already published are not changed;
those of 25 Dec 2026 have a one-sentence `source` field instead.

| Field | Contents |
|---|---|
| `found_by` | who found it |
| `solver` | solver and version, and Julia version |
| `formulation` | variables and scaling of the model that was solved, e.g. polar ACP, or current-voltage with a given scaling |
| `method` | one sentence that a reader without our code understands |
| `start` | `flat`, a published point (`<instance>/<X>`), or a file with its SHA-256 |
| `parents` | every point the start was built from, back to a flat start or a published point |
| `parameters` | everything the method needs: random seed and generator, start number, perturbation, fixed quantities, solver options that differ from the default |
| `changed` | for a point made by setting a switch: which limits or voltages were fixed, to what, and that they were released again |
| `reproduced` | `true` if the recipe was run again and gave the same states and cost (within 1e-8 relative), with the date; `false` if it did not or was not tried |
| `rebuild` | optional: a simpler recipe that needs only this repository and gives the same point, with its own `start`, `changed`, `parameters` and `reproduced` |
| `states` | the limits in which it differs from A, as printed by `states.jl` |

Example, for A2 of case13659_pegase__api, from what the README records about it (that point's file itself is not changed):

```json
"provenance": {
  "method": "From A: voltages of buses 12131, 12132 and 5090 fixed at 1.1 pu, solved, released, polished",
  "start": "case13659_pegase__api/A",
  "parents": ["case13659_pegase__api/A"],
  "changed": {"vm": {"12131": 1.1, "12132": 1.1, "5090": 1.1}, "released": true},
  "states": {"gen@5089": ".", "gen@5090": ".", "gen@12132": "."},
  "reproduced": false
}
```

Leave a field out if it is unknown, rather than guess. If the recipe does not reproduce the point, say so. A point that cannot be reproduced can still be
published, since the checks do not depend on how it was found.

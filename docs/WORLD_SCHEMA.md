# What-If Lab semantics and bounds

What-If Lab evaluates explicitly registered capability relationships. It does not read game logic to discover dependencies, run a failure in the game, or measure actual reliability. Use its result to identify specific cases to test in Studio.

## World input

`rostation.world.v1` contains 1-256 `systems`. Each system has:

| Field | Meaning | Limit |
| --- | --- | --- |
| `id` | Unique stable system identifier | 1-80 UTF-8 bytes |
| `name` | Display name; defaults to `id` | 1-256 UTF-8 bytes |
| `path` | Optional object path for display | 0-1024 UTF-8 bytes |
| `enabled` | Baseline availability setting; defaults to `true` | Boolean |
| `provides` | Capabilities supplied when this system is active | Up to 32 unique names |
| `requires` | Capabilities that must all be available | Up to 32 unique names |

Capability names match `[a-z][a-z0-9_.:-]{0,63}`. Missing capability lists default to empty. A scenario disables a list of known system IDs. Unknown or duplicate IDs are rejected.

## Availability

Every required capability must be available (AND). If several systems provide the same capability, any one available provider suffices (OR). Enabled systems with no requirements seed the computation. Newly satisfied systems then supply their capabilities until no more systems can activate. A cycle that has no available external seed stays blocked.

`affected_system_ids` includes baseline-active systems that became unavailable, including directly disabled systems. `newly_impacted_system_ids` includes only the indirect cascade. `preexisting_blocked_system_ids` lists systems already unavailable in the baseline; these are not presented as newly broken.

The calculation is deterministic. Changing the input order does not change availability. This is a dependency model: it does not represent partial capacity, fuel amounts, time delays, probabilities, resource consumption, or undeclared script conditions.

## Diagnostic limits

Availability and impact sets use the complete validated world. To keep explanations bounded, each missing-capability record includes at most the first 16 IDs from each provider list. `provider_count`, `disabled_provider_count`, `blocked_provider_count`, and `providers_truncated` identify omitted detail. The shared `capability_providers` map contains every declared provider once per capability.

Each unavailable system has one illustrative `cause_path`, limited to 32 dependency links and a 2048-provider traversal budget. A `dependency_trace_limit` step explicitly identifies truncation. A single path does not prove failure of every alternative provider; consult the complete provider map and system availability for OR relationships. Diagnostic truncation does not approximate availability or impact counts.

## Ranking and recovery

Single-failure ranking considers baseline-active systems. It sorts by indirect cascade size, then the number of lost declared capabilities, then system ID. These counts are not failure probability or a measured risk score.

Recovery compares restoring each one scenario-disabled system independently. It reports newly restored systems and capabilities. It is not an optimal multi-step repair plan. A system disabled in the baseline remains disabled when a scenario failure is removed.

## Director plans

`rostation.director.v1` contains `title`, `premise`, `entry`, and 2-8 `stages`. A stage contains `id`, `title`, `narration`, `disabled_system_ids`, 1-4 textual `objectives`, and 0-3 `choices`. Each choice contains a `label` and `next_stage_id`.

Stage IDs match `[a-z][a-z0-9_-]{0,47}`. All stages must be reachable from the entry, all destinations must exist, the graph must be acyclic, and at least one stage must be terminal. Each stage's disabled-system list is its complete state, not a delta from the preceding stage. Invented system IDs are rejected.

The rehearsal validates and calculates each stage. Narrative, objectives, and choice labels remain authored proposals. It does not install a quest, generate gameplay scripts, or launch a live event.

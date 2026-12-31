# Same tool names as Cua Driver

Status: accepted, 2026-12-24. Replaced by [0004](0004-our-own-contract.md) on 2026-12-30.

Blood Drive uses the names and inputs of the tools in Cua Driver 0.85, but its inner design is new. Agents that know Cua Driver can switch, and both drivers can run the same tests, so the comparison is fair.

By default, an agent sees only the combined tools. The single tools appear when a person turns the full list on, because a long tool list uses up space that the agent needs for its task.

## Considered options

- **A new, smaller tool design.** More original, but agents must learn it, and no test could compare the two drivers directly.
- **A file-by-file port of Cua Driver.** Its macOS crate has about 105,000 lines of Rust. We read it to learn how macOS behaves, and we do not copy its structure.

## Consequences

- Cua Driver changes quickly: it went from 0.35 to 0.85 between October and December 2026. We match one named version and move to a newer one on purpose.
- The README credits Cua AI. Any code that we take from Cua Driver keeps its MIT notice.

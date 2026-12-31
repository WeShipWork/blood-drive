# Our own contract

Status: accepted, 2026-12-30. Replaces [0003](0003-same-names-as-cua-driver.md).

The contract in `contract/tools/` is ours, and it describes each tool in our words. A tool or an input is added, kept or folded into another one by what is better for the people and agents who use Blood Drive.

Agents written for Cua Driver send the names and inputs of its tools. Where Blood Drive has such a tool, it keeps accepting that name and those inputs, so these agents work without a change and both drivers can run the same cases.

## Considered options

- **Keep the match with one version of Cua Driver.** Then each release of Cua Driver decides what our tools are. Its version 0.90 has no `run_script`, no `verify_state` and no `get_guide`, and the agents that use Blood Drive need them.
- **New names for every tool.** Agents written for Cua Driver would stop working, and no case could run through both drivers.

## Consequences

- No change may break a name or an input of Cua Driver's tools that Blood Drive accepts.
- `contract/differences.json` names each place where Blood Drive behaves in another way on purpose, with its test.
- The parts that are ours alone carry our names: a script of `run_script` uses the object `drive`, and a call that fails throws a `DriveError`.
- Code or a sequence of calls that follows the source of Cua Driver keeps its credit and its MIT notice.

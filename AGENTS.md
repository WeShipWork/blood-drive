# Blood Drive

An AI agent sees and uses the native apps on a person's computer, in the background, through a driver written only in Blood. Read [docs/spec.md](docs/spec.md) first: "The end" says when the product is done, and [GLOSSARY.md](GLOSSARY.md) fixes the words.

## Keep going until the end

`./drive progress` shows how much of the whole product is done. When one piece ends, start the next one in the same turn. Write to the maintainer when a whole group in `./drive progress` is done, or when a choice blocks all work. A choice that blocks one tool goes into `docs/choices.md` with the safe behavior you took, and the work goes on.

## Finish the piece

A piece is finished when its behavior works in the test machine and a test holds it there. Close each gap inside the piece that has it: the code, its test and its docs land together, so the tree holds no TODO, no stub and no "known limit". Work that is cut out for later never gets done.

If macOS itself makes something impossible, prove it: a test shows the failure, and the tool refuses with a code and a next step.

## Our contract, tested beside Cua Driver

The contract in `contract/tools/` is ours: it holds the names, inputs and results that Blood Drive accepts and returns. Agents written for Cua Driver send the names and inputs of its tools. Blood Drive accepts them, and no change may break one. `./drive compare <tool>` runs a case through both drivers in the test machine.

- Equal or better passes. Where Cua Driver crashes, lies about success or takes the person's focus, Blood Drive does the right thing, and `contract/differences.json` names each difference on purpose and its test.
- Read the source of Cua Driver at the pinned commit in `contract/cua.txt` to learn how a system behaves, then write a new Blood design. Code or a sequence of calls that follows it credits it in a comment at that place.

## Proof comes from the app

The test app writes down what reached it, and the test reads that log. The driver's own reply is a claim. Each background test also checks that the front app, the front window and the pointer stayed.

Clicks, keys and drags run only in the test machine (`./drive vm`). On the Mac that a person works on, run read-only commands and builds.

`confirmed` means the driver read the change back. Every other outcome says `unverifiable`, with the next step for the agent.

## Commands

`./drive help` lists them. Before a commit, run `./drive check`. `mise.toml` holds the version of each tool, and the hook in `hk.pkl` runs the same check before each push: fix what it finds, and push with the hook on. `./drive vm` takes a lock, because all agents share one test machine: build and unit-test first, then enter with everything ready.

## Read before you write

| When you | Read |
| --- | --- |
| Write any Blood | the `blood` skill, then [docs/agents/blood.md](docs/agents/blood.md) for what cost us time |
| Add or change a tool | [docs/agents/tools.md](docs/agents/tools.md) |
| Call macOS | [docs/agents/macos.md](docs/agents/macos.md) |
| Review a change, or ask another agent for a review | [docs/agents/review.md](docs/agents/review.md) for the faults that came back here |
| Work on Linux | [docs/linux.md](docs/linux.md) for the design and what holds each part, then [docs/agents/linux.md](docs/agents/linux.md) for X11, AT-SPI and builds |
| Work on Windows | [docs/windows.md](docs/windows.md) for the design, then [docs/agents/windows.md](docs/agents/windows.md) for what the real machine showed |
| Put a number in a document | [docs/agents/measurements.md](docs/agents/measurements.md) |
| Change the installer or make a release | [docs/releasing.md](docs/releasing.md), and "Signature and update" in [docs/agents/macos.md](docs/agents/macos.md) |
| Work on the website in `site/` | [docs/agents/site.md](docs/agents/site.md) |
| Write for people (README, guide, tool descriptions) | [docs/agents/writing.md](docs/agents/writing.md) |

A lesson that cost you more than one failed attempt goes into the matching file above, in the same commit.

## What only a maintainer does

A release, a repository setting, a certificate, an account, and each message to people outside. Prepare it completely, say what is ready, and let the maintainer do the last step. Push only the branch that you were asked to work on.

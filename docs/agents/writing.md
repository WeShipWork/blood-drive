# Write for people

For the README, the guide, tool descriptions and release notes. The reader is a stranger who gives the page ten seconds. They decide in the first screen whether to stay.

## The README, from top to bottom

1. **A scene** that moves and shows the product at work. `<picture>` gives a still image to people who turn motion off.
2. **The problem of the reader** in one bold line, then what Blood Drive does about it in one sentence.
3. **What it runs on**, before the first command: which systems, and any real limits.
4. **A demo** that a reader understands without the text around it. The caption says whether it is a drawing or a real recording, and at what speed it plays.
5. **Measured numbers**, each with its machine and a link to how to measure it again. [measurements.md](measurements.md) has the rules.
6. **Get it**: commands that a reader can copy in order, and what they see when it worked.
7. **What it does**, as promises to the reader ("Your pointer stays"), each one held by a test.
8. **Details** that few readers need, inside `<details>`.

One joke for each section at most, and one line for Mono, the inspector. A joke never stands in a warning, a command or an error.

## Every text

- Write about what happens to the reader, then about how it works. "You keep your pointer" comes before "events go to one process".
- Say `works` only for what is in the build today. Say `will` for the rest.
- Copy names, commands and replies from the running product. Run each command on the page before you commit it.
- Credit Cua Driver by name where Blood Drive learned from it, and compare only what `./drive compare` measured.
- Put an HTML comment beside each fact that can go stale, with the file or command that it comes from. The next writer checks it there.
- Keep pictures other than SVG out of git. [art/README.md](../../art/README.md) says where they go.
- Give each picture an `alt` text that tells what happens in it. Make a second file for narrow screens when words in a picture get too small to read.

## Tool descriptions and hints

An agent reads these on each turn, so each word costs money. Say what the tool does, when to choose it over the one beside it, and what the agent does next. Leave out how it works inside.

## Before the commit

- Read the page as a stranger: from the first screen alone, can you say what it does, for whom, and whether you can use it today?
- Follow **Get it** from the top in a clean folder.
- `dist/drive-tools art-checks` compares the list of working tools with the build, and refuses a link or a path that leads out of this repository. `dist/drive-tools contract-guide` checks the guide.

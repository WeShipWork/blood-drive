# Contribute

Thank you. Open an issue before you start a large change.

## Report a problem

Say which version, operating system and desktop you use, which app the agent worked in, what you expected, and what happened. A fault that lets an agent do more than the person allowed goes to [SECURITY.md](SECURITY.md).

## Set up

[mise](https://mise.jdx.dev) installs Blood and the other tools at the right versions, and [hk](https://hk.jdx.dev) checks your work before each push:

```sh
mise install
hk install
```

The hook runs `./drive check` and looks for secrets in the commits that you push. It takes about a minute. macOS also needs the command line tools of Xcode.

## Change the code

1. Read [AGENTS.md](AGENTS.md). It holds the rules for people too, and points to the document for each kind of work.
2. Write a test that fails without your change. The test app writes down what reached it, and the test reads that log.
3. Run `./drive check`. Tests that click or type run only in a test machine: `./drive vm` for macOS and `./drive linux` for Linux.
4. Open a pull request. Say what changes for the person who uses Blood Drive, and how you tested it.

The driver is written only in [Blood](https://github.com/anomalyco/blood). Code or a sequence of calls that comes from another project needs a comment at that place, with its name and license.

Your work comes under the [MIT license](LICENSE) of this repository.

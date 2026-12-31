# Choices for the maintainer

Each entry is a choice that holds up one tool. The entry says what Blood Drive does until the maintainer decides.

## A display for the agent on Windows

`agent_display` gives an agent a display of its own on macOS and Linux. Windows takes a new display only from a driver of the kind "indirect display", and that driver needs the signature of Microsoft.

- **Now:** the tool refuses with `display_unavailable`. The agent works in windows behind those of the person. The case `tests/windows/cases/agent_display/none.json` holds this.
- **A driver of our own** needs an account for the hardware program of Microsoft, a certificate, and code that is not in Blood, because the frame of such a driver is a library for C++.
- **A driver of somebody else,** which the person installs, would give the tool a display. Blood Drive would then need to know how to talk to each one.
- **A hidden desktop** of `CreateDesktop` needs no driver. The person can never see what the agent does there, and remote-control malware works in the same way, so programs against malware look for it. Blood Drive does not do this.

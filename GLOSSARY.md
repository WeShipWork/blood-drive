# Blood Drive

Blood Drive lets an AI agent see and use the native apps on a person's computer in the background, while the person keeps their pointer, their front window and their keyboard. It is written in Blood.

## Language

**Blood Drive**:
The product in this repository: a computer-use driver written in Blood.
_Avoid_: The driver (when Cua Driver is also in the text), Blood Driver

**Cua Driver**:
Another computer-use driver, written in Rust by Cua AI. Blood Drive accepts the names and inputs of its tools, and the tests run each case through both drivers.
_Avoid_: Cua (Cua AI has other products), upstream, the original

**Combined tool**:
One of the few tools that an agent sees by default. It covers a whole area, such as `computer` for native windows.
_Avoid_: Packed tool, live tool, meta tool

**Single tool**:
One narrow operation, such as `click`, that an agent sees only when a person turns the full list on.
_Avoid_: Legacy tool, command, action

**Session**:
The work of one agent in one connection, with its own reads, tokens, picture limit and cursor. It has a name that the agent chose, or none.
_Avoid_: Connection (one connection can hold more sessions), run

**Limits**:
The list of apps, tools and folders that the person allows to an agent. The spec calls the use of such a list the strict mode.
_Avoid_: Manifest, capabilities, permissions (macOS gives those)

**Teller**:
The small program inside KDE or GNOME that says where windows lie and brings one to the front, because Wayland has no way to ask for that.
_Avoid_: Helper, plugin

**Unproven**:
Said of a claim or a route that no test on a real desktop has confirmed yet.
_Avoid_: Should work, supported

**Vision add-on**:
Our own optional download that finds icons in a screenshot. It contains no Cua code and no Cua model.
_Avoid_: Perception extension (that is Cua's), plugin

**Maintainer**:
A person who decides what this project publishes and which exceptions its rules allow.
_Avoid_: Owner, a name of a person

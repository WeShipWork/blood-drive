# Our own vision add-on

Status: accepted, 2026-12-24.

Some apps, such as games and remote desktops, do not describe their controls. Cua Driver handles them with an optional Rust add-on whose icon model has an AGPL license. We build our own add-on in Blood instead, with an icon model that we train from an Apache-licensed base.

On macOS, Core ML runs the model and Apple's Vision framework reads the text. Neither exists on Linux. There a model runner in pure Blood runs both our icon model and the text models of PaddlePaddle, which have an Apache license.

## Considered options

- **Support Cua's add-on.** Same results as Cua Driver, but users must accept the AGPL license, and the code is not Blood.
- **Text only, with no icon model.** Simple, but it misses every button that has no text.
- **A pure Blood model runner from the start.** It delays the vision add-on on macOS, where Core ML already runs models well.

## Consequences

- We need training images whose licenses allow this use. The license of each data set must be checked at its source, not only on its download page.
- Training uses Python. The add-on that users install does not.
- In one test on 2026-12-24, Apple's text reader needed 26 seconds for its first run and 97 ms for the next one. The add-on must do that first run before an agent waits for it.

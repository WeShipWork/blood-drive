# Only Blood in the driver

Status: accepted, 2026-12-24.

The driver has no C, Swift or Objective-C files. Blood calls the macOS frameworks directly through its foreign function interface, including the private SkyLight calls that background input needs. A pure Blood driver is the point of this project, and small helper files would remove the reason for it to exist.

If macOS makes one part impossible in Blood, the proof goes to the maintainer, who decides on an exception.

## Considered options

- **Blood with small C helpers.** Faster to build, but the claim "written in Blood" becomes weak.
- **Blood for tests and tools too.** Not required. Test apps, benchmark scripts and model training can use other languages, because users never run them.

## Consequences

- `run_script` cannot use QuickJS, which Cua Driver uses. It uses the Blood version of [Psychoscript](https://github.com/anomalyco/psychoscript), whose core package has no foreign code.
- Blood is pre-alpha. A compiler update can break the build, so the repository pins one Blood version.

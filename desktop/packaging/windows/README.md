# Windows build

The Windows artifact is built by
`.github/workflows/windows-mfilm.yml` on `windows-2022` with MSVC, Qt 6
WebEngine and the M-Film C engine. It is the original Darkrooms web UI plus
M-Film colour tables; SpektraLab is not in that artifact.

Why SpektraLab is a separate step:

- Qt's official Windows WebEngine binaries are MSVC.
- SpektraLab's Windows acceptance path in its own documentation is MinGW.
- The current SpektraLab checkout also carries local host/lens patches that
  are not in the upstream repository.

A SpektraLab-enabled Windows build needs either an MSVC experiment on
SpektraLab or a MinGW QML build. Keep that decision separate from the Linux
desktop and from the M-Film WebEngine artifact.

# Platform packaging

The desktop sources are shared. Only packaging and platform launch details
live here:

- `linux/` — Arch `PKGBUILD`, `.desktop` files, icon and the `prime-run`
  launcher used by the hybrid-GPU laptop. Build after `desktop/build-spectral`
  exists.
- `windows/` — notes for the MSVC/Qt WebEngine build; the reproducible build
  itself is `.github/workflows/windows-mfilm.yml` at the repository root.

Linux and Windows use the same `desktop/src`, `desktop/qml`, `desktop/webui`
and `desktop/webui_server.py`. Platform differences are `#ifdef`/runtime
checks, not a fork.

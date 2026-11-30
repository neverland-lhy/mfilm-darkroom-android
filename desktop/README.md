# M-Film Darkroom for the desktop

A Qt 6 / QML desktop darkroom with M-Film's shelf, canisters and controls. Two
film engines live behind the same UI:

- **M-Film** — the camera's own GPL-2.0 darkroom (`android/app/src/main/cpp/mfilm`),
  the 68 LOOKnn.LUT tables from the card, and the XL full-sensor path.
- **Spectral** — SpektraLab's C++/Vulkan engine, linked into this process
  (no `spektralab-host` child): LibRaw decodes to linear ProPhoto, `spk_*`
  develops the film and paper spectrally, and SpektraLab's output transform
  writes sRGB JPEG/PNG. Films with a SpektraLab profile use it by default;
  the rest fall back to M-Film's table.

This is a personal build. SpektraLab's engine is GPL-3.0-or-later and M-Film is
GPL-2.0-only; the two are linked here deliberately, outside the upstream
licence split. Do not redistribute this combination without resolving that.

## Build (Linux)

```sh
# 1. SpektraLab's engine dependencies (once, in a SpektraLab checkout)
cd ../spektralab   # a SpektraLab checkout beside this repository
engine/setup-deps.sh
python3 engine/setup-input-codecs.py --sources build/deps/input-codecs \
  --build build/input-codecs --install build/deps/input-codecs/install-linux --generator Ninja
# Lensfun is not needed: this tree uses engine/host/lens_stub.cpp.

# 2. M-Film desktop
cd /path/to/mfilm-darkroom-android/desktop
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release \
  -DSPEKTRALAB_ROOT=../spektralab
cmake --build build -j4
./build/mfilm-darkroom
```

The build copies:

- `android/app/src/main/assets/mfilm/` (FOSFILMS.BIN, LOOKnn.LUT) to `build/mfilm/`
- SpektraLab's engine resources to `build/spectral/`

## Run

```sh
./build/mfilm-darkroom --open /path/to/frame.CR2
./build/mfilm-darkroom --roll /path/to/ROLL_001.TXT
./build/mfilm-darkroom --develop frame.CR2 --out print.jpg --film portra400 --size 3
```

`--size 3` is the whole sensor (5472 × 3648 on a 70D). The spectral engine
renders at full source resolution; on a small GPU close other 3D programs
first. If a spectral render fails, the frame is developed with M-Film's
colour table instead and the log says why.

`--straighten <tenths> --crop <0..4> --zoom <100..200> --sharpen <0..100>`
apply after either engine, on the finished print.

## Darkrooms (the original interface)

`mfilm-darkrooms` is the original Darkrooms front end: the app's own
`index.html`, CSS, JavaScript and Barlow fonts, hosted in Qt WebEngine. A local
adapter (`webui_server.py`) answers the original `/api/*` calls and drives the
M-Film / SpektraLab engine. The four screens — Film rolls, the Develop drawer,
the red safelight, Lights on — are the shipped UI, not a QML reconstruction.

```sh
./build/mfilm-darkrooms --library /path/to/rolls
./build/mfilm-darkrooms --library /path/to/rolls --drawer
./build/mfilm-darkrooms --library /path/to/rolls --develop-ui   # spectral
./build/mfilm-darkrooms --library /path/to/rolls --develop-ui --fast  # M-Film only
```

The adapter scans `ROLL_*.TXT`, serves thumbnails through the engine, sends the
same SSE job events the original UI expects, and writes developed prints to
`~/Pictures/M-Film`. Spectral rendering is the default; `--fast` uses the
M-Film colour tables for a quicker pass.

On a 4K panel a full-size spectral render owns the whole GTX 1050 while the
web view also needs the GPU. Measured on this laptop: full-size spectral
developing runs at about 38 fps, the M-Film (`--fast`) path at about 59 fps,
and Half size is the middle ground. Use Half size while proofing, full size
for the final print. The adapter now kills its engine child when the window
closes, so a stopped develop cannot leave a 270%-CPU orphan behind.

SpektraLab's automatic exposure is deliberately disabled for M-Film
negatives, and the engine is opened with `product_defaults: true` so print
compensation does not cancel the camera's exposure either. The camera's own
exposure (including an in-camera -1 EV) is kept, and the drawer's Exposure
control is an additional compensation on top.

The drawer's **Film format** control (and `--film-format <mm>` on the CLI) sets
SpektraLab's `film_format_mm`: 35 mm, 645 (56 mm), 6x7 (70 mm), or 4x5
(127 mm). Bigger film makes the grain finer at the same print size; 35 mm is
the default.

The pacman package in `packaging/linux/` installs:

- `/usr/bin/mfilm-darkrooms` and `/usr/bin/mfilm-darkroom`
- `/usr/share/mfilm-darkroom/webui` (the original web UI)
- `/usr/share/mfilm-darkroom/webui_server.py` (the local API adapter)
- `/usr/share/mfilm-darkroom/{mfilm,spectral}` (engine resources)
- desktop entries for both front ends
- `mfilm-darkrooms-nvidia` and a **Darkrooms (NVIDIA)** desktop entry for
  hybrid laptops: Qt WebEngine picks the Intel GPU by default, which cannot
  hold 60 fps at 4K with the drawer blur. `prime-run` raises it to 60 fps.

The UI keeps the original look but quiets three expensive idle effects: the
full-screen grain layer no longer shimmers, animations on hidden screens are
paused, and the drawer/action bar no longer use live backdrop blur. These cost
a full 4K composite per frame on this laptop; the CSS overrides are at the end
of `webui/app.css` if you want the original motion back.

## Qt front end

The QML front end remains available as `mfilm-darkroom`:

- `qml/Main.qml` — three-column desktop layout: shelf/controls, preview /
  develop / log, frame/presets/adjustments.
- `qml/Shelf.qml`, `qml/Canister.qml` — the camera's horizontal shelf, with the
  selected canister lifted, the amber ring, smooth centring and hold-to-star.
- `qml/MfilmSlider.qml`, `qml/MfilmSwitch.qml`, `qml/MfilmButton.qml`,
  `qml/Histogram.qml` — the phone controls in the M-Film palette.
- `src/engine.cpp` — M-Film's `fos_dev.c` behind Qt, plus the spectral branch
  and the post-engine straighten/crop/sharpen.
- `src/spectral.cpp` — direct SpektraLab engine integration.

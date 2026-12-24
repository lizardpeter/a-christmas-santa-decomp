# A Christmas Santa, enhanced

The whole game in Rust, ported from the verified reconstruction in `../src` and drawn with wgpu: Vulkan, DirectX 12 or Metal
on a computer, WebGPU or WebGL 2 in a browser. What changed from the original is listed in `../records/patches.tsv`.

It needs the original game's `.ipa` file (version 1.1.1) for pictures and sounds. None of that is in this repository.

- **Computer:** put the `.ipa` next to the program, or drop it onto the window. The save stays next to the program too.
- **Browser:** open <https://lizardpeter.github.io/a-christmas-santa-decomp/> and choose the file. The browser keeps it, and nothing is uploaded.

## Controls

| | touch or mouse | keyboard | gamepad |
|---|---|---|---|
| climb | left arrow | Left, Up, A or W | left or up |
| dive | right arrow | Right, Down, D or S | right or down |
| rocket | rocket button | Space or Shift | A or right trigger |
| launch, next, buy | the button | Enter or Space | A |
| pause, back | | Esc | B or Start |
| full screen | | F11 | |

In the shop, Up and Down choose a row and Enter buys.

## Building

```sh
cargo run --release                                        # this computer
cargo build --release --target x86_64-pc-windows-msvc      # Windows; on Linux use x86_64-pc-windows-gnu and mingw-w64
./build-web.sh                                             # the browser version, in dist/
cargo test                                                 # some tests need the .ipa, see tests/original.rs
```

Linux needs the development packages of ALSA and udev. CI publishes the browser version from main to GitHub Pages, and keeps the Windows and browser builds of every run as artifacts.

## Source

| | |
|---|---|
| `sim.rs` | the flight's physics; one full tick gives the original's result to the last bit |
| `scenes/` | the screens, one file per scene of the original |
| `stage.rs` | pictures, buttons and moves, in place of cocos2d |
| `ipa.rs` | reads the original's archive and its images |
| `gfx.rs`, `shader.wgsl` | drawing, and the filter that enlarges the art |
| `app.rs`, `web.rs`, `web/` | the window and the page |

`cargo run --release --example capture` plays without a window and saves pictures; its source lists the commands.

The font is Varela Round (SIL Open Font License, `assets/VarelaRound-OFL.txt`).

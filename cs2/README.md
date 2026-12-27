# CS2 on this machine

CachyOS, i3 (X11), Intel Iris Xe + RTX 3050 Laptop, game on the HDMI monitor.

## Setup

1. Install:

   ```sh
   sudo pacman -Syu --needed steam lib32-nvidia-utils lib32-vulkan-icd-loader lib32-mesa lib32-vulkan-intel nvidia-prime ttf-liberation
   ```

2. Link the configs: `./install.sh --configs-only` (puts `cs2-scale` in `~/.local/bin`).
3. Steam, CS2, Properties, Launch Options:

   ```
   SDL_VIDEO_MINIMIZE_ON_FOCUS_LOSS=0 game-performance prime-run "$HOME/.local/bin/cs2-scale" %command%
   ```

`game-performance` comes with CachyOS.

## cs2-scale

Stretches `HDMI-1` to CS2's saved resolution with bilinear filtering, so 4:3 looks less jagged, and restores it on quit. Use another output with `CS2_OUTPUT=eDP-1`.

- Do not change resolution during a game: the one crash seen here (NVIDIA Xid 31) followed a screen change while CS2 ran. Apply, quit, start again.
- While the screen is scaled, CS2 hides larger resolutions.
- If the screen stays scaled: `xrandr --output HDMI-1 --scale 1x1`

## cs2_video.txt

A snapshot of the video settings, for reference. `install.sh` does not copy it. The original is in `~/.local/share/Steam/userdata/<id>/730/local/cfg/`.

- Black gun and hands went away after setting High Dynamic Range to Quality.

## Other notes

- Mouse: `system/30-mouse.conf`.
- Mic: keep the input on the built-in mic. Using a Bluetooth headset mic lowers its audio to call quality.

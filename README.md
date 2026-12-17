# Muse Screen for Roku

Turn a spare Roku into a portable third screen for a Mac: a sideloaded
SceneGraph channel streams your Mac desktop over token-gated HLS, and the Roku
remote can move/click/scroll the Mac cursor. Built Dec 16, 2026; tested on a
Roku Express 3930RW (Roku OS 16.0.4).

## Modes
- **Muse Screen** — live Mac desktop (HLS, ~4-10s delay) with an instant gold
  overlay cursor. D-pad moves, OK clicks, `*` right-clicks, Play toggles scroll
  mode, FF/RW scrolls, Replay reconnects, Back returns to menu.
- **Dashboard** — visual stat cards/gauges/clock from `board-data.json`
  (see `examples/`). OK refreshes.
- **Gallery Vote** — flip through images from `gallery.json` with Left/Right.
- **Status** — Mac uptime/disk and vote counts from `votes.json`.
- **Version History** — in-app changelog; every release is listed here and in
  `VERSION_HISTORY.md`.

## How it works
```
Mac display --Quartz capture.py--> ffmpeg H.264+AAC --> rolling HLS segments
                                        |
                        token-gated server (mac/hls-server.py, port 8917)
                                        |
                        Roku channel (SceneGraph Video, streamFormat=hls)
```
Only `/<token>/...` paths are served; everything else 404s. The token lives in
`mac/.token` (chmod 600, gitignored) and in your built channel zip — treat both
like passwords. Never commit them.

## Setup
Requirements: macOS, ffmpeg (`brew install ffmpeg`), a Roku with developer mode.

1. Roku: Home screen, press **Home Home Home Up Up Right Left Right Left Right**
   (briskly; IR remotes must point at the box). Enable installer, set a dev
   web-server password (username is always `rokudev`), note the Roku IP.
   Make sure Roku software is up to date (Settings > System > Software update)
   or sideloading fails with installer error 577.
2. Mac: grant Screen Recording to Python and ffmpeg
   (System Settings > Privacy & Security > Screen & System Audio Recording),
   and Accessibility to Python (for remote cursor control).
3. Start the streamer:
   ```bash
   cd mac && ./muse-roku-stream.sh lan    # same Wi-Fi as the Roku
   ```
4. Build + sideload the channel with your Mac IP and token:
   ```bash
   ./build-channel.sh "http://<mac-ip>:8917/<token>" "https://<remote-host>/<token>"
   # upload muse-screen.zip at http://<roku-ip> (user rokudev), Install
   ```
   Roku holds one sideloaded channel at a time; installing replaces it.
5. Open **Muse Screen** on the Roku.

## Security
- LAN only by default. The control endpoint can click anything on your Mac —
  anyone with the token + network access can too. Keep the token long/random,
  rotate it (`rm mac/.token`, rerun, rebuild channel) if it leaks.
- Remote use (hotel/family house, v1.0.5): the channel probes LAN first and
  falls back to one public HTTPS tunnel. `mac/remote-on.sh` starts a second,
  watch-only server on 127.0.0.1:8918 (no `/control` route exists on it, so
  the public path can never click the Mac) and points a Tailscale Funnel at
  that port only; it auto-offs after 30 min idle / 4 h max and resets the
  funnel. `mac/remote-off.sh` is the kill switch. Build the channel with your
  funnel host as the second build argument. Anyone with the token URL could
  watch — don't stream while passwords/private material are on screen, and
  rotate the token after trips if you want.
- Dashboard/gallery/status data files are yours to supply; examples in
  `examples/` are fictional. Keep real data out of git (see `.gitignore`).

## Versioning / revert
Every update bumps the version, adds entries to `VERSION_HISTORY.md` and the
in-app Version History screen, and archives the built zip in `versions/`
(gitignored — it contains your token). Revert = sideload an older archived zip,
or rebuild that version's source with your current token.

## License
MIT — see `LICENSE`.

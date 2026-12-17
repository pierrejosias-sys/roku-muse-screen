# Version History
Every update: bump version, add an entry here AND in-app
(channel/components/VersionHistory.brs), archive the built zip locally in
versions/ (contains your token — never commit). Revert = sideload older zip.

## v1.0.5 — 2026-12-16
- Anywhere mode: channel probes LAN first, falls back to ONE public HTTPS
  tunnel to a watch-only server instance (no /control route remotely).
- Token-in-path credential, wrong token 404; auto-off 30m idle / 4h max;
  kill switch mac/remote-off.sh. Verified from outside LAN.

## v1.0.4 — 2026-12-16
- Version History menu screen; version in menu title; archived revert zips.
## v1.0.3 — 2026-12-16
- Roku remote controls the Mac: D-pad overlay cursor, OK click, * right-click,
  Play scroll-mode, FF/RW scroll. Dashboard rebuilt as visual cards/gauges.
## v1.0.2 — 2026-12-16
- Multi-mode menu: Screen / Dashboard / Gallery Vote / Status.
  Real Mac capture via Quartz -> HLS. First sideload on Express 3930RW.
## v1.0.1 — 2026-12-16
- Token-gated HLS streamer; test-pattern stream verified.
## v1.0.0 — 2026-12-16
- Watch-only SceneGraph HLS channel, placeholder URL, icons/splash.

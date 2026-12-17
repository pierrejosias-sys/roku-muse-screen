' Version history - Project rule: every update gets an entry
' here, visible in-app, and an archived zip in versions/ so any version can
' be reverted by sideloading its zip. Newest first. Keep in sync with
' VERSION_HISTORY.md and README.md.

function AppVersion() as string
    return "1.0.5"
end function

function VersionHistoryText() as string
    lines = [
        "v1.0.5 - Dec 16, 2026  (this version)",
        "    Anywhere mode: LAN first, secure tunnel fallback for",
        "    hotel/family. Remote is watch-only (no mouse control),",
        "    auto-off 30m idle / 4h max. Home control unchanged.",
        "",
        "v1.0.4 - Dec 16, 2026",
        "    Version History screen + archived revert zips for every version.",
        "",
        "v1.0.3 - Dec 16, 2026",
        "    Roku remote controls the Mac: D-pad gold cursor, OK click,",
        "    * right-click, Play scroll mode, FF/RW scroll.",
        "    Dashboard rebuilt visual: stat cards, gauges, clock.",
        "",
        "v1.0.2 - Dec 16, 2026",
        "    Multi-mode menu: Muse Screen / Dashboard / Gallery Vote / Status.",
        "    Real Mac capture (Quartz). First sideload live, Roku OS 16.0.4.",
        "",
        "v1.0.1 - Dec 16, 2026  (pre-sideload test build)",
        "    Token-gated HLS streamer on Mac :8917, test pattern verified.",
        "    Sideload blocked until Roku software update ran.",
        "",
        "v1.0.0 - Dec 16, 2026  (first build)",
        "    Watch-only HLS channel, auto-retry / OK reconnect, placeholder URL.",
        "",
        "Revert: tell Muse a version number - archived zips live in",
        "roku-muse-screen/versions/ and sideload replaces this channel."
    ]
    txt = ""
    for each line in lines
        txt = txt + line + Chr(10)
    end for
    return txt
end function

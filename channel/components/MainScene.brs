' Muse Screen v1.0.5 - menu / live Mac screen + Roku-remote mouse control /
' visual Dashboard board / Gallery vote / status / version history.
' Screen control: D-pad moves an instant overlay cursor (lerp-animated) and
' sends coords to the Mac; OK=click, *=right-click, Play=scroll-mode toggle,
' FF/RW=scroll, Replay=reconnect, Back=menu. Overlay is instant; the HLS
' picture lags 4-10s, so clicks land at overlay coords, not the lagged frame.

sub init()
    m.player = m.top.findNode("player") : m.title = m.top.findNode("title")
    m.menu = m.top.findNode("menu") : m.body = m.top.findNode("body")
    m.poster = m.top.findNode("poster") : m.caption = m.top.findNode("caption")
    m.hint = m.top.findNode("hint") : m.board = m.top.findNode("board")
    m.cursor = m.top.findNode("cursor") : m.ripple = m.top.findNode("ripple")
    m.tick = m.top.findNode("tick")
    m.tick.observeField("fire", "onTick")
    m.modes = ["Muse Screen - watch + control the Mac", "Dashboard", "Gallery Vote", "Status - system / votes", "Version History - v" + AppVersion()]
    m.sel = 0 : m.mode = "menu" : m.voteItems = [] : m.voteIdx = 0 : m.retry = 0
    ' cursor state in 1920x1080 space; target = where keys put it, pos = drawn (lerped)
    m.cx = 960.0 : m.cy = 540.0 : m.tx = 960.0 : m.ty = 540.0
    m.scrollMode = false : m.lastDir = "" : m.streak = 0 : m.pulse = 0
    m.player.observeField("state", "onPlayerState")
    m.top.setFocus(true)
    ' LAN first (home, full control); tunnel fallback (away, watch-only)
    m.base = LanBase() : m.remote = false : m.probed = false
    showMenu()
    m.probe = CreateObject("roSGNode", "FetchTask")
    m.probe.url = LanBase() + "/status.json" : m.probe.timeoutMs = 2500
    m.probe.observeField("result", "onProbeResult")
    m.probe.control = "RUN"
end sub

sub hideAll()
    m.player.visible = false : m.body.visible = false : m.poster.visible = false
    m.caption.visible = false : m.board.visible = false : m.cursor.visible = false
    m.menu.visible = false : m.title.visible = false
end sub

sub showMenu()
    m.mode = "menu" : m.scrollMode = false
    m.player.control = "stop"
    hideAll()
    m.title.visible = true : m.menu.visible = true
    m.title.text = "MUSE  v" + AppVersion() + "  -  pick a mode"
    txt = ""
    for i = 0 to m.modes.Count() - 1
        if i = m.sel then txt = txt + ">  " else txt = txt + "    "
        txt = txt + m.modes[i] + Chr(10) + Chr(10)
    end for
    m.menu.text = txt
    if m.remote then m.hint.text = "REMOTE watch-only (tunnel)    Up/Down + OK = open    Back = exit" else m.hint.text = "Up/Down + OK = open    Back = exit"
end sub

sub onProbeResult()
    m.probed = true
    if m.probe.result = invalid or m.probe.result = ""
        m.base = RemoteBase() : m.remote = true
        if m.mode = "menu" then showMenu()
    end if
end sub

sub openMode()
    if m.sel = 0 then startScreen()
    if m.sel = 1 then fetchBoard()
    if m.sel = 2 then fetchVote()
    if m.sel = 3 then fetchText("/status.json", "STATUS")
    if m.sel = 4 then showHistory()
end sub

' ---------- Version History (local, no server needed) ----------
sub showHistory()
    m.mode = "history"
    hideAll()
    m.title.visible = true : m.title.text = "VERSION HISTORY"
    m.body.visible = true : m.body.text = VersionHistoryText()
    m.hint.text = "Back = menu"
end sub

' ---------- Muse Screen + remote mouse ----------
sub startScreen()
    m.mode = "screen"
    hideAll()
    m.player.visible = true : m.cursor.visible = true
    m.cursor.translation = [m.cx, m.cy]
    updateScreenHint()
    url = m.base + "/live.m3u8"
    if m.top.streamUrlOverride <> invalid and m.top.streamUrlOverride <> "" then url = m.top.streamUrlOverride
    c = CreateObject("roSGNode", "ContentNode")
    c.title = "Muse Screen" : c.url = url : c.streamFormat = "hls" : c.live = true
    m.player.content = c : m.player.control = "play"
    m.tick.control = "start"
    sendControl("move")
end sub

sub updateScreenHint()
    if m.remote
        m.hint.text = "REMOTE watch-only - control is home-LAN only    Replay = reconnect    Back = menu"
    else if m.scrollMode
        m.hint.text = "SCROLL MODE  Up/Down/Left/Right = scroll    Play = mouse mode    Back = menu"
    else
        m.hint.text = "D-pad = move cursor    OK = click    * = right-click    Play = scroll mode    FF/RW = scroll    Back = menu"
    end if
end sub

sub onTick()
    if m.mode <> "screen" then return
    ' smooth lerp toward target so cursor glides instead of jumping per keypress
    m.cx = m.cx + (m.tx - m.cx) * 0.38
    m.cy = m.cy + (m.ty - m.cy) * 0.38
    if Abs(m.tx - m.cx) < 0.6 then m.cx = m.tx
    if Abs(m.ty - m.cy) < 0.6 then m.cy = m.ty
    m.cursor.translation = [m.cx, m.cy]
    if m.pulse > 0
        m.pulse = m.pulse - 1
        m.ripple.visible = true
        s = 1.0 + (10 - m.pulse) * 0.16
        m.ripple.scale = [s, s]
        if m.pulse = 0 then m.ripple.visible = false
    end if
end sub

sub sendControl(action as string)
    if m.remote then return
    url = m.base + "/control?a=" + action + "&x=" + Str(Int(m.tx)).Trim() + "&y=" + Str(Int(m.ty)).Trim()
    task = CreateObject("roSGNode", "FetchTask")
    task.url = url
    task.control = "RUN"
end sub

sub moveCursor(dir as string)
    if dir = m.lastDir then m.streak = m.streak + 1 else m.streak = 0 : m.lastDir = dir
    stp = 26
    if m.streak > 3 then stp = 52
    if m.streak > 8 then stp = 104
    if m.streak > 16 then stp = 180
    if dir = "left" then m.tx = m.tx - stp
    if dir = "right" then m.tx = m.tx + stp
    if dir = "up" then m.ty = m.ty - stp
    if dir = "down" then m.ty = m.ty + stp
    if m.tx < 0 then m.tx = 0
    if m.tx > 1919 then m.tx = 1919
    if m.ty < 0 then m.ty = 0
    if m.ty > 1079 then m.ty = 1079
    sendControl("move")
end sub

sub onPlayerState()
    if m.mode <> "screen" then return
    if m.player.state = "error" or m.player.state = "finished"
        m.retry = m.retry + 1
        if m.retry = 3 and not m.remote
            m.base = RemoteBase() : m.remote = true : m.retry = 0 : updateScreenHint()
        end if
        if m.retry < 20 then startScreen()
    else if m.player.state = "playing"
        m.retry = 0
    end if
end sub

' ---------- Dashboard (visual cards) ----------
sub fetchBoard()
    m.mode = "board"
    hideAll()
    m.board.visible = true
    m.hint.text = "OK = refresh    Back = menu"
    runFetch(m.base + "/board.json", "onBoardResult")
end sub

function mkRect(parent as object, x as integer, y as integer, w as integer, h as integer, color as string) as object
    r = CreateObject("roSGNode", "Rectangle")
    r.translation = [x, y] : r.width = w : r.height = h : r.color = color
    parent.appendChild(r)
    return r
end function

sub mkLabel(parent as object, x as integer, y as integer, w as integer, text as string, font as string, color as string)
    l = CreateObject("roSGNode", "Label")
    l.translation = [x, y] : l.width = w : l.height = 90
    l.font = font : l.color = color : l.text = text : l.wrap = true
    parent.appendChild(l)
end sub

' card: cream panel, coral top bar, big value, small label, optional gauge 0..1
sub mkCard(parent as object, x as integer, y as integer, w as integer, h as integer, heading as string, value as string, subtext as string, gauge as float, accent as string)
    mkRect(parent, x, y, w, h, "0xF5EFE0FF")
    mkRect(parent, x, y, w, 14, accent)
    mkLabel(parent, x + 28, y + 26, w - 56, heading, "font:SmallBoldSystemFont", "0x8A7B5CFF")
    mkLabel(parent, x + 28, y + 62, w - 56, value, "font:LargeBoldSystemFont", "0x14141CFF")
    mkLabel(parent, x + 28, y + h - 78, w - 56, subtext, "font:SmallSystemFont", "0x44445AFF")
    if gauge >= 0
        mkRect(parent, x + 28, y + h - 108, w - 56, 16, "0xDDD3B8FF")
        gw = Int((w - 56) * gauge)
        if gw < 4 then gw = 4
        if gw > w - 56 then gw = w - 56
        mkRect(parent, x + 28, y + h - 108, gw, 16, accent)
    end if
end sub

sub onBoardResult()
    data = ParseJson(m.task.result)
    ' clear previous cards
    while m.board.getChildCount() > 0
        m.board.removeChildIndex(0)
    end while
    if data = invalid or data.cards = invalid
        mkLabel(m.board, 90, 200, 1700, "Could not load board. Is the Mac server running?", "font:LargeSystemFont", "0xFFFFFFFF")
        return
    end if
    ' header: gold star + JARVIS + clock
    star = CreateObject("roSGNode", "Poster")
    star.translation = [80, 36] : star.width = 96 : star.height = 96 : star.uri = "pkg:/images/star.png"
    m.board.appendChild(star)
    mkLabel(m.board, 200, 44, 900, "JARVIS", "font:LargeBoldSystemFont", "0xF5EFE0FF")
    mkLabel(m.board, 200, 118, 900, data.dateLine, "font:MediumSystemFont", "0xB8B8C8FF")
    mkLabel(m.board, 1300, 44, 540, data.clock, "font:LargeBoldSystemFont", "0xFFD166FF")
    mkLabel(m.board, 1300, 118, 540, data.fresh, "font:SmallSystemFont", "0x8FE3A8FF")
    ' cards grid 3 cols x 2 rows
    accents = ["0xFF6B5BFF", "0xFFD166FF", "0x2EC4B6FF", "0xFF6B5BFF", "0x2EC4B6FF", "0xFFD166FF"]
    for i = 0 to data.cards.Count() - 1
        if i > 5 then exit for
        card = data.cards[i]
        col = i mod 3 : row = Int(i / 3)
        x = 80 + col * 600 : y = 210 + row * 370
        gauge = -1.0
        if card.gauge <> invalid then gauge = card.gauge
        mkCard(m.board, x, y, 560, 330, card.heading, card.value, card.subtext, gauge, accents[i])
    end for
end sub

' ---------- text modes (Status) ----------
sub fetchText(path as string, heading as string)
    m.mode = "text"
    hideAll()
    m.title.visible = true : m.title.text = heading
    m.body.visible = true : m.body.text = "Loading from Mac..."
    m.hint.text = "OK = refresh    Back = menu"
    m.pendingPath = path : m.pendingHeading = heading
    runFetch(m.base + path, "onTextResult")
end sub

sub runFetch(url as string, handler as string)
    m.task = CreateObject("roSGNode", "FetchTask")
    m.task.url = url
    m.task.observeField("result", handler)
    m.task.control = "RUN"
end sub

sub onTextResult()
    data = ParseJson(m.task.result)
    if data = invalid or data.lines = invalid
        m.body.text = "Could not load. Is the Mac server running on port 8917?"
        return
    end if
    txt = ""
    for each line in data.lines
        txt = txt + line + Chr(10)
    end for
    m.body.text = txt
end sub

' ---------- Gallery Vote ----------
sub fetchVote()
    m.mode = "vote"
    hideAll()
    m.title.visible = true : m.title.text = "GALLERY VOTE"
    m.caption.visible = true : m.caption.text = "Loading pieces..."
    m.poster.visible = true
    m.hint.text = "Left/Right = piece    Back = menu"
    runFetch(m.base + "/vote.json", "onVoteResult")
end sub

sub onVoteResult()
    data = ParseJson(m.task.result)
    if data = invalid or data.items = invalid or data.items.Count() = 0
        m.caption.text = "Could not load vote queue from Mac."
        return
    end if
    m.voteItems = data.items : m.voteIdx = 0
    showVote()
end sub

sub showVote()
    item = m.voteItems[m.voteIdx]
    m.poster.uri = m.base + item.img
    m.caption.text = Str(m.voteIdx + 1).Trim() + "/" + Str(m.voteItems.Count()).Trim() + "  " + item.name + "   -   " + item.where + " - " + item.method
end sub

' ---------- keys ----------
function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if m.mode = "menu"
        if key = "up" then m.sel = (m.sel + m.modes.Count() - 1) mod m.modes.Count() : showMenu() : return true
        if key = "down" then m.sel = (m.sel + 1) mod m.modes.Count() : showMenu() : return true
        if key = "OK" then openMode() : return true
        return false
    end if
    if key = "back" then showMenu() : return true
    if m.mode = "screen"
        if key = "play" then m.scrollMode = not m.scrollMode : updateScreenHint() : return true
        if key = "options" then m.pulse = 10 : sendControl("rclick") : return true
        if key = "OK" then m.pulse = 10 : sendControl("click") : return true
        if key = "fastforward" then sendControl("scrolldown") : return true
        if key = "rewind" then sendControl("scrollup") : return true
        if key = "instantreplay" or key = "replay" then m.retry = 0 : startScreen() : return true
        if key = "up" or key = "down" or key = "left" or key = "right"
            if m.scrollMode
                sendControl("scroll" + key)
            else
                moveCursor(key)
            end if
            return true
        end if
        return true
    end if
    if m.mode = "board" and key = "OK" then fetchBoard() : return true
    if m.mode = "text" and key = "OK" then fetchText(m.pendingPath, m.pendingHeading) : return true
    if m.mode = "vote" and m.voteItems.Count() > 0
        if key = "right" then m.voteIdx = (m.voteIdx + 1) mod m.voteItems.Count() : showVote() : return true
        if key = "left" then m.voteIdx = (m.voteIdx + m.voteItems.Count() - 1) mod m.voteItems.Count() : showVote() : return true
    end if
    return true
end function

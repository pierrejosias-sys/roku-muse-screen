' Injected at build time by build-channel.sh. Placeholders in source -
' never commit real URLs/token. LAN first (home, full control); remote
' tunnel fallback (hotel/family, watch-only - server has no /control).
function LanBase() as string
    return "http://REPLACE_MAC_IP:8917/REPLACE_TOKEN"
end function
function RemoteBase() as string
    return "https://REPLACE_REMOTE_HOST/REPLACE_TOKEN"
end function
function BaseUrl() as string
    return LanBase()
end function
function StreamUrl() as string
    return BaseUrl() + "/live.m3u8"
end function

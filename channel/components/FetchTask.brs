sub init()
    m.top.functionName = "fetch"
end sub
sub fetch()
    xfer = CreateObject("roUrlTransfer")
    xfer.SetUrl(m.top.url)
    xfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
    port = CreateObject("roMessagePort")
    xfer.SetMessagePort(port)
    timeoutMs = 15000
    if m.top.timeoutMs <> invalid and m.top.timeoutMs > 0 then timeoutMs = m.top.timeoutMs
    if xfer.AsyncGetToString()
        msg = wait(timeoutMs, port)
        if type(msg) = "roUrlEvent" and msg.GetResponseCode() = 200
            m.top.result = msg.GetString()
            return
        end if
    end if
    m.top.result = ""
end sub

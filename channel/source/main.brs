sub Main(args as dynamic)
    screen = CreateObject("roSGScreen")
    port = CreateObject("roMessagePort")
    screen.setMessagePort(port)
    scene = screen.CreateScene("MainScene")
    ' Deep-link / input-launch override: contentId may carry a full stream URL.
    ' Normal launch uses the URL baked in by build-channel.sh (components/Config.brs).
    if args <> invalid and args.contentId <> invalid and args.contentId <> ""
        scene.streamUrlOverride = args.contentId
    end if
    screen.show()
    while true
        msg = wait(0, port)
        if type(msg) = "roSGScreenEvent" and msg.isScreenClosed() then return
    end while
end sub

-- mpv script for ETEA's radio (services/Radio.qml): the title other players see over MPRIS
-- is the song the station says is playing (ICY), and the station's own name while it says
-- nothing. Radio starts mpv with --force-media-title=<station>, which is kept for those gaps.
local station = mp.get_property("force-media-title", "")

mp.observe_property("metadata/by-key/icy-title", "string", function(_, song)
    song = song and song:gsub("^%s+", ""):gsub("%s+$", "") or ""
    -- Some stations send only " - " or their own name between songs
    if song == "" or song == "-" or song == " - " then
        song = station
    end
    mp.set_property("force-media-title", song)
end)

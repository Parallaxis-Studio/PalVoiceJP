-- Use only the DLL in the current mod's Scripts directory.
local function sink()
    local mapfile=assert(package.searchpath('pv_map',package.path))
    local path=assert(mapfile:match('^(.*[/\\])'))..'PalVoiceAudio.dll'
    local function fn(name)
        local func,err=package.loadlib(path,'pv_'..name)
        if not func then error(tostring(err)) end
        return func
    end
    local digits={}
    for i=0,9 do digits[tostring(i)]=fn('d'..i) end
    local begin,add,play,hold=fn('begin'),fn('add'),fn('play'),fn('hold')
    local out={stop=fn('stop'),pause=fn('pause'),resume=fn('resume'),beat=fn('beat')}
    local volume=fn('volume')
    function out.volume(permille)
        assert(math.type(permille)=='integer' and permille>=0 and permille<=1000)
        begin()
        for s in tostring(permille):gmatch('.') do digits[s]() end
        volume()
    end
    function out.play(slots,paused)
        assert(#slots<=64)
        begin()
        for _,id in ipairs(slots) do
            assert(id>0 and id<=9999 and id%1==0)
            for s in tostring(id):gmatch('.') do digits[s]() end
            add()
        end
        if paused then hold() else play() end
    end
    fn('init')()
    out.stop()
    return out
end
return sink

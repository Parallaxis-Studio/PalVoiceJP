local hooks,events,actors,window={},{},{},nil
local function action(s) events[#events+1]=s end
local function expected(s) assert(events[#events]==s,table.concat(events,' ')) end
local function object(t)
    t=t or {};t.IsValid=function() return true end;return t
end
local function array(t)
    t.GetArrayNum=function()return #t end;return t
end
local function text(s)return {ToString=function()return s end} end
local lang,paused='zh-Hans',false
local npc,reported,volumeCalls=0.73,nil,0
local option=object({GetAudioSettings=function()
    return {NPCVoice=npc,PalVoice=0.8,PlayerVoice=0.23,Master=0.92} end})
local dirty
function FindFirstOf(key)assert(key=='PalOptionSubsystem');return option end
local name=nil
local func=object({GetOptionSubsystem=function(_,w) assert(w==window);return option end,GetCurrentLanguage=function()return text(lang)end, IsGamePaused=function()return paused end})
function StaticFindObject()return func end
function FindAllOf()return {window} end
function RegisterLoadMapPreHook(f) OnMap=f end
function NotifyOnNewObject(_,f) OnNew=f end
function RegisterHook(n,f,post)
if n=='/Script/Pal.PalOptionSubsystem:SetAudioSettings' then dirty=post end
hooks[n:match(':([%w_]+)$')]=f end
function LoopInGameThreadWithDelay(_,f) tick=f end
local visible=true
local function widget()
    local label=object({GetText=function()return text(name or '')end})
    return object({IsRegisteredText=true,GetAddress=function()return 1 end,IsVisible=function()return visible end,
        WBP_Talk=object({IsVisible=function()return visible end,Text_TalkerName=label}),DisplayTextIndex=0,CurrentDIsplaySplittedTextIndex=0})
end
local cfg=require('pv_config');cfg.log=false
package.loaded.pv_audio=function()return {
    volume=function(gain) reported=gain;volumeCalls=volumeCalls+1 end,
    stop=function()action('stop')end,play=function(a,p)action((p and 'hold' or 'play')..a[1])end,
    pause=function()action('pause')end,resume=function()action('resume')end,beat=function()end} end
dofile('main.lua')
tick()
local function hook(key) hooks[key]({get=function()return window end}) end
local function display(k,r)
    window=widget()
    window.DisplayTextIdList=array({text(k:upper())})
    window.PageParagraphNumbers=array(r.zhp)
    window.SplittedTextArray=array(r.zh)
    for s,a in pairs(db.names)do if a==r.actor then name=s;break end end
    OnNew();hook('SetTextList');tick()
end
for k,r in pairs(db.ids) do
    if r.zh[1]>0 and r.zh[2] and r.zh[2]>0 then
        actors[r.actor]=true
        display(k,r);expected('play'..r.zh[1])
        local n=#events
        hook('SkipText');tick();tick();assert(#events==n)
        window.CurrentDIsplaySplittedTextIndex=1;hook('SetupNextSplittedText');tick()
        assert(events[#events-1]=='stop');expected('play'..r.zh[2])
        paused=true;tick();expected('pause');paused=false;tick();expected('resume')
        visible=false;tick();expected('stop');visible=true;tick();expected('play'..r.zh[2])
        window.IsRegisteredText=false;tick();expected('stop')
        display(k,r);expected('play'..r.zh[1])
        hook('BP_OnDeactivated');tick();expected('stop')
        display(k,r);expected('play'..r.zh[1])
        hook('SetTextList');tick();expected('play'..r.zh[1]);assert(events[#events-1]=='stop')
        window.DisplayTextIdList[1]=text('not-a-real-id');tick();expected('stop')
        paused=true;display(k,r);expected('hold'..r.zh[1]);paused=false;tick()
        cfg.muted[r.actor]=true;tick();expected('stop');cfg.muted[r.actor]=nil
        display(k,r);OnMap();window=nil;tick();expected('stop')
    end
end
assert(reported==730 and volumeCalls==1)
local seen=0;for _ in pairs(actors)do seen=seen+1 end;assert(seen==5 and actors.SnowBoss)
for k,r in pairs(db.ids) do
    if r.zh[1]>0 then
        display(k,r)
        local n=#events
        npc=0;dirty();tick();assert(reported==0 and #events==n)
        npc=0.333;for i=1,5 do tick() end
        assert(reported==333 and #events==n)
        paused=true;tick();expected('pause')
        npc=1;dirty();tick();assert(reported==1000)
        paused=false;tick();expected('resume')
        npc=nil;dirty();tick();assert(reported==1000)
        npc=0.15;OnMap();window=nil;dirty();tick();assert(reported==150)
        npc=0;display(k,r);assert(reported==0)
        npc=0.6;dirty();tick();assert(reported==600)
        break
    end
end
print('PASS mock PalOptionSubsystem NPCVoice: first read, polling, applied settings, mute/resume, fallback, missing field, no restart')
local conflict
for k,r in pairs(db.ids) do
    if r.zh[1]>0 then
        display(k,r)
        for s,actor in pairs(db.names)do if actor~=r.actor then name=s;break end end
        tick();expected('stop')
        name='';tick();expected('play'..r.zh[1])
        cfg.strictSpeaker=true;tick();expected('stop');cfg.strictSpeaker=false
        display(k,r);window.DisplayTextIndex=-1;tick();expected('stop')
        display(k,r);hook('Destruct');tick();expected('stop')
        break
    end
end
assert(#events>100)

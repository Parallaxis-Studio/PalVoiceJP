-- PalVoiceJP / Steam 27199634. Read-only UE4SS 4.0 adapter.
local function start()
    local cfg=require('pv_config')
    if not cfg.enabled then print('[PalVoice] disabled\n');return end
    local db=require('pv_map')
    local sink=require('pv_audio')()
    local function log(s) if cfg.log then print('[PalVoice] '..s..'\n') end end
    local core=require('pv_core').new(db,sink,cfg,log)
    local class='WBP_TalkWindow_C'
    local full='/Game/Pal/Blueprint/UI/TalkWindow/WBP_TalkWindow.'..class
    local window,epoch,scan,blocked=nil,0,0,false
    local registered=false
    local lastNotice=nil
    local function notice(msg)
        if msg~=lastNotice then log(msg);lastNotice=msg end
    end
    local function valid(o) return o and o:IsValid() end
    -- WBP_Sound_Settings converts NPCVoice * 100 for display; the subsystem
    -- already returns 0..1. Only read on the game thread, never set options.
    local option,utility,lastGain,failed,untilRead
    local function readNPC(instance)
        if not valid(instance) then return nil end
        local settings=instance:GetAudioSettings()
        local gain=settings.NPCVoice
        if type(gain)=='number' and gain==gain and gain>=0 and gain<=1.00001 then
            return math.min(1000,math.floor(gain*1000+0.5))
        end
    end
    local function locateOption(context)
        if not valid(utility) then utility=StaticFindObject('/Script/Pal.Default__PalUtility') end
        if valid(utility) and valid(context) then return utility:GetOptionSubsystem(context) end
    end
    local function updateNPC(context,force)
        if not force and untilRead and untilRead>0 then untilRead=untilRead-1;return end
        untilRead=math.ceil(100/cfg.intervalMs)-1
        local ok,gain=pcall(readNPC,option)
        if not ok or not gain then
            local found,obj=pcall(locateOption,context)
            option=found and obj or nil
            ok,gain=pcall(readNPC,option)
        end
        if not ok or not gain then
            local found,obj=pcall(FindFirstOf,'PalOptionSubsystem')
            option=found and obj or nil
            ok,gain=pcall(readNPC,option)
        end
        if not ok or not gain then
            untilRead=math.ceil(1500/cfg.intervalMs)-1
            if not failed then log('NPCVoice unavailable; retained permille='..tostring(lastGain or 1000)) end
            failed=true
            return
        end
        if gain~=lastGain or failed then
            sink.volume(gain)
            log(('NPCVoice=%.1f%%'):format(gain/10))
            lastGain=gain
        end
        failed=false
    end
    local function reset(why)
        core:close(why);window=nil;epoch=epoch+1;blocked=false;scan=0
    end
    local function asString(v)
        if type(v)=='string' then return v end
        return v:ToString()
    end
    local function name(w)
        local label=w.WBP_Talk.Text_TalkerName
        if not valid(label) then return nil end
        local ok,text=pcall(function() return asString(label:GetText()) end)
        if not ok then text=asString(label.Text) end
        return db.names[text]
    end
    local function locate()
        local found=FindAllOf(class) or {}
        for _,obj in ipairs(found) do
            if valid(obj) and obj:IsVisible() and obj.IsRegisteredText and valid(obj.WBP_Talk) then
                return obj
            end
        end
    end
    local intl,statics
    local function language()
        if not valid(intl) then intl=StaticFindObject('/Script/Engine.Default__KismetInternationalizationLibrary') end
        if valid(intl) then return asString(intl:GetCurrentLanguage()) end
        return 'unknown'
    end
    local function paused(w)
        if not valid(statics) then statics=StaticFindObject('/Script/Engine.Default__GameplayStatics') end
        if not valid(statics) then error('GameplayStatics unavailable') end
        return statics:IsGamePaused(w)==true
    end
    local lang='unknown'
    local function observe(w)
        if not valid(w) or blocked or not w.IsRegisteredText or not w:IsVisible() then return nil end
        if not valid(w.WBP_Talk) or not w.WBP_Talk:IsVisible() then return nil end
        local row,page=w.DisplayTextIndex,w.CurrentDIsplaySplittedTextIndex
        local ids=w.DisplayTextIdList
        if not row or row<0 or row>=ids:GetArrayNum() then return nil end
        local id=asString(ids[row+1])
        if not db.ids[id:lower()] then
            if #id<160 and id:match('^[%w_]+$') then notice('unmapped id='..id) end
            return nil
        end
        local paras=w.PageParagraphNumbers
        local n=paras:GetArrayNum()
        if n<1 or n>256 or not page or page<0 or page>=n or w.SplittedTextArray:GetArrayNum()~=n then
            notice('waiting_layout id='..id..' count='..n);return nil
        end
        local layout={}
        for i=1,n do
            local num=paras[i]
            if type(num)~='number' or num<1 or num>(layout[i-1] or 0)+1 or num<(layout[i-1] or 1) then return nil end
            layout[i]=num
        end
        local ok,actor=pcall(name,w)
        if not ok then actor=nil end
        if actor and actor~=db.ids[id:lower()].actor then notice('speaker_conflict id='..id..' actor='..actor)
        elseif not actor and cfg.strictSpeaker then notice('speaker_unknown id='..id)
        else lastNotice=nil end
        if not core.active then
            local known,l=pcall(language)
            lang=known and l or 'unknown'
        end
        return {window=w:GetAddress(),epoch=epoch,id=id,actor=actor,lang=lang,paragraphs=layout,
                index=row,page=page,paused=paused(w)}
    end
    -- Read the final widget fields on the next game-thread tick, independently of
    -- whether this engine dispatches a Blueprint hook before or after its body.
    local function event(method,ctx)
        local w=ctx:get()
        if not valid(w) then return end
        local owns=not valid(window) or w:GetAddress()==window:GetAddress()
        if method=='Destruct' or method=='BP_OnDeactivated' then
            if owns then core:close(method);blocked=true;window=w end
        elseif method=='SetTextList' then
            core:close(method);epoch=epoch+1;blocked=false;window=w
        elseif method=='SetupNextText' or method=='SetupNextSplittedText' then
            if not owns then reset('other_window') end
            window=w;blocked=false
        elseif method=='OnInitialized' then scan=0
        end
        log('hook '..method)
    end

    local function hooks()
        if registered or not valid(StaticFindObject(full)) then return end
        registered=true
        for _,method in ipairs({'SetTextList','SetupNextText','SetupNextSplittedText','BP_OnDeactivated',
          'Destruct','OnInitialized','SetTalkerName','ProgressText','SkipText','SetHide','ShowChoice'}) do
            local ok=pcall(RegisterHook,full..':'..method,function(ctx)
                local success=pcall(event,method,ctx)
                if not success then scan=0 end
            end)
            log('attach '..method..'='..tostring(ok))
        end
    end
    -- The post hook is just a wake-up. Never retain hook parameters or
    -- change the game's return value. Poll during speech even without it.
    local settingsDirty=false
    local setHook=pcall(RegisterHook,'/Script/Pal.PalOptionSubsystem:SetAudioSettings',
        function() end,function() settingsDirty=true end)
    local function tick()
        if scan<=0 then
            scan=math.ceil(1200/cfg.intervalMs)
            if not registered then
                local result=pcall(hooks)
                if not result then notice('attach_unavailable, polling') end
            end
            if not valid(window) or blocked or not window.IsRegisteredText or not window:IsVisible() then
                local obj=locate()
                if obj and (not blocked or not valid(window) or window:GetAddress()~=obj:GetAddress()) then
                    window=obj;blocked=false
                end
            end
        end
        scan=scan-1
        local frame=valid(window) and observe(window) or nil
        if frame or settingsDirty then
            updateNPC(window,settingsDirty or (frame and not core.active))
            settingsDirty=false
        end
        core:frame(frame)
        if not valid(window) then window=nil end
    end
    local errors=0
    local notified=pcall(NotifyOnNewObject,full,function() scan=0 end)
    local mapok=pcall(RegisterLoadMapPreHook,function()
        reset('map');intl=nil;statics=nil;option=nil;utility=nil;untilRead=0;log('load_map')
    end)
    local function safeTick()
        local ok,err=pcall(tick)
        if not ok then
            core:close('read_error')
            errors=errors+1
            if errors<=4 or errors%400==0 then log('read_error '..tostring(err)) end
        end
    end
    LoopInGameThreadWithDelay(cfg.intervalMs,safeTick)
    log('ready build='..db.build..' mapHook='..tostring(mapok)..' createNotify='..tostring(notified)..' NPCVoiceHook='..tostring(setHook))
end
local ready,err=pcall(start)
if not ready then print('[PalVoice] disabled: '..tostring(err)..'\n') end

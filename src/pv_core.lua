-- Pure page routing. No subtitle text or assumed dialogue sequence.
local M={}
local function same(a,b)
    if not a or #a~=#b then return false end
    for i=1,#b do if a[i]~=b[i] then return false end end
    return true
end
local function chinese(lang)
    lang=lang:lower():gsub('_','-')
    return lang=='zh' or lang:sub(1,3)=='zh-'
end
-- Partition complete source clips between the displayed pages, never duplicate
-- a clip. Use paragraph boundaries when they correspond, even with auto-wrap.
function M.route(r,lang,paragraphs,page)
    local n=#paragraphs
    if n<1 or page<0 or page>=n then return {},'invalid' end
    local function direct(arr)
        local slot=arr[page+1]
        return slot==0 and {} or {slot}
    end
    local zh=chinese(lang)
    if zh and same(paragraphs,r.zhp) then return direct(r.zh),'zh' end
    if same(paragraphs,r.jap) then return direct(r.ja),'ja' end
    if same(paragraphs,r.zhp) then return direct(r.zh),'zh' end
    local src,para=r.ja,r.jap
    if zh then src,para=r.zh,r.zhp end
    local lo,hi,first,last,mode=1,n,1,#src,'id-partition'
    if paragraphs[n]==para[#para] and paragraphs[1]==1 then
        local p=paragraphs[page+1]
        lo,hi=page+1,page+1
        while lo>1 and paragraphs[lo-1]==p do lo=lo-1 end
        while hi<n and paragraphs[hi+1]==p do hi=hi+1 end
        while first<=last and para[first]<p do first=first+1 end
        while last>=first and para[last]>p do last=last-1 end
        mode='paragraph-partition'
    end
    local function bound(t) return first+math.ceil(t*(last-first+1)/(hi-lo+1)) end
    local slots={}
    for j=bound(page+1-lo),bound(page+2-lo)-1 do
        if src[j] and src[j]>0 then slots[#slots+1]=src[j] end
    end
    return slots,mode
end
function M.new(db,sink,cfg,log)
    local self={active=nil,paused=false}
    function self:close(reason)
        if self.active then sink.stop();log('stop reason='..reason) end
        self.active=nil;self.paused=false
    end
    function self:frame(e)
        if not e then self:close('closed');return end
        local id=e.id:lower()
        local r=db.ids[id]
        if not r or cfg.muted[r.actor] or (e.actor and e.actor~=r.actor) or
           (cfg.strictSpeaker and not e.actor) then
            self:close('unmapped_or_speaker')
            return
        end
        local key=table.concat({e.window,e.epoch,id,e.index,e.page,e.lang,table.concat(e.paragraphs,',')},'|')
        if self.active~=key then
            self:close('switch')
            local slots,mode=M.route(r,e.lang,e.paragraphs,e.page)
            self.active=key
            self.paused=e.paused
            log(('page id=%s actor=%s via=%s lang=%s index=%d page=%d/%d para=%d mode=%s slots=%s'):format(
                id,r.actor,e.actor and 'name+id' or 'unique-id',e.lang,e.index,e.page,#e.paragraphs,
                e.paragraphs[e.page+1] or -1,mode,table.concat(slots,',')))
            if #slots>0 then sink.play(slots,e.paused) else sink.stop() end
        elseif e.paused~=self.paused then
            self.paused=e.paused
            if e.paused then sink.pause() else sink.resume() end
            log(e.paused and 'pause' or 'resume')
        end
        sink.beat()
    end
    return self
end
return M

-- Runtime coverage gates; these are not a substitute for linguistic review.
local root = (arg and arg[1]) or "."
local ns = {db={language="en"},locale="enUS"}
local function load(name) assert(loadfile(root.."/QuestLore/"..name))("QuestLore",ns) end
load("Text.lua");load("Locale.lua");load("Stories.lua")
load("Narratives.lua");load("Origins_Stories.lua")
for _,lang in ipairs({"fr","de","pt","pl","ru"}) do load("Narratives_"..lang..".lua") end
load("Origins.lua");load("Model.lua");load("History.lua")
local function count(t) local n=0;for _ in pairs(t) do n=n+1 end;return n end
assert(count(ns.Narratives)==5259)
for _,lang in ipairs({"fr","de","pt","pl","ru"}) do
    local bank=assert(ns.NarrativeTranslations[lang],"missing language "..lang)
    local origins=assert(ns.OriginTranslations[lang],"missing introductions "..lang)
    assert(count(bank)==5259 and count(origins)==90,"translation coverage "..lang)
    ns.db.language=lang
    for id,original in pairs(ns.Narratives) do
        local text=assert(bank[id],"missing quest "..id..lang)
        assert(type(text)=="string" and text:find("%S"),"nonempty translated text")
        assert(text~=original.en,"English fallback is not a completed translation: "..id..lang)
        assert(not text:find("ZXQ") and not text:find("<unk>") and not text:find("__P%d"),"unresolved marker "..id..lang)
        local model=ns.Model.Build({id=id,title="Client title"},lang)
        assert(model.body==text and model.language==lang and not model.translationFallback,"selected bank "..id..lang)
        assert(model.title=="Client title","translated bank preserves client title "..id..lang)
    end
    for key,original in pairs(ns.OriginStories.en) do
        local text=assert(origins[key],"missing introduction "..key..lang)
        assert(type(text)=="string" and text:find("%S") and text~=original,"translated introduction "..key..lang)
        assert(not text:find("ZXQ") and not text:find("<unk>"),"unresolved introduction marker")
    end
    local history=ns.History.New({{key="quest:363",id=363,title="Old",body="Old",kind="story",source=""}})
    assert(history.entries[1].body==bank[363] and history.entries[1].description==nil,"translated summary archive")
    local localizedHistory=ns.History.New({{key="quest:363",id=363,title="Old English title",gameTitle="Titre localisé",body="Old",kind="story",source=""}})
    assert(localizedHistory.entries[1].title=="Titre localisé" and localizedHistory.entries[1].body==bank[363],"archive preserves localized game title while translating narrative")
    local intro=ns.Origins.Build({race="Scourge",class="PRIEST",faction="Horde"})
    assert(intro.language==lang and intro.body==origins["Scourge:PRIEST"],"translated origin selection")
end
print("PASS: 26,295 translated quest summaries and 450 introductions; exhaustive selection, no empty/English fallback/sentinel, localized client titles and summary-only history")

-- Lua 5.1 has no UTF-8 library. Validate the decoded value so escaping
-- cannot hide invalid bytes or unexpected script. Allow Hangul, printable
-- ASCII (including English names), and the corpus's typographic quotes.
local function hasValidHangul(text, extendedPunctuation)
    local index, hangul = 1, false
    while index <= #text do
        local first = text:byte(index)
        local size, value, minimum
        if first < 128 then size, value, minimum = 1, first, 0
        elseif first >= 194 and first <= 223 then size, value, minimum = 2, first - 192, 128
        elseif first >= 224 and first <= 239 then size, value, minimum = 3, first - 224, 2048
        elseif first >= 240 and first <= 244 then size, value, minimum = 4, first - 240, 65536
        else return false end
        for offset = 1, size - 1 do
            local byte = text:byte(index + offset)
            if not byte or byte < 128 or byte > 191 then return false end
            value = value * 64 + byte - 128
        end
        if value < minimum or value > 0x10FFFF or (value >= 0xD800 and value <= 0xDFFF) then return false end
        if value >= 0xAC00 and value <= 0xD7A3 then
            hangul = true
        elseif not ((value >= 0x20 and value <= 0x7E) or value == 0x2018 or value == 0x2019
            or value == 0x201C or value == 0x201D or value == 0x300C or value == 0x300D
            or (extendedPunctuation and (value == 10 or value == 0x00B7 or value == 0x2013 or value == 0x2014 or value == 0x2026))) then
            return false
        end
        index = index + size
    end
    return hangul
end

local function assertKoreanBank(bank, base)
    assert(type(bank)=="table", "missing Korean quest bank")
    assert(count(bank)==count(base), "Korean quest bank count differs from source")
    for id,original in pairs(base) do
        local text=bank[id]
        assert(type(text)=="string" and text:find("%S") and text~=original.en, "missing or untranslated Korean quest "..id)
        assert(hasValidHangul(text), "invalid UTF-8, unexpected character or no Hangul syllable in Korean quest "..id)
        assert(not text:find("ZXQ") and not text:find("<unk>") and not text:find("__P%d"), "unresolved Korean marker in quest "..id)
    end
end

local function assertKoreanAssignments(file, base)
    local previous, rows = 0, 0
    for line in file:lines() do
        if line~="" and not line:find("^%-%-") and line~="local _, ns = ..."
            and line~="ns.NarrativeTranslations = ns.NarrativeTranslations or {}"
            and line~="ns.NarrativeTranslations.ko = {}" then
            local key, body=line:match('^ns%.NarrativeTranslations%.ko%[(%d+)%] = "(.*)"$')
            local id=tonumber(key)
            assert(id and base[id] and id>previous and not body:gsub("\\.", ""):find('"', 1, true),
                "malformed, unknown, duplicate or unordered Korean row: "..line)
            previous, rows=id, rows+1
        end
    end
    assert(rows==count(base), "Korean assignment count differs from source")
end

local function assertKoreanRowOrder(path, base)
    local file=assert(io.open(path, "r"), "missing Korean quest bank file: "..path)
    local ok, failure=pcall(assertKoreanAssignments, file, base)
    file:close()
    assert(ok, failure)
end

local fixture={[1]={en="A quest."}}
assert(pcall(assertKoreanBank, {[1]="멀록을 찾아간다."}, fixture))
local namedFixture={[7627]={en="Gorzeeki builds the wheel for Xoroth."}}
for _,fragment in ipairs({"그로зеeki", "고ولاش", "피न", "인스트ิน"}) do
    local text=fragment.." 뒤에 Gorzeeki와 Xoroth가 나옵니다."
    assert(not pcall(assertKoreanBank, {[7627]=text}, namedFixture), "mixed-script Korean fixture passed: "..fragment)
end
for _,bad in ipairs({{}, {[2]="멀록"}, {[1]="멀록", [2]="멀록"},
    {[1]=""}, {[1]="A quest."}, {[1]="Arugal"}, {[1]="멀록 ZXQ"},
    {[1]="멀록 <unk>"}, {[1]="멀록 __P0"}, {[1]="멀록\192\175"},
    {[1]="멀록\237\160\128"}, {[1]="멀록\244\144\128\128"},
    {[1]="멀록\226!"}, {[1]="멀록\226"}, {[1]="멀록\224\128\175"}}) do
    assert(not pcall(assertKoreanBank, bad, fixture), "invalid Korean fixture passed")
end
local duplicate=assert(io.tmpfile())
assert(duplicate:write('ns.NarrativeTranslations.ko[1] = "멀록"\n'))
assert(duplicate:seek("set"))
assert(pcall(assertKoreanAssignments, duplicate, fixture), "valid Korean assignment failed")
assert(duplicate:seek("end"))
assert(duplicate:write('ns.NarrativeTranslations.ko[1] = "다른 멀록"\n'))
assert(duplicate:seek("set"))
local duplicateOK=pcall(assertKoreanAssignments, duplicate, fixture)
duplicate:close()
assert(not duplicateOK, "duplicate Korean assignment passed")

assertKoreanRowOrder(root.."/QuestLore/Narratives_ko.lua", ns.Narratives)
load("Narratives_ko.lua")
local korean=ns.NarrativeTranslations.ko
assertKoreanBank(korean, ns.Narratives)
assert(korean[10]:match("^Scrimshank는[^.]+사라졌습니다%.") and korean[10]:find("Fizzledowser는", 1, true),
    "Korean quest 10: Scrimshank is the missing surveyor")
assert(korean[2781]:find("유목민 지도자", 1, true) and korean[2781]:find("그의 목에 현상금을 걸고", 1, true),
    "Korean quest 2781: the company puts a bounty on the nomad leader's head")
assert(korean[7884]:find("거북 비늘 다리보호구가 필요합니다", 1, true),
    "Korean quest 7884: Chronos needs turtlescale leggings")
-- Keep the actor, handoff destination and item explicit in these parallel summaries.
assert(korean[7627]:find("바퀴는 소환진의", 1, true), "Korean quest 7627: the wheel contains the summoning energy")
for _,id in ipairs({7905,7926}) do
    assert(korean[id]:find("홍보용 교환권을", 1, true) and korean[id]:find("장터 안에 있는 Gelvas Grimgate에게", 1, true),
        "Korean quest "..id..": bring the voucher to Gelvas Grimgate inside the fair")
end
for _,id in ipairs({7907,7927,7928,7929}) do
    assert(korean[id]:find("Darkmoon Faire에 카드 한 벌을 가져오라는", 1, true),
        "Korean quest "..id..": bring the complete deck, not the ninth card")
end
ns.db.language="ko"
for id,body in pairs(ns.NarrativeTranslations.ko) do
    local model=ns.Model.Build({id=id,title="클라이언트 제목"})
    assert(model.kind=="story" and model.body==body and model.language=="ko" and model.requestedLanguage=="ko" and not model.translationFallback,"Korean selected bank: "..id)
    assert(model.title=="클라이언트 제목","Korean summary preserves client title: "..id)
end
load("Origins_ko.lua")
local intros=assert(ns.OriginTranslations.ko,"missing Korean introductions")
assert(count(intros)==count(ns.OriginStories.en),"Korean introduction count matches English")
for key,english in pairs(ns.OriginStories.en) do
    local body=intros[key]
    assert(type(body)=="string" and body~=english and hasValidHangul(body),"valid Korean introduction: "..key)
    local culture,class=key:match("^(.*):([^:]+)$")
    local race,faction=culture:match("^([^:]+):([^:]+)$")
    local intro=ns.Origins.Build({race=race or culture,class=class,faction=faction})
    assert(intro.language=="ko" and intro.requestedLanguage=="ko" and not intro.translationFallback
        and intro.body==body,"Korean introduction selected: "..key)
end
local intro=ns.Origins.Build({race="Gnome",class="WARLOCK",faction="Alliance"})
assert(intro.body:find("Gnomeregan",1,true) and intro.body:find("흑마법사",1,true),
    "Gnome Warlock introduction preserves its place and class")
intros["Gnome:WARLOCK"]=nil
local fallback=ns.Origins.Build({race="Gnome",class="WARLOCK",faction="Alliance"})
assert(fallback.language=="en" and fallback.requestedLanguage=="ko" and fallback.translationFallback
    and fallback.body==ns.OriginStories.en["Gnome:WARLOCK"],"future missing Korean introduction still falls back to English")
print("PASS: 5,259 Korean quest summaries and 90 introductions; exact coverage, UTF-8/Hangul, selection and fallback")

load("Encyclopedia_Data.lua");load("Encyclopedia_ko.lua")
assert(count(ns.EncyclopediaData)==2163,"Korean encyclopedia covers the entire catalogue")
for id,entry in pairs(ns.EncyclopediaData) do
    local body=entry.ko and entry.ko.body
    assert(type(body)=="string" and body~=entry.en.body and hasValidHangul(body,true),"valid Korean encyclopedia article: "..id)
    local _,sourceBreaks=entry.en.body:gsub("\n","")
    local _,translatedBreaks=body:gsub("\n","")
    assert(translatedBreaks==sourceBreaks,"Korean article retains source paragraph breaks: "..id)
    assert(not body:find("ZXQ",1,true) and not body:find("<unk>",1,true) and not body:find("__P%d"),"unresolved Korean article marker: "..id)
end
for _,case in ipairs({
    {"npc:alamar-grimm","흑마법사","무기들을 가르치"},
    {"npc:abominable-greench","노움","녹색 인형"},
    {"npc:danitha-morr","성기사","파일드인"},
    {"npc:hogger","놀","녹룬"},
}) do
    local body=ns.EncyclopediaData[case[1]].ko.body
    assert(body:find(case[2],1,true) and not body:find(case[3],1,true),"Korean article preserves its subject: "..case[1])
end
load("ReleaseNotes.lua")
local function assertKoreanNotes(notes)
    assert(type(notes.ko)=="string" and notes.ko~=notes.en and hasValidHangul(notes.ko,true),"valid Korean release notes")
end
assertKoreanNotes(ns.ReleaseNotes.notes)
for _,release in ipairs(ns.ReleaseNotes.history) do assertKoreanNotes(release.notes) end
print("PASS: Korean encyclopedia bodies and installed release archive; UTF-8/Hangul and no English fallback")

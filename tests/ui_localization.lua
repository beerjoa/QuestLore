-- Behavioral coverage for native-language UI independently of narrative banks.
return function(env)
    local originalGetLocale=GetLocale
    for _, pair in ipairs({{"esMX","es"},{"esES","es"},{"enUS","en"},{"enGB","en"},
        {"frFR","fr"},{"deDE","de"},{"ptBR","pt"},{"ptPT","pt"},{"plPL","pl"},{"ruRU","ru"},{"koKR","ko"},{"jaJP","en"}}) do
        GetLocale=function() return pair[1] end
        local ns=env.login({language="auto",attachToTracker=false,followPolestar=false,followRestedXP=false})
        assert(ns.Locale.GetUI()==pair[2],"native UI detection "..pair[1])
        assert(ns.Locale.Get()==(pair[2]=="es" and "es" or "en"),"automatic narrative policy preserved")
        assert(ns.db.uiLanguage=="auto","automatic interface choice persisted")
        assert(ns.Options.value:GetText()==ns.L("Tamaño del texto: ",pair[2])..ns.db.fontSize,"options localized at login")
    end
    GetLocale=originalGetLocale
    local ns=env.login({language="en",uiLanguage="auto",attachToTracker=false,followPolestar=false,followRestedXP=false})
    env.tick(0.2)
    ns.QueueRefresh=function() end
    ns.API.isActive=function(id) return id==12 end
    ns.API.ReadOriginal=function(id)
        return {id=id,title="Título del cliente",description="Texto original en español.",objectives="Objetivos originales."}
    end
    local model=ns.Model.Build({id=12,title="Título del cliente"},"en")
    ns.Window.frame:SetSize(320,500)
    ns.Window:Render(model)
    local originalBody=model.body
    local originalSize=ns.db.fontSize
    -- Simulate native button font strings, including wrapping at narrow widths.
    for _,button in ipairs({ns.Options.reset,ns.Options.historyButton}) do
        local font=button:CreateFontString(nil,"OVERLAY","GameFontNormal")
        button.GetFontString=function(self) font:SetText(self:GetText());return font end
    end
    local savedHistory=ns.History.New({model})
    local historyCount=#ns.history.entries
    local header={es="Lore",en="Lore",fr="Histoire",de="Hintergrund",pt="História",pl="Lore",ru="История",ko="세계관"}
    local show={es="Mostrar el relato",en="Show story",fr="Afficher le récit",de="Geschichte anzeigen",pt="Mostrar história",pl="Pokaż opowieść",ru="Показать историю",ko="이야기 표시"}
    for _, language in ipairs({"es","en","fr","de","pt","pl","ru","ko"}) do
        for _, choice in ipairs(ns.Options.uiLanguageChoices) do
            if choice.language==language then choice.scripts.OnClick(choice) end
        end
        assert(ns.Locale.GetUI()==language and ns.db.uiLanguage==language,"interface choice applied")
        assert(ns.db.language=="en" and ns.Locale.Get()=="en","interface change preserves summary choice")
        assert(ns.Window.headerLabel:GetText()==header[language],"tracker header localized")
        assert(ns.Window.body:GetText()==originalBody,"interface switch preserves English narrative")
        assert(savedHistory.entries[1].body==originalBody and #ns.history.entries==historyCount,"interface switch preserves archive")
        assert(ns.db.fontSize==originalSize,"interface change preserves font preference")
        assert(BINDING_HEADER_QUESTLORE=="QuestLore" and BINDING_NAME_QUESTLORE_TOGGLE==show[language],"bindings localized")
        assert(BINDING_NAME_QUESTLORE_HISTORY==ns.L("Abrir el historial"),"history binding localized")
        assert(ns.Options.historyCategory.name=="QuestLore · "..ns.L("Historial"),"registered archive category renamed")
        assert(ns.Model.Build(nil,"en").title==ns.L("Selecciona una misión"),"empty-state UI independent of summary")
        assert(ns.Model.Build({id=999999,loading=true},"en").body==ns.L("Cargando el relato de la misión…"),"loading UI independent of summary")
        assert(ns.Window.fullTextButton:GetText()==ns.L("Leer texto completo"),"full-text action localized")
        ns.FullText:Open(12)
        assert(ns.FullText.title:GetText()=="Título del cliente" and ns.FullText.body:GetText():find("Texto original en español.",1,true),"original reader remains client-language text")
        ns.FullText.close.scripts.OnEnter(ns.FullText.close)
        assert(GameTooltip:GetText()==ns.L("Cerrar"),"reader close tooltip localized")
        ns.FullText.grip.scripts.OnEnter(ns.FullText.grip)
        assert(GameTooltip:GetText()==ns.L("Arrastra para cambiar el tamaño"),"reader resize tooltip localized")
        ns.FullText:Close()
        ns.Window.minimize.scripts.OnEnter(ns.Window.minimize)
        assert(GameTooltip:GetText()==ns.L("Minimizar ventana"),"minimize tooltip localized")
        for _, width in ipairs({320,600}) do
            ns.Options.panel:SetWidth(width);ns.Options:Layout()
            for _, group in ipairs({ns.Options.uiLanguageChoices,ns.Options.languageChoices}) do
                for i=1,#group-1 do
                    assert(-group[i+1].point[3]>=-group[i].point[3]+group[i].label:GetStringHeight()+4,"wrapped language labels do not overlap")
                end
            end
            assert(ns.Options.content:GetHeight()>-ns.Options.historyButton.point[3],"options scroller reaches last action")
            assert(ns.Options.reset:GetHeight()>=ns.Options.reset:GetFontString():GetStringHeight()+12,"translated reset button fits its label")
        end
        for _, choice in ipairs(ns.Options.uiLanguageChoices) do assert(choice.checked==(choice.language==language),"only UI selection checked") end
    end
    ns.Locale.SetUI("de")
    ns.Window.frame:SetSize(200,500);ns.Window:Layout()
    assert(ns.Window.FOOTER_HEIGHT>30 and ns.Window.FOOTER_HEIGHT>=ns.Window.fullTextButton.label:GetStringHeight()+8,"wrapped full-text action reserves its entire footer")
    ns.Locale.SetUI("pt")
    local oldUI=ns.db.uiLanguage
    ns.Locale.SetUI("invalid")
    assert(ns.db.uiLanguage==oldUI,"invalid UI preference ignored")
    local reloaded=env.login(ns.db)
    assert(reloaded.Locale.GetUI()=="pt" and reloaded.Locale.Get()=="en","per-character independent languages survive login")
    local migrated=env.login({language="de",attachToTracker=false,followPolestar=false,followRestedXP=false})
    assert(migrated.db.uiLanguage=="de","previous explicit interface preference preserved on upgrade")
    local repaired=env.login({uiLanguage="invalid",language="auto",attachToTracker=false,followPolestar=false,followRestedXP=false})
    assert(repaired.db.uiLanguage=="auto","invalid persisted UI preference repaired")
    GetLocale=function() return "koKR" end
    local korean=env.login({language="en",uiLanguage="en",visible=false,attachToTracker=false,followPolestar=false,followRestedXP=false})
    local function choice(choices,language)
        for _, button in ipairs(choices) do
            if button.language==language then return button end
        end
        error("missing language choice: "..language)
    end
    local options=korean.Options
    local storyKO=choice(options.languageChoices,"ko")
    local interfaceKO=choice(options.uiLanguageChoices,"ko")
    assert(storyKO.label:GetText()=="한국어 (베타)" and interfaceKO.label:GetText()=="한국어","Korean choices use distinct native captions")
    local title,description="클라이언트 제목","게임 클라이언트의 원본 설명입니다."
    for _, id in ipairs({363,364}) do
        korean.history:Record(korean.Model.Build({id=id,title=title},"en"))
    end
    options:OpenHistory();options.historyPanel:Show();options.historyPanel:SetWidth(320)
    local count=#korean.history.entries
    assert(not korean.db.visible and options.historyByKey["quest:363"].body:GetText()==korean.Narratives[363].en,"archive starts in English while tracker is hidden")
    storyKO.scripts.OnClick(storyKO)
    assert(korean.Locale.GetUI()=="en" and korean.Locale.Get()=="ko","Korean story leaves English UI selected")
    local row=options.historyByKey["quest:363"]
    assert(row.title:GetText()==title and row.body:GetText()==korean.NarrativeTranslations.ko[363],"hidden tracker does not delay Korean archive")
    local function linksDeathknell(spans, language)
        for _, span in ipairs(spans) do
            if span.id=="place:deathknell" and span.language==language then return true end
        end
        return false
    end
    assert(linksDeathknell(row.spans,"ko"),"Korean archive has Korean encyclopedia links while interface is English")
    assert(#korean.history.entries==count,"Korean relocalization does not add history rows")
    local lastBottom=0
    for _, historyRow in ipairs(options.historyRows) do
        assert(historyRow.y>=lastBottom,"narrow Korean history rows do not overlap")
        assert(historyRow.height>=historyRow.bodyTop+historyRow.body:GetStringHeight(),"Korean archive row reaches its last line")
        lastBottom=historyRow.y+historyRow.height
    end
    assert(options.historyContent:GetHeight()>=lastBottom,"narrow Korean archive reaches its last row")
    interfaceKO.scripts.OnClick(interfaceKO)
    assert(korean.Locale.GetUI()=="ko" and korean.Locale.Get()=="ko","Korean interface preserves Korean story")
    korean.API.superTracked=function() return 363 end
    korean.API.isActive=function(id) return id==363 end
    korean.API.isLogVisible=function() return false end
    korean.API.Read=function(id) return {id=id,title=title,description=description,sourceLocale="koKR"} end
    korean.API.ReadOriginal=korean.API.Read
    korean.SetVisible(true)
    korean.Window:SetMinimized(false)
    korean.QueueRefresh();env.tick(0.2)
    local live=korean.history.live
    assert(korean.Window.title:GetText()==title and korean.Window.body:GetText()==korean.NarrativeTranslations.ko[363],
        ("live tracker shows the Korean bank and client title (client=%s, focus=%s, kind=%s, guard=%s)"):format(
            tostring(korean.locale),tostring(korean.FocusedQuestID()),tostring(live and live.kind),tostring(live and live.guardRejected)))
    assert(linksDeathknell(korean.Window.entitySpans,"ko"),"Korean live body links to the Korean article")
    for _, entry in ipairs(korean.db.history) do
        assert(not entry.description and not entry.body:find(description,1,true),"archive does not store original client text")
    end
    korean.FullText:Open(363)
    assert(korean.FullText.title:GetText()==title and korean.FullText.body:GetText():find(description,1,true),"Korean reader preserves original client text")
    korean.FullText:Close()
    assert(korean.Updates:Notes()==korean.ReleaseNotes.notes.ko and korean.Updates:Notes()~=korean.Updates:Notes("en"),"Korean UI uses Korean release notes")
    assert(korean.Updates:Changelog():find(korean.ReleaseNotes.notes.ko,1,true),"Korean changelog includes the installed release")
    local storyEN=choice(options.languageChoices,"en")
    storyEN.scripts.OnClick(storyEN);env.tick(0.2)
    assert(korean.Locale.GetUI()=="ko" and korean.Window.body:GetText()==korean.Narratives[363].en,"English story returns while UI stays Korean")
    local deathknell=false
    for _, span in ipairs(korean.Window.entitySpans) do
        if span.id=="place:deathknell" then deathknell=true end
    end
    assert(deathknell,"link matching follows the English summary language")
    storyKO.scripts.OnClick(storyKO)
    local interfaceEN=choice(options.uiLanguageChoices,"en")
    interfaceEN.scripts.OnClick(interfaceEN)
    local reload=env.login(korean.db)
    GetLocale=originalGetLocale
    assert(reload.Locale.GetUI()=="en" and reload.Locale.Get()=="ko","Korean story and English UI survive reload")
    for _, button in ipairs(reload.Options.uiLanguageChoices) do
        assert(button.checked==(button.language=="en"),"only saved English UI is checked")
    end
    for _, button in ipairs(reload.Options.languageChoices) do
        assert(button.checked==(button.language=="ko"),"only saved Korean story is checked")
    end
    print("PASS: eight native interfaces, independent saved language choices, wrapped settings, Korean live/archive and original-language reader")
end

--Luctus Aktensystem
--Made by OverlordAkise

luctus_aktensys_windows = luctus_aktensys_windows or {}

function LuctusAktensysUnfocusAllWindows()
    --gui.EnableScreenClicker(false)
    for pnl,n in pairs(luctus_aktensys_windows) do
        if not IsValid(pnl) then
            luctus_aktensys_windows[pnl] = nil
            continue
        end
        pnl:SetMouseInputEnabled(false)
        pnl:SetKeyboardInputEnabled(false)
    end
    hook.Add("KeyPress","luctus_aktensys_focusagain",function(ply,key)
        if key ~= IN_WALK then return end
        --gui.EnableScreenClicker(true)
        for pnl,n in pairs(luctus_aktensys_windows) do
            if not IsValid(pnl) then
                luctus_aktensys_windows[pnl] = nil
                continue
            end
            pnl:SetMouseInputEnabled(true)
            pnl:SetKeyboardInputEnabled(true)
            pnl:RequestFocus()
        end
        hook.Remove("KeyPress","luctus_aktensys_focusagain")
    end)
end

--For adding new frames to windows cache automatically, see 2nd last line
local function createDFrame(title,w,h)
    local win = vgui.Create("DFrame")
    win:SetTitle(title)
    win:SetSize(w,h)
    win:SetSizable(true)
    win:Center()
    win:MakePopup()
    function win:OnKeyCodePressed(but)
        if but == KEY_LALT then
            LuctusAktensysUnfocusAllWindows()
        end
    end
    luctus_aktensys_windows[win] = true
    return win
end

local function addUnfocusKeybind(el)
    function el:OnKeyCode(button)
        if button == KEY_LALT then
            LuctusAktensysUnfocusAllWindows()
        end
    end
end

local function onPlyRowClick(self,lineid,line)
    local steamid = line:GetColumnText(2)
    local jobcmd = line:GetColumnText(3)
    local menu = DermaMenu()
    menu:AddOption("Berichte ansehen", function()
        net.Start("luctus_aktensys_getply")
            net.WriteString(steamid)
            net.WriteString(jobcmd)
        net.SendToServer()
    end)
    menu:AddOption("Bericht erstellen", function() LuctusAktensysOpenCreateMenu(steamid) end)
    
    local subMenu, parent = menu:AddSubMenu("Copy...")
    parent:SetIcon("icon16/page_edit.png")
    subMenu:AddOption("Name", function() SetClipboardText(line:GetColumnText(1)) end)
    subMenu:AddOption("SteamID", function() SetClipboardText(steamid) end)
    subMenu:AddOption("Beruf", function() SetClipboardText(jobcmd) end)
    
    menu:Open()
end

local function onReportRowClick(self,lineid,line)
    local rowid = line:GetColumnText(1)
    local menu = DermaMenu()
    menu:AddOption("Bericht ansehen", function() net.Start("luctus_aktensys_getreport") net.WriteInt(rowid,32) net.SendToServer() end)
    if LuctusAktensysIsAdmin(LocalPlayer()) or line:GetColumnText(5) == LocalPlayer():SteamID() then
        menu:AddOption("Bericht nachträglich ändern/hinzufügen", function() LuctusAktensysOpenAddToMenu(rowid) end)
    end
    menu:AddOption("Bericht löschen", function() 
        Derma_Query("Bericht wirklich löschen? #"..rowid.." ?", "Aktensys | bestätigung", "Ja", function() 
            net.Start("luctus_aktensys_delete")
                net.WriteInt(rowid,32)
            net.SendToServer()
        end, "Nein", function()end)
    end)
    
    local subMenu, parent = menu:AddSubMenu("Copy...")
    parent:SetIcon("icon16/page_edit.png")
    subMenu:AddOption("ID", function() SetClipboardText(line:GetColumnText(1)) end)
    subMenu:AddOption("Datum", function() SetClipboardText(line:GetColumnText(2)) end)
    subMenu:AddOption("Beruf", function() SetClipboardText(line:GetColumnText(3)) end)
    subMenu:AddOption("Ersteller", function() SetClipboardText(line:GetColumnText(4)) end)
    subMenu:AddOption("ErstellerSID", function() SetClipboardText(line:GetColumnText(5)) end)
    subMenu:AddOption("Zusammenfassung", function() SetClipboardText(line:GetColumnText(6)) end)

    menu:Open()
end

function LuctusAktensysOpenMenu()
    local frame = createDFrame(LUCTUS_AKTENSYS_TITLE.." | v1.0",500,600)

    local liste = vgui.Create("DListView",frame)
    liste:Dock(FILL)
    liste:SetMultiSelect(false)
    liste:AddColumn("Name"):SetWidth(200)
    liste:AddColumn("SteamID"):SetWidth(150)
    liste:AddColumn("Beruf"):SetWidth(150)
    liste.DoDoubleClick = onPlyRowClick
    liste.OnRowRightClick = onPlyRowClick

    for k,ply in ipairs(player.GetAll()) do
        liste:AddLine(ply:Nick(),ply:SteamID(),RPExtraTeams[ply:Team()].command)
    end
    
    local b = vgui.Create("DButton",frame)
    b:Dock(BOTTOM)
    b:SetText("Offline Spieler Suchen")
    function b:DoClick()
        Derma_StringRequest(LUCTUS_AKTENSYS_TITLE.." | steamID suchen", "Gebe die SteamID von dem Spieler ein dessen Akte du ansehen willst", "-", function(sid)
            if not string.match(sid,"^STEAM_%d:%d:%d+$") then
                Derma_Message("Gebe eine gültige SteamID ein!", LUCTUS_AKTENSYS_TITLE.." | error", "OK" )
                return
            end
            net.Start("luctus_aktensys_getply") 
                net.WriteString(sid)
                net.WriteString("")
            net.SendToServer()
        end, function()end, "Search")
    end
    local b = vgui.Create("DButton",frame)
    b:Dock(BOTTOM)
    b:SetText("Akte für Offline Spieler erstellen")
    function b:DoClick()
        Derma_StringRequest(LUCTUS_AKTENSYS_TITLE.." | Bericht für SteamID erstellen", "Bitte gebe die SteamID ein um ein Bericht zu erstellen", "-", function(sid)
            if not string.match(sid,"^STEAM_%d:%d:%d+$") then
                Derma_Message("Bitte gebe eine gültige SteamID ein!", LUCTUS_AKTENSYS_TITLE.." | error", "OK" )
                return
            end
            LuctusAktensysOpenCreateMenu(sid)
        end, function()end, "Suchen")
    end
    
end

function LuctusAktensysOpenPlyMenu(tab)
    local plyName = "// Keine Einträge gefunden //"
    if tab[1] then
        plyName = "Berichte über "..tab[1].plyName
    end
    local frame = createDFrame(plyName,800,600)
    --tab. = rowid,date,plyName,plyJobc,creatorName,summary
    local list = vgui.Create("DListView",frame)
    list:Dock(FILL)
    list:SetMultiSelect(false)
    list:AddColumn("ID"):SetWidth(20)
    list:AddColumn("Datum")
    list:AddColumn("Beruf")
    list:AddColumn("Ersteller")
    list:AddColumn("ErstellerSID")
    list:AddColumn("Zusammenfassung")
    list.DoDoubleClick = onReportRowClick
    list.OnRowRightClick = onReportRowClick
    for k,l in ipairs(tab) do
        list:AddLine(l.rowid, l.date, l.plyJobc, l.creatorName, l.creatorSID, l.summary)
    end
end

local function createLabelEntry(parent,label,entry)
    local l = vgui.Create("DLabel",parent) l:Dock(TOP) l:SetText(label)
    local t = vgui.Create("DTextEntry",parent) t:Dock(TOP) t:SetText(entry) t:SetDrawLanguageID(false)
end
function LuctusAktensysOpenReportMenu(row)
    local frame = createDFrame("Bericht #"..row.rowid,800,600)
    --rowid,date, plySID, plyName, plyJobc, creatorName, creatorSID, summary, fulltext
    createLabelEntry(frame,"Datum",row.date)
    createLabelEntry(frame,"Zusammenfassung",row.summary)
    createLabelEntry(frame,"Ersteller",row.creatorName.." ("..row.creatorSID..")")
    createLabelEntry(frame,"Titel","'"..row.plyName.."' as '"..row.plyJobc.."' ("..row.creatorSID..")")
    local l = vgui.Create("DLabel",frame) l:Dock(TOP) l:SetText("Bericht:")
    local descText = vgui.Create("DTextEntry",frame)
    descText:Dock(FILL)
    descText:SetDrawLanguageID(false)
    descText:SetMultiline(true)
    descText:SetText(row.fulltext)
end

function LuctusAktensysOpenCreateMenu(steamid,jobcommand)
    local ply = player.GetBySteamID(steamid)
    local name = ply and ply:Nick() or "<OFFLINE>"
    local jobname = ply and RPExtraTeams[ply:Team()].command or jobcommand
    local frame = createDFrame("Bericht erstellen über "..steamid,500,600)
    local jobDropdown
    if not jobname then
        jobDropdown = vgui.Create("DComboBox",frame)
        jobDropdown:Dock(TOP)
        for k,job in pairs(RPExtraTeams) do
            jobDropdown:AddChoice(job.command)
        end
        jobDropdown:SetValue("<Wähle den Job des damaligen spielers aus>")
    end
    --fields for: summary, body
    local summaryLabel = vgui.Create("DLabel",frame)
    summaryLabel:Dock(TOP)
    summaryLabel:SetText("Zusammenfassung / Titel")
    local summaryText = vgui.Create("DTextEntry",frame)
    summaryText:Dock(TOP)
    summaryText:SetDrawLanguageID(false)
    summaryText:SetPlaceholderText("Kurzfassung hier hineinschreiben")
    summaryText:SetText(tab and tab.summary or "")
    function summaryText:OnKeyCode(button)
        if button == KEY_LALT then
            LuctusAktensysUnfocusAllWindows()
        end
    end
    local descLabel = vgui.Create("DLabel",frame)
    descLabel:Dock(TOP)
    descLabel:SetText("Inhalt")
    local descText = vgui.Create("DTextEntry",frame)
    descText:Dock(FILL)
    descText:SetDrawLanguageID(false)
    descText:SetMultiline(true)
    descText:SetPlaceholderText("")
    descText:SetText(tab and tab.fulltext or LUCTUS_AKTENSYS_PAPER_TEMPLATE)
    addUnfocusKeybind(descText)
    local saveButton = vgui.Create("DButton",frame)
    saveButton:SetText("Bericht abgeben")
    saveButton:Dock(BOTTOM)
    function saveButton:DoClick()
        local psummary = summaryText:GetText()
        local pcontent = descText:GetText()
        if psummary == "" or pcontent == "" then
            Derma_Message("Jedes Feld bitte ausfüllen!", LUCTUS_AKTENSYS_TITLE.." | error", "OK")
            return
        end
        local jname = jobname
        if not jobname then
            local j,_ = jobDropdown:GetSelected()
            if not j then
                Derma_Message("Wähle ein Beruf aus!", LUCTUS_AKTENSYS_TITLE.." | error", "OK")
                return
            end
            jname = j
        end
        net.Start("luctus_aktensys_save")
        net.WriteString(steamid)
        net.WriteString(name)
        net.WriteString(jname)
        net.WriteString(psummary)
        local a = util.Compress(pcontent)
        net.WriteInt(#a,17)
        net.WriteData(a,#a)
        net.SendToServer()
        
        frame:Close()
    end
end

function LuctusAktensysOpenAddToMenu(rowid)
    local frame = createDFrame("zum Bericht hinzufügen #"..rowid,500,600)
    local descLabel = vgui.Create("DLabel",frame)
    descLabel:Dock(TOP)
    descLabel:SetText("Addition:")
    local descText = vgui.Create("DTextEntry",frame)
    descText:Dock(FILL)
    descText:SetDrawLanguageID(false)
    descText:SetMultiline(true)
    descText:SetPlaceholderText("")
    descText:SetText(tab and tab.fulltext or LUCTUS_AKTENSYS_PAPER_TEMPLATE)
    addUnfocusKeybind(descText)
    local saveButton = vgui.Create("DButton",frame)
    saveButton:SetText("Zum Bericht hinzufügen")
    saveButton:Dock(BOTTOM)
    function saveButton:DoClick()
        local pcontent = descText:GetText()
        if pcontent == "" then
            Derma_Message("Bitte Text hinzufügen!", LUCTUS_AKTENSYS_TITLE.." | error", "OK")
            return
        end
        net.Start("luctus_aktensys_edit")
        net.WriteInt(rowid,32)
        local a = util.Compress(pcontent)
        net.WriteInt(#a,17)
        net.WriteData(a,#a)
        net.SendToServer()
        
        frame:Close()
    end
end


hook.Add("PlayerButtonDown","luctus_aktensys_open",function(ply,button)
    if ply ~= LocalPlayer() then return end
    if not LUCTUS_AKTENSYS_ALLOWED_JOBS[team.GetName(LocalPlayer():Team())] and not LUCTUS_AKTENSYS_ADMINS[LocalPlayer():GetUserGroup()] then return end
    if button ~= LUCTUS_AKTENSYS_OPEN_BIND then return end
    RunConsoleCommand("say",LUCTUS_AKTENSYS_CHAT_COMMAND)
end)


net.Receive("luctus_aktensys",LuctusAktensysOpenMenu)

net.Receive("luctus_aktensys_getply",function()
    local lenge = net.ReadInt(17)
    local data = net.ReadData(lenge)
    local jtext = util.Decompress(data)
    local tab = util.JSONToTable(jtext)
    if tab == nil then return end
    LuctusAktensysOpenPlyMenu(tab)
end)

net.Receive("luctus_aktensys_getreport",function()
    local lenge = net.ReadInt(17)
    local data = net.ReadData(lenge)
    local jtext = util.Decompress(data)
    local tab = util.JSONToTable(jtext)
    if tab == nil then return end
    LuctusAktensysOpenReportMenu(tab)
end)

net.Receive("luctus_aktensys_getid",function(len,ply)
    local lenge = net.ReadInt(17)
    local data = net.ReadData(lenge)
    local jtext = util.Decompress(data)
    local tab = util.JSONToTable(jtext)
    if tab == nil then return end
    luctusOpenPaperWindow(tab)
end)


print("[luctus_aktensys] cl loaded")

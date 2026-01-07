--Luctus Aktensystem
--Made by OverlordAkise

util.AddNetworkString("luctus_aktensys")
util.AddNetworkString("luctus_aktensys_getply")
util.AddNetworkString("luctus_aktensys_getreport")
util.AddNetworkString("luctus_aktensys_save")
util.AddNetworkString("luctus_aktensys_edit")
util.AddNetworkString("luctus_aktensys_delete")

require("mysqloo")

LUCTUS_AKTENSYS_MYSQL = LUCTUS_AKTENSYS_MYSQL or {
    host = "127.0.0.1",
    port = 3306,
    database = "gmod",
    username = "gmod",
    password = "",
    socket = nil,
}

local luctus_aktensys_db

local function LuctusAktensysDBReady()
    return luctus_aktensys_db and luctus_aktensys_db:status() == mysqloo.DATABASE_CONNECTED
end

local function LuctusAktensysDBQuery(query, onSuccess, onError)
    if not LuctusAktensysDBReady() then
        local err = "MySQL connection not ready."
        ErrorNoHaltWithStack(err)
        if onError then onError(err) end
        return
    end
    local q = luctus_aktensys_db:query(query)
    function q:onSuccess(data)
        if onSuccess then onSuccess(data) end
    end
    function q:onError(err)
        ErrorNoHaltWithStack(err)
        if onError then onError(err) end
    end
    q:start()
end

local function LuctusAktensysDBEscape(value)
    if not luctus_aktensys_db then
        return tostring(value or "")
    end
    return luctus_aktensys_db:escape(tostring(value or ""))
end

hook.Add("PostGamemodeLoaded","luctus_aktensystem",function()
    luctus_aktensys_db = mysqloo.connect(
        LUCTUS_AKTENSYS_MYSQL.host,
        LUCTUS_AKTENSYS_MYSQL.username,
        LUCTUS_AKTENSYS_MYSQL.password,
        LUCTUS_AKTENSYS_MYSQL.database,
        LUCTUS_AKTENSYS_MYSQL.port,
        LUCTUS_AKTENSYS_MYSQL.socket
    )

    function luctus_aktensys_db:onConnected()
        local createQuery = [[
            CREATE TABLE IF NOT EXISTS `luctus_aktensys` (
                `id` INT NOT NULL AUTO_INCREMENT,
                `date` DATETIME NOT NULL,
                `plySID` VARCHAR(64) NOT NULL,
                `plyName` TEXT NOT NULL,
                `plyJobc` TEXT NOT NULL,
                `creatorName` TEXT NOT NULL,
                `creatorSID` VARCHAR(64) NOT NULL,
                `summary` TEXT NOT NULL,
                `fulltext` LONGTEXT NOT NULL,
                `active` TINYINT(1) NOT NULL DEFAULT 1,
                PRIMARY KEY (`id`),
                INDEX (`plySID`),
                INDEX (`creatorSID`),
                INDEX (`active`)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
        ]]
        LuctusAktensysDBQuery(createQuery)
    end

    function luctus_aktensys_db:onConnectionFailed(err)
        ErrorNoHaltWithStack(err)
    end

    luctus_aktensys_db:connect()
end)

function LuctusAktensysGetReport(rowid, callback, onError)
    local rid = tonumber(rowid) or 0
    local query = string.format(
        "SELECT `id` AS rowid, `date`, `plySID`, `plyName`, `plyJobc`, `creatorName`, `creatorSID`, `summary`, `fulltext`, `active` FROM `luctus_aktensys` WHERE `active`=1 AND `id`=%d LIMIT 1",
        rid
    )
    LuctusAktensysDBQuery(query, function(data)
        callback((data and data[1]) or {})
    end, onError)
end

function LuctusAktensysGetPly(steamid,jobcommand, callback, onError)
    local jsql = ""
    if jobcommand and jobcommand ~= "" then
        jsql = " AND plyJobc='"..LuctusAktensysDBEscape(jobcommand).."'"
    end
    local query = string.format(
        "SELECT `id` AS rowid, `date`, `plyName`, `plyJobc`, `creatorName`, `creatorSID`, `summary` FROM `luctus_aktensys` WHERE `plySID`='%s'%s AND `active`=1 ORDER BY `date` DESC",
        LuctusAktensysDBEscape(steamid),
        jsql
    )
    LuctusAktensysDBQuery(query, function(data)
        callback(data or {})
    end, onError)
end

function LuctusAktensysSaveReport(creator, pSID, pName, pJob, summary, fulltext, callback)
    local query = string.format(
        "INSERT INTO `luctus_aktensys` (`date`, `plySID`, `plyName`, `plyJobc`, `creatorName`, `creatorSID`, `summary`, `fulltext`, `active`) VALUES (NOW(), '%s', '%s', '%s', '%s', '%s', '%s', '%s', 1)",
        LuctusAktensysDBEscape(pSID),
        LuctusAktensysDBEscape(pName),
        LuctusAktensysDBEscape(pJob),
        LuctusAktensysDBEscape(creator:Nick()),
        LuctusAktensysDBEscape(creator:SteamID()),
        LuctusAktensysDBEscape(summary),
        LuctusAktensysDBEscape(fulltext)
    )
    LuctusAktensysDBQuery(query, function()
        hook.Run("LuctusAktensysCreated",creator,pSID,pName,pJob,summary)
        if callback then callback("Successfully saved the report!") end
    end, function()
        if callback then callback("ERROR SAVING REPORT!") end
    end)
end

function LuctusAktensysEditReport(rowid,newtext, callback)
    local rid = tonumber(rowid) or 0
    local query = string.format(
        "UPDATE `luctus_aktensys` SET `fulltext`=CONCAT(`fulltext`, '%s') WHERE `id`=%d",
        LuctusAktensysDBEscape(newtext),
        rid
    )
    LuctusAktensysDBQuery(query, function()
        if callback then callback("Successfully added to the report!") end
    end, function()
        if callback then callback("ERROR EDITING REPORT!") end
    end)
end

function LuctusAktensysDeleteReport(ply, rowid, callback)
    if rowid < 1 then return end
    local rid = tonumber(rowid) or 0
    local query = string.format("UPDATE `luctus_aktensys` SET `active` = 0 WHERE `id`=%d", rid)
    LuctusAktensysDBQuery(query, function()
        hook.Run("LuctusAktensysDeleted",ply,rowid)
        if callback then callback("Successfully deleted report!") end
    end, function()
        if callback then callback("ERROR DELETING REPORT!") end
    end)
end

function LuctusAktensysOwnsReport(ply,rowid, callback)
    local rid = tonumber(rowid) or 0
    local query = string.format(
        "SELECT `id` FROM `luctus_aktensys` WHERE `id`=%d AND `creatorSID`='%s' LIMIT 1",
        rid,
        LuctusAktensysDBEscape(ply:SteamID())
    )
    LuctusAktensysDBQuery(query, function(data)
        local owns = data and data[1] and tonumber(data[1].id) == rid
        callback(owns and true or false)
    end, function()
        callback(false)
    end)
end

hook.Add("PlayerSay","luctus_aktensys",function(ply,text,team)
    if text == LUCTUS_AKTENSYS_CHAT_COMMAND and LuctusAktensysHasAccess(ply) then
        if LUCTUS_AKTENSYS_PC_ONLY then
            ply:PrintMessage(HUD_PRINTTALK,"You can only open this menu by interacting with a PC!")
            return
        end
        net.Start("luctus_aktensys") net.Send(ply)
        return ""
    end
end)

net.Receive("luctus_aktensys_getply",function(len,ply)
    if not LuctusAktensysHasAccess(ply) then return end
    local steamid = net.ReadString()
    local jobcommand = net.ReadString()
    LuctusAktensysGetPly(steamid,jobcommand,function(data)
        net.Start("luctus_aktensys_getply")
            local t = util.TableToJSON(data)
            local a = util.Compress(t)
            net.WriteInt(#a,17)
            net.WriteData(a,#a)
        net.Send(ply)
        hook.Run("LuctusAktensysGetPlayer",ply,steamid)
    end,function(err)
        ply:PrintMessage(HUD_PRINTTALK, "ERROR LOADING REPORTS!")
    end)
end)

net.Receive("luctus_aktensys_getreport",function(len,ply)
    if not LuctusAktensysHasAccess(ply) then return end
    local rid = net.ReadInt(32)
    LuctusAktensysGetReport(rid,function(data)
        net.Start("luctus_aktensys_getreport")
            local t = util.TableToJSON(data)
            local a = util.Compress(t)
            net.WriteInt(#a,17)
            net.WriteData(a,#a)
        net.Send(ply)
        hook.Run("LuctusAktensysGetReport",ply,rid)
    end,function(err)
        ply:PrintMessage(HUD_PRINTTALK, "ERROR LOADING REPORT!")
    end)
end)

net.Receive("luctus_aktensys_save",function(len,ply)
    if not LuctusAktensysHasAccess(ply) then return end
    local steamid = net.ReadString()
    local name = net.ReadString()
    local jobname = net.ReadString()
    local summary = net.ReadString()
    local lenge = net.ReadInt(17)
    local data = net.ReadData(lenge)
    local fulltext = util.Decompress(data)
    LuctusAktensysSaveReport(ply, steamid, name, jobname, summary, fulltext, function(message)
        ply:PrintMessage(HUD_PRINTTALK, message or "-")
    end)
end)

net.Receive("luctus_aktensys_edit",function(len,ply)
    if not LuctusAktensysHasAccess(ply) then return end
    local rowid = net.ReadInt(32)
    local lenge = net.ReadInt(17)
    local data = net.ReadData(lenge)
    local fulltext = util.Decompress(data)
    local addedText = "\n\n// Änderung von "..ply:Nick().." ("..ply:SteamID()..") am "..os.date("%d.%m.%Y %H:%M:%S").." //\n"..fulltext
    local function doEdit()
        LuctusAktensysEditReport(rowid,addedText,function(message)
            ply:PrintMessage(HUD_PRINTTALK, message or "-")
            hook.Run("LuctusAktensysEdited",ply,rowid)
        end)
    end
    if LuctusAktensysIsAdmin(ply) then
        doEdit()
        return
    end
    LuctusAktensysOwnsReport(ply,rowid,function(owns)
        if not owns then return end
        doEdit()
    end)
end)

net.Receive("luctus_aktensys_delete",function(len,ply)
    if not LuctusAktensysHasAccess(ply) then return end
    if not LuctusAktensysIsAdmin(ply) then return end
    local rowid = net.ReadInt(32)
    LuctusAktensysDeleteReport(ply, rowid, function(message)
        ply:PrintMessage(HUD_PRINTTALK, message or "-")
    end)
end)

print("[luctus_aktensystem] sv loaded")

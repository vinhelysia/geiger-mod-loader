-- The manager prefixes offlineRequest and offlineVi when installing this helper.
local api = ...
if not (network and network.download and timer and system and system.CachesDirectory) then
    print("[Geiger Offline] Solar2D network or cache unavailable")
    return
end
local lfs = require("lfs")
local cache, docs = system.CachesDirectory, system.DocumentsDirectory
local root = "geiger_offline/"
local catalogs = {
    "lib.audio.obj_list.sound_list", "lib.interface.image_list",
    "lib.interface.image_list_seasonal", "lib.interface.image_sheet_list",
    "lib.interface.texture_list", "lib.loading.obj_list.loading_tip_list"
}
local files, queue, waiting, retryAt = {}, {}, {}, {}
local download = network.download
local maxSize = 32 * 1024 * 1024

local function path(name, dir)
    return system.pathForFile(name, dir)
end

local function prepare(name, dir)
    local prefix = ""
    for part in name:gmatch("([^/]+)/") do
        prefix = prefix .. part
        local folder = path(prefix, dir)
        if not folder or not (lfs.attributes(folder, "mode") == "directory" or lfs.mkdir(folder)) then
            return false
        end
        prefix = prefix .. "/"
    end
    return true
end

local function mediaName(name)
    if type(name) ~= "string" or #name > 220 or not name:match("^[%w_-][%w_./-]*$")
        or name:find("..", 1, true) or name:find("//", 1, true) then return false end
    local ext = name:match("%.([^.]+)$")
    return ext == "jpg" or ext == "png" or ext == "ogg" or ext == "mp3"
end

local function size(file, name)
    if not file then return end
    local n = lfs.attributes(file, "size")
    if not n or n < 16 or n > maxSize then return end
    local f = io.open(file, "rb")
    if not f then return end
    local head = f:read(8) or ""
    f:close()
    local ext = name:sub(-3)
    if (ext == "jpg" and head:sub(1,3) == "\255\216\255")
        or (ext == "png" and head == "\137PNG\r\n\26\n")
        or (ext == "ogg" and head:sub(1,4) == "OggS")
        or (ext == "mp3" and (head:sub(1,3) == "ID3"
            or (head:byte(1) == 255 and (head:byte(2) or 0) >= 224))) then return n end
end

local function copy(source, name, dir, count, format)
    if not prepare(name, dir) then return false end
    local dest = path(name, dir)
    if not dest then return false end
    local tmp = dest .. ".geiger-part"
    local input = io.open(source, "rb")
    if not input then return false end
    local output = io.open(tmp, "wb")
    if not output then input:close(); return false end
    local left = count
    while left > 0 do
        local block = input:read(math.min(left, 65536))
        if not block or not output:write(block) then break end
        left = left - #block
    end
    input:close()
    if output:close() and left == 0 and size(tmp, format or name) == count and os.rename(tmp, dest) then
        return true
    end
    os.remove(tmp)
    return false
end

local function restore(item)
    local saved, live = path(root .. item.remote, docs), path(item.name, cache)
    local n = size(saved, item.remote)
    -- Two vanilla sound entries store MP3 data under a local .ogg filename.
    if n and size(live, item.remote) ~= n then
        return copy(saved, item.name, cache, n, item.remote) and n
    end
    return n
end

-- Copying every evicted file back inside a catalog require stalls the loading bar,
-- so restore in short slices. fetch() restores anything the game asks for sooner.
local nextRestore, restoring = 1, false
local function restoreSlice()
    local deadline = system.getTimer() + 6
    repeat
        local item = queue[nextRestore]
        if not item then restoring = false; return end
        nextRestore = nextRestore + 1
        pcall(restore, item)
    until system.getTimer() >= deadline
    timer.performWithDelay(1, restoreSlice)
end

local function register(list)
    if type(list) ~= "table" then return end
    for _, obj in ipairs(list) do
        local remote = obj.serverFile
        local name = obj.pathFile or remote
        if mediaName(remote) and mediaName(name) and not files[name] then
            local item = {remote = remote, name = name}
            files[name] = item
            queue[#queue+1] = item
        end
    end
    if not restoring and queue[nextRestore] then
        restoring = true
        timer.performWithDelay(1, restoreSlice)
    end
end
for _, module in ipairs(catalogs) do api.onModule(module, register) end

-- Both ordinary gameplay and the bulk pass can request the same asset.
-- Only publish a verified download, never the HTTP error body or a partial file.
local function fetch(item, url, callback)
    local name = item.name
    if waiting[name] then
        table.insert(waiting[name], callback)
        return
    end
    local n = restore(item)
    if n then return callback(n) end
    local live = path(name, cache)
    n = size(live, item.remote)
    if n then return callback(copy(live, root .. item.remote, docs, n) and n) end
    if (retryAt[name] or 0) > os.time() then return callback(false) end
    local part = root .. item.remote .. ".download"
    if not prepare(part, docs) then return callback(false) end
    local temp = path(part, docs)
    if not temp then return callback(false) end
    os.remove(temp)
    local listeners = {callback}
    waiting[name] = listeners
    local function finish(event)
        if waiting[name] ~= listeners or (event.phase and event.phase ~= "ended") then return end
        local bytes = not event.isError and event.status == 200 and size(temp, item.remote)
        if bytes and os.rename(temp, path(root .. item.remote, docs)) then
            bytes = restore(item)
        else
            os.remove(temp)
            bytes = false
        end
        waiting[name] = nil
        retryAt[name] = bytes and 0 or os.time() + 60
        for _, notify in ipairs(listeners) do
            local ok, err = pcall(notify, bytes)
            if not ok then print("[Geiger Offline] " .. tostring(err)) end
        end
    end
    local ok, id = pcall(download, url, "GET", finish, {timeout = 30}, part, docs)
    if not ok or not id then finish({isError=true}) end
    return id
end

local function endpoint()
    local config = main and main.server and main.server.config
    if not config or not config.getLink then return end
    local ok, base = pcall(config.getLink, config, "REMOTE_RESOURCES_PATH")
    if ok and type(base) == "string" and base:match("^https://[^/]+/.*/$") then return base end
end

network.download = function(url, method, listener, name, dir, ...)
    local item = files[name]
    if dir ~= cache or not item or method ~= "GET" or type(listener) ~= "function"
        or url ~= (endpoint() or "") .. item.remote then
        return download(url, method, listener, name, dir, ...)
    end
    return fetch(item, url, function(bytes)
        -- Defer even local hits: the game uses this callback to drain its queue.
        timer.performWithDelay(1, function()
            listener({phase="ended", isError=not bytes, status=bytes and 200 or 0, url=url})
        end)
    end)
end

local function guard(loader)
    if type(loader) ~= "table" or type(loader.addLoadFile) ~= "function" then return end
    local add = loader.addLoadFile
    loader.addLoadFile = function(self, data, ...)
        local name = data and data.obj and data.obj.pathFile
        if name and (retryAt[name] or 0) > os.time() then return end
        return add(self, data, ...)
    end
end
for _, module in ipairs({"lib.interface.image_logic", "lib.interface.image_sheet",
        "lib.interface.texture", "lib.loading.loading_tip_logic", "lib.audio.sound_logic"}) do
    api.onModule(module, guard)
end

api.onModule("lib.audio.sound_logic", function(sound)
    local run = sound.run
    if type(run) ~= "function" then return end
    sound.run = function(self, data, ...)
        local obj = data and (data.obj or (data.id and self:get(data.id)))
        if obj and obj.serverFile and not obj.fileObj and files[obj.pathFile]
            and not self:checkFileObj({obj=obj}) then
            if self:checkLoadFile({obj=obj}) then self:addLoadFile({obj=obj}) end
            local fallback = obj.replacementObjId and obj:getReplaceSoundObj()
            if not (fallback and fallback.fileObj) then return end
        end
        return run(self, data, ...)
    end
end)

local function progress()
    local group = display.newGroup()
    local width = math.min(display.actualContentWidth - 20, 610)
    local x, y = display.contentCenterX, (display.safeScreenOriginY or display.screenOriginY or 0) + 28
    local bg = display.newRoundedRect(group, x, y, width, 46, 6)
    bg:setFillColor(0.1, 0.1, 0.09, 0.96)
    local label = display.newText({parent=group, text="Geiger", x=x-30, y=y,
        width=width-74, font=native.systemFont, fontSize=14, align="center"})
    local stop = display.newText(group, offlineVi and "Dừng" or "Stop", x+width/2-32, y,
        native.systemFontBold, 15)
    stop:setFillColor(1, 0.85, 0.5)
    local stopped = false
    stop:addEventListener("tap", function() stopped = true; return true end)
    return function(text, done)
        label.text = text
        group:toFront()
        if done then
            stop.isVisible = false
            timer.performWithDelay(8000, function() display.remove(group) end)
        end
        return stopped
    end
end

local function start(attempt)
    -- 1.0.0 wrote "request" for passes that never saw image_list, so that marker is ignored.
    if not offlineRequest or not prepare(root .. "request2", docs) then return end
    local marker = path(root .. "request2", docs)
    local f = io.open(marker, "r")
    if f then
        local previous = f:read("*l")
        f:close()
        if previous == offlineRequest then return end
    end
    local base = endpoint()
    if not base and attempt < 30 then
        timer.performWithDelay(1000, function() start(attempt+1) end)
        return
    end
    local show = progress()
    if not base or #queue == 0 then
        show(offlineVi and "Chưa có dữ liệu. Hãy thử lại." or "Catalog unavailable. Retry from Geiger.", true)
        return
    end
    f = io.open(marker, "w")
    if not f then show(offlineVi and "Lỗi lưu trữ" or "Storage unavailable", true); return end
    f:write(offlineRequest)
    f:close()
    local index, failed, bytes, consecutive = 0, 0, 0, 0
    local function step()
        local status = string.format("%d/%d  ·  %.1f MiB  ·  %d %s", index-failed, #queue,
            bytes/1048576, failed, offlineVi and "lỗi" or "failed")
        local stopped = show(status)
        if stopped or index == #queue or consecutive >= 5 then
            local title = (stopped or consecutive >= 5) and (offlineVi and "Đã dừng" or "Stopped")
                or (offlineVi and "Đã lưu" or "Saved")
            show(title .. "  " .. status, true)
            print("[Geiger Offline] " .. title .. " " .. status)
            return
        end
        index = index + 1
        local item = queue[index]
        fetch(item, base .. item.remote, function(n)
            if n then bytes, consecutive = bytes+n, 0
            else failed, consecutive = failed+1, consecutive+1 end
            timer.performWithDelay(1, step)
        end)
    end
    step()
end

-- onGameBoot fires before the loading steps create main.config. Requiring a catalog here
-- fails, and Lua 5.1 then keeps the failed module, which stops the game at 33%.
-- Let the game load its own catalogs and start once loading has finished.
api.onGameBoot(function()
    if not offlineRequest then return end
    local function wait()
        if main and main.loading and main.loading.isFinish then return start(1) end
        timer.performWithDelay(1000, wait)
    end
    timer.performWithDelay(1000, wait)
end)

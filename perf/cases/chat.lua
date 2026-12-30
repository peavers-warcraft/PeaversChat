--------------------------------------------------------------------------------
-- Ultra Performance case: what PeaversChat costs while you play.
--
-- A chat addon has two places it can go wrong, and they are not the same place.
--
--   1. The message path. Every line that arrives in chat goes through whatever
--      filters are installed on it, and on a busy raid night that is hundreds a
--      minute. An addon that reformats each one, or runs a dozen patterns over
--      it, is doing that work forever.
--   2. The frame path. Skinning a chat window is cheap if you do it once and
--      expensive if you do it on every event the client fires - and the client
--      fires several every time a window is docked, resized, or the options
--      panel is opened.
--
-- So the claim under test is in three parts:
--
--   * A chat message costs *zero* client calls. The URL filter is pure string
--     work with a plain-substring bail at the front; it never touches a widget.
--   * Nothing runs per frame. There is no OnUpdate installed anywhere in the
--     addon, which is the kind of negative claim that rots quietly, so it is
--     hunted for rather than asserted: every frame the addon created is
--     searched for a handler and ticked for a simulated second. The scroll bar
--     attaches one for the duration of a thumb drag and takes it off again on
--     mouse-up, which is why a drag is not simulated here: what is under test
--     is what the addon costs while you are playing, not while you are holding
--     a mouse button down on it.
--   * The recurring frame-path cost is switching tabs, and it is bounded.
--
-- The one-off cost of skinning the windows at login is reported in the notes
-- rather than the headline, because dividing a login by a second is a number
-- that means nothing.
--
-- Main.lua is not loaded: it needs PeaversCommons, which is a different addon.
-- The case wires the modules together in the same order Main.lua does, and that
-- order is asserted below so the two cannot drift apart silently.
--------------------------------------------------------------------------------

-- Not addon code: this runs in the harness's fengari VM (Lua 5.3), outside WoW,
-- against globals the runner injects. Linting it as a WoW addon is a category
-- error - HARNESS_LIB and ADDON_DIR come from the runner, `unpack` is
-- deliberately reassigned because fengari is 5.3, and the case overwrites
-- Blizzard globals on purpose to drive the code under test.
---@diagnostic disable: undefined-global, deprecated, duplicate-set-field, missing-fields

local Stubs = dofile(HARNESS_LIB .. "/wow-stubs.lua").Install()

_G.unpack = _G.unpack or table.unpack

local Count = Stubs.Count

--------------------------------------------------------------------------------
-- Widgets that answer the questions this addon actually asks
--
-- The shared stub turns an unknown method into an inert counted no-op, which is
-- right for SetColorTexture and wrong for GetDrawLayer: the skin decides what to
-- take down by asking each region which layer it is in, and a stub that answers
-- "a function" makes every region look like chrome. Everything added here is
-- either a real read the addon branches on, or state it writes and reads back.
--
-- The prefix guard is the trap the harness README warns about, in its second
-- form. This addon stores its own state on Blizzard's widgets under __pc and
-- peavers prefixes, and in the game those read back nil until they are set.
-- Under the bare catch-all they read back as a function, every "have I done this
-- yet?" check answers yes, and the addon skips the work the case exists to
-- measure.
--------------------------------------------------------------------------------

local function IsOurs(key)
    return type(key) == "string"
        and (key:sub(1, 1) == "_" or key:sub(1, 4) == "__pc" or key:sub(1, 7) == "peavers")
end

local TextureMT = {}
TextureMT.__index = function(_, key)
    if IsOurs(key) then return nil end

    if key == "GetObjectType" then return function(self) return self._type or "Texture" end end
    if key == "GetDrawLayer" then return function(self) return self._layer end end
    if key == "IsShown" then return function(self) return self._shown end end
    if key == "GetAlpha" then return function(self) return self._alpha or 1 end end
    if key == "GetText" then return function(self) return self._text end end
    if key == "GetFont" then return function() return "Fonts\\FRIZQT__.TTF", 12, "" end end
    if key == "GetStringWidth" then
        return function(self) Count("GetStringWidth") return #(self._text or "") * 6 end
    end

    return function(self, ...)
        Count(key)
        if key == "SetText" then
            self._text = ...
        elseif key == "Show" then
            self._shown = true
        elseif key == "Hide" then
            self._shown = false
        elseif key == "SetShown" then
            self._shown = (...) and true or false
        elseif key == "SetAlpha" then
            self._alpha = ...
        end
    end
end

local function NewTexture(layer, objectType)
    return setmetatable({
        _layer = layer or "ARTWORK",
        _type = objectType or "Texture",
        _shown = true,
        _alpha = 1,
    }, TextureMT)
end

local FrameMT = {}
FrameMT.__index = function(_, key)
    if IsOurs(key) then return nil end

    if key == "GetName" then return function(self) return self._name end end
    if key == "GetID" then return function(self) return self._id or 0 end end
    if key == "GetParent" then return function(self) return self._parent end end
    if key == "IsShown" then return function(self) return self._shown end end
    if key == "GetAlpha" then return function(self) return self._alpha or 1 end end
    if key == "GetEffectiveScale" then return function() return 1 end end
    -- Counted, both of them: the addon reads before it writes so that a frame
    -- already unclamped is left alone, and the read is the client call that
    -- makes the write avoidable.
    if key == "IsClampedToScreen" then
        return function(self) Count("IsClampedToScreen") return self._clamped and true or false end
    end
    if key == "SetClampedToScreen" then
        return function(self, value) Count("SetClampedToScreen") self._clamped = value and true or false end
    end
    if key == "GetWidth" then return function(self) Count("GetWidth") return self._width or 400 end end
    if key == "GetHeight" then return function(self) Count("GetHeight") return self._height or 180 end end
    if key == "GetFont" then return function() return "Fonts\\FRIZQT__.TTF", 14, "" end end
    if key == "GetScript" then return function(self, s) return self._scripts[s] end end
    if key == "GetAttribute" then return function(self, a) return self._attributes[a] end end
    if key == "GetRegions" then
        return function(self) return unpack(self._regions) end
    end
    if key == "CreateTexture" then
        return function(self, _, layer)
            Count("CreateTexture")
            local tex = NewTexture(layer)
            self._regions[#self._regions + 1] = tex
            return tex
        end
    end
    if key == "CreateFontString" then
        return function(self, _, layer)
            Count("CreateFontString")
            local fs = NewTexture(layer, "FontString")
            self._regions[#self._regions + 1] = fs
            return fs
        end
    end
    if key == "GetHighlightTexture" or key == "GetPushedTexture"
        or key == "GetNormalTexture" or key == "GetDisabledTexture" then
        return function(self)
            self._buttonTextures[key] = self._buttonTextures[key] or NewTexture("ARTWORK")
            return self._buttonTextures[key]
        end
    end

    return function(self, ...)
        Count(key)
        if key == "Show" then
            self._shown = true
        elseif key == "Hide" then
            self._shown = false
        elseif key == "SetShown" then
            self._shown = (...) and true or false
        elseif key == "SetAlpha" then
            self._alpha = ...
        elseif key == "SetWidth" then
            self._width = ...
        elseif key == "SetHeight" then
            self._height = ...
        elseif key == "SetScript" or key == "HookScript" then
            local script, fn = ...
            self._scripts[script] = fn
        end
    end
end

local createdFrames = {}

local function NewFrame(name, id, parent)
    local frame = setmetatable({
        _name = name,
        _id = id,
        _parent = parent,
        _shown = true,
        _alpha = 1,
        _scripts = {},
        _regions = {},
        _attributes = {},
        _buttonTextures = {},
        -- Clamped, like every real frame starts. The addon reads this before it
        -- writes, so a stub that could not answer measured a call per refresh
        -- that the client never makes: without IsClampedToScreen there is no way
        -- to know it is already unclamped, so it gets unclamped again every
        -- second. The fixture has to be able to answer or it charges the addon
        -- for work it does not do.
        _clamped = true,
    }, FrameMT)

    createdFrames[#createdFrames + 1] = frame
    if name then _G[name] = frame end
    return frame
end

-- Anything the addon builds itself goes through CreateFrame, and everything
-- that does is a candidate for an OnUpdate later on.
_G.CreateFrame = function(_, name, parent)
    return NewFrame(name, 0, parent)
end

--------------------------------------------------------------------------------
-- A chat window
--
-- Three of Blizzard's own background textures per frame, because taking those
-- down is real work the skin does and leaving them out would flatter it.
--------------------------------------------------------------------------------

local MESSAGES = {
    "|cff8787edPeavers|r: has anyone got a link for the weakaura",
    "|Hchannel:Guild|h[G]|h |cff8787edPeavers|r: https://wago.io/abcdef here you go",
    "|cffa335ee|Hitem:19019::::::::80:::::|h[Thunderfury, Blessed Blade of the Windseeker]|h|r",
    "|TInterface\\Icons\\INV_Misc_Coin_01:14|t You receive loot: 12 gold.",
    "Peavers hits Training Dummy for 48,231 Fire damage.",
}

local function NewChatFrame(index, windowName)
    local frame = NewFrame("ChatFrame" .. index, index)
    frame.name = windowName
    frame.isDocked = true

    for _, layer in ipairs({ "BACKGROUND", "BACKGROUND", "BORDER" }) do
        frame._regions[#frame._regions + 1] = NewTexture(layer)
    end

    -- Uncounted on purpose. The client calls AddMessage with or without this
    -- addon, so charging the addon for it would flatter nothing and mislead
    -- everything: what we want is the cost the rewrite *adds*.
    frame.AddMessage = function(self, text) self._lastLine = text end
    frame.messageTypeList = { "SAY" }
    frame.defaultLanguage = "Common"

    frame.GetNumMessages = function() return #MESSAGES end
    frame.GetMessageInfo = function(_, i) return MESSAGES[((i - 1) % #MESSAGES) + 1] end

    -- The scroll position, as a ScrollingMessageFrame keeps it: lines up from
    -- the bottom, zero at the newest message. Counted, because reading it is a
    -- client call the scroll bar makes and has to be charged for.
    frame._scrollOffset = 0
    frame.GetScrollOffset = function(self) Count("GetScrollOffset") return self._scrollOffset end
    frame.SetScrollOffset = function(self, offset)
        Count("SetScrollOffset")
        self._scrollOffset = offset
    end
    frame.GetNumLinesDisplayed = function() Count("GetNumLinesDisplayed") return 3 end
    for _, method in ipairs({ "ScrollUp", "ScrollDown", "PageUp", "PageDown",
                              "ScrollToTop", "ScrollToBottom" }) do
        frame[method] = function() Count(method) end
    end

    -- Parented to the dock, as the client parents a docked tab. That is what
    -- StripHost looks for, and the strip is drawn on whatever it finds.
    local tab = NewFrame("ChatFrame" .. index .. "Tab", index, _G.GeneralDockManager)
    for _, layer in ipairs({ "BACKGROUND", "BORDER", "BORDER", "ARTWORK" }) do
        tab._regions[#tab._regions + 1] = NewTexture(layer)
    end
    tab._height = 24
    tab.Text = NewTexture("OVERLAY", "FontString")
    tab.Text._text = windowName

    local editBox = NewFrame("ChatFrame" .. index .. "EditBox", index, frame)
    editBox._attributes.chatType = "SAY"
    editBox.chatFrame = frame
    editBox.header = NewTexture("OVERLAY", "FontString")
    for _, layer in ipairs({ "BACKGROUND", "BACKGROUND", "BORDER" }) do
        editBox._regions[#editBox._regions + 1] = NewTexture(layer)
    end
    frame.editBox = editBox

    local buttonFrame = NewFrame("ChatFrame" .. index .. "ButtonFrame", index, frame)
    buttonFrame._regions[#buttonFrame._regions + 1] = NewTexture("BACKGROUND")
    NewFrame("ChatFrame" .. index .. "ButtonFrameUpButton", index, buttonFrame)
    NewFrame("ChatFrame" .. index .. "ButtonFrameDownButton", index, buttonFrame)
    NewFrame("ChatFrame" .. index .. "ButtonFrameBottomButton", index, buttonFrame)

    frame.ScrollBar = NewFrame(nil, index, frame)
    frame.ScrollToBottomButton = NewFrame(nil, index, frame)

    return frame, tab
end

--------------------------------------------------------------------------------
-- The rest of the client
--------------------------------------------------------------------------------

-- Both forms. The global-name form is what most of the addon uses; the scroll
-- bar hooks methods on a chat frame it did not create, which is the three
-- argument form and is a different code path in the client.
_G.hooksecurefunc = function(a, b, c)
    local owner, name, fn = _G, a, b
    if type(a) == "table" then owner, name, fn = a, b, c end

    local original = owner[name]
    owner[name] = function(...)
        original(...)
        fn(...)
    end
end

_G.PixelUtil = { GetNearestPixelSize = function() return 1 end }
_G.IsInInstance = function() return false, "none" end
_G.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
_G.ChatFontNormal = {}
_G.SetCVar = function() Count("SetCVar") end

-- Who a sender is to you. Counted, every one: these are the client calls the
-- guild advert filter makes, and it may only make them for a line that has
-- already read as an advert. Nobody here is a friend unless a test says so.
local friendGUID = nil
_G.GetCVar = function() Count("GetCVar") return "inline" end
_G.UnitGUID = function() Count("UnitGUID") return "Player-1-00000001" end
_G.IsGuildMember = function() Count("IsGuildMember") return false end
_G.IsGUIDInGroup = function() Count("IsGUIDInGroup") return false end
_G.C_FriendList = {
    IsFriend = function(guid) Count("IsFriend") return guid == friendGUID end,
}
_G.C_BattleNet = {
    GetGameAccountInfoByGUID = function() Count("GetGameAccountInfoByGUID") return nil end,
}

_G.NUM_CHAT_WINDOWS = 3

_G.ChatTypeInfo = {
    SAY = { r = 1, g = 1, b = 1 },
    GUILD = { r = 0.25, g = 1, b = 0.25 },
    WHISPER = { r = 1, g = 0.5, b = 1 },
}

-- The client's own entry points. The addon hooks rather than replaces every one
-- of these, so they have to exist and they have to be callable.
_G.FCFTab_UpdateColors = function() end
_G.FCF_SelectDockFrame = function() end
_G.FCF_Tab_OnClick = function() end
_G.FCF_SetWindowName = function() end
_G.FCF_StartAlertFlash = function() end
_G.FCF_StopAlertFlash = function() end
_G.FCF_OpenTemporaryWindow = function() end
_G.FCF_OpenNewWindow = function() end
_G.FCF_DockFrame = function() end
_G.ChatEdit_UpdateHeader = function() end
_G.ChatEdit_ActivateChat = function() end
_G.SetItemRef = function() end

-- The client's own message handler, which the addon now stands beside rather
-- than inside: it composes a line and writes it to whichever frame it is given.
_G.ChatFrame_MessageEventHandler = function(frame, _, message)
    frame:AddMessage(message, 1, 1, 1)
    return false
end
local blizzardHandler = _G.ChatFrame_MessageEventHandler

local filters = {}
_G.ChatFrame_AddMessageEventFilter = function(event, fn)
    filters[event] = filters[event] or {}
    table.insert(filters[event], fn)
end
_G.ChatFrame_RemoveMessageEventFilter = function() end

-- The buttons the addon hides.
for _, name in ipairs({
    "ChatFrameMenuButton", "QuickJoinToastButton", "ChatFrameChannelButton",
    "ChatFrameToggleVoiceDeafenButton", "ChatFrameToggleVoiceMuteButton",
    "CombatLogQuickButtonFrame_Custom",
}) do
    NewFrame(name, 0)
end

_G.EventUtil = { ContinueOnAddOnLoaded = function(_, fn) fn() end }

-- Channel format strings, in the shape the enUS client ships them.
_G.CHAT_GUILD_GET = "|Hchannel:Guild|h[Guild]|h %s: "
_G.CHAT_OFFICER_GET = "|Hchannel:o|h[Officer]|h %s: "
_G.CHAT_PARTY_GET = "|Hchannel:party|h[Party]|h %s: "
_G.CHAT_PARTY_LEADER_GET = "|Hchannel:party|h[Party Leader]|h %s: "
_G.CHAT_RAID_GET = "|Hchannel:raid|h[Raid]|h %s: "
_G.CHAT_RAID_LEADER_GET = "|Hchannel:raid|h[Raid Leader]|h %s: "
_G.CHAT_RAID_WARNING_GET = "[Raid Warning] %s: "
_G.CHAT_INSTANCE_CHAT_GET = "|Hchannel:Battleground|h[Instance]|h %s: "
_G.CHAT_INSTANCE_CHAT_LEADER_GET = "|Hchannel:Battleground|h[Instance Leader]|h %s: "

-- Only the pieces of PeaversCommons these modules reach for.
local events = {}
_G.PeaversCommons = {
    Events = {
        RegisterEvent = function(_, event, handler)
            events[event] = events[event] or {}
            table.insert(events[event], handler)
        end,
    },
    Utils = { Print = function() end },
    Theme = {
        Colors = {
            bgBase = { 0.086, 0.086, 0.086, 0.97 },
            bgNested = { 0.110, 0.110, 0.110, 1 },
            border = { 0.176, 0.176, 0.176, 1 },
            borderHover = { 0.290, 0.290, 0.290, 1 },
            accent = { 0.506, 0.549, 0.973, 1 },
            text = { 1, 1, 1, 1 },
            textSec = { 0.725, 0.725, 0.725, 1 },
            textMuted = { 0.580, 0.580, 0.580, 1 },
        },
        Hairline = function(parent) return parent:CreateTexture(nil, "ARTWORK") end,
    },
}

local dock = NewFrame("GeneralDockManager", 0)
dock._parent = _G.UIParent

local chatFrames, chatTabs = {}, {}
for i, windowName in ipairs({ "General", "Combat Log", "Whisper" }) do
    chatFrames[i], chatTabs[i] = NewChatFrame(i, windowName)
end
_G.SELECTED_DOCK_FRAME = chatFrames[1]

--------------------------------------------------------------------------------
-- The addon
--------------------------------------------------------------------------------

local PC = {}

-- Config.lua is not loaded: it builds a real ConfigManager out of
-- PeaversCommons. These are the same defaults, with every optional feature ON,
-- because a budget written against the cheap configuration is not a budget.
PC.Config = {
    enabled = true,
    background = true,
    bgColor = { r = 0.03, g = 0.045, b = 0.05 },
    bgAlpha = 0.65,
    border = true,
    borderColor = { r = 1, g = 1, b = 1 },
    borderAlpha = 0.10,
    paddingLeft = 8,
    paddingRight = 6,
    paddingTop = 6,
    paddingBottom = 6,
    edgeToEdge = true,
    fontSize = 13,
    fontOutline = "NONE",
    shadow = true,
    fading = false,
    timeVisible = 120,
    maxLines = 1000,
    styleTabs = true,
    tabFontSize = 12,
    tabFont = "",
    tabsInside = true,
    tabStripHeight = 0,
    tabStyle = "boxed",
    tabUppercase = false,
    tabUnderline = true,
    tabTextColor = { r = 0.650, g = 0.650, b = 0.650 },
    tabSelectedColor = { r = 1, g = 1, b = 1 },
    accentColor = { r = 0.506, g = 0.549, b = 0.973 },
    styleEditBox = true,
    editBoxPosition = "bottom",
    editBoxHeight = 22,
    editBoxAttached = true,
    altArrowKeys = false,
    editBoxChannelColor = true,
    showMenuButton = false,
    showSocialButton = false,
    showScrollButtons = false,
    showBottomButton = true,
    showVoiceButtons = false,
    showCombatLogBar = false,
    urlLinks = true,
    urlColor = { r = 0.506, g = 0.549, b = 0.973 },
    urlBrackets = true,
    copyButton = true,
    copyButtonVisibility = "dim",
    copyIconSize = 11,
    copyStripColors = true,
    -- Always-on rather than the shipped hover default: a budget written against
    -- the setting that draws nothing is not a budget.
    scrollBar = true,
    scrollBarVisibility = "always",
    scrollBarWidth = 4,
    scrollBarColor = { r = 0.400, g = 0.400, b = 0.400 },
    shortChannelNames = true,
    shortChannelNamesWithdrawn = true,
    timestamps = "%H:%M ",
    hideGuildAds = true,
    guildAdWords = { "recruit", "<*>" },
    -- Already told, so the one-time notice does not print into the harness.
    guildAdsNoticed = true,
    hideChatSpam = false,
    chatSpamNoticed = true,
    debugMode = false,
    Save = function() end,
}

local function Load(path)
    return assert(loadfile(ADDON_DIR .. "/src/" .. path))("PeaversChat", PC)
end

Load("Core/Frames.lua")
Load("Core/Skin.lua")
Load("Core/Tabs.lua")
Load("Core/EditBox.lua")
Load("Core/Buttons.lua")
Load("Core/ScrollBar.lua")
Load("Core/Links.lua")
Load("Core/GuildAds.lua")
Load("Core/ChatSpam.lua")
Load("Core/Copy.lua")
Load("Core/Channels.lua")

--------------------------------------------------------------------------------
-- Login
--
-- Same order as Main.lua: every module registers itself as a Frames handler,
-- Frames runs them in registration order, and Skin has to be first because it
-- is the one that takes Blizzard's textures down.
--------------------------------------------------------------------------------

Stubs.ResetCounts()

PC.Skin:Initialize()
PC.Tabs:Initialize()
PC.EditBox:Initialize()
PC.Buttons:Initialize()
PC.ScrollBar:Initialize()
PC.GuildAds:Initialize()
PC.Links:Initialize()
PC.Copy:Initialize()

PC.Frames:Initialize()
PC.Frames:InstallHooks()
PC.Tabs:InstallHooks()
PC.EditBox:InstallHooks()
PC.Channels:Initialize()

local loginCalls = Stubs.TotalCalls()

assert(PC.Frames:Count() == 3, "the sweep adopted " .. PC.Frames:Count() .. " windows, expected 3")
assert(chatFrames[1].peaversBox, "ChatFrame1 was never skinned")
assert(dock.peaversStrip, "the tab strip background was never drawn on the dock")
assert(chatTabs[1].peaversTabBox, "the tab was never restyled")
assert(chatFrames[1].editBox.peaversBox, "the edit box was never skinned")
assert(dock.peaversCopyButton, "the copy button was never built on the strip host")
assert(chatFrames[1].__pcAddMessage == nil,
    "a Blizzard chat frame had its AddMessage replaced - nothing here may touch the message path")
assert(_G.ChatFrame_MessageEventHandler == blizzardHandler,
    "the client's chat handler was replaced - the documented seam is a message filter")
assert(PC.Links:IsInstalled(), "the URL filter was never installed")
assert(PC.GuildAds:IsInstalled(), "the guild advert filter was never installed")
assert(filters.CHAT_MSG_CHANNEL[1] ~= filters.CHAT_MSG_CHANNEL[2] and #filters.CHAT_MSG_CHANNEL == 2,
    "expected exactly the two message filters on public channels")
assert(_G.CHAT_GUILD_GET:find("%[G%]"), "channel names were not abbreviated")
assert(_G.ChatFrameMenuButton:IsShown() == false, "the menu button is still on screen")
assert(dock.peaversCopyButton:IsShown(), "the copy button is hidden")
assert(chatFrames[1].peaversScrollBar, "the scroll bar was never built")
assert(chatFrames[1].peaversScrollBar:IsShown(), "the scroll bar is hidden while set to always")
assert(chatFrames[1].__pcScrollHooked, "the scroll bar never hooked the client's scroll functions")

--------------------------------------------------------------------------------
-- Switching tabs
--
-- The recurring frame-path cost. Clicking a tab repaints the whole tab row,
-- which is the most expensive thing this addon does in response to something
-- you do more than once.
--------------------------------------------------------------------------------

local function SwitchTab(i)
    _G.SELECTED_DOCK_FRAME = chatFrames[((i - 1) % 3) + 1]
    _G.FCF_Tab_OnClick(chatTabs[((i - 1) % 3) + 1])
end

SwitchTab(1)

local TAB_SWITCHES_PER_SECOND = 1

Stubs.ResetCounts()
for i = 1, 200 do SwitchTab(i) end
local perTabSwitch = Stubs.TotalCalls() / 200

--------------------------------------------------------------------------------
-- A chat message
--
-- Every line that arrives goes through whatever filters are installed on it, so
-- the honest question is what one costs. Half the sample carries a URL and half
-- does not, which is roughly what chat looks like and stops the cheap early bail
-- from flattering the number.
--------------------------------------------------------------------------------

local SAMPLE = {
    "has anyone got a link for the weakaura",
    "check https://wago.io/abcdef for the import string",
    "pull in 3",
    "the guide is at wowhead.com/guide/whatever, read it",
    "ok.thanks that worked",
    "nice one",
    "www.warcraftlogs.com/reports/abc123 if you want the parse",
    "brb 2 min",
}

local MESSAGES_PER_SECOND = 10

-- What the client does with its filters: each in turn, stopping at the first
-- that discards the line, and handing the next one whatever the last rewrote.
-- Measuring one filter on its own would miss the other, and both are on the
-- path of every line.
local lineID = 0

local function Deliver(frame, event, msg, opts)
    opts = opts or {}
    lineID = lineID + 1
    local args = {
        msg, opts.author or "Stranger-Realm", "Common", opts.channel or "2. Trade - City",
        "", opts.flags or "", 2, 2, opts.base or "Trade - City", 0,
        opts.lineID or lineID, opts.guid or "Player-1-0000BEEF",
    }

    for _, filter in ipairs(filters[event] or {}) do
        local results = { filter(frame, event, unpack(args, 1, 12)) }
        if results[1] then return true end
        if results[2] then
            for i = 1, 12 do args[i] = results[i + 1] end
        end
    end
    return false, args[1]
end

Stubs.ResetCounts()
for i = 1, 400 do
    Deliver(chatFrames[1], "CHAT_MSG_CHANNEL", SAMPLE[((i - 1) % #SAMPLE) + 1])
end
local perMessage = Stubs.TotalCalls() / 400

-- The headline claim, asserted: an ordinary line costs the client nothing, with
-- both filters on its path.
assert(perMessage == 0,
    ("%.2f client calls per ordinary chat line - something on the message path started asking the client"):format(perMessage))

do
    local _, rewritten = Deliver(chatFrames[1], "CHAT_MSG_CHANNEL", "see www.example.com")
    assert(rewritten and rewritten:find("|Hurl:", 1, true),
        "the filter is installed but is not linking anything")
end

--------------------------------------------------------------------------------
-- Guild adverts
--
-- Two questions: does it hide what it says it hides and nothing else, and what
-- does a hidden line cost. The second is not zero - the client is asked who the
-- sender is to you - and the point is that it is only ever asked about a line
-- that has already read as an advert.
--------------------------------------------------------------------------------

local ADVERTS = {
    "<Ascend> is recruiting for Mythic progression! Raid times Wed/Thu 8-11pm ST. /w for info",
    "|cffffd100|HclubFinder:ClubFinder-1-1234-5678-12345678|h[Guild: Chill Vibes]|h|r Join us for M+ and raids!",
    "Looking for a new home? <Night Owls> is a social guild with weekly raids. All levels welcome!",
    "Need 9 signatures for my guild charter, will pay 1g each!",
    "LF more raiders for our AOTC team, Tue/Thu 9-12 server time. PST for invite",
    "GUILD RECRUITING!!! LEVELING GUILD, ALL WELCOME, WHISPER FOR INVITE",
    "Hey! Our guild is looking for active players to join our community, we do M+ and raids. Want an invite?",
    "Semi-hardcore guild LF dps for Mythic raiding. Raid times Tue/Thu 8-11 EST. Discord required.",
    "|cff66bbff|HclubTicket:abc123|h[Join: Keystone Heroes]|h|r Community for M+ pushers, all welcome, join now!",
    "Inviting new and returning players to Phoenix Rising, 7/8N, raid fri/sat",
    "Midnight Sun is a newly formed guild LF members of all levels",
    "Die Gilde <Nachtwache> rekrutiert! Raid Mi/Do 20-23 Uhr",
    -- Hidden by the word list alone, which is what the list is for.
    "Is <Ascend> still recruiting?",
    "Any guilds recruiting? 645 dk tank LF CE guild",
}

local ORDINARY = {
    "LF tank for +12 Ara-Kara, need 1 more",
    "LFM HC raid need 2 heals, 620+ ilvl, w/ me",
    "LF guild, 640 resto shaman, looking for AOTC raiding",
    "my guild just killed queen ansurek lets gooo",
    "WTS Boost M+ 10 keys, cheap, /w",
    "how do i leave a guild?",
    "recruit a friend anyone? need someone to level with",
    "LFM Heroic Nerub-ar Palace pug, 5/8, need tank, raid starts 8pm ST",
    "where do I buy a guild charter?",
    "<3 thanks guys",
    "Our guild is doing a transmog run tonight, anyone want to join us?",
    "guild bank tab is bugged for anyone else?",
    "LF raiding guild for me and my friend, we're both 640",
}

for _, line in ipairs(ADVERTS) do
    assert(Deliver(chatFrames[1], "CHAT_MSG_CHANNEL", line) == true, "advert not hidden: " .. line)
end
for _, line in ipairs(ORDINARY) do
    assert(Deliver(chatFrames[1], "CHAT_MSG_CHANNEL", line) == false, "ordinary line hidden: " .. line)
end

-- The evidence rules on their own, with the word list emptied: the last two
-- adverts above are there only because of the list, and must come back.
do
    local words = PC.Config.guildAdWords
    PC.Config.guildAdWords = {}
    assert(not PC.GuildAds:IsAdvert("Is <Ascend> still recruiting?"),
        "an empty word list still hid a question about a guild")
    assert(PC.GuildAds:IsAdvert(ADVERTS[8]), "the evidence rules missed an advert with no listed word in it")
    PC.Config.guildAdWords = words
end

-- People you know are never hidden, nor a channel that exists for this.
do
    friendGUID = "Player-1-0000F00D"
    assert(Deliver(chatFrames[1], "CHAT_MSG_CHANNEL", ADVERTS[1], { guid = friendGUID }) == false,
        "a friend's guild advert was hidden")
    friendGUID = nil

    assert(Deliver(chatFrames[1], "CHAT_MSG_CHANNEL", ADVERTS[1],
        { channel = "4. GuildRecruitment - City", base = "GuildRecruitment - City" }) == false,
        "an advert in the GuildRecruitment channel was hidden")

    assert(Deliver(chatFrames[1], "CHAT_MSG_SAY", ADVERTS[1], { flags = "GM" }) == false,
        "a GM was hidden")

    assert(Deliver(chatFrames[1], "CHAT_MSG_WHISPER", ADVERTS[7]) == true,
        "an inline whisper advert from a stranger was not hidden")

    local inline = _G.GetCVar
    _G.GetCVar = function() return "popout" end
    assert(Deliver(chatFrames[1], "CHAT_MSG_WHISPER", ADVERTS[7]) == false,
        "a whisper was hidden while whispers open their own tab, leaving it empty")
    _G.GetCVar = inline
end

-- Delivered to three windows, judged and logged once.
do
    local before = PC.GuildAds:Count()
    for i = 1, 3 do
        assert(Deliver(chatFrames[i], "CHAT_MSG_CHANNEL", ADVERTS[1], { lineID = 999999 }) == true,
            "the second and third window were shown a line the first hid")
    end
    assert(PC.GuildAds:Count() == before + 1,
        ("one line in three windows was logged %d times"):format(PC.GuildAds:Count() - before))
end

-- Trade on a busy evening: one line in five an advert, every advert from a
-- stranger, which is the expensive case.
local TRADE = {
    SAMPLE[1], SAMPLE[2], ADVERTS[1], SAMPLE[3], SAMPLE[4],
    SAMPLE[5], ADVERTS[6], SAMPLE[6], SAMPLE[7], SAMPLE[8],
}

Stubs.ResetCounts()
local tradeHidden = 0
for i = 1, 400 do
    if Deliver(chatFrames[1], "CHAT_MSG_CHANNEL", TRADE[((i - 1) % #TRADE) + 1]) then
        tradeHidden = tradeHidden + 1
    end
end
local perTradeLine = Stubs.TotalCalls() / 400
local perAdvert = Stubs.TotalCalls() / tradeHidden

assert(tradeHidden == 80, ("%d of 400 trade lines hidden, expected 80"):format(tradeHidden))

--------------------------------------------------------------------------------
-- Chat spam
--
-- Skill links with nothing said around them, and one person saying the same
-- thing over and over. Every line below comes from a sender of its own unless
-- the test is about repeating.
--------------------------------------------------------------------------------

local strangers = 0
local function Stranger()
    strangers = strangers + 1
    return "Player-1-S" .. strangers
end

local linkIDs, nextLinkID = {}, 1953
local function Link(kind, name)
    -- An id of its own per name, as the client's links have.
    if not linkIDs[name] then
        nextLinkID = nextLinkID + 1
        linkIDs[name] = nextLinkID
    end
    return ("|cff71d5ff|H%s:%d:0|h[%s]|h|r"):format(kind, linkIDs[name], name)
end

local BLINK, KICK, FIREBALL = Link("spell", "Blink"), Link("spell", "Kick"), Link("spell", "Fireball")
local SWORD = Link("item", "Thunderfury, Blessed Blade of the Windseeker")

local SPAM = {
    BLINK,
    "lol " .. BLINK,
    BLINK .. " " .. KICK .. FIREBALL,
    "{skull} " .. Link("talent", "Hot Streak") .. "!!!",
    "|cnIQ4:|Hachievement:6:x|h[Level 10]|h|r gg",
    SWORD .. SWORD .. SWORD,
}

local NOT_SPAM = {
    "what is " .. BLINK,
    BLINK .. "?",
    "what's " .. BLINK,
    SWORD .. " " .. Link("achievement", "Ahead of the Curve"),
    BLINK .. " |Hurl:www.example.com|h[www.example.com]|h",
    "group for " .. Link("achievement", "Ahead of the Curve"),
    -- One name, three item levels: three things for sale.
    "WTS |Hitem:1::1|h[Boots]|h |Hitem:1::2|h[Boots]|h |Hitem:1::3|h[Boots]|h",
    "LFM " .. Link("achievement", "Ahead of the Curve"),
    "LF " .. Link("enchant", "Enchant Weapon - Crusader"),
    Link("trade", "Blacksmithing"),
    SWORD,
    "WTS " .. SWORD .. " 500g",
    KICK .. " 5g",
    "open with " .. KICK .. " then " .. BLINK .. " and then " .. FIREBALL,
    KICK .. " got nerfed again in the patch",
    "no links here at all",
}

local trade = chatFrames[1]
assert(Deliver(trade, "CHAT_MSG_CHANNEL", BLINK, { guid = Stranger() }) == false,
    "spam was hidden while the setting was off")

-- On by itself, with the advert half off: the shared filter has to stay on and
-- has to stop hiding adverts.
PC.Config.hideGuildAds, PC.Config.hideChatSpam = false, true
PC.GuildAds:Sync()
assert(PC.GuildAds:IsInstalled(), "the filter came off with spam still being hidden")
assert(Deliver(trade, "CHAT_MSG_CHANNEL", ADVERTS[1], { guid = Stranger() }) == false,
    "an advert was hidden with only the spam setting on")

for _, line in ipairs(SPAM) do
    assert(Deliver(trade, "CHAT_MSG_CHANNEL", line, { guid = Stranger() }) == true, "spam not hidden: " .. line)
end
for _, line in ipairs(NOT_SPAM) do
    assert(Deliver(trade, "CHAT_MSG_CHANNEL", line, { guid = Stranger() }) == false, "ordinary line hidden: " .. line)
end

do
    local who = Stranger()
    local function Say(text, guid) return Deliver(trade, "CHAT_MSG_CHANNEL", text, { guid = guid or who }) end

    assert(Say("WTS boosts, cheap and fast") == false, "the first copy of a line was hidden")
    assert(Say("wts BOOSTS cheap and fast!!! {star}") == true, "a dressed-up repeat was not hidden")
    assert(Say("WTS boosts, cheap and fast", Stranger()) == false, "somebody else's first copy was hidden")
    assert(Say("inv pls") == false and Say("inv pls") == false, "a short reply said twice was hidden")

    assert(Say("Спасибо!") == false and Say("Спасибо!") == false, "a short Cyrillic reply said twice was hidden")
    assert(Say("Продаю бусты быстро") == false and Say("Продаю бусты быстро!") == true,
        "a repeated Cyrillic line was not hidden")
    assert(Say("WTS |Hitem:1::1|h[Boots of Speed]|h") == false and Say("WTS |Hitem:1::2|h[Boots of Speed]|h") == false,
        "a different item with the same name was taken for a repeat")
    assert(Say("wts:!! |Hitem:1::1|h[Boots of Speed]|h") == true, "a repeated item line was not hidden")

    Stubs.time = Stubs.time + 299
    assert(Say("WTS boosts, cheap and fast") == true, "a repeat inside five minutes was not hidden")
    Stubs.time = Stubs.time + 2
    assert(Say("WTS boosts, cheap and fast") == false, "a line was not shown again after five minutes")
    assert(Say("WTS boosts, cheap and fast") == true, "the five minutes did not start over")

    -- One line in several windows is one line, not a repeat of itself.
    for i = 1, 3 do
        assert(Deliver(chatFrames[i], "CHAT_MSG_CHANNEL", "selling flasks in the city", { lineID = 999998, guid = who }) == false,
            "a line was taken for a repeat of itself in another window")
    end

    for _ = 1, 2 do
        assert(Deliver(trade, "CHAT_MSG_CHANNEL", ADVERTS[1],
            { channel = "4. GuildRecruitment - City", base = "GuildRecruitment - City", guid = who }) == false,
            "a repeated advert in the GuildRecruitment channel was hidden as spam")
    end

    -- Portals: only from a mage, whatever else the line says.
    local mage = Stranger()
    local askedClass = 0
    _G.GetPlayerInfoByGUID = function(guid)
        askedClass = askedClass + 1
        if guid == mage then return "Magier", "MAGE" end
        if guid == who then return "Krieger", "WARRIOR" end
    end
    assert(Say("WTS PORTALS to all cities, 1g tips welcome", mage) == true, "a mage's portal advert was not hidden")
    assert(Say(Link("spell", "Portal: Stormwind") .. " 1g pst me", mage) == true, "a linked portal advert was not hidden")
    assert(Say("LF portal to Darnassus, tipping 2g", who) == false, "somebody asking for a portal was hidden")
    assert(Say("LF portal to Ironforge, tipping 2g", Stranger()) == false, "a sender of unknown class was hidden")
    assert(Say("LFM Opening of the Dark Portal, need tank", mage) == false, "a Dark Portal group was hidden")
    askedClass = 0
    assert(Say("need a tank for the dungeon", mage) == false, "a mage was hidden for something else")
    assert(askedClass == 0, "the class was asked for on a line with no portal in it")
    assert(Deliver(trade, "CHAT_MSG_WHISPER", "your portal is up", { guid = mage }) == false, "a mage's whisper was hidden")
    friendGUID = mage
    assert(Say("portal to Darnassus is up", mage) == false, "a friend's portal was hidden")
    _G.GetPlayerInfoByGUID = nil

    friendGUID = Stranger()
    assert(Say(BLINK, friendGUID) == false, "a friend's skill link was hidden")
    friendGUID = nil
    assert(Deliver(trade, "CHAT_MSG_WHISPER", BLINK, { guid = Stranger() }) == false, "a whisper was hidden as spam")
end

-- Both halves on, nothing hidden: still nothing asked of the client but the time.
PC.Config.hideGuildAds = true
PC.GuildAds:Sync()
Stubs.ResetCounts()
for i = 1, 400 do
    Deliver(trade, "CHAT_MSG_CHANNEL", SAMPLE[((i - 1) % #SAMPLE) + 1], { guid = Stranger() })
end
assert(Stubs.TotalCalls() == 0, "an ordinary line started asking the client things with spam hiding on")

PC.Config.hideChatSpam = false
PC.GuildAds:Sync()

--------------------------------------------------------------------------------
-- A big pull
--
-- The scenario this addon did not have and badly needed.
--
-- The client calls FCF_StartAlertFlash for every message that arrives in a
-- chat window which is not the one on screen. A docked combat log is exactly
-- that window, and a Mythic+ pull puts hundreds of lines a second into it. Any
-- hook on that function is on the path of every one of them.
--
-- Three hundred a second is a busy pull. The number to watch is not the total
-- but the shape: the first line of a flash does real work and every line after
-- it must do none, because the tab is already flashing and there is nothing to
-- say.
--------------------------------------------------------------------------------

local COMBAT_LOG_LINES_PER_SECOND = 300

-- Counting client calls is not enough here, and finding that out is the reason
-- this scenario exists twice. The work this hook used to do per line was pure
-- Lua - building a string to compare against the last one - and made no client
-- calls at all once it decided nothing had changed. The harness saw a flat zero
-- both before and after the fix. So what is counted is how many times the
-- repaint is entered, which is the thing that was actually happening three
-- thousand times.
local paints = 0
do
    local realPaint = PC.Tabs.Paint
    PC.Tabs.Paint = function(self, tab)
        paints = paints + 1
        return realPaint(self, tab)
    end
end

local function FloodCombatLog(lines)
    -- The combat log window is docked and not selected, which is what makes the
    -- client flash its tab.
    local logFrame = chatFrames[2]

    _G.FCF_StopAlertFlash(logFrame)

    paints = 0
    Stubs.ResetCounts()
    for _ = 1, lines do
        _G.FCF_StartAlertFlash(logFrame)
    end
    return Stubs.TotalCalls() / lines, paints
end

FloodCombatLog(50)
local perCombatLogLine, floodPaints = FloodCombatLog(3000)

-- The client also calls FCFTab_UpdateColors from the dock's own update path,
-- which an arriving message is enough to dirty. Same shape, same trap: repaint
-- on every call and a busy instance walks every window hundreds of times a
-- second to conclude nothing changed.
local function FloodTabColours(calls)
    paints = 0
    for _ = 1, calls do
        _G.FCFTab_UpdateColors(chatTabs[1], true)
    end
    return paints
end

FloodTabColours(50)
local colourPaints = FloodTabColours(3000)

assert(colourPaints == 0,
    ("%d repaints for 3000 FCFTab_UpdateColors calls with no selection change")
        :format(colourPaints))

-- The guard, asserted rather than described. Three thousand lines into a
-- flashing tab is one repaint; anything more means the hook has gone back to
-- doing work per line, which is what tanked a Mythic+ pull.
assert(floodPaints <= 2,
    ("%d repaints for 3000 combat log lines - the alert-flash hook is working per line again")
        :format(floodPaints))

--------------------------------------------------------------------------------
-- Being told to look again
--
-- The client fires UPDATE_CHAT_WINDOWS on every visit to the options panel,
-- every dock and undock, and some loading screens, and each one asks this addon
-- to re-apply itself to every window. Nothing has usually changed, so the honest
-- cost of being asked is close to zero - but only because each painter compares
-- what it is about to draw against what it drew last time. Without that this is
-- five textures a window, every time, forever.
--
-- Measured at one a second, which is far more often than the client asks.
--------------------------------------------------------------------------------

PC.Frames:Refresh()

local REFRESHES_PER_SECOND = 1

Stubs.ResetCounts()
for _ = 1, 200 do PC.Frames:Refresh() end
local perRefresh = Stubs.TotalCalls() / 200


--------------------------------------------------------------------------------
-- The idle claim
--
-- Every frame the addon created, hunted for an OnUpdate. WoW does not tick a
-- hidden frame, so a shown frame with a handler is the only thing that could
-- cost anything while nothing is happening.
--------------------------------------------------------------------------------

local function IdleCallsPerSecond()
    local handlers = {}
    for _, frame in ipairs(createdFrames) do
        local fn = frame:GetScript("OnUpdate")
        if fn and frame:IsShown() then
            handlers[#handlers + 1] = { frame = frame, fn = fn }
        end
    end

    if #handlers == 0 then return 0, 0 end

    Stubs.ResetCounts()
    local step = 1 / 144
    for _ = 1, 144 do
        Stubs.time = Stubs.time + step
        for _, handler in ipairs(handlers) do
            handler.fn(handler.frame, step)
        end
    end
    return Stubs.TotalCalls(), #handlers
end

local idleCalls, handlerCount = IdleCallsPerSecond()

return {
    {
        name = "chat flowing, 10 messages/sec",
        callsPerFrame = 0,
        callsPerSecond = perMessage * MESSAGES_PER_SECOND,
        idleCallsPerSecond = 0,
        notes = string.format(
            "%.2f client calls per message: the matcher is pure string work and never touches a widget",
            perMessage),
    },
    {
        name = "trade chat, 10 lines/sec, 1 in 5 a guild advert",
        callsPerFrame = 0,
        callsPerSecond = perTradeLine * MESSAGES_PER_SECOND,
        idleCallsPerSecond = 0,
        notes = string.format(
            "%.0f client calls per hidden advert, asking who the sender is to you; none for any other line",
            perAdvert),
    },
    {
        name = "switching tabs, 1/sec",
        callsPerFrame = 0,
        callsPerSecond = perTabSwitch * TAB_SWITCHES_PER_SECOND,
        idleCallsPerSecond = 0,
        notes = string.format(
            "%.0f calls to repaint the whole tab row; %d calls to skin every window at login, once",
            perTabSwitch, loginCalls),
    },
    {
        name = "combat log flooding, 300 lines/sec",
        callsPerFrame = 0,
        callsPerSecond = perCombatLogLine * COMBAT_LOG_LINES_PER_SECOND,
        idleCallsPerSecond = 0,
        notes = string.format(
            "%d repaint(s) for 3000 combat log lines and %d for 3000 dock updates: after the first, there is nothing to say",
            floodPaints, colourPaints),
    },
    {
        name = "told to re-apply, 1/sec",
        callsPerFrame = 0,
        callsPerSecond = perRefresh * REFRESHES_PER_SECOND,
        idleCallsPerSecond = 0,
        notes = string.format(
            "%.1f calls to re-apply the skin to every window when nothing has changed",
            perRefresh),
    },
    {
        name = "idle, chat on screen",
        callsPerFrame = 0,
        idleCallsPerSecond = idleCalls,
        notes = string.format("%d OnUpdate handlers installed anywhere in the addon", handlerCount),
    },
}

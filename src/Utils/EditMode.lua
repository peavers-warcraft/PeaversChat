local addonName, PC = ...

--------------------------------------------------------------------------------
-- Edit Mode
--
-- This addon does not own a frame - it restyles Blizzard's chat, which is
-- already a system in Edit Mode with its own position and size. So the settings
-- attach to that system rather than registering a frame of our own.
--
-- Position is the one place the two overlap. Edit Mode moves and sizes the chat
-- frame; positionEnabled below decides whether this addon overrides that with a
-- fixed spot instead, and the rest of the Position group only appears when it
-- does.
--------------------------------------------------------------------------------

local PeaversCommons = _G.PeaversCommons

local EditMode = {}
PC.EditMode = EditMode

--------------------------------------------------------------------------------
-- Applying a change
--
-- Every setting ends here: repaint what is already on screen so the change is
-- visible without typing a line of chat.
--------------------------------------------------------------------------------

function PC.ApplySetting()
    -- Both message filters install or remove themselves to match the
    -- settings, and the URL filter rebuilds its colour. Without this,
    -- switching one on here did nothing until a reload.
    if PC.GuildAds then PC.GuildAds:Sync() end
    if PC.Links then PC.Links:Refresh() end
    if PC.Channels then
        PC.Channels:Apply()
        PC.Channels:ApplyTimestamps()
    end
    if PC.Buttons then PC.Buttons:Refresh() end
    if PC.Frames then PC.Frames:Refresh() end
    if PC.Tabs then PC.Tabs:PaintAll() end
end

--------------------------------------------------------------------------------
-- Groups
--------------------------------------------------------------------------------

EditMode.SECTIONS = {
    { key = "frame", label = "Frame" },
    { key = "position", label = "Position" },
    { key = "padding", label = "Padding" },
    { key = "text", label = "Text" },
    { key = "tabs", label = "Tabs" },
    { key = "editbox", label = "Edit Box" },
    { key = "buttons", label = "Buttons" },
    { key = "scrollbar", label = "Scroll Bar" },
    { key = "links", label = "Links And Copy" },
    { key = "filters", label = "Filters" },
}

local function OnlyWhenPositioned(cfg) return not cfg.positionEnabled end

-- Every font Commons knows about, LibSharedMedia's included, behind an entry
-- that means "leave Blizzard's alone". A function rather than a list so a font
-- another addon registers after this one loads still turns up.
local function FontChoices()
    local list = { { value = "", label = "Blizzard default" } }
    local fonts = PeaversCommons.ConfigManager.GetFonts()
    local sorted = {}
    for path, name in pairs(fonts) do
        sorted[#sorted + 1] = { value = path, label = tostring(name) }
    end
    table.sort(sorted, function(a, b) return a.label < b.label end)
    for _, option in ipairs(sorted) do list[#list + 1] = option end
    return list
end

EditMode.ENTRIES = {
    ----------------------------------------------------------------- frame ---
    {
        key = "enabled", label = "Enabled", kind = "checkbox", section = "frame",
        default = true,
        desc = "Off gives the chat frame back to Blizzard.",
    },
    {
        key = "background", label = "Show A Background", kind = "checkbox",
        section = "frame", default = true, revealsOthers = true,
    },
    {
        key = "bgColor", label = "Background Colour", kind = "color", section = "frame",
        default = { r = 0.03, g = 0.045, b = 0.05 },
        hidden = function(cfg) return not cfg.background end,
    },
    {
        key = "bgAlpha", label = "Background Opacity", kind = "slider", section = "frame",
        min = 0, max = 1, step = 0.02, unit = "percent", default = 1,
        hidden = function(cfg) return not cfg.background end,
    },
    {
        key = "border", label = "Show A Border", kind = "checkbox", section = "frame",
        default = false, revealsOthers = true,
    },
    {
        key = "borderColor", label = "Border Colour", kind = "color", section = "frame",
        default = { r = 1, g = 1, b = 1 },
        hidden = function(cfg) return not cfg.border end,
    },
    {
        key = "borderAlpha", label = "Border Opacity", kind = "slider", section = "frame",
        min = 0.02, max = 1, step = 0.02, unit = "percent", default = 0.10,
        hidden = function(cfg) return not cfg.border end,
    },
    {
        key = "edgeToEdge", label = "Fill To The Edges", kind = "checkbox",
        section = "frame", default = true,
    },
    {
        key = "edgeToEdgeWithdrawn", label = "Fill To The Edges When Withdrawn",
        kind = "checkbox", section = "frame", default = false,
    },

    -------------------------------------------------------------- position ---
    {
        key = "positionEnabled", label = "Pin To A Fixed Spot", kind = "checkbox",
        section = "position", default = true, revealsOthers = true,
        desc = "Off leaves the chat frame to Edit Mode, which then moves and "
            .. "sizes it like any other frame.",
    },
    {
        key = "chatPoint", label = "Corner", kind = "dropdown", section = "position",
        fallback = "BOTTOMLEFT", hidden = OnlyWhenPositioned,
        values = {
            { value = "TOPLEFT", label = "Top left" },
            { value = "TOPRIGHT", label = "Top right" },
            { value = "BOTTOMLEFT", label = "Bottom left" },
            { value = "BOTTOMRIGHT", label = "Bottom right" },
        },
    },
    { key = "chatX", label = "X Offset", kind = "number", section = "position",
      default = 10, hidden = OnlyWhenPositioned },
    { key = "chatY", label = "Y Offset", kind = "number", section = "position",
      default = 33, hidden = OnlyWhenPositioned },
    {
        key = "chatWidth", label = "Width", kind = "number", section = "position",
        default = 508, hidden = OnlyWhenPositioned,
        desc = "Zero keeps whatever width the frame already has.",
    },
    {
        key = "chatHeight", label = "Height", kind = "number", section = "position",
        default = 181, hidden = OnlyWhenPositioned,
        desc = "Zero keeps whatever height the frame already has.",
    },

    --------------------------------------------------------------- padding ---
    {
        key = "paddingSplit", label = "Set Each Edge Separately", kind = "checkbox",
        section = "padding", default = true, revealsOthers = true,
    },
    {
        key = "padding", label = "Padding", kind = "slider", section = "padding",
        min = 0, max = 30, step = 1, unit = "px", default = 6,
        hidden = function(cfg) return cfg.paddingSplit end,
    },
    {
        key = "paddingLeft", label = "Left", kind = "slider", section = "padding",
        min = 0, max = 30, step = 1, unit = "px", default = 7,
        hidden = function(cfg) return not cfg.paddingSplit end,
    },
    {
        key = "paddingRight", label = "Right", kind = "slider", section = "padding",
        min = 0, max = 30, step = 1, unit = "px", default = 5,
        hidden = function(cfg) return not cfg.paddingSplit end,
    },
    {
        key = "paddingTop", label = "Top", kind = "slider", section = "padding",
        min = 0, max = 30, step = 1, unit = "px", default = 5,
        hidden = function(cfg) return not cfg.paddingSplit end,
    },
    {
        key = "paddingBottom", label = "Bottom", kind = "slider", section = "padding",
        min = 0, max = 30, step = 1, unit = "px", default = 5,
        hidden = function(cfg) return not cfg.paddingSplit end,
    },

    ------------------------------------------------------------------ text ---
    {
        -- Spelled out rather than taken from the common fontFace entry, whose
        -- fallback is the collection's display face: chat is read, not
        -- glanced at, and an upgrade should not change anybody's chat font.
        key = "fontFace", label = "Chat Font", kind = "dropdown", section = "text",
        values = FontChoices, fallback = "",
        desc = "Also used by the edit box. Includes fonts from LibSharedMedia.",
    },
    {
        key = "fontSize", label = "Font Size", kind = "slider", section = "text",
        min = 8, max = 24, step = 1, unit = "pt", default = 12,
    },
    {
        -- Three-way here, not the tick most addons store, so the outline is
        -- spelled out rather than left to the common schema.
        key = "fontOutline", label = "Font Outline", kind = "dropdown",
        section = "text", fallback = "NONE",
        values = {
            { value = "NONE", label = "None" },
            { value = "OUTLINE", label = "Outline" },
            { value = "THICKOUTLINE", label = "Thick outline" },
        },
    },
    { key = "shadow", label = "Text Shadow", kind = "checkbox", section = "text", default = true },
    {
        key = "fading", label = "Fade Old Messages", kind = "checkbox",
        section = "text", default = false, revealsOthers = true,
    },
    {
        key = "timeVisible", label = "Fade After", kind = "slider", section = "text",
        min = 10, max = 600, step = 10, default = 120,
        hidden = function(cfg) return not cfg.fading end,
    },
    {
        key = "maxLines", label = "Scrollback Lines", kind = "slider", section = "text",
        min = 100, max = 5000, step = 100, default = 1000,
        hidden = function() return not PC.Skin.CanResizeBuffer() end,
    },
    {
        key = "timestamps", label = "Timestamps", kind = "dropdown", section = "text",
        fallback = "default",
        values = {
            { value = "default", label = "Leave Blizzard's setting alone" },
            { value = "none", label = "None" },
            { value = "hm", label = "13:45" },
            { value = "hms", label = "13:45:07" },
        },
    },
    {
        key = "shortChannelNames", label = "Short Channel Names", kind = "checkbox",
        section = "text", default = false,
    },
    {
        key = "shortChannelNamesWithdrawn", label = "Short Names When Withdrawn",
        kind = "checkbox", section = "text", default = false,
    },

    ------------------------------------------------------------------ tabs ---
    {
        key = "styleTabs", label = "Restyle The Tabs", kind = "checkbox",
        section = "tabs", default = true, revealsOthers = true,
    },
    {
        key = "tabStyle", label = "Tab Style", kind = "dropdown", section = "tabs",
        fallback = "boxed", hidden = function(cfg) return not cfg.styleTabs end,
        values = {
            { value = "boxed", label = "A box for each tab" },
            { value = "text", label = "The name alone" },
        },
    },
    {
        key = "tabFontSize", label = "Tab Font Size", kind = "slider", section = "tabs",
        min = 8, max = 20, step = 1, unit = "pt", default = 10,
        hidden = function(cfg) return not cfg.styleTabs end,
    },
    {
        key = "tabFont", label = "Tab Font", kind = "dropdown", section = "tabs",
        values = FontChoices, fallback = "",
        hidden = function(cfg) return not cfg.styleTabs end,
    },
    {
        key = "tabsInside", label = "Tabs Inside The Frame", kind = "checkbox",
        section = "tabs", default = true,
        hidden = function(cfg) return not cfg.styleTabs end,
    },
    {
        key = "tabStripHeight", label = "Tab Strip Height", kind = "slider",
        section = "tabs", min = 0, max = 40, step = 1, unit = "px", default = 0,
        desc = "Zero sizes the strip to the tab text.",
        hidden = function(cfg) return not cfg.styleTabs end,
    },
    {
        key = "tabUppercase", label = "Uppercase Tab Names", kind = "checkbox",
        section = "tabs", default = false,
        hidden = function(cfg) return not cfg.styleTabs end,
    },
    {
        key = "tabUnderline", label = "Underline The Selected Tab", kind = "checkbox",
        section = "tabs", default = true, revealsOthers = true,
        hidden = function(cfg) return not cfg.styleTabs end,
    },
    {
        key = "tabUnderlineColorMode", label = "Underline Colour", kind = "dropdown",
        section = "tabs", fallback = "class", revealsOthers = true,
        hidden = function(cfg) return not cfg.styleTabs or not cfg.tabUnderline end,
        values = {
            { value = "accent", label = "Accent colour" },
            { value = "class", label = "Class colour" },
            { value = "custom", label = "Custom colour" },
        },
    },
    {
        key = "tabUnderlineColor", label = "Custom Underline Colour", kind = "color",
        section = "tabs", default = { r = 1, g = 1, b = 1 },
        hidden = function(cfg)
            return not cfg.styleTabs or not cfg.tabUnderline or cfg.tabUnderlineColorMode ~= "custom"
        end,
    },
    {
        key = "tabTextColor", label = "Tab Text Colour", kind = "color", section = "tabs",
        default = { r = 0.580, g = 0.580, b = 0.580 },
        hidden = function(cfg) return not cfg.styleTabs end,
    },
    {
        key = "tabSelectedColor", label = "Selected Tab Colour", kind = "color",
        section = "tabs", default = { r = 1, g = 1, b = 1 },
        hidden = function(cfg) return not cfg.styleTabs end,
    },
    {
        key = "accentColor", label = "Accent Colour", kind = "color", section = "tabs",
        default = { r = 0.506, g = 0.549, b = 0.973 },
        hidden = function(cfg) return not cfg.styleTabs end,
    },

    --------------------------------------------------------------- editbox ---
    {
        key = "styleEditBox", label = "Restyle The Edit Box", kind = "checkbox",
        section = "editbox", default = true, revealsOthers = true,
    },
    {
        key = "editBoxPosition", label = "Position", kind = "dropdown", section = "editbox",
        fallback = "bottom", hidden = function(cfg) return not cfg.styleEditBox end,
        values = {
            { value = "bottom", label = "Below the chat frame" },
            { value = "top", label = "Above the chat frame" },
            { value = "blizzard", label = "Where Blizzard puts it" },
        },
    },
    {
        key = "editBoxAttached", label = "Join It To The Chat Frame", kind = "checkbox",
        section = "editbox", default = true,
        desc = "No gap: the edit box shares the frame's bottom edge.",
        hidden = function(cfg)
            return not cfg.styleEditBox or (cfg.editBoxPosition or "bottom") ~= "bottom"
        end,
    },
    {
        key = "editBoxHeight", label = "Height", kind = "slider", section = "editbox",
        min = 14, max = 40, step = 1, unit = "px", default = 22,
        hidden = function(cfg) return not cfg.styleEditBox end,
    },
    {
        key = "editBoxChannelColor", label = "Colour By Channel", kind = "checkbox",
        section = "editbox", default = true,
        hidden = function(cfg) return not cfg.styleEditBox end,
    },
    {
        key = "altArrowKeys", label = "Alt With Arrow Keys Moves The Cursor",
        kind = "checkbox", section = "editbox", default = true,
    },

    --------------------------------------------------------------- buttons ---
    -- All off by default bar one: everything here duplicates something reachable
    -- elsewhere, which is why the frame is cleaner without them.
    { key = "showMenuButton", label = "Chat Menu", kind = "checkbox", section = "buttons", default = false },
    {
        key = "showSocialButton", label = "Social Button", kind = "checkbox",
        section = "buttons", default = false,
        desc = "The group finder toast beside the chat window, or the friends "
            .. "button on clients that have no toast.",
    },
    { key = "showScrollButtons", label = "Scroll Buttons", kind = "checkbox", section = "buttons", default = false },
    {
        key = "showBottomButton", label = "Jump To Newest", kind = "checkbox",
        section = "buttons", default = true,
        desc = "The one that earns its place: nothing else tells you there is "
            .. "unread chat below.",
    },
    { key = "showVoiceButtons", label = "Voice Buttons", kind = "checkbox", section = "buttons", default = false },
    { key = "showCombatLogBar", label = "Combat Log Filter Bar", kind = "checkbox", section = "buttons", default = false },

    ------------------------------------------------------------- scrollbar ---
    -- Off by default, and the rest of the group only appears once it is on.
    {
        key = "scrollBar", label = "Show A Scroll Bar", kind = "checkbox",
        section = "scrollbar", default = false, revealsOthers = true,
        desc = "A thin flat bar down the right edge of the window, drawn in the "
            .. "window's own colours rather than Blizzard's.",
    },
    {
        key = "scrollBarVisibility", label = "Scroll Bar Shows", kind = "dropdown",
        section = "scrollbar", fallback = "hover",
        hidden = function(cfg) return not cfg.scrollBar end,
        values = {
            { value = "hover", label = "Only while hovered" },
            { value = "dim", label = "Dimmed until hovered" },
            { value = "always", label = "Always" },
        },
    },
    {
        key = "scrollBarWidth", label = "Scroll Bar Width", kind = "slider",
        section = "scrollbar", min = 2, max = 12, step = 1, unit = "px", default = 4,
        hidden = function(cfg) return not cfg.scrollBar end,
    },
    {
        key = "scrollBarColor", label = "Scroll Bar Colour", kind = "color",
        section = "scrollbar", default = { r = 0.400, g = 0.400, b = 0.400 },
        hidden = function(cfg) return not cfg.scrollBar end,
        desc = "The thumb takes this colour; the track behind it is the same "
            .. "colour, faint.",
    },

    ----------------------------------------------------------------- links ---
    {
        key = "urlLinks", label = "Make URLs Clickable", kind = "checkbox",
        section = "links", default = true, revealsOthers = true,
    },
    {
        key = "urlColor", label = "Link Colour", kind = "color", section = "links",
        default = { r = 0.506, g = 0.549, b = 0.973 },
        hidden = function(cfg) return not cfg.urlLinks end,
    },
    {
        key = "urlBrackets", label = "Wrap Links In Brackets", kind = "checkbox",
        section = "links", default = true,
        hidden = function(cfg) return not cfg.urlLinks end,
    },
    {
        key = "copyButton", label = "Show A Copy Button", kind = "checkbox",
        section = "links", default = true, revealsOthers = true,
    },
    {
        key = "copyStripColors", label = "Copy Without Colours", kind = "checkbox",
        section = "links", default = true,
        hidden = function(cfg) return not cfg.copyButton end,
    },
    {
        key = "copyButtonVisibility", label = "Copy Button Shows", kind = "dropdown",
        section = "links", fallback = "dim",
        hidden = function(cfg) return not cfg.copyButton end,
        values = {
            { value = "dim", label = "Dimmed until hovered" },
            { value = "always", label = "Always" },
            { value = "hover", label = "Only while hovered" },
        },
    },
    {
        key = "copyIconSize", label = "Copy Icon Size", kind = "slider", section = "links",
        min = 8, max = 20, step = 1, unit = "px", default = 11,
        hidden = function(cfg) return not cfg.copyButton end,
    },

    --------------------------------------------------------------- filters ---
    {
        key = "hideGuildAds", label = "Hide Guild Adverts", kind = "checkbox",
        section = "filters", default = false,
        desc = "Hides guild recruitment in public channels, say, yell and whispers "
            .. "from strangers: any line with \"recruit\" or a <Guild Name> in it, and "
            .. "adverts that read like one without. Friends, guildmates and your "
            .. "group are never hidden. /pchat ads shows what went and why; "
            .. "/pchat ads words edits the list.",
    },
    {
        key = "hideChatSpam", label = "Hide Skill And Repeat Spam", kind = "checkbox",
        section = "filters", default = false,
        desc = "Hides lines that are only spell, talent or achievement links, mages "
            .. "advertising portals, and the same line repeated by one person within five minutes, in public "
            .. "channels, say and yell. Friends, guildmates and your group are never "
            .. "hidden. /pchat spam shows what went and why.",
    },
}

--------------------------------------------------------------------------------
-- Registration
--------------------------------------------------------------------------------

function EditMode:BuildSchema()
    if self.schema then return self.schema end

    self.schema = PeaversCommons.SettingsSchema:New({
        config = PC.Config,
        sections = self.SECTIONS,
        entries = self.ENTRIES,
        apply = function() PC.ApplySetting() end,
    })

    return self.schema
end

function EditMode:Register()
    if not PeaversCommons.EditMode or not PeaversCommons.EditMode.available then
        return false
    end
    if not (Enum and Enum.EditModeSystem and Enum.EditModeSystem.ChatFrame) then
        return false
    end

    PeaversCommons.EditMode:RegisterSystem({
        systemID = Enum.EditModeSystem.ChatFrame,
        name = "Peavers Chat",
        schema = self:BuildSchema(),
    })

    return true
end

return EditMode

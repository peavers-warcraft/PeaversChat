--------------------------------------------------------------------------------
-- PeaversChat Configuration
--
-- Account-wide by design. What the chat window looks like and which buttons sit
-- around it are properties of the screen rather than of the character, so this
-- uses the flat (non-profile) ConfigManager variant, exactly as PeaversToolTip
-- and PeaversMiniMap do.
--
-- The defaults are the product. The brief for this addon was "out of the box
-- quality with a few tweak points", so a fresh install is already the finished
-- look: a translucent slate panel with a faint hairline, boxed tabs with an
-- accent line under the one you are reading, the input box attached to the
-- foot of the window, every piece of Blizzard's chrome around the frame gone,
-- URLs clickable, and a copy button where you can see it. Nothing below needs touching to get there.
--------------------------------------------------------------------------------

local addonName, PC = ...

local PeaversCommons = _G.PeaversCommons
local ConfigManager = PeaversCommons.ConfigManager

PC.name = PC.name or addonName

local PC_DEFAULTS = {
    -- Master toggle. Off restores Blizzard's own chat, live, without a reload.
    enabled = true,

    ----------------------------------------------------------------------------
    -- The box
    --
    -- Colours are spelled out rather than read from PeaversCommons.Theme so that
    -- a future reskin of the config UI does not silently restyle everybody's
    -- chat window. The fill is a cool near-black slate rather than pure black,
    -- which reads as a surface rather than a hole; the hairline is white at a
    -- tenth of its strength, which reads as an edge on any background.
    --
    -- 0.65 alpha rather than the config UI's 0.97: chat sits over the world for
    -- hours at a time, and a fully opaque slab in the corner of the screen is a
    -- different thing from an opaque settings panel you open for a minute.
    --
    -- A saved setting shadows its default forever, so changing these only
    -- changes fresh installs. The keys that are new in style version 2 are set
    -- to the old look for anybody upgrading; see Main.lua.
    ----------------------------------------------------------------------------
    background = true,
    bgColor = { r = 0.03, g = 0.045, b = 0.05 },
    bgAlpha = 1,
    border = false,
    borderColor = { r = 1, g = 1, b = 1 },
    borderAlpha = 0.10,
    styleVersion = 2,
    -- Padding is per side. How much room the text wants from the border differs
    -- by edge: the left is where every line starts and is the one you actually
    -- read against, the right is ragged, the top sits under a tab row and the
    -- bottom over an edit box.
    paddingLeft = 7,
    paddingRight = 5,
    paddingTop = 5,
    paddingBottom = 5,

    -- Legacy. Read once to seed the four above for anybody upgrading, then
    -- never again. Kept in the defaults so migration has something to read on a
    -- profile that predates the split.
    padding = 6,
    paddingSplit = true,

    -- Blizzard gives every chat window a clamping inset, which is why dragging
    -- one to the left of the screen stops short against nothing you can see.
    -- Cleared once per window, out of combat, and never hooked.
    -- NOTE: this lets you drag the window to the edge. It does not move it.
    -- Moving is positionEnabled, below - the two get confused constantly, and
    -- somebody who switches this on and waits for the window to travel is
    -- waiting for a feature that lives a few lines further down.
    edgeToEdge = true,
    edgeToEdgeWithdrawn = false,

    ----------------------------------------------------------------------------
    -- Where the window sits
    --
    -- On for fresh installs only: a saved setting shadows its default, so an
    -- upgrade never starts moving a window somebody already arranged.
    --
    -- Only the dock leader is placed; docked windows follow it.
    ----------------------------------------------------------------------------
    positionEnabled = true,
    chatPoint = "BOTTOMLEFT",
    -- The corner of the screen `chatPoint` is measured from. Stored because
    -- GetPoint returns it and an anchor does not round-trip without it: a window
    -- whose TOPLEFT sits against the screen's BOTTOMLEFT is not the same window
    -- as one whose TOPLEFT sits against the screen's TOPLEFT, and replaying the
    -- second when the first was captured moves it a screen height. nil means the
    -- same corner, which is what every position written before this existed
    -- meant and what the settings page still writes.
    chatRelativePoint = "BOTTOMLEFT",
    chatX = 10,
    chatY = 33,
    -- 0 means "leave the size alone", which is what somebody who wants the
    -- window moved but not resized is asking for.
    chatWidth = 508,
    chatHeight = 181,

    ----------------------------------------------------------------------------
    -- Text
    ----------------------------------------------------------------------------
    fontSize = 12,
    -- Same rule as tabFont below: empty keeps Blizzard's chat font. Anything
    -- else is a font file path, from the bundled faces or LibSharedMedia.
    fontFace = "",
    fontOutline = "NONE",       -- "NONE" | "OUTLINE" | "THICKOUTLINE"
    shadow = true,

    -- Blizzard fades chat out after two minutes. Off by default: the whole point
    -- of a chat log is that it is still there when you look back at it.
    fading = false,
    timeVisible = 120,

    -- Blizzard keeps 128 lines. A copy button is worth much more against a
    -- buffer you can actually scroll back through, and the cost of a longer one
    -- is memory the client was going to allocate lazily anyway. Ignored where
    -- resizing breaks battleground chat - see Skin.CanResizeBuffer.
    maxLines = 1000,

    ----------------------------------------------------------------------------
    -- Tabs
    ----------------------------------------------------------------------------
    styleTabs = true,
    tabFontSize = 10,

    -- Empty means "whatever font the tab already had", which is Blizzard's and
    -- is correct in every locale. A chosen font is only applied when the client
    -- can render the locale with it.
    tabFont = "Fonts\\ARIALN.TTF",

    -- The window's background reaches up over the tab strip, so the tabs sit
    -- inside the box rather than balanced on top of it. 0 measures how far the
    -- tabs actually reach; anything else overrides that measurement.
    tabsInside = true,
    tabStripHeight = 0,
    -- "boxed" gives every tab a box of its own; "text" is the word alone.
    tabStyle = "boxed",
    tabUppercase = false,
    tabUnderline = true,
    tabTextColor = { r = 0.580, g = 0.580, b = 0.580 },
    tabSelectedColor = { r = 1.000, g = 1.000, b = 1.000 },
    accentColor = { r = 0.506, g = 0.549, b = 0.973 },
    -- The selected tab's line: "accent" | "class" (your class) | "custom".
    tabUnderlineColorMode = "class",
    tabUnderlineColor = { r = 1, g = 1, b = 1 },

    ----------------------------------------------------------------------------
    -- Edit box
    ----------------------------------------------------------------------------
    styleEditBox = true,
    editBoxPosition = "bottom",     -- "bottom" | "top" | "blizzard"
    editBoxHeight = 22,
    -- Below the window with no gap, sharing its bottom edge, so the two read
    -- as one panel. Only means anything with editBoxPosition = "bottom".
    editBoxAttached = true,

    -- Blizzard binds the arrow keys to chat history unless Alt is held. Off here
    -- means the arrows move the cursor, like every other text field on the
    -- machine, which is what people expect the first time they mistype a word.
    altArrowKeys = true,

    -- The edit box border takes the colour of the channel you are about to
    -- speak in, so /g and /w look different before you have read the header.
    editBoxChannelColor = true,

    ----------------------------------------------------------------------------
    -- Buttons
    --
    -- All off by default. Everything they do has a keybind, a slash command or a
    -- menu behind it, and the row of gold icons round the frame is most of what
    -- makes the default chat window look like the default chat window.
    ----------------------------------------------------------------------------
    showMenuButton = false,     -- the chat menu, bottom-left
    showSocialButton = false,   -- QuickJoinToast on retail, FriendsMicroButton on Classic
    showScrollButtons = false,  -- page up / page down
    showBottomButton = true,    -- jump to the newest message (earns its place)
    showVoiceButtons = false,   -- channel, mute, deafen
    showCombatLogBar = false,   -- Blizzard_CombatLog's gold quick-filter strip

    ----------------------------------------------------------------------------
    -- Scroll bar
    --
    -- Off. Blizzard's own scrollbar is hidden with the rest of the chrome above,
    -- and this draws a flat one in the window's colours instead - but a chat
    -- window that has never had a scrollbar should not grow one because the
    -- addon updated. Switched on from the settings page by anybody who wants it.
    --
    -- Hover is the default once it is on, and is the one setting in this block
    -- that hides a control. In the other two the bar is on screen and clickable
    -- at all times.
    ----------------------------------------------------------------------------
    scrollBar = false,
    scrollBarVisibility = "hover",  -- "hover" | "dim" | "always"
    scrollBarWidth = 4,
    scrollBarColor = { r = 0.400, g = 0.400, b = 0.400 },

    ----------------------------------------------------------------------------
    -- Links
    ----------------------------------------------------------------------------
    urlLinks = true,
    urlColor = { r = 0.506, g = 0.549, b = 0.973 },
    urlBrackets = true,

    ----------------------------------------------------------------------------
    -- Guild adverts
    --
    -- Off. A filter that hides other people's messages is not something anybody
    -- should find switched on by an update: a line that never arrives cannot
    -- tell you it was hidden. Switched on from the settings page or with
    -- /pchat ads on, and once on, nothing it hides is lost - /pchat ads lists
    -- every line it took and why, and the first time it hides one it says so.
    --
    -- The words hide a line on their own, before any of the evidence rules are
    -- consulted. "<*>" is any name in angle brackets.
    ----------------------------------------------------------------------------
    hideGuildAds = false,
    guildAdWords = { "recruit", "<*>" },
    guildAdsNoticed = false,

    -- Skill links with nothing said around them, and the same line over and
    -- over from one person. Off, and logged, for the same reasons.
    hideChatSpam = false,
    chatSpamNoticed = false,

    ----------------------------------------------------------------------------
    -- Copy
    ----------------------------------------------------------------------------
    copyButton = true,
    copyStripColors = true,

    -- "dim" keeps the mark faintly visible at all times, which is the rule this
    -- suite holds to: no click target you cannot see. "hover" is the exception,
    -- for anybody who would rather have nothing there at all.
    copyButtonVisibility = "dim",   -- "dim" | "always" | "hover"
    copyIconSize = 11,

    ----------------------------------------------------------------------------
    -- Channels
    ----------------------------------------------------------------------------
    -- Off. The bracket these rewrite is the display text of a channel
    -- hyperlink, and altering a hyperlink's display text is not the same kind
    -- of edit as changing a word. Say is the one channel with no hyperlink in
    -- its format string, and say is the one channel that kept working.
    shortChannelNames = false,
    shortChannelNamesWithdrawn = false,
    -- "default" leaves whatever the player already set in the game's own
    -- options; "none", "hm" or "hms" are turned into the CVar's own format by
    -- Channels:ApplyTimestamps. A raw format string from an older build is
    -- still honoured.
    timestamps = "default",

    -- Where /pchat minimal keeps what it turned off, so it can put it back.
    minimalBackup = {},

    -- Where /pchat without keeps what it removed, so it can be put back.
    withoutBackup = {},

    debugMode = false,
    DEBUG_ENABLED = false,
}

PC.Config = ConfigManager:New(PC, PC_DEFAULTS, {
    savedVariablesName = "PeaversChatDB",
})

return PC.Config

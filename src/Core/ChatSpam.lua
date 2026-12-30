--------------------------------------------------------------------------------
-- Chat spam
--
-- The rules for the lines nobody meant to say anything with. Four of them:
--
--  1. Skill links with next to nothing around them: "[Blink]", "lol [Fireball]",
--     "[Kick] [Kick] [Kick]". Spells, talents and achievements. A line that
--     asks, trades or forms a group ("LFM [Mythic: ...]", "what is [Blink]?")
--     is left alone, and so is one with a sentence around the links.
--  2. The same link three times over in one line, whatever kind of link it is.
--  3. The same line again from the same person within five minutes, whatever it
--     says. The first copy is always shown, and one more every five minutes for
--     as long as it goes on, so a group that is still looking is still seen.
--     Case, punctuation and raid icons do not make it a different line.
--  4. The word "portal" from a mage, linked or typed: portals for sale. Anybody
--     else saying it is looking for one, and is left alone.
--
-- Off by default, for the same reason the guild advert filter is. Channels, say
-- and yell only: a stranger whispering you twice may well want an answer.
--
-- Rules only. The message filter, the people who are never hidden and the log
-- of what went all belong to GuildAds, which asks here once per line - one
-- filter on the client's chat events rather than two.
--
-- Cost: rule 3 has to remember every line, so each costs a few string passes, a
-- small table and one GetTime. Rule 4 asks the client for the sender's class,
-- but only about a line with the word in it.
--------------------------------------------------------------------------------

local _, PC = ...

local ChatSpam = {}
PC.ChatSpam = ChatSpam

local find, match, gmatch, gsub, lower = string.find, string.match, string.gmatch, string.gsub, string.lower

-- Enchants, professions and items are not here: those links are how people
-- trade, and a bare one in Trade is a shop window.
local SKILL_LINKS = {
    spell = true, talent = true, pvptal = true, achievement = true,
}

-- One of these outside the links means the line is after something.
local PURPOSE = {
    wts = true, wtb = true, wtt = true, sell = true, selling = true, buy = true,
    buying = true, lf = true, lfg = true, lfm = true, lfw = true, looking = true,
    need = true, want = true, inv = true, invite = true, pst = true, free = true,
    what = true, whats = true, how = true, where = true, which = true,
    who = true, why = true, when = true, does = true, is = true, anyone = true,
    any = true, can = true, group = true, forming = true, invites = true,
    trade = true, trading = true,
}

local SAME_LINK_LIMIT = 3

--- Whether the links in a line are all it is. Returns the reason, or nil.
local function LinkSpam(msg)
    if not find(msg, "|H", 1, true) then return nil end

    local skills, others, seen = 0, 0, {}
    -- Counted by what is linked, not by name: three drops of one item at
    -- different item levels read the same and are three different things.
    for link, kind in gmatch(msg, "|H((%a+)[^|]*)|h.-|h") do
        if SKILL_LINKS[kind] then skills = skills + 1 else others = others + 1 end
        seen[link] = (seen[link] or 0) + 1
        if seen[link] == SAME_LINK_LIMIT then return "the same link over and over" end
    end
    -- An item, a profession or a web address beside the skill is something said.
    if skills == 0 or others > 0 then return nil end

    local rest = lower(PC.GuildAds.Readable((gsub(msg, "|H.-|h.-|h", " "))))
    -- A question, or a number: a price, a key level, a head count.
    if find(rest, "[%?%d]") then return nil end

    local words = 0
    for word in gmatch(rest, "[%w\128-\255']+") do
        -- "what's" and "who's" ask as much as "what" and "who" do.
        if PURPOSE[word] or PURPOSE[match(word, "^[^']*")] then return nil end
        words = words + 1
    end

    -- One link carries at most two words, and each further link one more, so
    -- "open with [A] then [B] then [C]" is still somebody explaining.
    if words > skills + 1 then return nil end
    return skills == 1 and "a skill link and nothing else" or "skill links and nothing else"
end

local REPEAT_WINDOW = 300
-- "yes" and "inv pls" are said twice by people who mean it both times.
-- In characters, not bytes: a Cyrillic letter is two and a Chinese one three.
local REPEAT_MIN_LENGTH = 12

-- When each line was last shown, by sender. Two tables turned over once a
-- window: anything in the older one when it is dropped has already expired, so
-- a night in Trade holds ten minutes of lines at most.
local recent, older, turnedAt = {}, {}, 0

local function IsRepeat(msg, sender)
    if type(sender) ~= "string" or sender == "" then return false end

    local text = gsub(lower(PC.GuildAds.Readable(msg)), "[%s%p%c]+", "")
    if #gsub(text, "[\128-\191]", "") < REPEAT_MIN_LENGTH then return false end

    -- Two items can share a name, so what is linked is part of what was said.
    for link in gmatch(msg, "|H([^|]*)|h") do text = text .. " " .. link end

    local now = _G.GetTime()
    if now - turnedAt >= REPEAT_WINDOW then
        recent, older, turnedAt = {}, recent, now
    end

    local key = sender .. " " .. text
    local shownAt = recent[key] or older[key]
    if shownAt and now - shownAt < REPEAT_WINDOW then return true end

    recent[key] = now
    return false
end

--- Whether a mage is selling portals. A sender the client knows nothing about
--- yet has no class, and gets the benefit of the doubt.
local function IsPortalAdvert(msg, guid)
    -- The Dark Portal is a place and a dungeon, not something a mage can sell.
    local text = gsub(lower(PC.GuildAds.Readable(msg)), "dark%s+portal", "")
    if not find(text, "portal", 1, true) then return false end
    if type(guid) ~= "string" or guid == "" or type(_G.GetPlayerInfoByGUID) ~= "function" then return false end

    local _, class = _G.GetPlayerInfoByGUID(guid)
    return class == "MAGE"
end

--- Why a line is spam, or nil when it is not. Called once per line: asking
--- twice about the same one would call the second a repeat.
function ChatSpam:Reason(event, msg, author, guid)
    if event == "CHAT_MSG_WHISPER" then return nil end

    local reason = LinkSpam(msg)
    if reason then return reason end
    if IsPortalAdvert(msg, guid) then return "a mage selling portals" end

    local sender = type(guid) == "string" and guid ~= "" and guid or author
    if IsRepeat(msg, sender) then return "said the same thing in the last five minutes" end
    return nil
end

return ChatSpam

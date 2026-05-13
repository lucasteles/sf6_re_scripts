-- Begin Utils
-- {{INJECT_UTILS}} --
-- End Utils
--
BOX_SCALE = 0.01
PROP_PADDING = 5

local function create_player_config(name)
    return {
        name = name,
        properties = true,
        position = true,
        box_size = false,
        hide_all = true,
        hitboxes = true,
        hurtboxes = true,
        pushboxes = true,
        throwboxes = true,
        throwhurtboxes = true,
        armorboxes = true,
        proximityboxes = true,
        uniqueboxes = true,
        clashbox = true
    }
end

local p1 = create_player_config("Player 1")
local p2 = create_player_config("Player 2")

local Colors = {
    White = 0xFFFFFFFF,
    HitBox = 0x6D0040C0,
    ThrowBox = 0x6DD080FF,
    ClashBox = 0x5D3891E6,
    ProximityBox = 0x405b5b5b,
    PushBox = 0x1000FFFF,
    HurtBox = 0x2000FF00,
    ThrowHurtBox = 0x20FF0000,
    ArmorBox = 0x40FF0040,
    UniqueBox = 0x6DEEFF00
}

local CondFlags = {
    NoStanding = 16, -- Can't hit standing opponent
    NoCrouching = 32, -- Can't hit crouching opponents
    NoAirborne = 64, -- Can't hit airborne
    NoHitFront = 256, -- Can't hit in front of the player
    NoHitBehind = 512, -- Can't hit behind the player
    ComboOnlyStrike = 262144, -- Strike that can only hit a juggled/combo'd opponent
    ComboOnlyProjectile = 524288 -- Projectile that can only hit a juggled/combo'd opponent
}

local HitType = {
    Projectile = 1,
    Strike = 2
}

local HurtBoxType = {
    Armor = 1,
    Parry = 2
}

local Invuln = {
    Stand = 1, -- Stand Attack Intangibility
    Crouch = 2, -- Crouch Attack Intangibility
    Air = 4, -- Air Attack Intangibility
    CrossUp = 64, -- Cross-Up Attack Intangibility
    Reverse = 128 -- Reverse Hit Intangibility
}

function draw.box(pos, size, color, border_color)
    border_color = border_color or (color | 0xFF000000)
    draw.outline_rect(pos.x, pos.y, size.x, size.y, border_color)
    draw.filled_rect(pos.x, pos.y, size.x, size.y, color)
end

function draw.point(pos, radius, color, segs)
    radius = radius or 14
    color = color or Colors.White
    segs = segs or radius
    draw.filled_circle(pos.x, pos.y, radius, color, segs);
end

local function sfix_box(box)
    if box ~= nil then
        local pos, size = sfix_rect(box)
        pos = pos * BOX_SCALE
        size = size * BOX_SCALE

        -- fix position and size
        pos.x = pos.x - size.x
        pos.y = pos.y - size.y

        local topLeft = draw.world_to_screen(vec3(pos.x - size.x, pos.y + size.y))
        local topRight = draw.world_to_screen(vec3(pos.x + size.x, pos.y + size.y))
        local bottomLeft = draw.world_to_screen(vec3(pos.x - size.x, pos.y - size.y))
        local bottomRight = draw.world_to_screen(vec3(pos.x + size.x, pos.y - size.y))

        if topLeft and topRight and bottomLeft and bottomRight then
            local finalPos = vec2((topLeft.x + topRight.x) / 2, (bottomLeft.y + topLeft.y) / 2)
            local finalSize = vec2((topRight.x - topLeft.x), (topLeft.y - bottomLeft.y))
            return finalPos, finalSize
        end
    end

    return nil, nil
end

local function sfix_vec2_screen(value)
    local point = sfix_vec2(value) * BOX_SCALE
    return draw.world_to_screen(point:to_vec3())
end

local function box_size_str(box)
    local w = sfix_int(box.SizeX) * 2
    local h = sfix_int(box.SizeY) * 2
    return w .. " x " .. h
end

local function draw_hitbox_attr(display, box, pos, size)
    -- Identify hitbox properties
    local finalString = ""

    if display.properties then
        local hitboxExceptions = "Can't Hit "

        if flagged(box.CondFlag, CondFlags.NoStanding) then
            hitboxExceptions = hitboxExceptions .. "Standing, "
        end
        if flagged(box.CondFlag, CondFlags.NoCrouching) then
            hitboxExceptions = hitboxExceptions .. "Crouching, "
        end
        if flagged(box.CondFlag, CondFlags.NoAirborne) then
            hitboxExceptions = hitboxExceptions .. "Airborne, "
        end
        if flagged(box.CondFlag, CondFlags.NoHitFront) then
            hitboxExceptions = hitboxExceptions .. "Forward, "
        end
        if flagged(box.CondFlag, CondFlags.NoHitBehind) then
            hitboxExceptions = hitboxExceptions .. "Backwards, "
        end

        if string.len(hitboxExceptions) > 10 then
            -- Remove final commma
            hitboxExceptions = string.sub(hitboxExceptions, 0, -3)
            finalString = finalString .. hitboxExceptions .. "\n"
        end

        if flagged(box.CondFlag, CondFlags.ComboOnlyStrike) or flagged(box.CondFlag, CondFlags.ComboOnlyProjectile) then
            finalString = finalString .. "Combo Only\n"
        end
    end

    if display.box_size then
        finalString = box_size_str(box) .. "\n" .. finalString
    end

    if finalString ~= "" then
        draw.text(finalString, pos.x + PROP_PADDING, (pos.y + size.y), Colors.White)
    end
end

local function draw_hurtbox_attr(display, box, pos, size)
    local finalString = ""

    if display.properties then
        local hurtInvuln = ""
        if box.TypeFlag == HitType.Projectile then
            hurtInvuln = hurtInvuln .. "Projectile"
        end
        if box.TypeFlag == HitType.Strike then
            hurtInvuln = hurtInvuln .. "Strike"
        end

        local hurtImmune = ""
        if flagged(box.Immune, Invuln.Stand) then
            hurtImmune = hurtImmune .. "Stand, "
        end
        if flagged(box.Immune, Invuln.Crouch) then
            hurtImmune = hurtImmune .. "Crouch, "
        end
        if flagged(box.Immune, Invuln.Air) then
            hurtImmune = hurtImmune .. "Air, "
        end
        if flagged(box.Immune, Invuln.CrossUp) then
            hurtImmune = hurtImmune .. "Behind, "
        end
        if flagged(box.Immune, Invuln.Reverse) then
            hurtImmune = hurtImmune .. "Reverse, "
        end

        if string.len(hurtInvuln) > 0 then
            -- Remove final commma
            hurtInvuln = hurtInvuln .. " Invulnerable"
            finalString = finalString .. hurtInvuln .. "\n"
        end

        if string.len(hurtImmune) > 0 then
            hurtImmune = string.sub(hurtImmune, 0, -3)
            hurtImmune = hurtImmune .. " Attack Intangible"
            finalString = finalString .. hurtImmune .. "\n"
        end
    end

    if display.box_size then
        finalString = box_size_str(box) .. "\n" .. finalString
    end

    if finalString ~= "" then
        draw.text(finalString, pos.x + PROP_PADDING, (pos.y + size.y), Colors.White)
    end
end

local function draw_player_boxes(display, obj, actParam)
    if display.hide_all == true then
        return
    end

    local col = actParam.Collision
    for j, box in reversePairs(col.Infos._items) do
        local pos, size = sfix_box(box)
        if pos then
            if isAttackBox(box) then
                if isHitBox(box) then
                    if display.hitboxes then
                        draw.box(pos, size, Colors.HitBox)
                    end
                    draw_hitbox_attr(display, box, pos, size)
                elseif isThrowBox(box) then
                    if display.throwboxes then
                        draw.box(pos, size, Colors.ThrowBox)
                    end
                    draw_hitbox_attr(display, box, pos, size)
                    -- Projectile Clash boxes have a GuardBit of 0 (while most other boxes have either 7 or some random, non-zero, positive integer)
                elseif box.GuardBit == 0 then
                    if display.clashbox then
                        draw.box(pos, size, Colors.ClashBox)
                    end
                    -- Any remaining boxes are drawn as proximity boxes
                elseif display.proximityboxes then
                    draw.box(pos, size, Colors.ProximityBox)
                end
            elseif isPushBox(box) then
                if display.pushboxes then
                    draw.box(pos, size, Colors.PushBox)
                end
                -- If the rectangle has a HitNo field, the box falls under hurt boxes
            elseif isHurtBox(box) then
                local displayed = false
                -- TypeFlag > 0 indicates a hurt box
                if box.TypeFlag > 0 then
                    if box.Type == HurtBoxType.Armor or box.Type == HurtBoxType.Parry then
                        -- Armorboxes
                        if display.armorboxes then
                            draw.box(pos, size, Colors.ArmorBox)
                            displayed = true
                        end
                    else -- Hurtboxes
                        if display.hurtboxes then
                            draw.box(pos, size, Colors.HurtBox)
                            displayed = true
                        end
                    end
                    -- otherwise is a throw hurt box
                elseif display.throwhurtboxes then
                    draw.box(pos, size, Colors.ThrowHurtBox)
                    displayed = true
                end

                -- Display hurtbox properties
                if displayed then
                    draw_hurtbox_attr(display, box, pos, size)
                end
            elseif isUniqueBox(box) then
                if display.uniqueboxes then
                    draw.box(pos, size, Colors.UniqueBox)
                end
            end
        end
    end

    local pos = sfix_vec2_screen(obj.pos)
    if pos and display.position then
        draw.point(pos);
    end
end

local function draw_projectiles()
    local sWork = Battle:Field("Work")
    local cWork = sWork.Global_work

    for i, obj in pairs(cWork) do
        local actParam = obj.mpActParam
        if actParam and not obj:get_IsR0Die() then
            if obj:get_IsTeam1P() then
                draw_player_boxes(p1, obj, actParam)
            elseif obj:get_IsTeam2P() then
                draw_player_boxes(p2, obj, actParam)
            end
        end
    end
end

local function draw_player()
    local player = Battle:Field("Player")
    for i, player in pairs(player.mcPlayer) do
        local actParam = player.mpActParam
        if i == 0 and actParam then
            draw_player_boxes(p1, player, actParam)
        elseif i == 1 and actParam then
            draw_player_boxes(p2, player, actParam)
        else
            break
        end
    end
end

local function player_gui(display)
    if imgui.tree_node(display.name) then
        _, display.hide_all = imgui.checkbox("Hide Boxes", display.hide_all)
        _, display.hitboxes = imgui.checkbox("Display Hitboxes", display.hitboxes)
        _, display.hurtboxes = imgui.checkbox("Display Hurtboxes", display.hurtboxes)
        _, display.pushboxes = imgui.checkbox("Display Pushboxes", display.pushboxes)
        _, display.throwboxes = imgui.checkbox("Display Throw Boxes", display.throwboxes)
        _, display.throwhurtboxes = imgui.checkbox("Display Throw Hurtboxes", display.throwhurtboxes)
        _, display.armorboxes = imgui.checkbox("Display Armor Boxes", display.armorboxes)
        _, display.proximityboxes = imgui.checkbox("Display Proximity Boxes", display.proximityboxes)
        _, display.clashbox = imgui.checkbox("Display Projectile Clash Boxes", display.clashbox)
        _, display.uniqueboxes = imgui.checkbox("Display Unique Boxes", display.uniqueboxes)
        _, display.properties = imgui.checkbox("Display Properties", display.properties)
        _, display.box_size = imgui.checkbox("Display Sizes", display.box_size)
        _, display.position = imgui.checkbox("Display Position", display.position)
        imgui.tree_pop()
    end
end

re.on_draw_ui(function()
    if imgui.tree_node("Hitbox Viewer") then
        player_gui(p1)
        player_gui(p2)
        imgui.tree_pop()
    end
end)

re.on_frame(function()
    if (p1.hide_all and p2.hide_all) then
        return
    end

    if Battle:Update() then
        draw_projectiles()
        draw_player()
    end
end)

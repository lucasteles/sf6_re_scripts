-- Begin Utils
-- {{INJECT_UTILS}} --
-- End Utils
--
function create_player_config(pl_no, opponent_no)
    return {
        display_info = false,
        pl_no = pl_no,
        opponent_no = opponent_no,
        absolute_range = 0,
        relative_range = 0
    }
end

local p1 = create_player_config(0, 1)
local p2 = create_player_config(1, 0)

local text_color = 0xFFAAFFFF

local Stance = {
    Standing = 0,
    Crouching = 1
}

-- imgui.colored_and_white_text = function(color_text, white_text)
function imgui.multi_color(color_text, white_text)
    imgui.text_colored(color_text, text_color)
    imgui.same_line()
    imgui.text(white_text)
end

local function update_hitbox_range(p, player)
    local actParam = player.mpActParam
    if actParam == nil then
        return
    end

    local facingRight = player.rl_dir
    local dir = facingRight and 1 or -1
    local maxLeft = nil
    for _, rect in reversePairs(actParam.Collision.Infos._items) do
        if rect ~= nil then
            local pos, size = sfix_rect(rect)
            if isAttackBox(rect) then
                local left = 0
                if isHitBox(rect) or isThrowBox(rect) then
                    left = pos.x + size.x * dir
                    if maxLeft == nil then
                        maxLeft = left
                    else
                        if facingRight then
                            if left > maxLeft then
                                maxLeft = left
                            end
                        else
                            if left < maxLeft then
                                maxLeft = left
                            end
                        end
                    end
                end
            end
        end
    end
    if maxLeft ~= nil then
        local playerPosX = sfix(player.pos.x)
        -- Replace start_pos because it can fail to track the actual starting location of an action (e.g., DJ 2MK)
        -- local playerStartPosX = fixed(player.start_pos.x.v)
        local playerStartPosX = sfix(player.act_root.x)
        p.absolute_range = abs(maxLeft - playerStartPosX)
        p.relative_range = abs(maxLeft - playerPosX)
    end
end

local function load_projectiles(work, pl_no)
    result = {}
    for i, obj in pairs(work) do
        if obj.owner_add ~= nil and obj.pl_no == pl_no then
            local objEngine = obj.mpActParam.ActionPart._Engine
            table.insert(result, {
                index = i,
                pos = sfix_vec2(obj.pos),
                speed = sfix_vec2(obj.speed),
                acc = sfix_vec2(obj.alpha),
                action = {
                    id = obj.mActionId,
                    frame = math.floor(sfix(objEngine:get_ActionFrame())),
                    end_frame = math.floor(sfix(objEngine:get_ActionFrameNum())),
                    margin_frame = math.floor(sfix(objEngine:get_MarginFrame()))
                }

            })
        end
    end
    return result
end

local function update_player(p, cPlayer, storageData, work)
    local chargeInfo = storageData.UserEngines[p.pl_no].m_charge_infos
    local player = cPlayer[p.pl_no]
    local cTeam = player.mpTeam

    -- ActEngine
    -- Player ActID, Current Frame, Final Frame, IASA Frame
    p.action = nil
    local actParam = player.mpActParam
    if actParam ~= nil then
        local engine = actParam.ActionPart._Engine
        if engine ~= nil then
            p.action = {
                id = engine:get_ActionID(),
                frame = math.floor(sfix(engine:get_ActionFrame())),
                end_frame = math.floor(sfix(engine:get_ActionFrameNum())),
                margin_frame = math.floor(sfix(engine:get_MarginFrame()))
            }
        end
    end

    -- HitDT
    -- if cPlayer.vs_player ~= nil then
    --     p.hitDT = cPlayer.vs_player.cPlayer.pDmgHitDT
    -- end
    p.last_given_hit = cPlayer[p.opponent_no].pDmgHitDT

    --[[ DEPRECATED (improved, direct method found)
    -- local engine = gBattle:get_field("Rollback"):get_data():GetLatestEngine().ActEngines[0]._Parent._Engine
    -- p.mActionId = cPlayer.mActionId
    --]]

    -- Player Data
    p.hp_cap = player.heal_new
    p.current_hp = player.vital_new
    p.hp_cooldown = player.healing_wait
    p.facing_right = player.rl_dir
    p.curr_hitstop = player.hit_stop
    p.max_hitstop = player.hit_stop_org
    p.curr_hitstun = player.damage_time
    p.max_hitstun = player.damage_info.time
    p.curr_blockstun = player.guard_time
    p.stance = player.pose_st
    p.throw_invuln = player.catch_muteki
    p.full_invuln = player.muteki_time
    p.juggle = player.combo_dm_air
    p.drive = player.focus_new
    p.drive_cooldown = player.focus_wait
    p.super = cTeam.mSuperGauge
    p.buff = player.style_timer
    p.poison_timer = player.damage_cond.timer
    p.chargeInfo = chargeInfo
    p.pos = sfix_vec2(player.pos)
    p.speed = sfix_vec2(player.speed)
    p.acc = sfix_vec2(player.alpha)
    p.pushback = sfix(player.vector_zuri.speed)
    p.self_pushback = sfix(player.vs_vec_zuri.zuri.speed)
    p.vs_distance = sfix(player.vs_distance)

    -- Max blockstun tracker
    if p.max_blockstun == nil then
        p.max_blockstun = 0
    end
    if p.curr_blockstun > p.max_blockstun then
        p.max_blockstun = p.curr_blockstun
    elseif p.curr_blockstun == 0 then
        p.max_blockstun = 0
    end

    p.projectiles = load_projectiles(work, p.pl_no)
    update_hitbox_range(p, player)
end

local function multi_color_vec2(label, value)
    imgui.multi_color(label .. " X:", value.x)
    imgui.multi_color(label .. " Y:", value.y)
end

local function draw_info_gui(player)
    if imgui.tree_node("General Info") then
        imgui.multi_color("Current HP:", player.current_hp)
        imgui.multi_color("HP Cap:", player.hp_cap)
        imgui.multi_color("HP Regen Cooldown:", player.hp_cooldown)
        imgui.multi_color("Drive Gauge:", player.drive)
        imgui.multi_color("Drive Cooldown:", player.drive_cooldown)
        imgui.multi_color("Super Gauge:", player.super)
        imgui.multi_color("Buff Duration:", player.buff)
        imgui.multi_color("Poison Duration:", player.poison_timer)
        imgui.tree_pop()
    end

    if imgui.tree_node("State Info") then
        imgui.multi_color("Action ID:", player.action.id)
        imgui.multi_color("Action Frame:", player.action.frame .. " / " .. player.action.margin_frame .. " (" ..
            player.action.end_frame .. ")")
        imgui.multi_color("Current Hitstop:", player.curr_hitstop .. " / " .. player.max_hitstop)
        imgui.multi_color("Current Hitstun:", player.curr_hitstun .. " / " .. player.max_hitstun)
        imgui.multi_color("Current Blockstun:", player.curr_blockstun .. " / " .. player.max_blockstun)
        imgui.multi_color("Throw Protection Timer:", player.throw_invuln)
        imgui.multi_color("Intangible Timer:", player.full_invuln)
        imgui.tree_pop()
    end

    if imgui.tree_node("Movement Info") then
        imgui.multi_color("Facing:", player.facing_right == true and "Right" or "Left")
        if player.stance == Stance.Standing then
            stanceName = "Standing"
        elseif player.stance == Stance.Crouching then
            stanceName = "Crouching"
        else
            stanceName = "Jumping"
        end

        imgui.multi_color("Stance:", stanceName)
        multi_color_vec2("Position", player.pos)
        multi_color_vec2("Speed", player.speed)
        multi_color_vec2("Acceleration", player.acc)
        imgui.multi_color("VS Distance:", player.vs_distance)
        imgui.multi_color("Pushback:", player.pushback)
        imgui.multi_color("Self Pushback:", player.self_pushback)
        imgui.tree_pop()
    end

    if imgui.tree_node("Attack Info") then
        imgui.multi_color("Absolute Range:", player.absolute_range)
        imgui.multi_color("Relative Range:", player.relative_range)
        imgui.multi_color("Juggle Counter:", player.juggle)
        if imgui.tree_node("Latest Attack Info") then
            local hit = player.last_given_hit
            if hit == nil then
                imgui.text_colored("No hit yet", text_color)
            else
                imgui.multi_color("Damage:", hit.DmgValue)
                imgui.multi_color("Self Drive Gain:", hit.FocusOwn)
                imgui.multi_color("Opponent Drive Gain:", hit.FocusTgt)
                imgui.multi_color("Self Super Gain:", hit.SuperOwn)
                imgui.multi_color("Opponent Super Gain:", hit.SuperTgt)
                imgui.multi_color("Self Hitstop:", hit.HitStopOwner)
                imgui.multi_color("Opponent Hitstop:", hit.HitStopTarget)
                imgui.multi_color("Stun:", hit.HitStun)
                imgui.multi_color("Knockdown Duration:", hit.DownTime)
                imgui.multi_color("Juggle Limit:", hit.JuggleLimit)
                imgui.multi_color("Juggle Increase:", hit.JuggleAdd)
                imgui.multi_color("Juggle Start:", hit.Juggle1st)
            end
            imgui.tree_pop()
        end
        imgui.tree_pop()
    end

    if player.chargeInfo:get_Count() > 0 then
        if imgui.tree_node("Charge Info") then
            for i = 0, player.chargeInfo:get_Count() - 1 do
                local value = player.chargeInfo:get_Values()._dictionary._entries[i].value
                if value ~= nil then
                    num = i + 1
                    imgui.multi_color("Move " .. num .. " Charge Time:", value.charge_frame)
                    imgui.multi_color("Move " .. num .. " Charge Keep Time:", value.keep_frame)
                end
            end

            imgui.tree_pop()
        end
    end

    if imgui.tree_node("Projectiles") then
        for _, p in pairs(player.projectiles) do
            if imgui.tree_node("[" .. p.index .. "] " .. p.action.id) then
                imgui.multi_color("Action ID:", p.action.id)
                imgui.multi_color("Action Frame:",
                    p.action.frame .. " / " .. p.action.margin_frame .. " (" .. p.action.end_frame .. ")")
                multi_color_vec2("Position", p.pos)
                multi_color_vec2("Speed", p.speed)
                multi_color_vec2("Acceleration", p.acc)
                imgui.tree_pop()
            end
        end
        imgui.tree_pop()
    end
end

local function render_player_info_window(title, player, work)
    if not player.display_info then
        return
    end

    imgui.begin_window(title, true, 0)
    draw_info_gui(player)
    imgui.end_window()
end

re.on_draw_ui(function()
    if imgui.tree_node("Info Display") then
        _, p1.display_info = imgui.checkbox("Display P1 Battle Info", p1.display_info)
        _, p2.display_info = imgui.checkbox("Display P2 Battle Info", p2.display_info)
        imgui.tree_pop()
    end
end)

re.on_frame(function()
    if not (p1.display_info or p2.display_info) then
        return
    end

    if Battle:Update() then
        local player = Battle:Field("Player").mcPlayer
        local work = Battle:Field("Work").Global_work
        local storageData = Battle:Field("Command").StorageData

        -- if sPlayer.move_ctr > 0 then
        update_player(p1, player, storageData, work)
        update_player(p2, player, storageData, work)

        render_player_info_window("Player 1", p1)
        render_player_info_window("Player 2", p2)
    end
end)

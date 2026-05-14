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

local function gui_text(color_text, white_text)
    imgui.text_colored(color_text, text_color)
    imgui.same_line()
    imgui.text(white_text)
end

local function gui_vec2(label, value)
    gui_text(label .. " X:", value.x)
    gui_text(label .. " Y:", value.y)
end

local function update_hitbox_range(p, player)
    local actParam = player.mpActParam
    if actParam == nil then
        return
    end

    local facingRight = player.rl_dir
    local dir = facingRight and 1 or -1
    local max = nil
    for _, rect in reversePairs(actParam.Collision.Infos._items) do
        if rect ~= nil then
            local pos, size = sfix_rect(rect)
            if isAttackBox(rect) then
                local curr = 0
                if isHitBox(rect) or isThrowBox(rect) then
                    curr = pos.x + size.x * dir
                    if not max then
                        max = curr
                    else
                        if facingRight then
                            if curr > max then
                                max = curr
                            end
                        else
                            if curr < max then
                                max = curr
                            end
                        end
                    end
                end
            end
        end
    end
    if max ~= nil then
        local playerPosX = sfix(player.pos.x)
        -- Replace start_pos because it can fail to track the actual starting location of an action (e.g., DJ 2MK)
        local playerStartPosX = sfix(player.act_root.x)
        p.absolute_range = round(abs(max - playerStartPosX))
        p.relative_range = round(abs(max - playerPosX))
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
                    frame = sfix_int(objEngine:get_ActionFrame()),
                    end_frame = sfix_int(objEngine:get_ActionFrameNum()),
                    margin_frame = sfix_int(objEngine:get_MarginFrame())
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
                frame = sfix_int(engine:get_ActionFrame()),
                end_frame = sfix_int(engine:get_ActionFrameNum()),
                margin_frame = sfix_int(engine:get_MarginFrame())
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

local function draw_info_gui(player)
    if imgui.tree_node("General Info") then
        gui_text("Current HP:", player.current_hp)
        gui_text("HP Cap:", player.hp_cap)
        gui_text("HP Regen Cooldown:", player.hp_cooldown)
        gui_text("Drive Gauge:", player.drive)
        gui_text("Drive Cooldown:", player.drive_cooldown)
        gui_text("Super Gauge:", player.super)
        gui_text("Buff Duration:", player.buff)
        gui_text("Poison Duration:", player.poison_timer)
        imgui.tree_pop()
    end

    if imgui.tree_node("State Info") then
        gui_text("Action ID:", player.action.id)
        gui_text("Action Frame:",
            player.action.frame .. " / " .. player.action.margin_frame .. " (" .. player.action.end_frame .. ")")
        gui_text("Current Hitstop:", player.curr_hitstop .. " / " .. player.max_hitstop)
        gui_text("Current Hitstun:", player.curr_hitstun .. " / " .. player.max_hitstun)
        gui_text("Current Blockstun:", player.curr_blockstun .. " / " .. player.max_blockstun)
        gui_text("Throw Protection Timer:", player.throw_invuln)
        gui_text("Intangible Timer:", player.full_invuln)
        imgui.tree_pop()
    end

    if imgui.tree_node("Movement Info") then
        gui_text("Facing:", player.facing_right == true and "Right" or "Left")
        if player.stance == Stance.Standing then
            stanceName = "Standing"
        elseif player.stance == Stance.Crouching then
            stanceName = "Crouching"
        else
            stanceName = "Jumping"
        end

        gui_text("Stance:", stanceName)
        gui_vec2("Position", player.pos)
        gui_vec2("Speed", player.speed)
        gui_vec2("Acceleration", player.acc)
        gui_text("VS Distance:", player.vs_distance)
        gui_text("Pushback:", player.pushback)
        gui_text("Self Pushback:", player.self_pushback)
        imgui.tree_pop()
    end

    if imgui.tree_node("Attack Info") then
        gui_text("Absolute Range:", player.absolute_range)
        gui_text("Relative Range:", player.relative_range)
        gui_text("Juggle Counter:", player.juggle)
        if imgui.tree_node("Latest Attack Info") then
            local hit = player.last_given_hit
            if hit == nil then
                imgui.text_colored("No hit yet", text_color)
            else
                gui_text("Damage:", hit.DmgValue)
                gui_text("Self Drive Gain:", hit.FocusOwn)
                gui_text("Opponent Drive Gain:", hit.FocusTgt)
                gui_text("Self Super Gain:", hit.SuperOwn)
                gui_text("Opponent Super Gain:", hit.SuperTgt)
                gui_text("Self Hitstop:", hit.HitStopOwner)
                gui_text("Opponent Hitstop:", hit.HitStopTarget)
                gui_text("Stun:", hit.HitStun)
                gui_text("Knockdown Duration:", hit.DownTime)
                gui_text("Juggle Limit:", hit.JuggleLimit)
                gui_text("Juggle Increase:", hit.JuggleAdd)
                gui_text("Juggle Start:", hit.Juggle1st)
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
                    gui_text("Move " .. num .. " Charge Time:", value.charge_frame)
                    gui_text("Move " .. num .. " Charge Keep Time:", value.keep_frame)
                end
            end

            imgui.tree_pop()
        end
    end

    if imgui.tree_node("Projectiles") then
        for _, p in pairs(player.projectiles) do
            if imgui.tree_node("[" .. p.index .. "] " .. p.action.id) then
                gui_text("Action ID:", p.action.id)
                gui_text("Action Frame:",
                    p.action.frame .. " / " .. p.action.margin_frame .. " (" .. p.action.end_frame .. ")")
                gui_vec2("Position", p.pos)
                gui_vec2("Speed", p.speed)
                gui_vec2("Acceleration", p.acc)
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

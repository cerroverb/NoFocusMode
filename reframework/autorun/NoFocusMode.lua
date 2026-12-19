-- SPDX-License-Identifier: GPL-3.0-or-later
-- Copyright (C) 2026 cerroverb
-- No Focus Mode: Manual Aim / Focus Aim Restricted (MA) for Monster Hunter Wilds.
-- With a melee weapon drawn, the focus button on its own no longer enters Focus Mode, and the focus
-- reticle stays hidden. Focus button + R1 still performs a Focus Strike, turned only the way a normal
-- attack turns, never towards the camera. R1 on its own keeps its normal use, unless "R1 alone does
-- the Focus Strike" is on, in which case R1 alone strikes and no longer sheathes.
-- Monster wounds are highlighted while the focus button is held, or always with "Always show wounds" on.
-- With an Insect Glaive, focus button + B during the charged attack with all three extracts still
-- does the Rising Spiral Slash.
-- The Gunlance's Wyvern's Fire can be aimed upwards again, as in earlier games, without holding L2:
-- either the left stick tilts the gun up and down (default), or, as in Monster Hunter Rise, the camera
-- turns behind the hunter when it starts and the blast follows the camera.
-- Ranged weapons and a sheathed weapon keep the game's behavior.
-- Switches are in the REFramework menu under "No Focus Mode" and are saved to reframework/data/NoFocusMode.json.
-- "Mod enabled" turns the whole mod off without removing it, for comparing with the unmodded game.
-- With "Log focus state" on, Focus Strike presses, actions and focus state are written to
-- re2_framework_log.txt. Logging is off by default, and its hook is only installed when it is on at
-- script load.
--
-- Method names come from the game's il2cpp_dump.json (REFramework SDK dump).
-- Hook patterns follow Bimmr's MHWS-Weapon-Swapper (HunterCharacter.update, get_IsMaster,
-- BaseActionController:get_CurrentAction, json config) and MHWS-Buffer (getMasterPlayerInfo,
-- SKIP_ORIGINAL, replacing a return value with sdk.to_ptr): https://github.com/Bimmr
-- Reading keys follows getKey() on the command controller's merged input in DerKleineLi's MHWs-MIGGA
-- (Kinsect_dont_come_back.lua): https://github.com/DerKleineLi/MHWs-MIGGA
-- The wound highlight follows kmy0's HudController (hud/hook/options/scar.lua), which sets
-- app.cEnemyLoopEffectHighlight._IsAim from a hook on isActivate() (its "Always Display Wounds" sets it
-- to true), and hiding the reticle follows its
-- slinger_reticle element (findDisplayControl, _TargetControl, set_ForceInvisible):
-- https://github.com/kmy0/HudController
-- The game's Focus Strike command (app.PlayerCommand.TYPE AIM_SP_B) and app.PlayerUtil.checkCommandResult
-- come from lingsamuel's Smart Focus Attack (Nexus Mods 75) and its _CatLib fsm.lua.

local CONFIG_PATH = "NoFocusMode.json"

-- How the Gunlance's Wyvern's Fire is aimed, an index into WYVERNS_FIRE_MODES.
local WYVERNS_FIRE_MODES = {
    en = { "Off, fires straight ahead", "Camera turns behind the hunter, Focus Mode held for the player",
        "Left stick tilts the gun up and down, no Focus Mode" },
    ja = { "オフ、正面に撃つ", "カメラがハンターの後ろに回り、集中モードを自動で保持",
        "左スティックで砲身を上下に傾ける、集中モードなし" },
}
local WYVERNS_FIRE_CAMERA = 2
local WYVERNS_FIRE_STICK = 3

local settings = {
    enabled = true,
    log_state = false,
    focus_strike_only = true,
    no_aim_turning = true,
    wounds_only_while_focus_held = true,
    wounds_always_visible = false,
    hide_focus_reticle = true,
    no_target_pull = true,
    no_strike_turn_to_camera = true,
    rising_spiral_slash = true,
    strike_on_r1_alone = false,
    wyverns_fire_mode = WYVERNS_FIRE_STICK,
    language = 1,
}

-- Menu language, an index into LANGUAGES. Auto follows the game's text language.
local LANGUAGES = { "Auto (game language) / 自動（ゲームの言語）", "English", "日本語" }
local LANGUAGE_AUTO, LANGUAGE_JAPANESE = 1, 3
-- via.Language
local GAME_LANGUAGE_JAPANESE = 0
local TEXT = {
    en = {
        enabled = "Mod enabled (off: the game behaves as without the mod)",
        focus_strike_only = "L2 alone does nothing, L2 + R1 does a Focus Strike (melee, weapon drawn)",
        no_aim_turning = "No turning towards the camera (melee)",
        wounds_only_while_focus_held = "Show wounds only while L2 is held",
        wounds_always_visible = "Always show wounds (overrides the L2 rule)",
        hide_focus_reticle = "Hide the focus reticle (melee, weapon drawn)",
        no_target_pull = "No pull towards the target on Focus Strikes (melee)",
        no_strike_turn_to_camera = "Focus Strikes go where the hunter faces, not the camera (Sword and Shield, Hammer, Hunting Horn, Lance, Gunlance)",
        rising_spiral_slash = "L2 + B does the Rising Spiral Slash (Insect Glaive charged attack, three extracts)",
        wyverns_fire_mode = "Wyvern's Fire aiming (Gunlance)",
        strike_on_r1_alone = "R1 alone does the Focus Strike, R1 no longer sheathes (melee, weapon drawn)",
        log_state = "Log focus state (applies after Reset scripts)",
    },
    ja = {
        enabled = "MODを有効にする（オフ：MODなしと同じ動作）",
        focus_strike_only = "L2単体では何もしない、L2 + R1で集中弱点攻撃（近接武器、抜刀中）",
        no_aim_turning = "カメラ方向への旋回なし（近接武器）",
        wounds_only_while_focus_held = "傷口はL2を押している間だけ表示",
        wounds_always_visible = "傷口を常に表示（L2の設定より優先）",
        hide_focus_reticle = "集中モードの照準を非表示（近接武器、抜刀中）",
        no_target_pull = "集中弱点攻撃でターゲットに引き寄せられない（近接武器）",
        no_strike_turn_to_camera = "集中弱点攻撃をカメラではなくハンターの向いている方向に出す（片手剣、ハンマー、狩猟笛、ランス、ガンランス）",
        rising_spiral_slash = "L2 + Bで飛天螺旋斬（操虫棍の溜め攻撃中、強化エキス3色）",
        wyverns_fire_mode = "竜撃砲の狙い方（ガンランス）",
        strike_on_r1_alone = "R1単体で集中弱点攻撃、R1で納刀しなくなる（近接武器、抜刀中）",
        log_state = "集中状態をログに記録（スクリプトのリセット後に反映）",
    },
}

-- app.WeaponDef.TYPE: LONG_SWORD = 0 through ROD = 10 are melee. BOW, HEAVY_BOWGUN and LIGHT_BOWGUN follow.
local LAST_MELEE_WEAPON_TYPE = 10
-- app.PlayerKey.PAD
local PAD_KEY_FOCUS_STRIKE = 3 -- ATTACK_SP_B, R1 on a pad
local PAD_KEY_FOCUS = 18 -- AIM
local PAD_KEY_ATTACK_01 = 1 -- B on a pad
-- Insect Glaive (app.WeaponDef.TYPE ROD). Its Rising Spiral Slash is the focus button + B during the
-- charged attack with all three extracts (Wp10Action.cHoldAttackSuper).
local INSECT_GLAIVE = 10
local RISING_SPIRAL_SLASH_FROM = "cHoldAttackSuper"
-- Gunlance (app.WeaponDef.TYPE GUN_LANCE) Wyvern's Fire: Wp07Action.cRyuugekiStart, cRyuugekiIdle and
-- cRyuugekiShoot. The unmodded game aims the blast only in Focus Mode, which it takes during cRyuugekiStart.
local GUNLANCE = 7
local WYVERNS_FIRE_ACTIONS = { cRyuugekiStart = true, cRyuugekiIdle = true, cRyuugekiShoot = true }
-- app.HunterDef.ACTION_START_TURN_TYPE: the _AIM variants turn towards the camera.
local START_TURN_FOR_AIM = { [3] = 1, [4] = 2 } -- LV1_AIM -> LV1, LV2_AIM -> LV2

-- Frames the focus button is held on for the game after a Focus Strike press, so Focus Mode can
-- start, and frames it stays on after the strike press is passed to the game.
local STRIKE_WINDOW_FRAMES = 30
local FRAMES_AFTER_STRIKE = 10

local function load_settings()
    local saved = json.load_file(CONFIG_PATH)
    if not saved then return end
    for key in pairs(settings) do
        if saved[key] ~= nil then
            settings[key] = saved[key]
        end
    end
end

load_settings()

local function log_line(text)
    if settings.log_state then
        log.info("[NoFocusMode] " .. string.format("%.3f ", os.clock()) .. text)
    end
end

local function get_master_hunter()
    local player_manager = sdk.get_managed_singleton("app.PlayerManager")
    if not player_manager then return nil end
    local player_info = player_manager:getMasterPlayerInfo()
    if not player_info then return nil end
    return player_info:get_Character()
end

local function is_melee(hunter)
    local weapon_type = hunter:get_WeaponType()
    return weapon_type >= 0 and weapon_type <= LAST_MELEE_WEAPON_TYPE
end

local function current_action_name(hunter)
    local action = hunter:get_BaseActionController():get_CurrentAction()
    return action and action:get_type_definition():get_name() or "none"
end

local function is_wyverns_fire(hunter)
    return hunter:get_WeaponType() == GUNLANCE and WYVERNS_FIRE_ACTIONS[current_action_name(hunter)] == true
end

local function is_camera_aimed_wyverns_fire(hunter)
    return settings.wyverns_fire_mode == WYVERNS_FIRE_CAMERA and is_wyverns_fire(hunter)
end

-- More than one hunter object can report get_IsMaster, so the master is matched
-- against the character from PlayerManager instead. Its address is looked up once per frame,
-- and only the address is kept, so no hook calls into an object from an earlier frame.
local master_hunter_address = nil
local hide_focus_reticle_now = false
-- The master's Gunlance action on the previous frame, to tell a second Wyvern's Fire shot from a new one.
local master_gunlance_action = nil

-- With the mod switched off no hunter counts as the master, so every hook leaves the game alone.
re.on_frame(function()
    local master = settings.enabled and get_master_hunter() or nil
    master_hunter_address = master and master:get_address() or nil
    master_gunlance_action = master and master:get_WeaponType() == GUNLANCE and current_action_name(master) or nil
    local melee_drawn = master ~= nil and is_melee(master) and not is_camera_aimed_wyverns_fire(master) and master:get_IsWeaponOn()
    hide_focus_reticle_now = settings.hide_focus_reticle and settings.focus_strike_only and melee_drawn
end)

local function is_master_hunter(hunter)
    return hunter ~= nil and master_hunter_address ~= nil and hunter:get_address() == master_hunter_address
end

local function is_master_melee(hunter)
    return is_master_hunter(hunter) and is_melee(hunter)
end

local function is_master_melee_drawn(hunter)
    return is_master_melee(hunter) and hunter:get_IsWeaponOn()
end

local function hunter_from_args(args)
    return sdk.to_managed_object(args[2])
end

-- Focus button state as the player pressed it, read before this script changes it.
local focus_button_held = false

-- While the hunter is in one of these actions after the strike press was sent, the game has not
-- started the strike yet: standing or moving, or a Focus Mode stance. Besides cAimIdle and cAimWalk
-- every weapon has, some have their own stances, such as the Switch Axe's cSwordAimWalk and the
-- Charge Blade's cAxeAimIdle.
local NOT_STARTED_ACTIONS = { cIdle = true, cIdleTurn = true, cMove = true, cMoveStop = true, cMoveTurn = true }

local function is_strike_not_started(action)
    return NOT_STARTED_ACTIONS[action] or (action:find("Aim", 1, true) ~= nil
        and (action:find("Idle", 1, true) ~= nil or action:find("Walk", 1, true) ~= nil))
end

-- action: the action the strike turned into, kept until the hunter leaves it.
local strike = { frames_left = 0, pending = false, sent = false, start_action = nil, key_index = PAD_KEY_FOCUS_STRIKE,
    action = nil }

local function reset_strike()
    strike.frames_left = 0
    strike.pending = false
    strike.sent = false
end

local function start_strike_window(hunter, input, key_index)
    strike.frames_left = STRIKE_WINDOW_FRAMES
    strike.pending = true
    strike.sent = false
    strike.start_action = current_action_name(hunter)
    strike.key_index = key_index
    input:getKey(key_index):clear()
    strike.action = nil
    log_line(string.format("strike armed during %s key %d", strike.start_action, key_index))
end

local function send_strike_press(strike_key)
    strike_key:set_On(true)
    strike_key:set_OnTrigger(true)
    if not strike.sent then
        log_line("strike passed to game")
    end
    strike.sent = true
end

-- The game's Focus Strike command, app.PlayerCommand.TYPE AIM_SP_B.
local FOCUS_STRIKE_COMMAND = 63
-- app.cPlayerCommandInput.INPUT_SECTION: the part of the current action a press was made in.
local SECTION_NORMAL = 0

-- The game keeps a press made in the pre-cancel or cancel part of an action and starts the strike
-- as soon as the action can be cancelled. A press made earlier in an attack or dodge, in its normal
-- part, is used up as an ordinary press and dropped. Standing, moving and the Focus Mode stance take
-- a press in their normal part. Returns true for a press the game will drop.
local function game_drops_press(controller, action)
    if strike.key_index ~= PAD_KEY_FOCUS_STRIKE or is_strike_not_started(action) then return false end
    local command_list = controller._CommandHolder:get_CommandList()
    for i = 0, command_list:get_size() - 1 do
        local command_input = command_list:get_element(i)
        if command_input.CommandIndex == FOCUS_STRIKE_COMMAND then
            local input_info = command_input._InputInfo
            for j = 0, input_info:get_size() - 1 do
                local info = input_info:get_element(j)
                if info:get_field("_Pushed") then
                    return info:get_field("_Section") == SECTION_NORMAL
                end
            end
        end
    end
    return false
end

-- Keeps Focus Mode on for the game and sends the press once Focus Mode is active. The press is sent
-- again each frame until the hunter leaves the action it was in for one that is not standing,
-- moving or a Focus Mode stance.
local function hold_focus_for_strike(hunter, focus_key, strike_key, controller)
    strike.frames_left = strike.frames_left - 1
    focus_key:set_On(true)
    if not strike.pending then return end

    local action = current_action_name(hunter)
    if strike.sent and action ~= strike.start_action and not is_strike_not_started(action) then
        strike.pending = false
        strike.frames_left = math.min(strike.frames_left, FRAMES_AFTER_STRIKE)
        strike.action = action
        log_line("strike ended in " .. action)
    elseif strike.sent and game_drops_press(controller, action) then
        -- Too early. Like the game, drop the strike, and let go of Focus Mode right away so the hunter
        -- does not end up in the Focus Mode stance.
        log_line("strike press too early during " .. action .. ", ignored")
        reset_strike()
        focus_key:clear()
        strike_key:clear()
        return
    elseif hunter:get_HunterContext():get_IsAim() then
        send_strike_press(strike_key)
    end
    if strike.frames_left == 0 and strike.pending then
        log_line("strike window ended in " .. action)
    end
end

local function is_rising_spiral_slash_press(hunter, input)
    return settings.rising_spiral_slash and focus_button_held and hunter:get_WeaponType() == INSECT_GLAIVE
        and input:getKey(PAD_KEY_ATTACK_01):get_OnTrigger()
        and current_action_name(hunter) == RISING_SPIRAL_SLASH_FROM
end

-- The key of a Focus Mode move pressed this frame: a Focus Strike, or the Insect Glaive's Rising
-- Spiral Slash. Both are passed to the game through the same window that holds Focus Mode on.
local function focus_move_pressed(hunter, input)
    local strike_key = input:getKey(PAD_KEY_FOCUS_STRIKE)
    if strike_key:get_OnTrigger() and (focus_button_held or settings.strike_on_r1_alone) then
        return PAD_KEY_FOCUS_STRIKE
    end
    if is_rising_spiral_slash_press(hunter, input) then
        return PAD_KEY_ATTACK_01
    end
    return nil
end

local function track_strike_action(hunter)
    if strike.action and current_action_name(hunter) ~= strike.action then
        strike.action = nil
    end
end

-- Whether the hunter's current action takes a Focus Strike right now. An action that can be
-- cancelled into a Focus Strike asks the game every frame whether the Focus Strike command
-- (app.PlayerCommand.TYPE AIM_SP_B) was given, through app.PlayerUtil.checkCommandResult. An action
-- that cannot, such as drawing the weapon, does not ask, and the game drops a press made then. The
-- mod does the same: a press while the game is not asking is ignored, and Focus Mode is not turned on.
-- Standing and moving with some weapons, such as the Hammer and the Lance, only ask for Focus Mode
-- (AIM). There the strike comes from the Focus Mode stance, which then asks for the Focus Strike.
local FOCUS_MODE_COMMAND = 61
local input_frame = 0
local asked_frame = { [FOCUS_MODE_COMMAND] = -1, [FOCUS_STRIKE_COMMAND] = -1 }

sdk.hook(sdk.find_type_definition("app.PlayerUtil"):get_method("checkCommandResult"), function(args)
    local command_type = sdk.to_int64(args[4]) & 0xFFFFFFFF
    if asked_frame[command_type] and is_master_hunter(sdk.to_managed_object(args[2]):get_Character()) then
        asked_frame[command_type] = input_frame
    end
end)

local function game_asks_for(command_type)
    return input_frame - asked_frame[command_type] <= 1
end

local function game_takes_focus_strike_now(action)
    return game_asks_for(FOCUS_STRIKE_COMMAND)
        or (NOT_STARTED_ACTIONS[action] and game_asks_for(FOCUS_MODE_COMMAND))
end

-- Stick option: the left stick's up and down tilts the gun through the game's own aim adjustment, the
-- one Focus Mode drives with the camera (HunterCharacter.onGunnerAimAdjust, a direction, with the
-- Gunlance's Wyvern's Fire limits). Left and right keep turning the hunter as in the unmodded game.
-- The stick is read from the pad as in DerKleineLi's MHWs-MIGGA (OmniMove.lua), since the game may not
-- pass it on during an attack, and the action parameters come from PlayerManager:get_Catalog() as in
-- its pandora.lua.
local GAMEPAD_TYPE = sdk.find_type_definition("via.hid.GamePad")
local NO_BASE_DIR = ValueType.new(sdk.find_type_definition("System.Nullable`1<via.vec3>"))

local function left_stick_up()
    local device = sdk.call_native_func(sdk.get_native_singleton("via.hid.GamePad"), GAMEPAD_TYPE, "get_MergedDevice")
    return device and device:get_AxisL().y or 0
end

local function wyverns_fire_aim_limits()
    return sdk.get_managed_singleton("app.PlayerManager"):get_Catalog():get_Wp07ActionParam():get_RyuugekiAimAdjustParam()
end

local function tilt_wyverns_fire(hunter)
    local limits = wyverns_fire_aim_limits()
    local stick_up = left_stick_up()
    local limit_degrees = math.abs(stick_up >= 0 and limits._LimitUpX or limits._LimitDownX)
    local pitch = math.rad(limit_degrees) * stick_up
    local forward = hunter:get_GameObject():get_Transform():get_AxisZ()
    local flat_length = math.sqrt(forward.x * forward.x + forward.z * forward.z)
    local direction = Vector3f.new(forward.x / flat_length * math.cos(pitch), math.sin(pitch),
        forward.z / flat_length * math.cos(pitch))
    hunter:call("onGunnerAimAdjust(via.vec3, app.cGunnerAimAdjustParam, System.Nullable`1<via.vec3>)",
        direction, limits, NO_BASE_DIR)
end

-- The command controller merges pad and keyboard input here, before the game reads its commands.
local merging_controller = nil

sdk.hook(sdk.find_type_definition("app.cPlayerCommandController"):get_method("mergeAndUpdateInput"), function(args)
    merging_controller = sdk.to_managed_object(args[2])
end, function(retval)
    local controller = merging_controller
    merging_controller = nil
    local hunter = controller and controller:get_Character()
    if not is_master_hunter(hunter) then return retval end

    input_frame = input_frame + 1
    local input = controller:get_MergedVirtualInput()
    local focus_key = input:getKey(PAD_KEY_FOCUS)
    focus_button_held = focus_key:get_On()

    track_strike_action(hunter)
    if settings.wyverns_fire_mode == WYVERNS_FIRE_STICK and is_wyverns_fire(hunter) then
        tilt_wyverns_fire(hunter)
    end
    if is_camera_aimed_wyverns_fire(hunter) then
        -- The game aims Wyvern's Fire only in Focus Mode, so Focus Mode is held on for the player.
        focus_key:set_On(true)
        reset_strike()
        return retval
    end
    if not settings.focus_strike_only or not is_master_melee_drawn(hunter) then
        reset_strike()
        return retval
    end
    if strike.frames_left == 0 then
        local key_index = focus_move_pressed(hunter, input)
        if key_index == PAD_KEY_FOCUS_STRIKE and not game_takes_focus_strike_now(current_action_name(hunter)) then
            input:getKey(key_index):clear()
            log_line("strike press ignored, no Focus Strike possible during " .. current_action_name(hunter))
        elseif key_index then
            start_strike_window(hunter, input, key_index)
        end
    end
    if strike.frames_left > 0 then
        hold_focus_for_strike(hunter, focus_key, input:getKey(strike.key_index), controller)
    else
        focus_key:clear()
    end
    return retval
end)

-- The game's camera reset, the one the camera reset button does, turns the camera behind the hunter
-- when Wyvern's Fire starts. The camera is reached through app.CameraManager._MasterPlCamera as in
-- DerKleineLi's MHWs-MIGGA (pandora.lua), and the hook on the action's doEnter follows lingsamuel's
-- Smart Focus Attack. A second shot starts straight from cRyuugekiShoot with the camera already behind
-- the hunter, so it is not reset again (a reset there can put the camera inside a monster next to the hunter).
local CAMERA_RESET_BEHIND_HUNTER = 1 -- app.cPlayerCameraCommandOperator.RESET_TYPE RESET

sdk.hook(sdk.find_type_definition("app.Wp07Action.cRyuugekiStart"):get_method("doEnter"), function(args)
    local hunter = sdk.to_managed_object(args[2]):get_Chara()
    if settings.wyverns_fire_mode ~= WYVERNS_FIRE_CAMERA or not is_master_hunter(hunter) then return end
    if master_gunlance_action == "cRyuugekiShoot" then
        log_line("second Wyvern's Fire shot, camera left as it is")
        return
    end
    local player_camera = sdk.get_managed_singleton("app.CameraManager")._MasterPlCamera
    player_camera:get_CommandOperator():call("requestReset(app.cPlayerCameraCommandOperator.RESET_TYPE)",
        CAMERA_RESET_BEHIND_HUNTER)
    log_line("Wyvern's Fire started, camera reset behind the hunter")
end)

-- Focus Strikes and other Focus Mode actions start with an _AIM turn towards the camera.
-- Using the plain turn makes them turn like a normal attack.
sdk.hook(sdk.find_type_definition("app.HunterCharacter"):get_method("beginActionStartTurn"), function(args)
    if not settings.no_aim_turning or not is_master_melee(hunter_from_args(args)) then return end
    local turn_type = sdk.to_int64(args[4]) & 0xFFFFFFFF
    local plain_turn = START_TURN_FOR_AIM[turn_type]
    if plain_turn then
        args[4] = sdk.to_ptr(plain_turn)
    end
end)

-- In Focus Mode the hunter turns to the camera through rotateAimTurnLook,
-- gated by isEnableAimTurn.
local hunter_type = sdk.find_type_definition("app.HunterCharacter")
local aim_turn_check_hunter = nil

sdk.hook(hunter_type:get_method("isEnableAimTurn"), function(args)
    aim_turn_check_hunter = hunter_from_args(args)
end, function(retval)
    local hunter = aim_turn_check_hunter
    aim_turn_check_hunter = nil
    if settings.no_aim_turning and is_master_melee(hunter) then
        return sdk.to_ptr(0)
    end
    return retval
end)

local function skip_aim_turn_rotation(args)
    if settings.no_aim_turning and is_master_melee(hunter_from_args(args)) then
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end

sdk.hook(hunter_type:get_method("rotateAimTurnLook"), skip_aim_turn_rotation)
sdk.hook(hunter_type:get_method("rotateAimTurnLook_WpOffset"), skip_aim_turn_rotation)

-- A Focus Strike picks a target on the monster (decideAimAttackSightPos, onAimAttackTargetDecided on
-- the weapon handling) and keeps tracking it during the attack (acAimTargetHold.updateTargetPos).
-- Analysis of the SDK dump points to that target as the source of the pull towards the wound, so
-- with this switch on no target is set and the strike moves the way its animation does.
local function block_target_pull(hunter)
    if settings.no_target_pull and is_master_melee(hunter) then
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end

local weapon_handling_type = sdk.find_type_definition("app.cHunterWeaponHandlingBase")
for _, method_name in ipairs({ "decideAimAttackSightPos", "onAimAttackTargetDecided" }) do
    sdk.hook(weapon_handling_type:get_method(method_name), function(args)
        return block_target_pull(sdk.to_managed_object(args[2]):get_Hunter())
    end)
end

sdk.hook(sdk.find_type_definition("app.PlayerCommonActionComponent.acAimTargetHold"):get_method("updateTargetPos"),
    function(args)
        return block_target_pull(sdk.to_managed_object(args[2]):get_Chara())
    end)

-- On the Sword and Shield, Hammer, Hunting Horn, Lance and Gunlance the Focus Strike action turns the
-- hunter to the camera itself instead of through rotateAimTurnLook. While a strike is starting or
-- playing, the direction-taking turn requests of the hunter and of the strike action
-- (cHunterActionBase.turnDirection and startAngleYRotToTarget) are skipped.
-- app.WeaponDef.TYPE SHORT_SWORD, HAMMER, WHISTLE, LANCE, GUN_LANCE
local STRIKE_TURNS_TO_CAMERA = { [1] = true, [4] = true, [5] = true, [6] = true, [7] = true }

local function is_master_melee_striking(hunter)
    return is_master_melee(hunter) and (strike.frames_left > 0 or strike.action ~= nil)
end

local function is_camera_turning_strike(hunter)
    return is_master_melee_striking(hunter) and STRIKE_TURNS_TO_CAMERA[hunter:get_WeaponType()] == true
end

local function skip_strike_turn(hunter)
    if settings.no_strike_turn_to_camera and is_camera_turning_strike(hunter) then
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end

for _, method_name in ipairs({ "turnDirection_MotionSequence", "requestInertialTurn",
    "setAngleYRotatorDampingTarget" }) do
    sdk.hook(hunter_type:get_method(method_name), function(args)
        return skip_strike_turn(hunter_from_args(args))
    end)
end

local hunter_action_type = sdk.find_type_definition("app.cHunterActionBase")
for _, method_name in ipairs({ "turnDirection", "startAngleYRotToTarget" }) do
    sdk.hook(hunter_action_type:get_method(method_name), function(args)
        return skip_strike_turn(sdk.to_managed_object(args[2]):get_Chara())
    end)
end

-- Reticle panels shown while the script holds Focus Mode on for a strike. kmy0's HudController maps
-- the focus reticle (UI020002) onto the general reticle HUD (UI020000) in data/ace.lua
-- (hudless_to_hud), so both are hidden.
-- GUIID values are from app.GUIID.ID in the SDK dump.
local FOCUS_RETICLE_GUI_IDS = { 46, 50 } -- UI020000, UI020002
-- GUI020016 turns visible at every strike and invisible after it. It is hidden only while the
-- strike window is open, since it also shows outside Focus Mode.
local STRIKE_ONLY_GUI_ID = 61 -- UI020016
local strike_panel_hidden = false
local focus_reticle_hidden = false

local function get_hud_display_manager()
    local gui_manager = sdk.get_managed_singleton("app.GUIManager")
    return gui_manager and gui_manager:get_HudDisplayManager()
end

-- Like kmy0's HudController, the change is written after app.GUIManager.lateUpdateApp(), once the
-- game has finished its own HUD updates for the frame. Panels are shown again only once, so the
-- game's own visibility is left alone.
local function apply_focus_reticle_visibility(display_manager)
    if not hide_focus_reticle_now and not focus_reticle_hidden then return end
    for _, gui_id in ipairs(FOCUS_RETICLE_GUI_IDS) do
        -- No display control exists until the HUD is loaded (title screen, loading).
        local display_control = display_manager:findDisplayControl(gui_id)
        if display_control and display_control._TargetControl then
            display_control._TargetControl:set_ForceInvisible(hide_focus_reticle_now)
        end
    end
    focus_reticle_hidden = hide_focus_reticle_now
end

local function apply_strike_panel_visibility(display_manager)
    local hide = settings.hide_focus_reticle and strike.frames_left > 0
    if not hide and not strike_panel_hidden then return end
    local display_control = display_manager:findDisplayControl(STRIKE_ONLY_GUI_ID)
    if display_control and display_control._TargetControl then
        display_control._TargetControl:set_ForceInvisible(hide)
    end
    strike_panel_hidden = hide
end

sdk.hook(sdk.find_type_definition("app.GUIManager"):get_method("lateUpdateApp"), nil, function(retval)
    local display_manager = get_hud_display_manager()
    if not display_manager then return retval end
    apply_focus_reticle_visibility(display_manager)
    apply_strike_panel_visibility(display_manager)
    return retval
end)

local highlight_effect = nil

sdk.hook(sdk.find_type_definition("app.cEnemyLoopEffectHighlight"):get_method("isActivate"), function(args)
    highlight_effect = sdk.to_managed_object(args[2])
end, function(retval)
    local effect = highlight_effect
    highlight_effect = nil
    if not effect or not settings.enabled then return retval end
    local show
    if settings.wounds_always_visible then
        show = true
    elseif settings.wounds_only_while_focus_held then
        show = focus_button_held
    else
        return retval
    end
    effect._IsAim = show
    return sdk.to_ptr(show and 1 or 0)
end)

local last_state = {}

local function read_focus_state(hunter)
    local context = hunter:get_HunterContext()
    local action = hunter:get_BaseActionController():get_CurrentAction()
    return {
        is_aim = context:get_IsAim(),
        aim_type = context:get_AimType(),
        action = action and action:get_type_definition():get_full_name() or "none",
        focus_button = focus_button_held,
    }
end

local function log_state_changes(hunter)
    local state = read_focus_state(hunter)
    if state.action ~= last_state.action then
        log_line("action " .. state.action)
    end
    if state.is_aim ~= last_state.is_aim or state.aim_type ~= last_state.aim_type then
        log_line(string.format("focus is_aim=%s aim_type=%d", tostring(state.is_aim), state.aim_type))
    end
    if state.focus_button ~= last_state.focus_button then
        log_line("focus_button=" .. tostring(state.focus_button))
    end
    last_state = state
end

-- update is inherited from app.CharacterBase, so this hook runs for every monster and NPC each frame.
-- It is installed only when logging is on at script load.
if settings.log_state then
    sdk.hook(hunter_type:get_method("update"), function(args)
        if not settings.log_state then return end
        local hunter = hunter_from_args(args)
        if not hunter or not hunter:get_type_definition():is_a("app.HunterCharacter") then return end
        if not is_master_hunter(hunter) then return end
        log_state_changes(hunter)
    end)
end

-- REFramework's default font, loaded with every character up to U+FFFF so Japanese shows.
local MENU_FONT = imgui.load_font(nil, imgui.get_default_font_size(), { 0x1, 0xFFFF, 0 })

local function save_setting(key, value)
    settings[key] = value
    json.dump_file(CONFIG_PATH, settings)
    log_line(string.format("setting %s=%s", key, tostring(value)))
end

local function menu_language()
    if settings.language ~= LANGUAGE_AUTO then
        return settings.language == LANGUAGE_JAPANESE and "ja" or "en"
    end
    local gui = sdk.get_native_singleton("via.gui.GUISystem")
    local language = sdk.call_native_func(gui, sdk.find_type_definition("via.gui.GUISystem"), "get_MessageLanguage")
    return language == GAME_LANGUAGE_JAPANESE and "ja" or "en"
end

local function setting_checkbox(text, key)
    local changed, value = imgui.checkbox(text[key], settings[key])
    if changed then save_setting(key, value) end
end

local function draw_settings()
    local changed, value = imgui.combo("Language / 言語", settings.language, LANGUAGES)
    if changed then save_setting("language", value) end
    local lang = menu_language()
    local text = TEXT[lang]
    changed, value = imgui.checkbox(text.enabled, settings.enabled)
    if changed then
        save_setting("enabled", value)
        reset_strike()
    end
    -- The other switches do nothing while the mod is off, so they are not shown.
    if not settings.enabled then return end
    setting_checkbox(text, "focus_strike_only")
    setting_checkbox(text, "no_aim_turning")
    setting_checkbox(text, "wounds_only_while_focus_held")
    setting_checkbox(text, "wounds_always_visible")
    setting_checkbox(text, "hide_focus_reticle")
    setting_checkbox(text, "no_target_pull")
    setting_checkbox(text, "no_strike_turn_to_camera")
    setting_checkbox(text, "rising_spiral_slash")
    changed, value = imgui.combo(text.wyverns_fire_mode, settings.wyverns_fire_mode, WYVERNS_FIRE_MODES[lang])
    if changed then save_setting("wyverns_fire_mode", value) end
    setting_checkbox(text, "strike_on_r1_alone")
    setting_checkbox(text, "log_state")
end

re.on_draw_ui(function()
    if not imgui.tree_node("No Focus Mode") then return end
    imgui.push_font(MENU_FONT)
    draw_settings()
    imgui.pop_font()
    imgui.tree_pop()
end)

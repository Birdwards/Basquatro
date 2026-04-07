G.DRAG_MARGIN = 0.5*G.CARD_H
G.DRAG_THRESHOLD_PLAY = G.DRAG_MARGIN
G.DRAG_THRESHOLD_HAND = G.TILE_H - 0.95*G.CARD_H - G.DRAG_MARGIN

L_cursor_press_ref = Controller.L_cursor_press
function Controller:L_cursor_press(x, y)
    local ret = L_cursor_press_ref(self, x, y)

    if self.dragging.target then
        self.dragging.target:stop_drag()
        self.dragging.target.states.drag.is = false
        self.dragging.target = nil
        self.cursor_down.handled = true
    end

    return ret
end

controller_update_ref = Controller.update
function Controller:update(dt)
    if self.dragging.target and (not self.dragging.target.area or self.dragging.target.area.config.type ~= 'deck') then--and (G.STATE == G.STATES.MENU or G.STATE == G.STATES.SELECTING_HAND or G.STATE == G.STATES.HAND_PLAYED or G.STATE == G.STATES.DRAW_TO_HAND) then
        self.cursor_up.handled = true
    end
    
    local ret = controller_update_ref(self, dt)
    return ret
end

set_screen_positions_ref = set_screen_positions
function set_screen_positions()
    local ret = set_screen_positions_ref()

    if G.STAGE == G.STAGES.RUN then
        G.play.T.y = 0
        G.jokers.T.y = G.TILE_H*0.5 - G.hand.T.h
        G.consumeables.T.y = G.jokers.T.y

        G.play:hard_set_VT()
        G.jokers:hard_set_VT()
        G.consumeables:hard_set_VT()
    end

    return ret
end

--no ref; completely overriding original function
function CardArea:move(dt)
    if self == G.play then
        local desired_y = (G.TILE_H - G.hand.T.h - 7.2)*((G.STATE == G.STATES.SELECTING_HAND or G.STATE == G.STATES.DRAW_TO_HAND) and 0 or 1)
        G.play.T.y = 15*G.real_dt*desired_y + (1-15*G.real_dt)*G.play.T.y
        if math.abs(desired_y - G.play.T.y) < 0.01 then G.play.T.y = desired_y end
    elseif self == G.jokers or self == G.consumeables then
        local desired_y = (G.TILE_H - G.hand.T.h - 3.6)*((G.STATE == G.STATES.SELECTING_HAND or G.STATE == G.STATES.DRAW_TO_HAND or G.STATE == G.STATES.HAND_PLAYED or G.STATE == G.STATES.PLAY_TAROT) and 1 or 0)
        self.T.y = 15*G.real_dt*desired_y + (1-15*G.real_dt)*self.T.y
        if math.abs(desired_y - self.T.y) < 0.01 then self.T.y = desired_y end
    end
    Moveable.move(self, dt)
    self:align_cards()
end

cardarea_draw_ref = CardArea.draw
function CardArea:draw()
    if self.config.type == 'hand' and (G.STATE == G.STATES.SELECTING_HAND or G.STATE == G.STATES.DRAW_TO_HAND) then
        if not self.children.area_play_uibox then
            G.FUNCS.update_play_uibox = function(e)
                if G.CONTROLLER.dragging.target and G.CONTROLLER.dragging.target.T.y <= G.DRAG_THRESHOLD_PLAY and self:can_highlight(G.CONTROLLER.dragging.target) and not G.CONTROLLER.dragging.target.highlighted then
                    e.config.colour = {1,1,1,0.1}
                else
                    e.config.colour = {0,0,0,0.1}
                end
            end
            self.children.area_play_uibox = UIBox{
                definition = 
                        {n=G.UIT.ROOT, config={minw = self.T.w,minh = self.T.h,align = "cm", padding = 0.1, mid = true, r = 0.1, ref_table = self, func = 'update_play_uibox'}},
                    config = { align = 'cm', offset = {x=0,y=-G.hand.T.y}, major = self, parent = self}
            }
        end
        self.children.area_play_uibox:draw()
    end

    local ret = cardarea_draw_ref(self)

    --todo: hand highlight might have to be done via direct lovely injection
    --[[if self.config.type == 'hand' then
        local hand_box = self.children.area_uibox.nodes[1]
        if self.children.area_uibox and not hand_box.config.func then
            print("oh hey 3")
            G.FUNCS.update_hand_uibox = function(e)
                print("oh hey")
                if G.CONTROLLER.dragging.target and G.CONTROLLER.dragging.target.T.y >= G.DRAG_THRESHOLD_HAND and self:can_highlight(G.CONTROLLER.dragging.target) and G.CONTROLLER.dragging.target.highlighted then
                    e.config.colour = {1,1,1,0.1}
                else
                    e.config.colour = {0,0,0,0.1}
                end
            end
            hand_box.config.func = 'update_hand_uibox'
        end
    end]]

    return ret
end

cardarea_align_cards_ref = CardArea.align_cards
function CardArea:align_cards()
    local ret = cardarea_align_cards_ref(self)

    if self.config.type == 'hand' and (G.STATE == G.STATES.SELECTING_HAND or G.STATE == G.STATES.DRAW_TO_HAND) then --not (G.STATE == G.STATES.TAROT_PACK or G.STATE == G.STATES.SPECTRAL_PACK or G.STATE == G.STATES.PLANET_PACK) then
        for k, card in ipairs(self.cards) do
            if card.highlighted and not card.states.drag.is then 
                card.T.y = card.T.y + G.HIGHLIGHT_H - G.hand.T.y
            end
        end
    end 

    if self.config.type == 'shop' then
        for k, card in ipairs(self.cards) do
            if card.highlighted and not card.states.drag.is then 
                card.T.y = card.T.y + G.HIGHLIGHT_H
            end
        end
    end

    if self.config.type == 'joker' or self.config.type == 'title_2' then
        for k, card in ipairs(self.cards) do
            if card.highlighted and not card.states.drag.is then
                card.T.y = card.T.y + G.HIGHLIGHT_H/2
            end
        end
    end 

    if self.config.type == 'consumeable'then
        for k, card in ipairs(self.cards) do
            if not card.highlighted and not card.states.drag.is then
                card.T.y = card.T.y - G.HIGHLIGHT_H
            end
        end
    end

    return ret
end

game_update_selecting_hand_ref = Game.update_selecting_hand
function Game:update_selecting_hand(dt)
    local ret = game_update_selecting_hand_ref(self, dt)

    if self.deck_preview and self.deck_preview.config.offset.y == -0.8 then
        self.deck_preview.config.offset.y = -G.hand.T.h-0.8
    end

    if self.buttons and self.buttons.role.major == G.hand and not self.deck_preview then
        self.buttons.role.major = G.play
    end

    return ret
end

card_hover_ref = Card.hover
function Card:hover()
    if self.facing == 'front' and (not self.states.drag.is or G.CONTROLLER.HID.touch) and not self.no_ui and not G.debug_tooltip_toggle then 
        if self.area and (self.area.config.type == 'joker' or self.area.config.type == 'consumeable' or self.area.config.type == 'shop') and not self.highlighted then
            self.area:add_to_highlighted(self)            
        end
    end

    local ret = card_hover_ref(self)
    return ret
end

card_stop_hover_ref = Card.stop_hover
function Card:stop_hover()
    if self.area and (self.area.config.type == 'joker' or self.area.config.type == 'consumeable' or self.area.config.type == 'shop') and self.highlighted then
        if (self.children.use_button and search_parents(G.CONTROLLER.hovering.target, self.children.use_button)) or 
        (self.children.buy_button and search_parents(G.CONTROLLER.hovering.target, self.children.buy_button)) or
        (self.children.buy_and_use_button and search_parents(G.CONTROLLER.hovering.target, self.children.buy_and_use_button)) then
            G.CONTROLLER.hovering.target.stop_hover = function() self:stop_hover() end
            return
        end
        self.area:remove_from_highlighted(self)
    end

    local ret = card_stop_hover_ref(self)
    return ret
end

--no ref because brand-new function (Card did not previously override Node:stop_drag())
function Card:stop_drag()
    if self.area == G.hand then
        if (self.T.y <= G.DRAG_THRESHOLD_PLAY or (self.area and self.area.config.type ~= 'hand')) and not self.highlighted then 
            self.area:add_to_highlighted(self)
        elseif (self.T.y >= G.DRAG_THRESHOLD_HAND or (self.area and self.area.config.type ~= 'hand')) and self.highlighted then
            self.area:remove_from_highlighted(self)
            play_sound('cardSlide2', nil, 0.3)
        end
    end
    self.super.stop_drag(self)
end

function search_parents(child, maybe_parent)
    if (not maybe_parent) or (not child) then
        return false
    elseif child == maybe_parent then
        return true
    elseif not child.parent then
        return false
    elseif child.parent == maybe_parent then
        return true
    else
        return search_parents(child.parent, maybe_parent)
    end
end

card_click_ref = Card.click
function Card:click()
    if (self.area and self.area.config.type == 'deck') then
        ret = card_click_ref(self)
        return(ret)
    end

    self.states.drag.is = true
    self:set_offset(G.CONTROLLER.cursor_down.T, 'Click')
    G.CONTROLLER.dragging.target = self
end
local Image = require "widgets/image"
local ImageButton = require "widgets/imagebutton"
local Widget = require "widgets/widget"
local Text = require "widgets/text"
local Grid = require "widgets/grid"
local ThreeSlice = require "widgets/threeslice"
local qcmode = GetModConfigData("FAST_CRAFT")
local TEMPLATES = require "widgets/redux/templates"
local RecipeTile = require("widgets/recipetile")
local CraftingMenuIngredients = require "widgets/redux/craftingmenu_ingredients"

Assets = {
	Asset("IMAGE", "images/crafting_menu_avatars_o.tex"),
	Asset("ATLAS", "images/crafting_menu_avatars_o.xml"),
}

local Assets = Assets
local env = env
local modimport = modimport
local AddClassPostConstruct = AddClassPostConstruct
local GetModConfigData = GetModConfigData

local TABS_LIST = {}

-- Functional key --
local FN_KEYS = GetModConfigData("FUN_KEY")
if type(FN_KEYS) == "string" and GLOBAL:rawget(FN_KEYS) then FN_KEYS = GLOBAL[FN_KEYS] end

GLOBAL.setfenv(1, GLOBAL)

STRINGS.UI.TABS_PIN = "Pin to"
STRINGS.UI.TABS_UNPIN = "Unpin from"
STRINGS.UI.OPEN_SCRAPBOOK = "Open scrapbook"

if GetModConfigData("TAB_RECIPES") then
	-- empty tabs ingredients create
	for i = 6, #CRAFTING_FILTER_DEFS - 1 do -- 6 = tools
		local filter = CRAFTING_FILTER_DEFS[i]
		TABS_LIST[filter.name] = TABS_LIST[filter.name] or {
			ingredients = {}
		}
	end
end

--- Icons ---
if GetModConfigData("ICON_PACK") == 1 then
	table.insert(Assets, Asset("IMAGE", "images/old/crafting_menu_icons.tex"))
	table.insert(Assets, Asset("ATLAS", "images/old/crafting_menu_icons.xml"))
	CRAFTING_ICONS_ATLAS = "images/old/crafting_menu_icons.xml"
elseif GetModConfigData("ICON_PACK") == 2 then
	table.insert(Assets, Asset("IMAGE", "images/blk/crafting_menu_icons.tex"))
	table.insert(Assets, Asset("ATLAS", "images/blk/crafting_menu_icons.xml"))
	CRAFTING_ICONS_ATLAS = "images/blk/crafting_menu_icons.xml"
end

-- Icons and old/new mode --
modimport("scripts/recipes_filter")

-- Deep craft ingredient chain lookup --
modimport("scripts/deep_craft")

-- Scrapbook Button --
AddClassPostConstruct("widgets/redux/craftingmenu_details",
	function(self, owner, parent_widget, panel_width, panel_height)
		local _PopulateRecipeDetailPanel = self.PopulateRecipeDetailPanel
		self.PopulateRecipeDetailPanel = function(self, data, skin_name)
			_PopulateRecipeDetailPanel(self, data, skin_name)
			if data == nil then
				self.scrap_button = nil
				self.pin_button = nil
				self:KillAllChildren()
				return
			end
			if GetModConfigData("SCRAP_BOOK") then
				local atlas = resolvefilepath("images/loading_screen_icons.xml")

				-- Scrapbook Button
				local is_viewed = data and TheScrapbookPartitions:WasViewedInScrapbook(data.recipe.name) or false
				local scrap_button = self:AddChild(Widget("left_root")):AddChild(ImageButton(atlas, "icon_lore.tex",
					"icon_lore.tex", nil, "icon_lore.tex", nil, { .35, .35 }, { 0, 0 }))
				scrap_button:SetPosition(-self.panel_width / 2 + 2, self.build_button_root:GetLocalPosition().y - 2)
				scrap_button.focus_scale = { .4, .4 }
				scrap_button.normal_scale = { .35, .35 }

				if is_viewed then
					scrap_button:Show()
				else
					scrap_button:Hide()
				end
				scrap_button:SetHoverText(STRINGS.UI.OPEN_SCRAPBOOK, {
					font = NEWFONT_OUTLINE,
					offset_x = 60,
					offset_y = -45,
					colour = UICOLOURS.WHITE
				})
				scrap_button:SetOnClick(function()
					TheScrapbookPartitions:TryToTeachScrapbookData_Note(data.recipe.name)
				end)
				self.scrap_button = scrap_button
			end


			-- description set 3 maxlines
			if self.root_left then
				for child in pairs(self.root_left:GetChildren()) do
					if child ~= self.namestring and child:is_a(Text) then
						local width = self.panel_width / 2
						child:SetMultilineTruncatedString(
							STRINGS.RECIPE_DESC[string.upper(data.recipe.description or data.recipe.product)],
							3, width, nil, false, true)
					end
				end
			end

			-- Recipe in tabs pin Button
			if GetModConfigData("TAB_SUPPORT") and GetModConfigData("TAB_RECIPES") and self.from_filter_name ~= "FAVORITES" and self.from_filter_name ~= "CHARACTER" and self.from_filter_name ~= "CRAFTING_STATION" then
				local function GetRepiceIndex(self)
					if data and TABS_LIST[self.from_filter_name] and TABS_LIST[self.from_filter_name].ingredients then
						for index, existing_recipe in ipairs(TABS_LIST[self.from_filter_name].ingredients) do
							if existing_recipe.type == data.recipe.name then
								return index
							end
						end
					end
					return nil
				end
				local atlas = resolvefilepath("images/global_redux.xml")
				local pinned_idx = GetRepiceIndex(self)

				local pin_button = self:AddChild(Widget("left_root")):AddChild(ImageButton(atlas,
					pinned_idx and "radiobutton_filled_gold_on.tex" or "radiobutton_filled_gold_off.tex",
					pinned_idx and "radiobutton_filled_gold_on.tex" or "radiobutton_filled_gold_off.tex", nil,
					pinned_idx and "radiobutton_filled_gold_on.tex" or "radiobutton_filled_gold_off.tex", nil, { .45, .45 },
					{ 0, 0 }))
				pin_button:SetPosition(-self.panel_width / 2 + 40, self.build_button_root:GetLocalPosition().y - 2)
				pin_button.focus_scale = { .5, .5 }
				pin_button.normal_scale = { .45, .45 }

				pin_button:SetHoverText((pinned_idx and STRINGS.UI.TABS_UNPIN or STRINGS.UI.TABS_PIN) .. " " ..
					(STRINGS.UI.CRAFTING_FILTERS[self.from_filter_name] and STRINGS.UI.CRAFTING_FILTERS[self.from_filter_name] or "Tab"),
					{
						font = NEWFONT_OUTLINE,
						offset_x = 45,
						offset_y = -45,
						colour = UICOLOURS.WHITE
					})

				pin_button:SetOnClick(function()
					if pinned_idx then
						TheCraftingMenuProfile:SetTabRecipes(self.from_filter_name, pinned_idx)
						pinned_idx = nil

						pin_button:SetTextures(atlas, "radiobutton_filled_gold_off.tex", "radiobutton_filled_gold_off.tex", nil,
							"radiobutton_filled_gold_off.tex", nil,
							{ .45, .45 }, { 0, 0 })
					else
						TheCraftingMenuProfile:SetTabRecipes(self.from_filter_name, nil, data.recipe.name)
						pinned_idx = GetRepiceIndex(self)
						pin_button:SetTextures(atlas, "radiobutton_filled_gold_on.tex", "radiobutton_filled_gold_on.tex", nil,
							"radiobutton_filled_gold_on.tex", nil,
							{ .45, .45 }, { 0, 0 })
					end
					pin_button:SetHoverText((pinned_idx and STRINGS.UI.TABS_UNPIN or STRINGS.UI.TABS_PIN) .. " " ..
						(STRINGS.UI.CRAFTING_FILTERS[self.from_filter_name] and STRINGS.UI.CRAFTING_FILTERS[self.from_filter_name] or "Tab"))
				end)
				self.pin_button = pin_button
			end
		end
	end)

local CraftingMenuWidget = require "widgets/redux/craftingmenu_widget"

-- Craft 1 click and favorite sort craft count --
local function Modded(self, w)
	if TheInput:IsKeyDown(FN_KEYS) and self.current_filter_name == "FAVORITES" then
		TheCraftingMenuProfile:RemoveFavorite(w.data.recipe.name)
		TheCraftingMenuProfile:AddFavorite(w.data.recipe.name)
		self:OnFavoriteChanged(w.data.recipe.name)
		self.owner:PushEvent("refreshcrafting")
		return
	end
	if w.data.meta.can_build and not (w.data == self.details_root.data) and ((TheInput:IsMouseDown(MOUSEBUTTON_RIGHT) and qcmode == 1) or (TheInput:IsKeyDown(KEY_CTRL) and qcmode == 2) or (not TheInput:IsMouseDown(MOUSEBUTTON_RIGHT) and qcmode == 0)) then
		self.details_root:PopulateRecipeDetailPanel(w.data, Profile:GetLastUsedSkinForItem(w.data.recipe.name))
		w.cell_root.last_recipe_click = GetTime()
	end
end

AddClassPostConstruct("widgets/redux/craftingmenu_widget", function(self, owner, crafting_hud, height)
	-- Init in fav filter --
	self.Initialize = function()
		self:UpdateFilterButtons()

		self:SelectFilter(CRAFTING_FILTERS.FAVORITES.name, true)
		local data = self.filtered_recipes[1]
		self:PopulateRecipeDetailPanel(data, data ~= nil and Profile:GetLastUsedSkinForItem(data.recipe.name) or nil)

		self:Refresh()
	end

	if GetModConfigData("FAV_SHOW_ALL") then
		local function IsRecipeValidForFilter(self, recipename, filter_recipes)
			if filter_recipes then
				return filter_recipes[recipename] ~= nil
			end
			return self:IsRecipeValidForSearch(recipename)
		end

		local function IsRecipeValidForStation(self, recipe, station, current_filter)
			if current_filter ~= "CRAFTING_STATION" then
				return true -- Only care about CRAFTING_STATION filter tab for this function.
			end

			if recipe == nil or station == nil then
				return true -- NOTES(JBK): This is here to not change old filtering before this function was added.
			end

			if recipe.station_tag == nil then
				return true
			end

			return station:HasTag(recipe.station_tag)
		end

		self.ApplyFilters = function()
			self.filtered_recipes = {}

			local builder = self.owner ~= nil and self.owner.replica.builder or nil
			local station = builder and builder:GetCurrentPrototyper() or nil

			local current_filter = self.current_filter_name
			local filter_recipes = (current_filter ~= nil and CRAFTING_FILTERS[current_filter] ~= nil) and
					FunctionOrValue(CRAFTING_FILTERS[current_filter].default_sort_values) or nil

			local show_hidden = current_filter == CRAFTING_FILTERS.EVERYTHING.name or
					current_filter == CRAFTING_FILTERS.FAVORITES.name -- FAV_SHOW_ALL edit

			--Forced hints are mainly used for hinting character skilltree recipe unlocks that also require
			--a crafting station, so we should make sure they do not show up on the wrong crafting station.
			local show_forced_hints = current_filter ~= CRAFTING_FILTERS.CRAFTING_STATION.name

			for i, recipe_name in metaipairs(self.sort_class) do
				local data = self.crafting_hud.valid_recipes[recipe_name]
				if data and
						(not data.meta.hide_due_to_missing_skin) and
						(show_hidden or data.meta.build_state ~= "hide") and
						(show_forced_hints or data.meta.build_state ~= "hint" or not data.recipe.force_hint) and
						IsRecipeValidForFilter(self, recipe_name, filter_recipes) and
						IsRecipeValidForStation(self, data.recipe, station, current_filter)
				then
					table.insert(self.filtered_recipes, data)
				end
			end

			if self.crafting_hud:IsCraftingOpen() then
				self:UpdateRecipeGrid(self.focus and not TheFrontEnd.tracking_mouse)
				--self.recipe_grid:ResetScroll()
				--self.recipe_grid:SetItemsData(self.filtered_recipes)
			else
				self.recipe_grid.dirty = true
			end
		end
	end
end)

local FGCOUNT_OFFSET_X = 0
local FGCOUNT_OFFSET_Y = -5
local function UpdateFGCount(fgcount, meta)
	if meta.limitedamount then
		fgcount:SetString(tostring(meta.limitedamount))
		local parentwidth, parentheight = fgcount.parent:GetSize()
		local fgwidth, fgheight = fgcount:GetRegionSize()
		fgcount:SetPosition((fgwidth - parentwidth) * 0.5 + FGCOUNT_OFFSET_X,
			(parentheight - fgheight) * 0.5 - FGCOUNT_OFFSET_Y)
		fgcount:Show()
	else
		fgcount:Hide()
	end
end

-- Overridden on the class, so the vanilla constructor builds this grid right away. Rebuilding it --
-- in a post construct would drop changes other mods made to recipe_grid (Crafting Visibility) --
CraftingMenuWidget.MakeRecipeList = function(self, width, height)
	local cell_size = 60
	local row_w = cell_size
	local row_h = cell_size
	local row_spacing = 6
	local item_size = 94
	local atlas = resolvefilepath(CRAFTING_ATLAS)

	local function ScrollWidgetsCtor(context, index)
		local w = Widget("crafting-cell-" .. index)

		w:SetScale(0.475)

		--------------
		w.cell_root = w:AddChild(ImageButton(atlas, "slot_frame.tex", "slot_frame_highlight.tex"))

		w.focus_forward = w.cell_root
		w.cell_root.ongainfocusfn = function()
			self.recipe_grid:OnWidgetFocus(w)
			w.cell_root.recipe_held = false
			w.cell_root.last_recipe_click = nil

			if TheInput:ControllerAttached() then
				self.details_root:PopulateRecipeDetailPanel(w.data,
					w.data ~= nil and Profile:GetLastUsedSkinForItem(w.data.recipe.name) or nil)
			end
			----------- Edit -----------
			if GetModConfigData("SUB_INGR") then
				w.cell_root.sub_ingredients = w.cell_root.parent:AddChild(Widget("sub_ingredients"))
				w.cell_root.sub_ingredients:MoveToFront()
				w.cell_root.background = w.cell_root.sub_ingredients:AddChild(ThreeSlice(
					resolvefilepath("images/crafting_menu.xml"), "popup_end.tex", "popup_short.tex"))
				if w.data and w.data.recipe then
					w.cell_root.ingredients = w.cell_root.sub_ingredients:AddChild(CraftingMenuIngredients(self.owner, 4,
						w.data.recipe, 1.5))
				end
				local num_items = w.cell_root.ingredients and tonumber(w.cell_root.ingredients.num_items) or 0
				w.cell_root.background:ManualFlow(math.min(5, num_items), true)

				local x = w.cell_root.background.startcap:GetPositionXYZ()
				w.cell_root.sub_ingredients:SetPosition(0, -105)
				w.cell_root.sub_ingredients:SetScale(1.25)
				--self:Refresh()
			end
		end
		w.cell_root.onlosefocus = function()
			if w.cell_root.sub_ingredients ~= nil then
				w.cell_root.sub_ingredients:Kill()
				w.cell_root.sub_ingredients = nil
			end
		end
		----------------------
		w.cell_root:SetWhileDown(function()
			if w.cell_root.recipe_held then
				DoRecipeClick(self.owner, w.data.recipe, self.details_root.skins_spinner:GetItem())
			end
		end)
		w.cell_root:SetOnDown(function()
			if w.cell_root.last_recipe_click and (GetTime() - w.cell_root.last_recipe_click) < 1 then
				w.cell_root.recipe_held = true
				w.cell_root.last_recipe_click = nil
			end
		end)
		----------- Edit -----------
		w.cell_root:SetOnClick(function()
			Modded(self, w) -- Need add --
			local is_current = w.data == self.details_root.data
			if is_current then -- clicking the item when it is already selected will trigger a build
				local already_buffered = self.owner.replica.builder:IsBuildBuffered(w.data.recipe.name)
				if not w.cell_root.recipe_held or already_buffered then
					local stay_open, error_msg = DoRecipeClick(self.owner, w.data.recipe,
						self.details_root.skins_spinner:GetItem())
					if not stay_open then
						self.owner:PushEvent("refreshcrafting") -- this is only really neede for free crafting

						if already_buffered or Profile:GetCraftingMenuBufferedBuildAutoClose() then
							self.owner.HUD:CloseCrafting()
							return
						end
					end
					if error_msg and not TheNet:IsServerPaused() then
						SendRPCToServer(RPC.CannotBuild, error_msg)
					end

					if stay_open and not already_buffered then
						w.cell_root.last_recipe_click = GetTime()
					end
				end
			else
				self.details_root:PopulateRecipeDetailPanel(w.data, Profile:GetLastUsedSkinForItem(w.data.recipe.name))
				w.cell_root.last_recipe_click = GetTime()
			end

			w.cell_root.recipe_held = false
		end)
		w.cell_root.OnControl = function(_self, control, down)
			if ImageButton.OnControl(_self, control, down) then return true end

			if not _self.focus then
				return false
			end

			if down and not _self.down then
				if control == CONTROL_MENU_MISC_1 then
					if self.crafting_hud.pinbar ~= nil then
						local slot = self.crafting_hud.pinbar:FindFirstUnpinnedSlot()
						if slot ~= nil then
							slot:SetFocus()
							slot.craft_button:OnControl(control, down)
							return true
						else
							slot = self.crafting_hud.pinbar:GetFirstButton()
							if slot ~= nil then
								TheFrontEnd:GetSound():PlaySound("dontstarve/HUD/click_move")
								slot:SetFocus()
								return true
							end
						end
					end
				elseif control == CONTROL_MENU_MISC_2 then
					local fav_button = self.details_root.fav_button
					if fav_button ~= nil and fav_button.onclick ~= nil then
						TheFrontEnd:GetSound():PlaySound("dontstarve/HUD/click_move")
						fav_button.onclick()
						return true
					end
				end
			end
		end

		----------------
		w.bg = w.cell_root:AddChild(Image(atlas, "slot_bg.tex"))
		w.item_img = w.bg:AddChild(Image("images/global.xml", "square.tex"))
		w.fg = w.bg:AddChild(Image("images/global.xml", "square.tex"))
		w.fgcount = w.item_img:AddChild(Text(NUMBERFONT, 32))
		w.fgcount:Hide()
		w.bg:MoveToBack()

		if GetModConfigData("CRAFT_COUNT") then
			w.numtogive = w.bg:AddChild(Text(UIFONT, 45, "", UICOLOURS.GOLD_UNIMPORTANT))
			w.numtogive:SetPosition(25, -25)
			w.numtogive:Hide()
		end

		return w
	end

	local function ScrollWidgetSetData(context, widget, data, index)
		if data ~= nil and data.recipe ~= nil and data.meta ~= nil then
			if widget.data ~= nil then
				if widget.data.recipe ~= data.recipe then
					widget.cell_root.recipe_held = false
					widget.cell_root.last_recipe_click = nil
				end
			end

			local recipe = data.recipe
			local meta = data.meta

			widget.cell_root:Show()
			----------- Edit -----------
			local skin_name
			if GetModConfigData("CRAFT_SKIN") then
				local last_skin = Profile:GetLastUsedSkinForItem(recipe.name)
				if last_skin ~= nil and TheInventory:CheckOwnership(last_skin) then
					skin_name = last_skin
				end
			end

			if GetModConfigData("CRAFT_COUNT") then
				if data.recipe.numtogive ~= nil and data.recipe.numtogive > 1 then
					widget.numtogive:SetString("x" .. data.recipe.numtogive)
					widget.numtogive:Show()
				else
					widget.numtogive:SetString("")
					widget.numtogive:Hide()
				end
			end
			----------------------------

			local tint = 1

			if meta.build_state == "buffered" then
				widget.bg:SetTexture(atlas, "slot_bg_buffered.tex")
				widget.fg:Hide()
				UpdateFGCount(widget.fgcount, meta)
			elseif meta.build_state == "prototype" and meta.can_build then
				widget.bg:SetTexture(atlas, "slot_bg_prototype.tex")
				widget.fg:SetTexture(atlas, "slot_fg_prototype.tex")
				widget.fg:Show()
				widget.fgcount:Hide()
			elseif meta.can_build then
				widget.bg:SetTexture(atlas, "slot_bg.tex")
				widget.fg:Hide()
				UpdateFGCount(widget.fgcount, meta)
			elseif meta.build_state == "hint" then
				widget.bg:SetTexture(atlas, "slot_bg_missing_mats.tex")
				tint = .7
				widget.fg:SetTexture(atlas, "slot_fg_lock.tex")
				widget.fg:Show()
				widget.fgcount:Hide()
			elseif meta.build_state == "no_ingredients" or meta.build_state == "prototype" then
				widget.bg:SetTexture(atlas, "slot_bg_missing_mats.tex")
				tint = .7
				widget.fg:Hide()
				UpdateFGCount(widget.fgcount, meta)
			else
				widget.bg:SetTexture(atlas, "slot_bg_missing_mats.tex")
				tint = .7
				widget.fg:SetTexture(atlas, "slot_fg_lock.tex")
				widget.fg:Show()
				widget.fgcount:Hide()
			end

			RecipeTile.sSetImageFromRecipe(widget.item_img, recipe, skin_name, tint)
			widget.item_img:ScaleToSize(item_size, item_size)

			widget:Enable()
		else
			widget:Disable()
			widget.cell_root:Hide()
		end

		widget.data = data
	end

	local size = GetModConfigData("COMP_CM") and { 0.25, 4, 5 } or { 0.5, 3, 7 }

	local grid = TEMPLATES.ScrollingGrid(
		{},
		{
			context                 = {},
			widget_width            = row_w + row_spacing,
			widget_height           = row_h + row_spacing,
			peek_percent            = size[1],
			num_visible_rows        = size[2],
			num_columns             = size[3],
			item_ctor_fn            = ScrollWidgetsCtor,
			apply_fn                = ScrollWidgetSetData,
			scrollbar_offset        = 7,
			scrollbar_height_offset = -50
		})


	grid.up_button:SetTextures(atlas, "scrollbar_arrow_up.tex", "scrollbar_arrow_up_hl.tex")
	grid.up_button:SetScale(0.4)

	grid.down_button:SetTextures(atlas, "scrollbar_arrow_down.tex", "scrollbar_arrow_down_hl.tex")
	grid.down_button:SetScale(0.4)

	grid.scroll_bar_line:SetTexture(atlas, "scrollbar_bar.tex")
	grid.scroll_bar_line:ScaleToSize(11, grid.scrollbar_height - 15)

	grid.position_marker:SetTextures(atlas, "scrollbar_handle.tex")
	grid.position_marker.image:SetTexture(atlas, "scrollbar_handle.tex")
	grid.position_marker:SetScale(.3)

	grid.custom_focus_check = function() return self.focus end

	return grid
end

--- Ing quick craft ---
--- Thanks a lot for the first base code Zaptrap --
if GetModConfigData("CRAFT_ING") then
	AddClassPostConstruct("widgets/ingredientui",
		function(self, atlas, image, quantity, on_hand, has_enough, name, owner, recipe_type, quant_text_scale,
						 ingredient_recipe)
			self:Kill()
			ImageButton._ctor(self, resolvefilepath("images/hud.xml"), has_enough and "inv_slot.tex" or "resource_needed.tex")

			local hud_atlas = resolvefilepath("images/hud.xml")
			local crafting_atlas = resolvefilepath("images/crafting_menu.xml")

			self:SetFocusScale(1.1)

			self.skin_name = Profile:GetLastUsedSkinForItem(recipe_type)
			self.def_image = image
			self.def_atlas = atlas

			local inv_image
			if self.skin_name ~= nil then
				inv_image = self.skin_name .. ".tex"
			else
				inv_image = image
			end

			self.ing = self.image:AddChild(Image(GetInventoryItemAtlas(inv_image, true) or atlas, inv_image))

			if recipe_type ~= nil and AllRecipes[recipe_type] then
				self:Enable()
			else
				self:Disable()
			end

			if quantity ~= nil then
				self.quant = self.image:AddChild(Text(SMALLNUMBERFONT, JapaneseOnPS4() and 30 or 24))
				self.quant:SetPosition(7, -32, 0)
				if quant_text_scale ~= nil then
					self.quant:SetScale(quant_text_scale, quant_text_scale)
				end
				if not IsCharacterIngredient(recipe_type) then
					local builder = owner ~= nil and owner.replica.builder or nil
					if builder ~= nil then
						quantity = RoundBiasedUp(quantity * builder:IngredientMod())
					end
					if on_hand > 999 then
						self.quant:SetString(string.format("999+/%d", quantity))
					else
						self.quant:SetString(string.format("%d/%d", on_hand, quantity))
					end
				elseif recipe_type == CHARACTER_INGREDIENT.MAX_HEALTH
						or recipe_type == CHARACTER_INGREDIENT.MAX_SANITY then
					self.quant:SetString(string.format("-%2.0f%%", quantity * 100))
				else
					self.quant:SetString(string.format("-%d", quantity))
				end
				if not has_enough then
					self.quant:SetColour(255 / 255, 155 / 255, 155 / 255, 1)
				end
			end

			self.recipe_type = recipe_type
			self.has_enough = has_enough
			self.owner = owner

			local tooltip = name

			local meta = ingredient_recipe ~= nil and ingredient_recipe.meta or nil

			if meta and (not has_enough or quantity == nil) then
				if meta.build_state == "hint" or meta.build_state == "hide" then
					self.fg = self.image:AddChild(Image(crafting_atlas, "ingredient_lock.tex"))
					self.fg:ScaleToSize(self.ing:GetSize())
				elseif meta.can_build then
					self.ingredient_recipe = ingredient_recipe
					if meta.build_state == "buffered" then
						self:SetTextures(hud_atlas, "inv_slot.tex", "inv_slot.tex")
						tooltip = tooltip ..
								"\n" ..
								TheInput:GetLocalizedControl(TheInput:GetControllerID(), CONTROL_PRIMARY) ..
								": " ..
								(ingredient_recipe.recipe.actionstr ~= nil and STRINGS.UI.CRAFTING.RECIPEACTION[ingredient_recipe.recipe.actionstr] or STRINGS.UI.CRAFTING.PLACE)
						--self.fg = self.image:AddChild(Image(crafting_atlas, "ingredient_craft.tex"))
						--self.fg:SetTint(0.2, 0.6, 0.7, 1)
					elseif meta.build_state == "prototype" then
						self.fg = self.image:AddChild(Image(crafting_atlas, "ingredient_prototype.tex"))
						tooltip = tooltip ..
								"\n" ..
								TheInput:GetLocalizedControl(TheInput:GetControllerID(), CONTROL_PRIMARY) ..
								": " .. STRINGS.UI.CRAFTING.PROTOTYPE
					else
						self.fg = self.image:AddChild(Image(crafting_atlas, "ingredient_craft.tex"))
						tooltip = tooltip ..
								"\n" ..
								TheInput:GetLocalizedControl(TheInput:GetControllerID(), CONTROL_PRIMARY) ..
								": " ..
								(ingredient_recipe.recipe.actionstr ~= nil and STRINGS.UI.CRAFTING.RECIPEACTION[ingredient_recipe.recipe.actionstr] or STRINGS.UI.CRAFTING.BUILD)
					end
					self.fg:ScaleToSize(self.ing:GetSize())

					self.onclick = function()
						if self.ingredient_recipe ~= nil and meta.can_build then
							DoRecipeClick(self.owner, self.ingredient_recipe.recipe, self.skin_name)
						end
					end
				elseif GetModConfigData("DEEP_CRAFT_ING") then
					-- ingredient itself can't be built yet (missing its own sub-ingredients) --
					-- find the closest thing in its ingredient chain we can craft right now --
					local deep_recipe = FindDeepCraftIngredient(owner, ingredient_recipe.recipe)
					if deep_recipe ~= nil then
						self.ingredient_recipe = ingredient_recipe
						self.deep_craft_recipe = deep_recipe

						self.fg = self.image:AddChild(Image(crafting_atlas, "ingredient_craft.tex"))
						self.fg:ScaleToSize(self.ing:GetSize())

						tooltip = tooltip ..
								"\n" ..
								TheInput:GetLocalizedControl(TheInput:GetControllerID(), CONTROL_PRIMARY) ..
								": " ..
								(deep_recipe.actionstr ~= nil and STRINGS.UI.CRAFTING.RECIPEACTION[deep_recipe.actionstr] or STRINGS.UI.CRAFTING.BUILD) ..
								" " .. (STRINGS.NAMES[string.upper(deep_recipe.product)] or deep_recipe.name)

						self.onclick = function()
							DoRecipeClick(self.owner, self.deep_craft_recipe,
								Profile:GetLastUsedSkinForItem(self.deep_craft_recipe.product))
						end
					end
				end

				self.ongainfocus = function()
					self.sub_ingredients = self.parent:AddChild(Widget("sub_ingredients"))
					self.sub_ingredients:MoveToBack()
					self.background = self.sub_ingredients:AddChild(ThreeSlice(crafting_atlas, "popup_end.tex", "popup_short.tex"))

					self.ingredients = self.sub_ingredients:AddChild(CraftingMenuIngredients(self.owner, 4,
						ingredient_recipe.recipe, 1.5))

					self._scale = 1.0


					local num_items = self.ingredients and tonumber(self.ingredients.num_items) or 0
					self.background:ManualFlow(math.min(5, num_items), true)

					local x = self.background.startcap:GetPositionXYZ()

					self.sub_ingredients:SetPosition(0, -75)
					self.sub_ingredients:SetScale(self._scale)
				end

				self.onlosefocus = function()
					if self.sub_ingredients ~= nil then
						self.sub_ingredients:Kill()
						self.sub_ingredients = nil
					end
				end
			end

			self.OnControl = function(_self, control, down)
				if ImageButton.OnControl(_self, control, down) then return true end
				if self.focus and down and not _self.down then
					if not TheInput:ControllerAttached() and self.ingredient_recipe ~= nil then
						if control == CONTROL_SCROLLBACK then
							local new_skin = self:GetPrevSkin(self.skin_name)
							if new_skin ~= self.skin_name then
								self:SetSkin(new_skin)
								TheFrontEnd:GetSound():PlaySound("dontstarve/HUD/click_move")
							else
								TheFrontEnd:GetSound():PlaySound("dontstarve/HUD/click_negative", nil, .1)
							end
							return true
						elseif control == CONTROL_SCROLLFWD then
							local new_skin = self:GetNextSkin(self.skin_name)
							if new_skin ~= self.skin_name then
								self:SetSkin(new_skin)
								TheFrontEnd:GetSound():PlaySound("dontstarve/HUD/click_move")
							else
								TheFrontEnd:GetSound():PlaySound("dontstarve/HUD/click_negative", nil, .1)
							end
							return true
						end
					end
				end
			end

			if not self.ingredient_recipe then
				self:Select() -- a disable that blocks focus highlighting
			end

			self:SetTooltip(tooltip)

			function self:GetPrevSkin(cur_skin)
				return GetPrevOwnedSkin(self.recipe_type, cur_skin)
			end

			function self:GetNextSkin(cur_skin)
				return GetNextOwnedSkin(self.recipe_type, cur_skin)
			end

			function self:SetSkin(new_skin)
				self.skin_name = new_skin
				local inv_image = self.skin_name and self.skin_name .. ".tex" or self.def_image
				self.ing:SetTexture(GetInventoryItemAtlas(inv_image, true) or self.def_atlas, inv_image)
			end
		end)
end

--- Recipe names are not always prefab names (walter_rope, hermitshop_*...), so STRINGS.NAMES can be nil ---
local function GetRecipeDisplayName(recipe)
	return STRINGS.NAMES[string.upper(recipe.nameoverride or recipe.name)]
		or STRINGS.NAMES[string.upper(recipe.product)]
		or recipe.name
end

-- Same for icons: walter_rope has no walter_rope.tex, the recipe itself knows its image (rope.tex) --
local function CreateRecipeIngredient(recipe_name)
	local ingredient = Ingredient(recipe_name, 0)
	local recipe = AllRecipes[recipe_name]
	if recipe ~= nil then
		ingredient.image = recipe.imagefn ~= nil and recipe.imagefn() or recipe.image
		ingredient.atlas = recipe.atlas -- nil is fine, Ingredient:GetAtlas() finds it by image
	end
	return ingredient
end

-- Wraps the constructor itself: the vanilla one crashes before any post construct could run --
local IngredientUI = require "widgets/ingredientui"
local _IngredientUI_ctor = IngredientUI._ctor
IngredientUI._ctor = function(self, atlas, image, quantity, on_hand, has_enough, name, owner, recipe_type, ...)
	if name == nil and recipe_type ~= nil and AllRecipes[recipe_type] ~= nil then
		name = GetRecipeDisplayName(AllRecipes[recipe_type])
	end
	_IngredientUI_ctor(self, atlas, image, quantity, on_hand, has_enough, name, owner, recipe_type, ...)

	-- lets the pinned tab popup recreate a single icon without touching the others --
	local quant_text_scale, ingredient_recipe = ...
	self.Recreate = function()
		local has, num_found = owner.replica.inventory:Has(recipe_type, 1, true)
		return IngredientUI(atlas, image, quantity, num_found, has, name, owner, recipe_type, quant_text_scale, ingredient_recipe)
	end
	self.display_name = name
end

--- Hold to craft in the pinned tab popup ---
-- Same rule as vanilla pins: click once, then press again within a second and hold --
local function SetupHoldCraft(pinslot, ing)
	local recipe_data = ing.ingredient_recipe
	local recipe = recipe_data.recipe
	local can_hold = ing.deep_craft_recipe == nil and recipe.placer == nil
	local _onclick = ing.onclick
	local _onlosefocus = ing.onlosefocus

	-- the popup was not rebuilt while the button was down, do it now --
	local function FlushRefresh()
		if ing.refresh_pending then
			ing.refresh_pending = nil
			pinslot.owner:PushEvent("refreshcrafting")
		end
	end

	ing:SetOnDown(function()
		-- stored in the pin slot, because ingredient widgets are recreated after every craft --
		local last = pinslot.last_tab_click
		pinslot.last_tab_click = nil
		ing.recipe_held = can_hold and last ~= nil and last.name == recipe.name and (GetTime() - last.time) < 1
	end)

	ing:SetWhileDown(function()
		if ing.recipe_held then
			local data = pinslot.craftingmenu:GetRecipeState(recipe.name)
			if data ~= nil and data.meta.can_build then
				DoRecipeClick(pinslot.owner, data.recipe, ing.skin_name)
			end
		end
	end)

	ing:SetOnClick(function()
		if ing.recipe_held then
			ing.recipe_held = false
		else
			_onclick()
			pinslot.last_tab_click = { name = recipe.name, time = GetTime() }
		end
		FlushRefresh()
	end)

	ing.onlosefocus = function(...)
		ing.recipe_held = false
		if _onlosefocus ~= nil then
			_onlosefocus(...)
		end
		FlushRefresh()
	end

	-- updates the button in place while it is held: recreating it would drop the press --
	local _tooltip = ing.tooltip
	ing.RefreshHeld = function()
		local meta = recipe_data.meta
		local has = pinslot.owner.replica.inventory:Has(ing.recipe_type, 1, true)
		local bg = (has or meta.build_state == "buffered") and "inv_slot.tex" or "resource_needed.tex"
		ing.image_normal = bg
		ing.image_focus = bg
		ing.image:SetTexture(ing.atlas, bg)

		if ing.fg ~= nil and ing.deep_craft_recipe == nil then
			local locked = meta.build_state == "hint" or meta.build_state == "hide"
			if locked or meta.can_build then
				ing.fg:SetTexture(resolvefilepath("images/crafting_menu.xml"),
					locked and "ingredient_lock.tex" or
					meta.build_state == "prototype" and "ingredient_prototype.tex" or "ingredient_craft.tex")
				ing.fg:Show()
			else
				ing.fg:Hide()
			end
			ing:SetTooltip(meta.can_build and _tooltip or ing.display_name)
		end

		-- "have/need" numbers below the button --
		if ing.sub_ingredients ~= nil and _onlosefocus ~= nil and ing.ongainfocus ~= nil then
			_onlosefocus()
			ing.ongainfocus()
		end
	end
end

local function SetupIngredient(pinslot, ing)
	if ing.ingredient_recipe ~= nil and ing.onclick ~= nil then
		SetupHoldCraft(pinslot, ing)
	end
end

local function ShowFilterPopup(pinslot, filter_recipe)
	local popup = pinslot.recipe_popup
	popup:ShowPopup(filter_recipe)
	for _, ing in ipairs(popup.ingredients.ingredient_widgets) do
		SetupIngredient(pinslot, ing)
	end
end

-- Rebuilding the popup kills the button under the mouse, so while it is held --
-- update that button in place, recreate only the other icons and do the full rebuild on release --
local function RefreshFilterPopup(pinslot, filter_recipe)
	local ingredients = pinslot.recipe_popup.ingredients
	local widgets = ingredients ~= nil and ingredients.ingredient_widgets or {}
	local held = nil
	for _, ing in ipairs(widgets) do
		if ing.down and ing.RefreshHeld ~= nil then
			held = ing
			break
		end
	end

	if held == nil then
		ShowFilterPopup(pinslot, filter_recipe)
		return
	end

	for i, ing in ipairs(widgets) do
		if ing ~= held then
			local new_ing = ing.parent:AddChild(ing.Recreate())
			new_ing:SetPosition(ing:GetPosition())
			if GetGameModeProperty("icons_use_cc") then
				new_ing.ing:SetEffect("shaders/ui_cc.ksh")
			end
			ing:Kill()
			widgets[i] = new_ing
			SetupIngredient(pinslot, new_ing)
		end
	end
	held.refresh_pending = true
	held.RefreshHeld()
end

--- Compact pinn bar ---
if GetModConfigData("COMP_PINBAR") then
	TUNING.MAX_PINNED_RECIPES = 12
end
AddClassPostConstruct("widgets/redux/craftingmenu_pinbar", function(self, owner, crafting_hud, height)
	if GetModConfigData("COMP_PINBAR") then
		local PinSlot = require "widgets/redux/craftingmenu_pinslot"
		local buttonsize = 60 -- 64
		local y = 241       -- 378 -76 -61
		self.pin_slots = {}
		local pinned_recipes = TheCraftingMenuProfile:GetPinnedRecipes()

		local function FindPinUp(_pin)
			for i = _pin.slot_num - 1, 1, -1 do
				if self.pin_slots[i]:IsVisible() then
					return self.pin_slots[i]
				end
			end

			if self.crafting_hud:IsCraftingOpen() and TheInput:ControllerAttached() then
				return self.page_spinner
			end
		end

		local function FindPinDown(_pin)
			for i = (_pin.slot_num or 0) + 1, TUNING.MAX_PINNED_RECIPES do
				if self.pin_slots[i]:IsVisible() then
					return self.pin_slots[i]
				end
			end
		end

		for i = 1, TUNING.MAX_PINNED_RECIPES do
			local pin_slot = self.root:AddChild(PinSlot(self.owner, crafting_hud, i, pinned_recipes[i]))
			pin_slot:SetPosition(0, y)
			pin_slot.FindPinUp = FindPinUp
			pin_slot.FindPinDown = FindPinDown
			pin_slot.hide_cursor = true
			pin_slot.in_pinbar = true
			table.insert(self.pin_slots, pin_slot)

			y = y - buttonsize - 3 -- 13
		end

		self.focus_forward = self.pin_slots[1]
	end

	if GetModConfigData("CHR_PINBAR") then
		local _RefreshPinnedRecipes = self.RefreshPinnedRecipes
		self.RefreshPinnedRecipes = function(self)
			_RefreshPinnedRecipes(self)
			local currentPage = TheCraftingMenuProfile:GetCurrentPage()
			self.page_spinner.page_text:SetString(tostring(currentPage <= 9 and currentPage or "C"))
		end

		local _Refresh = self.Refresh
		self.Refresh = function(self)
			_Refresh(self)
			local currentPage = TheCraftingMenuProfile:GetCurrentPage()
			self.page_spinner.page_text:SetString(tostring(currentPage <= 9 and currentPage or "C"))
		end
	end
end)

-- Tabs client_only port --
AddClassPostConstruct("widgets/redux/craftingmenu_pinslot", function(self, owner, craftingmenu, slot_num, pin_data)
	-- Crafting Visibility keeps refreshing every pin slot ever created, even killed ones (the pin bar --
	-- is rebuilt by FIX_PINBAR). Without a recipe there is nothing to refresh, so it skips them --
	local _Kill = self.Kill
	self.Kill = function(self)
		self.recipe_name = nil
		_Kill(self)
	end

	if GetModConfigData("CRAFT_COUNT") then
		-- not a child of item_img: the game kills all its children when the slot is empty --
		local side = craftingmenu.is_left_aligned and 1 or -1 -- the button image is mirrored on the right
		self.numtogive = self.craft_button.image:AddChild(Text(UIFONT, 35, "", UICOLOURS.GOLD_UNIMPORTANT))
		self.numtogive:SetPosition(31 * side, -31)
		self.numtogive:SetScale(1.25 * side, 1.25)
		self.numtogive:Hide()
	end

	----------- Edit: unpin ("x") via right-click instead of left-click -----------
	if GetModConfigData("UNPIN_RMB") then
		local _UnpinOnClick = self.craft_button.onclick
		self.craft_button.onclick = function()
			if self.unpin_button.focus then
				return -- swallow left-click over the unpin icon, RMB handles it below
			end
			_UnpinOnClick()
		end

		local _CraftButtonOnControl = self.craft_button.OnControl
		self.craft_button.OnControl = function(_self, control, down)
			if not TheInput:ControllerAttached() and control == CONTROL_SECONDARY and down and
					self.unpin_button.focus and self.recipe_name ~= nil then
				self:SetRecipe(nil, nil)
				return true
			end
			return _CraftButtonOnControl(_self, control, down)
		end
	end

	if GetModConfigData("TAB_SUPPORT") then
		self.filter_name = (self.recipe_name ~= nil and string.find(self.recipe_name, "filter_")) and
				string.sub(self.recipe_name, 8) or nil

		local _OnClick = self.craft_button.onclick
		self.craft_button:SetOnClick(function()
			if self.filter_name ~= nil and not self.unpin_button.focus then
				self.owner.HUD:OpenCrafting()
				self.craftingmenu.craftingmenu:SelectFilter(self.filter_name, true)
				local data = self.craftingmenu.craftingmenu.filtered_recipes[1]
				self.craftingmenu.craftingmenu:PopulateRecipeDetailPanel(data,
					data ~= nil and Profile:GetLastUsedSkinForItem(data.recipe.name) or nil)
				self.craft_button:SetHelpTextMessage(STRINGS.ACTIONS.RUMMAGE.GENERIC)
				return
			elseif self.filter_name ~= nil and self.unpin_button.focus then
				self.filter_name = nil
			end

			if self.craftingmenu:IsCraftingOpen() and not self.unpin_button.focus and self.recipe_name == nil and TheInput:IsKeyDown(FN_KEYS) then
				local curr_filter = "filter_" .. self.craftingmenu.craftingmenu.current_filter_name
				self.filter_name = self.craftingmenu.craftingmenu.current_filter_name
				self:SetRecipe(curr_filter, nil)
				return
			end

			_OnClick()
		end)

		local _OnControl = self.craft_button.OnControl
		self.craft_button.OnControl = function(_self, control, down)
			if ImageButton.OnControl(_self, control, down) then return true end
			if self.focus and down and not _self.down then
				if not TheInput:ControllerAttached() or not self.craftingmenu:IsCraftingOpen() or not control == CONTROL_MENU_MISC_1 or self.recipe_name ~= nil then
					return _OnControl(_self, control, down)
				end

				local recipe_name, skin_name = self.craftingmenu:GetCurrentRecipeName()
				if recipe_name ~= nil then
					return _OnControl(_self, control, down)
				elseif control == CONTROL_MENU_MISC_1 then
					local curr_filter = "filter_" .. self.craftingmenu.craftingmenu.current_filter_name
					self.filter_name = self.craftingmenu.craftingmenu.current_filter_name
					self:SetRecipe(curr_filter, nil)
					return true
				end
			end
		end

		local _RefreshCraftingHelpText = self.RefreshCraftingHelpText
		self.RefreshCraftingHelpText = function(self, controller_id)
			if self.filter_name ~= nil then
				return TheInput:GetLocalizedControl(controller_id, CONTROL_ACCEPT) .. " " .. STRINGS.ACTIONS.RUMMAGE.GENERIC
			end

			return _RefreshCraftingHelpText(self, controller_id)
		end

		if GetModConfigData("TAB_RECIPES") then
			local function GetFilterData(filter_name)
				for _, filter in ipairs(CRAFTING_FILTER_DEFS) do
					if filter.name == filter_name then
						return filter
					end
				end
				return nil
			end

			self.CreateFilterRecipe = function(self)
				local recipe = {
					name = self.recipe_name and self.recipe_name or 'filter',
					ingredients = {},
					tech_ingredients = {},
					character_ingredients = {}
				}
				local filter_data = GetFilterData(self.filter_name)
				if self.filter_name == "FAVORITES" then --update fav tab
					local fav = TheCraftingMenuProfile:GetFavorites()
					local j = 0
					local count = GetModConfigData("Favorite count") or 6
					for i = 1, count do
						while j < #fav do -- if first 4 items have special tag
							j = j + 1
							local data_f = GetValidRecipe(fav[j])
							if data_f ~= nil and data_f.builder_tag == nil then
								table.insert(recipe.ingredients, CreateRecipeIngredient(fav[j]))
								break
							end
						end
					end
				elseif self.filter_name == "CHARACTER" then --update char tab
					local j = 0
					local count = GetModConfigData("Character count") or 6
					for i = 1, count do
						while j < #CRAFTING_FILTERS["CHARACTER"].recipes do -- if first items have special tag
							j = j + 1
							local data_c = GetValidRecipe(CRAFTING_FILTERS["CHARACTER"].recipes[j])
							if data_c ~= nil and data_c.builder_tag ~= nil and owner ~= nil and owner:HasTag(data_c.builder_tag) then
								table.insert(recipe.ingredients, CreateRecipeIngredient(CRAFTING_FILTERS["CHARACTER"].recipes[j]))
								break
							end
						end
					end
				elseif self.filter_name == "CRAFTING_STATION" then --update station tab
					local j = 0
					for i = 1, 5 do
						while j < #CRAFTING_FILTERS["CRAFTING_STATION"].recipes do -- if first 4 items have special tag
							j = j + 1
							local data_s = self.craftingmenu:GetRecipeState(CRAFTING_FILTERS["CRAFTING_STATION"].recipes[j])
							if data_s ~= nil and data_s.meta.can_build then
								table.insert(recipe.ingredients, CreateRecipeIngredient(CRAFTING_FILTERS["CRAFTING_STATION"].recipes[j]))
								break
							end
						end
					end
				elseif TABS_LIST[self.filter_name] and TABS_LIST[self.filter_name].ingredients then
					recipe.ingredients = TABS_LIST[self.filter_name].ingredients
				end
				return recipe
			end


			local _ShowRecipe = self.ShowRecipe
			self.ShowRecipe = function(self)
				_ShowRecipe(self)

				if self.filter_name ~= nil and self.recipe_popup ~= nil then
					local filter_recipe = self:CreateFilterRecipe()
					if filter_recipe ~= nil and #filter_recipe.ingredients > 0 then
						self.recipe_popup.max_ingredients_wide = 8
						ShowFilterPopup(self, filter_recipe)
					end
				end
			end
		end

		self.UpdateFilterName = function(self)
			self.filter_name = (self.recipe_name ~= nil and string.find(self.recipe_name, "filter_")) and
					string.sub(self.recipe_name, 8) or nil
		end
	end

	local _Refresh = self.Refresh
	self.Refresh = function(self)
		local data = self.craftingmenu:GetRecipeState(self.recipe_name)
		local is_left = self.craftingmenu.is_left_aligned
		local item_size = 80
		local atlas = resolvefilepath(CRAFTING_ATLAS)
		local craftmenu = self.craftingmenu.craftingmenu
		if GetModConfigData("TAB_SUPPORT") then
			self:UpdateFilterName()
		end

		------ Add this  -----------
		if GetModConfigData("TAB_SUPPORT") and self.filter_name ~= nil and craftmenu.filter_buttons[self.filter_name] then
			local button = craftmenu.filter_buttons[self.filter_name]
			local can_prototype = false
			local new_recipe_available = false
			local inv_atlas = button.filter_img.atlas
			local inv_image = button.filter_img.texture

			if GetModConfigData("TAB_RECIPES") then
				local filter_recipe = self:CreateFilterRecipe()
				if self.recipe_popup:IsVisible() and #filter_recipe.ingredients > 0 then
					RefreshFilterPopup(self, filter_recipe)
				end
			end

			self.item_img:SetTexture(inv_atlas, inv_image or "default.tex", "default.tex")
			self.item_img:ScaleToSize(is_left and item_size or -item_size, item_size)
			self.item_img:SetTint(1, 1, 1, 1)

			if button ~= nil and button.filter_def.recipes ~= nil then
				local has_buffered = false
				local has_prototypeable = false
				local num_can_build = 0
				for _, recipe_name in pairs(FunctionOrValue(button.filter_def.recipes)) do
					local data_recipes = craftmenu.crafting_hud.valid_recipes[recipe_name]
					if data_recipes ~= nil then
						if data_recipes.meta.can_build then
							num_can_build = num_can_build + 1
							if data_recipes.meta.build_state == "prototype" then
								has_prototypeable = true
								can_prototype = true
							elseif data_recipes.meta.build_state == "buffered" then
								has_buffered = true
							end
						end
					end
				end

				self.craft_button:SetTextures(atlas,
					has_buffered and "pinslot_bg_buffered.tex" or num_can_build > 0 and "pinslot_bg_prototype.tex" or
					"pinslot_bg_missing_mats.tex",
					nil, nil, nil,
					has_buffered and "pinslot_bg_buffered.tex" or num_can_build > 0 and "pinslot_bg_prototype.tex" or
					"pinslot_bg_missing_mats.tex")

				if has_prototypeable then
					self.fg:SetTexture(atlas, "pinslot_fg_prototype.tex")
					self.fg:Show()
				else
					self.fg:Hide()
				end
			end
			self.craft_button:SetHelpTextMessage(STRINGS.ACTIONS.RUMMAGE.GENERIC)

			self:Show()
		else
			_Refresh(self)
		end

		if GetModConfigData("CRAFT_COUNT") then
			if data ~= nil and data.recipe ~= nil and data.meta ~= nil then
				if data.recipe.numtogive ~= nil and data.recipe.numtogive > 1 then
					self.numtogive:SetString("x" .. data.recipe.numtogive)
					self.numtogive:Show()
				else
					self.numtogive:SetString("")
					self.numtogive:Hide()
				end
			else
				self.numtogive:SetString("")
				self.numtogive:Hide()
			end
		end
	end
end)

-- Compact menu --
local CraftingMenuDetails = require "widgets/redux/craftingmenu_details"
local CraftingMenuPinBar = require "widgets/redux/craftingmenu_pinbar"

local HEIGHT = GetModConfigData("COMP_CM") and 650 or 600
local SCALE = GetModConfigData("COMP_CM") and 0.75 or 0.85
local SEARCH_BOX_HEIGHT = 40

AddClassPostConstruct("widgets/redux/craftingmenu_skinselector", function(self, recipe, owner, skin_name)
	self:SetScale(SCALE)
end)
AddClassPostConstruct("widgets/redux/craftingmenu_widget", function(self, owner, crafting_hud, height)
	local _RefreshCraftingHelpText = self.RefreshCraftingHelpText
	self.RefreshCraftingHelpText = function(self, controller_id)
		if self.filter_panel.focus then
			return TheInput:GetLocalizedControl(controller_id, CONTROL_ACCEPT) ..
					" " ..
					STRINGS.UI.HUD.SELECT ..
					" " ..
					TheInput:GetLocalizedControl(controller_id, CONTROL_MENU_MISC_1) .. " " .. STRINGS.UI.CRAFTING_MENU.PIN
		end
		return _RefreshCraftingHelpText(self, controller_id)
	end
end)

-- Overridden on the class for the same reason as MakeRecipeList --
if GetModConfigData("COMP_CM") then
	CraftingMenuWidget.UpdateEventButtonLayout = function(self)
		local is_event_layout = self.event_layout
		self.event_layout = self.special_event_filter.num_can_build ~= nil and self.special_event_filter.num_can_build > 0 or
				self.special_event_filter.has_unlocked or false

		if is_event_layout ~= self.event_layout then
			if self.event_layout then
				self.special_event_filter:Show()
				self.special_event_filter:SetHoverText(GetActiveSpecialEventCount() == 1 and
					STRINGS.UI.SPECIAL_EVENT_NAMES[string.upper(GetFirstActiveSpecialEvent())] or
					STRINGS.UI.SPECIAL_EVENT_NAMES.MULTIPLE_EVENTS)

				local pt = self.crafting_station_filter:GetPosition()
				self.crafting_station_filter:SetPosition(
					self.grid_left + self.grid_button_space + (self.event_layout and self.grid_button_space or 0), pt.y)

				self.search_box.textbox_root.textbox_bg:ScaleToSize(self.grid_button_space * 3.5, SEARCH_BOX_HEIGHT)
				self.search_box.textbox_root.textbox:SetRegionSize(self.grid_button_space * 3.5 - 30, SEARCH_BOX_HEIGHT)
			else
				self.special_event_filter:Hide()

				local pt = self.crafting_station_filter:GetPosition()
				self.crafting_station_filter:SetPosition(self.grid_left + self.grid_button_space, pt.y)

				self.search_box.textbox_root.textbox_bg:ScaleToSize(self.grid_button_space * 4, SEARCH_BOX_HEIGHT)
				self.search_box.textbox_root.textbox:SetRegionSize(self.grid_button_space * 4 - 30, SEARCH_BOX_HEIGHT)
			end
		end
	end

	CraftingMenuWidget.MakeFrame = function(self, width, height)
		width = 350 -- the vanilla constructor always passes 500
		local w = Widget("crafting_menu_frame")

		local atlas = resolvefilepath(CRAFTING_ATLAS)

		self.filter_panel = w:AddChild(self:MakeFilterPanel(width + 17))
		local filters_height = self.filter_panel.panel_height --147

		height = height + math.max(filters_height - 147, 0)

		local fill = w:AddChild(Image(atlas, "backing.tex"))
		fill:ScaleToSize(width + 10, height + 12, 6)
		fill:SetTint(1, 1, 1, 0.5)

		local left = w:AddChild(Image(atlas, "side.tex"))
		left:SetPosition(-width / 2 - 8, 1)
		left:ScaleToSize(-26, -(height - 20))

		local right = w:AddChild(Image(atlas, "side.tex"))
		right:SetPosition(width / 2 + 8, 1)
		right:ScaleToSize(26, height - 20)
		right:SetClickable(false)

		local top = w:AddChild(Image(atlas, "top.tex"))
		top:SetPosition(0, height / 2 + 10)
		top:ScaleToSize(375, 38)

		local bottom = w:AddChild(Image(atlas, "bottom.tex"))
		bottom:SetPosition(0, -height / 2 - 8)
		bottom:ScaleToSize(375, 38)
		bottom:SetClickable(false)

		----------------
		self.filter_panel:SetPosition(0, height / 2 - 20)
		self.filter_panel:MoveToFront()

		self.recipe_grid = w:AddChild(self:MakeRecipeList(width, height - filters_height))
		local grid_w, grid_h = self.recipe_grid:GetScrollRegionSize()
		self.recipe_grid:SetPosition(-2, height / 2 - filters_height - grid_h / 2)

		self.no_recipes_msg = w:AddChild(Text(UIFONT, 30, STRINGS.UI.CRAFTING_MENU.NO_ITEMS, UICOLOURS.GOLD_UNIMPORTANT))
		self.no_recipes_msg:SetPosition(-2, height / 2 - filters_height - grid_h / 2)
		self.no_recipes_msg:Hide()

		----------------

		self.itemlist_split = w:AddChild(Image(atlas, "horizontal_bar.tex"))
		self.itemlist_split:SetPosition(0, height / 2 - filters_height)
		self.itemlist_split:ScaleToSize(351, 15)

		self.itemlist_split2 = w:AddChild(Image(atlas, "horizontal_bar.tex"))
		self.itemlist_split2:SetPosition(0, height / 2 - filters_height - grid_h - 2)
		self.itemlist_split2:ScaleToSize(351, 15)

		----------------

		self.details_root = w:AddChild(CraftingMenuDetails(self.owner, self, width - 20 * 2, height - 20 * 2))
		self.details_root:SetPosition(0, height / 2 - filters_height - grid_h - 10)

		self.nav_hint = w:AddChild(Text(BODYTEXTFONT, 26))
		self.nav_hint:SetPosition(0, -height / 2 - 30)

		----------------

		self.recipe_grid:MoveToFront()

		fill:MoveToBack()
		return w
	end

	CraftingMenuWidget.MakeFilterPanel = function(self, width)
		width = width - 40
		local button_size = 38
		local grid_button_space = button_size + 5
		local grid_buttons_wide = math.floor(width / (button_size + 1))
		local grid_left = -grid_button_space * grid_buttons_wide / 2 + grid_button_space / 2

		self.grid_button_space = grid_button_space
		self.grid_left = grid_left

		local w = Widget("FilterPanel")

		self.top_row_widgets = {}

		local y = -2

		-- favorites filter button
		local favorites_filter = w:AddChild(self:MakeFilterButton(CRAFTING_FILTERS.FAVORITES, button_size))
		favorites_filter:SetPosition(grid_left, y)
		self.filter_buttons[CRAFTING_FILTERS.FAVORITES.name] = favorites_filter
		self.favorites_filter = favorites_filter
		table.insert(self.top_row_widgets, favorites_filter)

		self.event_layout = IsAnySpecialEventActive()

		-- special_event_filter
		local special_event_filter = w:AddChild(self:MakeFilterButton(CRAFTING_FILTERS.SPECIAL_EVENT, button_size))
		special_event_filter:SetPosition(grid_left + grid_button_space, y)
		self.filter_buttons[CRAFTING_FILTERS.SPECIAL_EVENT.name] = special_event_filter
		special_event_filter:Hide()
		self.special_event_filter = special_event_filter
		table.insert(self.top_row_widgets, special_event_filter)

		-- station filter button
		local filter_station = w:AddChild(self:MakeFilterButton(CRAFTING_FILTERS.CRAFTING_STATION, button_size))
		filter_station:SetPosition(grid_left + grid_button_space, y)
		self.filter_buttons[CRAFTING_FILTERS.CRAFTING_STATION.name] = filter_station
		self.crafting_station_filter = filter_station
		table.insert(self.top_row_widgets, filter_station)

		-- search bar
		self.search_box = w:AddChild(self:MakeSearchBox(grid_button_space * 4, SEARCH_BOX_HEIGHT))
		self.search_box:SetPosition(0, y)
		table.insert(self.top_row_widgets, self.search_box)

		-- modded items filter button
		local filter_mods = w:AddChild(self:MakeFilterButton(CRAFTING_FILTERS.MODS, button_size))
		filter_mods:SetPosition(grid_left + grid_button_space * 6, y)
		self.filter_buttons[CRAFTING_FILTERS.MODS.name] = filter_mods
		self.mods_filter = filter_mods
		table.insert(self.top_row_widgets, filter_mods)

		-- sort button
		self.sort_button = w:AddChild(self:AddSorter())
		self.sort_button:SetPosition(grid_left + grid_button_space * 7, y)
		table.insert(self.top_row_widgets, self.sort_button)

		y = y - button_size / 2

		self:UpdateEventButtonLayout()

		-- Divider
		y = y - 5
		local line_height = 4
		local line = w:AddChild(Image("images/ui.xml", "line_horizontal_white.tex"))
		line:SetPosition(0, y - line_height / 2)
		line:SetTint(unpack(BROWN))
		line:ScaleToSize(width, line_height)
		line:MoveToBack()
		y = y - line_height

		-- grid
		y = y - 8 - 17
		local filter_grid = w:AddChild(Grid())
		filter_grid:SetLooping(false, false)

		local widgets = {}
		for i, filter_def in ipairs(CRAFTING_FILTER_DEFS) do
			if not filter_def.custom_pos and (filter_def ~= CRAFTING_FILTERS.MODS or #filter_def.recipes > 0) then
				local w = self:MakeFilterButton(filter_def, button_size)

				w.button.OnControl = function(_self, control, down)
					if ImageButton.OnControl(_self, control, down) then return true end

					if not _self.focus then
						return false
					end

					if down and not _self.down then
						if control == CONTROL_MENU_MISC_1 then
							if self.crafting_hud.pinbar ~= nil then
								local slot = self.crafting_hud.pinbar:FindFirstUnpinnedSlot()
								if slot ~= nil then
									slot:SetFocus()
									slot.craft_button:OnControl(control, down)
									return true
								else
									slot = self.crafting_hud.pinbar:GetFirstButton()
									if slot ~= nil then
										TheFrontEnd:GetSound():PlaySound("dontstarve/HUD/click_move")
										slot:SetFocus()
										return true
									end
								end
							end
						end
					end
				end
				self.filter_buttons[filter_def.name] = w
				table.insert(widgets, w)
			end
		end
		filter_grid:FillGrid(grid_buttons_wide, grid_button_space, grid_button_space, widgets)
		filter_grid:SetPosition(grid_left, y)

		y = y - grid_button_space * filter_grid.num_rows - 6

		w.filter_grid = filter_grid
		w.focus_forward = filter_grid

		w:SetOnGainFocus(function()
			if TheInput:ControllerAttached() then
				self:PopulateRecipeDetailPanel(nil, nil)
			end
		end)
		w.panel_height = math.abs(y)

		return w
	end
end

AddClassPostConstruct("widgets/redux/craftingmenu_hud", function(self, owner, is_left_aligned)
	if GetModConfigData("COMP_CM") then
		if GetModConfigData("FIX_PINBAR") then
			self.closed_pos = Vector3(0, 0, 0)
			self.opened_pos = Vector3(450, 0, 0)
		elseif is_left_aligned then
			self.closed_pos = Vector3(0, 0, 0)
			self.opened_pos = Vector3(370, 0, 0) --370
		else
			self.closed_pos = Vector3(0, 0, 0)
			self.opened_pos = Vector3(-370, 0, 0)
		end
		self.craftingmenu:Kill()
		self.craftingmenu = self.ui_root:AddChild(CraftingMenuWidget(owner, self, HEIGHT))
		self.craftingmenu:SetPosition(is_left_aligned and -180 or 180, 20)
		self.craftingmenu:Disable()

		self.nav_hint = self.craftingmenu.nav_hint

		if GetModConfigData("FIX_PINBAR") then
			self.pb_root = self:AddChild(Widget("craftingmenu_root"))
			self.pinbar:KillAllChildren()
			self.pinbar = self.pb_root:AddChild(CraftingMenuPinBar(owner, self, HEIGHT))
			self.pinbar:SetPosition(0, GetModConfigData("COMP_PINBAR") and 40 or 0)
			self.pb_root:MoveToBack()

			self.is_left_aligned = false
		end

		local y_offset = IsSplitScreen() and -50 or 0
		self.openhint:SetPosition(is_left_aligned and 28 or -28, 34 + HEIGHT / 2 + y_offset + 40)


		self:RefreshControllers(TheInput:ControllerAttached())
		self.craftingmenu:DoFocusHookups()

		self.is_left_aligned = is_left_aligned
	end

	if GetModConfigData("TAB_SUPPORT") then
		self.GetRecipeState = function(self, recipe_name)
			return (recipe_name ~= nil and string.find(recipe_name, "filter_")) and { meta = {} } or
					self.valid_recipes[recipe_name]
		end
	end
end)

AddClassPostConstruct("craftingmenuprofile", function(self)
	if GetModConfigData("CHR_PINBAR") then
		local function findIndex(tbl, value)
			for index, v in ipairs(tbl) do
				if v == value then
					return index
				end
			end
			return 99
		end
		function self:NextPage()
			local next_page = self.pinned_page + 1
			if next_page == Profile:GetCraftingNumPinnedPages() + 1 and table.contains(env.CHARACTERLIST, ThePlayer.prefab) then
				self:SetCurrentPage(9 + findIndex(env.CHARACTERLIST, ThePlayer.prefab))
			else
				self:SetCurrentPage(next_page <= Profile:GetCraftingNumPinnedPages() and next_page or 1)
			end
		end

		function self:PrevPage()
			local prev_page = self.pinned_page - 1
			if prev_page > Profile:GetCraftingNumPinnedPages() then
				prev_page = Profile:GetCraftingNumPinnedPages()
			end
			if prev_page == 0 and table.contains(env.CHARACTERLIST, ThePlayer.prefab) then
				self:SetCurrentPage(9 + findIndex(env.CHARACTERLIST, ThePlayer.prefab))
			else
				self:SetCurrentPage(prev_page >= 1 and prev_page or Profile:GetCraftingNumPinnedPages())
			end
		end
	end

	if GetModConfigData("TAB_SUPPORT") and GetModConfigData("TAB_RECIPES") then
		self.SetTabRecipes = function(self, tab_name, index, recipe_name)
			if tab_name and TABS_LIST[tab_name] and index then
				table.remove(TABS_LIST[tab_name].ingredients, index)
				self.dirty = true
			elseif tab_name and recipe_name then
				TABS_LIST[tab_name] = TABS_LIST[tab_name] or {
					ingredients = {}
				}
				table.insert(TABS_LIST[tab_name].ingredients, CreateRecipeIngredient(recipe_name))
				self.dirty = true
			end
		end

		local _Save = self.Save
		self.Save = function(self, force_save)
			if force_save or (self.save_enabled and self.dirty) then
				local data = { tabs_items = {} }
				for tab_name, tab_data in pairs(TABS_LIST) do
					data.tabs_items[tab_name] = {}
					for _, ingredient in ipairs(tab_data.ingredients) do
						table.insert(data.tabs_items[tab_name], ingredient.type)
					end
				end

				TheSim:SetPersistentString("cmt_tabs", json.encode(data), false)
			end

			_Save(self, force_save)
		end

		local _Load = self.Load
		self.Load = function(self)
			TheSim:GetPersistentString("cmt_tabs", function(load_success, data)
				if load_success and data ~= nil then
					local status, data = pcall(function() return json.decode(data) end)
					if status and data then
						for tab_name, recipes in pairs(data.tabs_items) do
							TABS_LIST[tab_name] = {
								ingredients = {}
							}
							for _, recipe in ipairs(recipes) do
								local data_t = GetValidRecipe(recipe)
								if data_t then
									table.insert(TABS_LIST[tab_name].ingredients, CreateRecipeIngredient(recipe))
								end
							end
						end
					else
						print("Faild to load the crafting tabs!", status, data)
					end
				end
			end)

			_Load(self)
		end
	end
end)

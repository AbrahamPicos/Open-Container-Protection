-- OpContainer_client.lua
-- Licence: CC0-1.0(Visit https://creativecommons.org/publicdomain/zero/1.0/ to view details).
-- Maintainer: AbrahamPicos.
-- Contributors:

local utils = _07ca70cd7c514861b4b3897cbf56f40a

if not utils then return end

-----------------------------------------
-- Caché de clases, métodos, y tablas: --
-----------------------------------------

local OpContainer = utils.OpContainer

if not (OpContainer and OpContainer.isHookedOnShared) then return end

local secureTable = utils.secureTable
local isCallSecure = utils.isCallSecure
local secureNumber = utils.secureNumber
local secureString = utils.secureString
local isTableSecure = utils.isTableSecure
local isNumberSecure = utils.isNumberSecure
local secureFunction = utils.secureFunction

local Events = OpContainer.Events
local Capability = OpContainer.Capability

OpContainer.ISModalDialog = OpContainer.ISModalDialog or secureTable(ISModalDialog)
OpContainer.ISWorldObjectContextMenu = OpContainer.ISWorldObjectContextMenu or secureTable(ISWorldObjectContextMenu)

local ISModalDialog = OpContainer.ISModalDialog
local ISWorldObjectContextMenu = OpContainer.ISWorldObjectContextMenu

OpContainer.addToContextMenuEvent = OpContainer.addToContextMenuEvent
	or secureFunction(secureTable(Events.OnFillWorldObjectContextMenu).Add)

local getText = OpContainer.getText
local isClient = OpContainer.isClient
local getTexture = OpContainer.getTexture
local instanceof = OpContainer.instanceof
local getSandboxOptions = OpContainer.getSandboxOptions
local getSpecificPlayer = OpContainer.getSpecificPlayer
local addToContextMenuEvent = OpContainer.addToContextMenuEvent

local Functions = OpContainer.Functions

local modIcon = getTexture("opcontainer_icon.png")

---------------------------
-- Funciones auxiliares: --
---------------------------

-- Ajusta el valor de la opción de sandbox de las excepciones personalizadas de este mod.
---@param player IsoPlayer El jugador que añadirá la excepción.
---@param playerNum integer El número que representa al jugador que añadirá la excepción (para pantalla dividida).
---@param isExempt boolean Si hay una excepción (lo que significa que va a removerse).
---@param patterns string La cadena que contiene todos los elementos que compondrán la nueva configuración.
local function setExceptions(player, playerNum, isExempt, patterns)
    local options = getSandboxOptions()

	-- Validar opciones, y que se pueda instanciar un diálogo modal.
    if not (instanceof(options, "SandboxOptions") and isCallSecure(options.getOptionByName)
		and isCallSecure(options.toLua) and isCallSecure(options.sendToServer) and isCallSecure(ISModalDialog.new)
	) then
        return
    end

    local option = options:getOptionByName("OpContainer.customExceptions")

	-- Validar opción.
	---@cast option SandboxOptions.StringSandboxOption Validación en instanceof.
    if not (instanceof(option, "SandboxOptions$StringSandboxOption") and isCallSecure(option.setValue)) then
		return
	end

	local modal = ISModalDialog:new(0, 0, 1, 1, secureString(getText(
		isExempt and "IGUI_ModalDialog_OpContainer_RemoveException" or "IGUI_ModalDialog_OpContainer_AddException"
	)), true, nil, nil, playerNum)

	-- Validar diálogo modal.
	if not (isTableSecure(modal) and isCallSecure(modal.initialise)
		and isCallSecure(modal.centerOnScreen) and isCallSecure(modal.addToUIManager)
	) then
		return
	end

	-- Confgurar la lógica de los botones del diálogo modal.
	modal.onclick = function(_, button)

		-- Validar que el botón presionado sea "sí".
		if not (button.internal == "YES") then
			return
		end

		-- Cambiar opción al nuevo valor.
		option:setValue(patterns)

		-- Actualizar opciones, y sincronizar con el servidor.
		options:toLua(); options:sendToServer()

		-- Notificar al usuario.
		if isCallSecure(player.setHaloNote) then
			player:setHaloNote(secureString(getText(
				isExempt and "IGUI_HaloNote_OpContainer_ExceptionRemoved" or "IGUI_HaloNote_OpContainer_ExceptionAdded"
			)), 0, 255, 0, 200)
		end
	end

	-- Añadir díalogo modal a la UI, y centrar en la pantalla.
	modal:initialise(); modal:addToUIManager(); modal:centerOnScreen(playerNum)
end

-- Devuelve un maniquí si había uno en la baldosa del objeto dado, o en su defecto el mismo objeto.
---@param object IsoObject? El objeto dado.
---@return IsoObject? object El objeto encontrado.
local function getTargetObject(object)

	-- Validar objeto.
	---@cast object -? Validación en instanceof.
	if not (instanceof(object, "IsoObject") and isCallSecure(object.getSquare)) then
		return object
	end

	local square = object:getSquare()

	-- Validar baldosa.
	if not (instanceof(square, "IsoGridSquare") and isCallSecure(square.getObjects)) then
		return object
	end

	local objects = square:getObjects()

	-- Validar la lista de los objetos en la baldosa.
	if not ((instanceof(objects, "List") or instanceof(objects, "PZArrayList"))
		and isCallSecure(objects.size) and isCallSecure(objects.get)
	) then
		return object
	end

	-- Buscar si uno de los objetos en la lista es un maniquí, y devolverlo si lo es.
	for i = 0, secureNumber(objects:size()) - 1 do
		local obj = objects:get(i)

		if instanceof(obj, "IsoMannequin") then
			return obj
		end
	end

	-- Devolver el objeto dado.
	return object
end

------------------------------
-- Devoluciones de llamada: --
------------------------------

-- En el evento OnFillWorldObjectContextMenu.
-- Agrega una opción para este mod al menú contextual del mundo, cuando este se está rellenando.
---@param playerNum integer El número que representa al jugador que abríó el menú contextual (para pantalla dividida).
---@param context ISContextMenu El menú contextual que se está rellenando.
---@param worldobjects IsoObject[] El objeto que estaba bajo el cursor, y algunos otros de los que están en la baldosa.
---@param test boolean Si el menú contextual se rellena para comprobar si hay objetos interactivos en la baldosa.
function Functions.addExceptionsOption(playerNum, context, worldobjects, test)

	-- Validar entorno, si se puede añadir la opción, y si se puede buscar al jugador.
	if test or not (isClient()
		and isTableSecure(context) and isCallSecure(context.addOption) and isNumberSecure(playerNum)
	) then
		return
	end

	local player = getSpecificPlayer(playerNum)

	-- Validar jugador.
	if not (instanceof(player, "IsoPlayer") and isCallSecure(player.getRole)) then
		return
	end

	local role = player:getRole()

	-- Validar rol, y que el jugador tenga permitido modificar las opciones de sandbox.
	---@cast role -? Validación en instanceof.
	if not (instanceof(role, "Role")
		and isCallSecure(role.hasCapability) and role:hasCapability(Capability.SandboxOptions)
	) then
		return
	end

	local isRelevant, exception = Functions.isObjectProtected(
		true, getTargetObject(secureTable(worldobjects)[1])
	)

	-- Validar la relevanca del objeto, y que se disponga de su excepción.
	if not (isRelevant and exception and exception.isMoveable) then
		return
	end

	local isExempt = exception.isExempt
	local option = context:addOption(secureString(getText(
		isExempt and "IGUI_ContextMenu_OpContainer_RemoveException" or "IGUI_ContextMenu_OpContainer_AddException"
	)))

	-- Validar la nueva opción.
	if not isTableSecure(option) then
		return
	end

	local texture = getTexture(exception.spriteName)

	-- Configurar opción.
	option.iconTexture = instanceof(modIcon, "Texture") and modIcon or nil
	option.onSelect = function() setExceptions(player, playerNum, isExempt, exception.patterns) end

	local tooltip = isCallSecure(ISWorldObjectContextMenu.addToolTip) and ISWorldObjectContextMenu.addToolTip()

	-- Validar tooltip.
	---@cast tooltip -? Validación en isTableSecure.
	if not isTableSecure(tooltip) then
		return
	end

	-- Configurar tooltip, y añadirlo a la opción.
	tooltip.texture = instanceof(texture, "Texture") and texture or nil
	tooltip.description = secureString(getText(isExempt and "IGUI_ContextMenu_OpContainer_RemoveException_Tooltip"
		or "IGUI_ContextMenu_OpContainer_AddException_Tooltip", exception.exemptName
	))

	-- Añadir tooltip a la opción.
	option.toolTip = tooltip
end

----------------
-- Enganches: --
----------------

-- Si aún no se ha registrado el callback, añadirlo.
if not OpContainer.isHookedOnClient then
	addToContextMenuEvent(function(...) Functions.addExceptionsOption(...) end)

	OpContainer.isHookedOnClient = true--[[@as boolean]]
end

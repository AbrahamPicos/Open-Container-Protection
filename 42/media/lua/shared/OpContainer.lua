-- OpContainer.lua
-- Licence: CC0-1.0(Visit https://creativecommons.org/publicdomain/zero/1.0/ to view details).
-- Maintainer: AbrahamPicos.
-- Contributors:

require("OpContainer_secureUtils")

local utils = _07ca70cd7c514861b4b3897cbf56f40a

if not (utils and utils.loaded) then return end

---@class OCPSpriteException
---@field patterns string
---@field isExempt boolean
---@field exemptName string
---@field spriteName string
---@field isMoveable boolean

---@class ISMoveableSpriteProps
---@field isFromObject true?

---@class ISBaseTimedAction
---@field isObjectProtected boolean?

---@class OCPOptions
---@field customExceptions string -- "sprName1,sprName2,..."
---@field safeHouseCooldown integer
---@field safeHousePermission boolean
---@field vehicleInteriorPermission boolean

-----------------------------------------
-- Caché de clases, métodos, y tablas: --
-----------------------------------------

local math = utils.math
local table = utils.table
local string = utils.string

local pairs = utils.pairs
local print = utils.print
local secureTable = utils.secureTable
local isCallSecure = utils.isCallSecure
local secureNumber = utils.secureNumber
local secureString = utils.secureString
local isStringSecure = utils.isStringSecure
local isNumberSecure = utils.isNumberSecure
local secureFunction = utils.secureFunction

utils.OpContainer = utils.OpContainer or {

	Functions = {},

	Events = secureTable(Events),
	ArrayList = secureTable(ArrayList),
	SafeHouse = secureTable(SafeHouse),
	Capability = secureTable(Capability),
	SandboxVars = secureTable(SandboxVars),

	ISMoveablesAction = secureTable(ISMoveablesAction),
	ISDestroyStuffAction = secureTable(ISDestroyStuffAction),
	ISMoveableSpriteProps = secureTable(ISMoveableSpriteProps),
	ISRemoveCampfireAction = secureTable(ISRemoveCampfireAction),

	getText = secureFunction(getText--[[@as fun(s:string,...:number|string):string]]),
	isClient = secureFunction(isClient),
	isServer = secureFunction(isServer),
	getSprite = secureFunction(getSprite),
	getTexture = secureFunction(getTexture),
	instanceof = secureFunction(instanceof),
	getTimestampMs = secureFunction(getTimestampMs),
	getSandboxOptions = secureFunction(getSandboxOptions),
	getSpecificPlayer = secureFunction(getSpecificPlayer),

	ISMoveableDefinitions = secureTable(ISMoveableDefinitions)
}

local OpContainer = utils.OpContainer

local ArrayList = OpContainer.ArrayList
local SafeHouse = OpContainer.SafeHouse

OpContainer.LegacyFunctions = OpContainer.LegacyFunctions or {

	moveables = secureFunction(ISMoveablesAction.isValid),
	destroy = secureFunction(ISDestroyStuffAction.isValid),
	removeCampfire = secureFunction(ISRemoveCampfireAction.isValid), ---@diagnostic disable-next-line: param-type-mismatch
	place = secureFunction(ISMoveableSpriteProps.placeMoveableInternal),
}
OpContainer.Options = OpContainer.Options or secureTable(OpContainer.SandboxVars.OpContainer--[[@as OCPOptions]])

local Options = OpContainer.Options
local ISMoveablesAction = OpContainer.ISMoveablesAction
local ISDestroyStuffAction = OpContainer.ISDestroyStuffAction
local ISMoveableSpriteProps = OpContainer.ISMoveableSpriteProps
local ISRemoveCampfireAction = OpContainer.ISRemoveCampfireAction

local getText = OpContainer.getText
local isClient = OpContainer.isClient
local isServer = OpContainer.isServer
local getSprite = OpContainer.getSprite
local instanceof = OpContainer.instanceof
local getTimestampMs = OpContainer.getTimestampMs

local Functions = OpContainer.Functions
local LegacyFunctions = OpContainer.LegacyFunctions
local ISMoveableDefinitions = OpContainer.ISMoveableDefinitions
local BlockedMoveableModes = {pickup = true, rotate = true, scrap = true}

---------------------------
-- Funciones auxiliares: --
---------------------------

-- Verifica si un objeto es de interés para este mod.
---@param object IsoObject? El objeto que se evaluará.
---@return boolean? isRelevant Si es un objeto relevante.
local function isObjectRelevant(object)

	-- Validar objeto, y que el objeto no sea golpeable (lo que significa que no fue colocado por un jugador).
	---@cast object -? Validación en instanceof.
	if not instanceof(object, "IsoObject") or instanceof(object, "IsoThumpable")
		or (isCallSecure(object.isMovedThumpable) and object:isMovedThumpable())
		or (isCallSecure(object.getModData) and secureTable(object:getModData()).isPlayerPlaced)
	then
		return false
	end

	local sprite = isCallSecure(object.getSprite) and object:getSprite()
	local hasContainers = not (isCallSecure(object.getContainerCount) and secureNumber(object:getContainerCount()) < 1)

	-- Validar sprite.
	---@cast sprite -? Validación en instanceof.
	if not instanceof(sprite, "IsoSprite") then
		return hasContainers
	end

	local props = isCallSecure(sprite.getProperties) and sprite:getProperties()

	-- Validar que el objeto tenga una propiedad relevante.
	---@cast props -? Validación en instanceof.
	if instanceof(props, "PropertyContainer") and isCallSecure(props.has)
		and not (props:has("container") or props:has("fuelAmount"))
	then
		return hasContainers
	end

	-- Devolver verdadero.
	return true
end

-- Verifica si el jugador debería tener permitido alterar un objeto en una baldosa en específico.
---@param character IsoPlayer El personaje que intenta realizar la acción.
---@param square IsoGridSquare La baldosa de mapa donde se encuentra el objeto.
---@return boolean isPlayerAllowed Si el jugador está permitido.
---@return string? msg Un mensaje (si debería mostrarse un mensaje al usuario por esto).
local function isPlayerAllowedOnSquare(character, square)

	-- Si se permite en los interiores del mod Project RV Interior, y el objeto está en uno, devolver verdadero.
	if Options.vehicleInteriorPermission then
		local x, y = secureNumber(isCallSecure(square.getX) and square:getX()),
			secureNumber(isCallSecure(square.getY) and square:getY())

		if x > 22500 and y > 12000 then -- A partir de aquí comienza el mapa de los interiores.
			return true
		end
	end

	-- Validar que se permita en las safehouses, y que se pueda obtener la safeouse que contiene el objeto.
	if not (Options.safeHousePermission and isCallSecure(SafeHouse.getSafeHouse)) then
		return false
	end

	local safehouse =  SafeHouse.getSafeHouse(square)

	-- Validar que el objeto esté en una safehouse, y el jugador esté permitido en ella.
	if not (instanceof(safehouse, "SafeHouse") and isCallSecure(safehouse.playerAllowed)
		and safehouse:playerAllowed(character) and isCallSecure(safehouse.getDatetimeCreated)
	) then
		return false
	end

	local current = getTimestampMs()

	-- Validar que se tenga una referencia del tiempo actual.
	if not isNumberSecure(current) then
		return false
	end

	local elapsed = (current - secureNumber(safehouse:getDatetimeCreated())) / 1000 / 60
		- secureNumber(Options.safeHouseCooldown)

	-- Validar que ya haya pasado el tiempo de espera de la safehouse.
	if elapsed < 0 then
		return false, getText("IGUI_HaloNote_OpContainer_SafeHouseCooldown", secureNumber(
			isCallSecure(math.abs) and math.abs(secureNumber(isCallSecure(math.floor) and math.floor(elapsed)))
		))
	end

	-- Devolver verdadero.
	return true
end

-- Verifica si un sprite está exento debido a las excepciones personalizadas.
---@param moveProps ISMoveableSpriteProps|ISThumpableSpriteProps Las propiedades del sprite.
---@return OCPSpriteException? exception Los detalles sobre la excepción.
local function getSpriteException(moveProps)

	-- Validar herramientas necesarias.
	if not (isCallSecure(string.gsub) and isCallSecure(table.concat) and isCallSecure(string.find)
		and isCallSecure(string.gmatch) and isCallSecure(moveProps.hasFaces) and isCallSecure(moveProps.getFaces)
	) then
		return
	end

	local names = {} ---@type string[]
	local spriteName = secureString(moveProps.spriteName)

	-- Buscar los nombres de todos los sprites relacionados con este.
	for _, face in secureFunction(pairs(
		secureTable(moveProps:hasFaces() and moveProps:getFaces() or {N = spriteName})
	)) do
		local sprite = getSprite(secureString(face))
		local grid = instanceof(sprite, "IsoSprite") and isCallSecure(sprite.getSpriteGrid)
			and sprite:getSpriteGrid() or nil

		---@cast grid -? Validación en instanceof.
		for _, spr in secureFunction(pairs(secureTable(instanceof(grid, "IsoSpriteGrid")
			and isCallSecure(grid.getSprites) and grid:getSprites() or {[1] = sprite or {}}
		)--[[@as (IsoSprite[])]])) do
			names[#names + 1] = secureString(
				instanceof(sprite, "IsoSprite") and isCallSecure(spr.getName) and spr:getName()
			)
		end
	end

	local exception = {isExempt = false--[[@as boolean]], isMoveable = moveProps.isMoveable}
	local namesStr, patterns = secureString(table.concat(names, ",")), {}

	-- Buscar si alguno de los patrones en la configuración coincide con uno de los nombres.
	for pattern in secureFunction(string.gmatch(secureString(
		string.gsub(secureString(Options.customExceptions), "%s+", "")
	), "([^,]+)")) do

		if not isStringSecure(pattern) then -- Preservar la configuración.
			return
		end

		if not exception.isExempt and string.find(namesStr, pattern, 1, true) then
			exception.isExempt, exception.exemptName = true, pattern

		else -- Almacenar sólo los patrones que no coincidan.
			patterns[#patterns + 1] = pattern
		end
	end

	-- Si no hubo coincidencia, añadir el nombre del sprite a las excepciones.
	if not exception.isExempt then
		patterns[#patterns + 1], exception.exemptName = spriteName, spriteName
	end

	-- Preparar los patrones para ser almacenados en la configuración.
	exception.patterns, exception.spriteName = table.concat(patterns, ","), spriteName

	-- Devolver resultado.
	return isStringSecure(exception.patterns) and exception or nil
end

------------------------
-- Función Principal: --
------------------------

-- Verifica si se puede realizar una acción sobre un objeto según el criterio de este mod, considerando a objetos multi-sprite.
-- Los objetos multi-sprite tienen a otros objetos asociados en celdas adyacentes, y deben tratarse como un único objeto.
---@param object IsoObject? El objeto sobre el que se intenta realizar la acción.
---@param character IsoPlayer? El personaje que intenta realizar la acción.
---@param square IsoGridSquare? La baldosa de mapa donde se encuentra el objeto.
---@param moveProps (ISMoveableSpriteProps|ISThumpableSpriteProps)? Las propiedades del sprite asociado al objeto.
---@return boolean isObjectProtected Si el objeto será protegido por este mod.
---@return OCPSpriteException? exception Los detalles sobre la excepción (si no se proporcionó un jugador).
function Functions.isObjectProtected(object, character, square, moveProps)

	-- Validar entorno y objeto.
	---@cast object -? Validación en instanceof.
	if not ((isServer() or isClient()) and instanceof(object, "IsoObject")
		and isCallSecure(ArrayList.new) and isCallSecure(object.getSpriteGridObjectsIncludingSelf)
	) then
		return false
	end

	local objects = ArrayList.new()--[[@as ArrayList<IsoObject>]]

	-- Validar la nueva lista de objetos.
	if not (instanceof(objects, "ArrayList")
		and isCallSecure(objects.size) and isCallSecure(objects.get)
	) then
		return false
	end

	-- Buscar todos los objetos relacionados con este (miembros), y añadirlos a la lista.
	object:getSpriteGridObjectsIncludingSelf(objects)

	local hasRelevance = false

	-- Buscar si alguno de los miembros es relevante (lo que vuelve relevante al objeto).
	for i = 1, objects:size() do
		local obj = objects:get(i - 1)

		if isObjectRelevant(obj) then
			hasRelevance = true
			break
		end
	end

	-- Validar la relevancia del objeto.
	if not hasRelevance then
		return false
	end

	local exception = secureTable(getSpriteException(secureTable(moveProps
		or (isCallSecure(ISMoveableSpriteProps.fromObject) and ISMoveableSpriteProps.fromObject(object))
	)--[[@as ISMoveableSpriteProps|ISThumpableSpriteProps]]))--[[@as OCPSpriteException]]

	-- Si no hay jugador, devolver excepción y si es un objeto relevante.
	---@cast character -? Validación en instanceof.
	if not instanceof(character, "IsoPlayer") then
		return hasRelevance, exception -- Cuando solo se necesita información sobre el objeto.
	end

	-- Validar que el objeto no esté exento.
	if exception.isExempt then
		return false
	end

	-- Asegurar baldosa.
	square = square or (isCallSecure(object.getSquare) and object:getSquare())

	-- Validar square.
	---@cast square -? Validación en instanceof.
	if not instanceof(square, "IsoGridSquare") then
		return false
	end

	local isPlayerAllowed, msg = isPlayerAllowedOnSquare(character, square)

	-- Validar que el jugador no esté permitido en la baldosa.
	if isPlayerAllowed then
		return false
	end

	-- Si se está del lado del cliente, notificar al jugador la razón.
	if isClient() and isCallSecure(character.setHaloNote) then
		character:setHaloNote(
			secureString(msg or getText("IGUI_HaloNote_OpContainer_Protected")), 255, 0, 0, 200
		)
	end

	-- Devolver verdadero.
	return true
end

--------------
-- Parches: --
--------------

-- Se aplica a ISMoveablesAction:isValid.
-- Valida si un objeto puede recogerse, rotarse, o desmantelarse, según el criterio de este mod.
---@param o ISMoveablesAction Una instancia de la clase a la que pertenece la función a la que parcha.
---@return boolean isValid Si la acción es válida.
function Functions.isMoveablesActionValid(o)
	local isValid = LegacyFunctions.moveables(o)

	-- Validar acción, y que el modo de funcionamiento sea de interés para este mod.
	if not (isValid and BlockedMoveableModes[o.mode]) or ISMoveableDefinitions.cheat then
		return isValid
	end

	local character = o.character

	-- Validar que el jugador no esté usando el MoveablesCheat.
	if instanceof(character, "IsoPlayer")
		and isCallSecure(character.isMovablesCheat) and character:isMovablesCheat()
	then
		return isValid
	end

	-- Si aún no se obtuvo un resultado, obtener.
	if o.isObjectProtected == nil then
		local moveProps = secureTable(o.moveProps)

		-- Verificar si el objeto debería protegerse, y almacenar resultado en cache,
		o.isObjectProtected = Functions.isObjectProtected(
			o.object, character, o.square, moveProps.isFromObject and moveProps or nil
		)
	end

	-- Validar que el objeto no esté protegido por este mod.
	if o.isObjectProtected then
		o:stop()
		return false
	end

	-- Devolver verdadero.
	return true
end

-- Se aplica a ISDestroyStuffAction:isValid.
-- Valida si un objeto puede ser destruído con una almádena, según el criterio de este mod.
-- Aquí, por alguna razón decidieron nombrar como "item" el campo con el objeto que se destruirá.
---@param o ISDestroyStuffAction Una instancia de la clase a la que pertenece la función a la que parcha.
---@return boolean isValid Si la acción es válida.
function Functions.isDestroyActionValid(o)
	local isValid = LegacyFunctions.destroy(o)

	-- Validar acción,
	if not isValid then
		return isValid
	end

	local character = o.character

	-- Validar que el jugador no esté usando el BuildCheat.
	if instanceof(character, "IsoPlayer")
		and isCallSecure(character.isBuildCheat) and character:isBuildCheat()
	then
		return isValid
	end

	local isObjectProtected = o.isObjectProtected

	-- Si ya se obtuvo un resultado antes, reutilizar.
	if not (isObjectProtected == nil) then
		return not isObjectProtected
	end

	-- Verificar si el objeto debería protegerse, y almacenar resultado en cache,
	o.isObjectProtected = Functions.isObjectProtected(o.item, character)

	-- Devolver si el objeto está protegido por este mod.
	return not o.isObjectProtected
end

-- Se aplica a ISRemoveCampfireAction:isValid.
-- Valida si una hoguera puede ser recogida, según el criterio de este mod.
---@param o ISRemoveCampfireAction Una instancia de la clase a la que pertenece la función a la que parcha.
---@return boolean isValid Si la acción es válida.
function Functions.isRemoveCampfireActionValid(o)
	local isValid = LegacyFunctions.removeCampfire(o)

	-- Validar acción, y que el modo de funcionamiento sea de interés para este mod.
	if not isValid or ISMoveableDefinitions.cheat then
		return isValid
	end

	local character = o.character

	-- Validar que el jugador no esté usando el MovablesCheat.
	if instanceof(character, "IsoPlayer")
		and isCallSecure(character.isMovablesCheat) and character:isMovablesCheat()
	then
		return isValid
	end

	local isObjectProtected = o.isObjectProtected

	-- Si ya se obtuvo un resultado antes, reutilizar.
	if not (isObjectProtected == nil) then
		return not isObjectProtected
	end

	local campfire = secureTable(o.campfire)

	-- Verificar si el objeto debería protegerse, y almacenar resultado en cache,
	o.isObjectProtected = Functions.isObjectProtected(
		isCallSecure(campfire.getObject) and campfire:getObject(), character
	)

	-- Devolver si el objeto está protegido por este mod.
	return not o.isObjectProtected
end

-- Se aplica a ISMoveableSpriteProps:placeMoveableInternal.
-- Etiqueta a los objetos de interes colocados si no se volvieron golpeables al colocarlos.
-- Esto ayuda a diferenciarlos en casos especiales de los objetos que sí deben protegerse, como en el caso de los maniquíes.
---@param o ISMoveableSpriteProps Una instancia de la clase a la que pertenece la función a la que parcha.
---@param character IsoPlayer El jugador que colocará el objeto.
---@param square IsoGridSquare La baldosa de mapa donde se colocará el objeto.
---@param item InventoryItem El item correspondiente al objeto que se colocará.
---@param spriteName string El nombre del sprite del objeto que se colocará.
---@return IsoObject? object El objeto que fue colocado.
function Functions.placeMoveable(o, character, square, item, spriteName)
	local object = LegacyFunctions.place(o, character, square, item, spriteName)

	-- Validar entorno, objeto, y que el objeto necesite una etiqueta.
	---@cast object -? Validación en isObjectProtected.
	if not (isServer()
		and OpContainer.isObjectProtected(object, nil, square) and isCallSecure(object.getModData)
	) then
		return object
	end

	-- Marcar objeto como colocado por un jugador.
	secureTable(object:getModData()).isPlayerPlaced = true

	-- Si se puede sincronizar con los clientes, hacerlo.
	if isCallSecure(object.transmitModData) then
		object:transmitModData()
	end

	-- Devolver objeto.
	return object
end

----------------
-- Enganches: --
----------------

-- SOBRESCRIBIENDO FUNCIONES VANILLA:
-- En shared/Moveables/ISMoveablesAction.lua
-- En shared/Moveables/ISMoveableSpriteProps.lua
-- En shared/TimedActions/ISDestroyStuffAction.lua
-- En shared/Camping/TimedActions/ISRemoveCampfireAction.lua

-- Si aún no se ha hecho, aplicar los parches usando la técnica de monkey patching.
if not OpContainer.isHookedOnShared then

	function ISMoveablesAction:isValid()
		return Functions.isMoveablesActionValid(self)
	end; function ISDestroyStuffAction:isValid()
		return Functions.isDestroyActionValid(self)
	end; function ISRemoveCampfireAction:isValid()
		return Functions.isRemoveCampfireActionValid(self)
	end; function ISMoveableSpriteProps:placeMoveableInternal(_character, _square, _item, _spriteName)
		return Functions.placeMoveable(self, _character, _square, _item, _spriteName)
	end

	OpContainer.isHookedOnShared = true--[[@as boolean]] -- Previene inconsistencias graves si el archivo es recargado.
end

-------------------------------
-- Resumen de deuda técnica. --
-------------------------------

-- La opción para no proteger los contenedores en los interiores del mod "Project RV Interior" dejará sin proteger todos
--- los contenedores en esas habitaciones. Hace falta una integración con un mod de protección de vehículos para solo
--- permitir al jugador alterar los contenedores que le corresponden.

-- Las nuevas excepciones personalizados aún son difíciles de usar sin un menú que muestre las excepciones añadidas para
-- poder eliminarlas de forma conveniente. Esto es al menos molesto.

-- Los objetos construidos no se están etiquetando con isPlayerPlaced. Esto causa problemas con al menos los comederos
--- de animales. Tampoco hay protección contra el fuego aunque parece fácil de implementar con el evento OnNewFire.

-- Aunque desde el inicio este mod ha prometido protección del lado del servidor, se removió accidentalmente hace muchas
--- versiones. Es probable que se retire formalmente pronto, ya que no veo una forma de reimplementarla sin empeorar
--- gravemente la compatibilidad con cualquier mod que necesite remover objetos del mundo.

-- Las exepciones personalizadas pueden dar falsos positivos en presencia de mods como el "Open All Containers", la mejor
--- forma de corregirlos parece ser remover el soporte para excepciones por categorías, o moverlas a otra opción.

print("[OpContainer]: Loaded and ready.")

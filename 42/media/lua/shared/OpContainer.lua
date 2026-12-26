-- OpContainer.lua
-- Licence: CC0-1.0(Visit https://creativecommons.org/publicdomain/zero/1.0/ to view details).
-- Maintainer: AbrahamPicos.
-- Contributors:

require("OpContainer_secureUtils")

local utils = _07ca70cd7c514861b4b3897cbf56f40a

if not (utils and utils.loaded) then return end

-----------------------------------------
-- Caché de clases, métodos, y tablas: --
-----------------------------------------

local math = utils.math
local table = utils.table
local string = utils.string

local pairs = utils.pairs
local secureTable = utils.secureTable
local isCallSecure = utils.isCallSecure
local secureNumber = utils.secureNumber
local secureString = utils.secureString
local isTableSecure = utils.isTableSecure
local isStringSecure = utils.isStringSecure
local isNumberSecure = utils.isNumberSecure
local secureFunction = utils.secureFunction

utils.OpContainer = utils.OpContainer or {
	Functions = {},
	ISMoveableDefinitions = secureTable(ISMoveableDefinitions),

	Events = secureTable(Events),
	ArrayList = secureTable(ArrayList),
	SafeHouse = secureTable(SafeHouse),
	Capability = secureTable(Capability),
	SandboxVars = secureTable(SandboxVars),

	Actions = secureTable(Actions),
	ISMoveablesAction = secureTable(ISMoveablesAction),
	ISDestroyStuffAction = secureTable(ISDestroyStuffAction),
	ISMoveableSpriteProps = secureTable(ISMoveableSpriteProps),
	ISRemoveCampfireAction = secureTable(ISRemoveCampfireAction),

	getCell = secureFunction(getCell),
	getText = secureFunction(getText--[[@as fun(s:string,...:number|string):string]]),
	isClient = secureFunction(isClient),
	isServer = secureFunction(isServer),
	getSprite = secureFunction(getSprite),
	getTexture = secureFunction(getTexture),
	instanceof = secureFunction(instanceof),
	getTimestampMs = secureFunction(getTimestampMs),
	getSandboxOptions = secureFunction(getSandboxOptions),
	getSpecificPlayer = secureFunction(getSpecificPlayer)
}

local OpContainer = utils.OpContainer

local ArrayList = OpContainer.ArrayList
local SafeHouse = OpContainer.SafeHouse

OpContainer.LegacyFunctions = OpContainer.LegacyFunctions or {
	build = secureFunction(Actions.build),
	moveables = secureFunction(ISMoveablesAction.isValid),
	destroy = secureFunction(ISDestroyStuffAction.isValid),
	removeCampfire = secureFunction(ISRemoveCampfireAction.isValid), ---@diagnostic disable-next-line: param-type-mismatch
	place = secureFunction(ISMoveableSpriteProps.placeMoveableInternal),
}
OpContainer.Options = OpContainer.Options or secureTable(OpContainer.SandboxVars.OpContainer--[[@as OCPOptions]])

local Actions = OpContainer.Actions
local Options = OpContainer.Options
local ISMoveablesAction = OpContainer.ISMoveablesAction
local ISDestroyStuffAction = OpContainer.ISDestroyStuffAction
local ISMoveableSpriteProps = OpContainer.ISMoveableSpriteProps
local ISRemoveCampfireAction = OpContainer.ISRemoveCampfireAction

OpContainer.addToNewFireEvent = OpContainer.addToNewFireEvent or secureFunction(secureTable(Events.OnNewFire).Add)

local getCell = OpContainer.getCell
local getText = OpContainer.getText
local isClient = OpContainer.isClient
local isServer = OpContainer.isServer
local getSprite = OpContainer.getSprite
local instanceof = OpContainer.instanceof
local getTimestampMs = OpContainer.getTimestampMs
local addToNewFireEvent = OpContainer.addToNewFireEvent

local Functions = OpContainer.Functions
local LegacyFunctions = OpContainer.LegacyFunctions
local ISMoveableDefinitions = OpContainer.ISMoveableDefinitions
local BlockedMoveableModes = {pickup = true, rotate = true, scrap = true}

---------------------------
-- Funciones auxiliares: --
---------------------------

-- Verifica si un objeto es de interés para este mod.
---@param object IsoObject? El objeto que se evaluará.
---@return boolean? isRelevant Si el objeto es relevante.
---@return boolean? isPlayerplaced Si el objeto fue colocado por un jugador.
local function isObjectRelevant(object)

	-- Validar objeto, y que el objeto no sea golpeable (lo que significa que no fue colocado por un jugador).
	---@cast object -? Validación en instanceof.
	if not instanceof(object, "IsoObject") or instanceof(object, "IsoThumpable")
		or (isCallSecure(object.isMovedThumpable) and object:isMovedThumpable())
		or (isCallSecure(object.getModData) and secureTable(object:getModData()).isPlayerPlaced)
	then
		return false, true
	end

	local sprite = isCallSecure(object.getSprite) and object:getSprite()
	local hasContainers = not (isCallSecure(object.getContainerCount) and secureNumber(object:getContainerCount()) < 1)

	-- Validar sprite.
	---@cast sprite -? Validación en instanceof.
	if not (instanceof(sprite, "IsoSprite") and isCallSecure(sprite.getProperties)) then
		return hasContainers
	end

	local props = sprite:getProperties()

	-- Validar que el objeto tenga una propiedad relevante.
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
		pattern = secureString(pattern)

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

----------------------------
-- Funciónes Principales: --
----------------------------

-- Verifica si se puede realizar una acción sobre un objeto, según el criterio de este mod.
---@param full boolean Si es necesario comprobar permisos y excepciones (si es false soĺo necesita el parámetro object).
---@param object IsoObject? El objeto sobre el que se intenta realizar la acción.
---@param character IsoPlayer? El personaje que intenta realizar la acción.
---@param square IsoGridSquare? La baldosa de mapa donde se encuentra el objeto.
---@param moveProps (ISMoveableSpriteProps|ISThumpableSpriteProps)? Las propiedades del sprite asociado al objeto.
---@return boolean isObjectProtected Si el objeto será protegido por este mod.
---@return OCPSpriteException? exception Los detalles sobre la excepción (si no se proporcionó un jugador).
function Functions.isObjectProtected(full, object, character, square, moveProps)

	-- Validar objeto.
	---@cast object -? Validación en instanceof.
	if not (instanceof(object, "IsoObject")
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
	for i = 0, secureNumber(objects:size()) - 1 do
		local isRelevant, isPlayerPlaced = isObjectRelevant(objects:get(i))

		if isPlayerPlaced then
			hasRelevance = false
			break

		elseif isRelevant then
			hasRelevance = true
		end
	end

	-- Validar la relevancia del objeto, o que no se necesite solo eso.
	if not hasRelevance or not full then
		return hasRelevance
	end

	local exception = getSpriteException(secureTable( moveProps
		or (isCallSecure(ISMoveableSpriteProps.fromObject) and ISMoveableSpriteProps.fromObject(object))
	)--[[@cast -?]])

	-- Si no hay jugador, devolver excepción, y si es un objeto relevante.
	---@cast character -? Validación en instanceof.
	if not instanceof(character, "IsoPlayer") then
		return hasRelevance, exception -- Cuando solo se necesita información sobre el objeto.
	end

	-- Validar que el objeto no esté exento.
	if exception and exception.isExempt then
		return false
	end

	-- Asegurar baldosa.
	square = square or (isCallSecure(object.getSquare) and object:getSquare())

	-- Validar baldosa.
	---@cast square -? Validación en instanceof.
	if not instanceof(square, "IsoGridSquare") then
		return false
	end

	local isAllowed, text = isPlayerAllowedOnSquare(character, square)

	-- Validar que el jugador no esté permitido en la baldosa, y que se le pueda notificar.
	if isAllowed or not isCallSecure(character.setHaloNote) then
		return not isAllowed
	end

	-- Devolver verdadero, y notificar al jugador la razón.
	character:setHaloNote(
		secureString(text or getText("IGUI_HaloNote_OpContainer_Protected")), 255, 0, 0, 200
	)
	return true
end

-- Busca los objetos que hay en la baldosa en la que se colocará un objeto.
---@param square IsoGridSquare? La baldosa donde se colocará el objeto.
---@param args umbrella.Actions.BuildArgs? Los argumentos de la acción de construcción (si no se proporciona baldosa).
---@return table<IsoObject,boolean?>? before El mapa con los objetos que habían.
---@return IsoGridSquare? square La baldosa donde se colocará el objeto.
function Functions.getObjectsBeforePlace(square, args)

	-- Validar entorno.
	if not isServer() then
		return
	end

	-- Asegurar baldosa.
	---@cast args -? Validación en isTableSecure.
	if not square and isTableSecure(args) then
		local cell = getCell()

		square = instanceof(cell, "IsoCell") and isCallSecure(cell.getGridSquare)
			and cell:getGridSquare(secureNumber(args.x), secureNumber(args.y), secureNumber(args.z)) or nil
	end

	-- Validar baldosa.
	---@cast square -? Validación en instanceof.
	if not (instanceof(square, "IsoGridSquare") and isCallSecure(square.getObjects)) then
		return
	end

	local objects = square:getObjects()

	-- Validar la lista de los objetos en la baldosa.
	if not ((instanceof(objects, "List") or instanceof(objects, "PZArrayList"))
		and isCallSecure(objects.size) and isCallSecure(objects.get)
	) then
		return
	end

	local before = {} ---@type table<IsoObject,boolean?>

	-- Buscar y almacenar en un mapa todos los objetos que hay en la baldosa.
	for i = 0, secureNumber(objects:size()) - 1 do
		before[objects:get(i) or {}] = true
	end

	-- Devolver mapa y baldosa.
	return before, square
end

------------------------------
-- Devoluciones de llamada: --
------------------------------

-- En el evento OnNewFire.
-- Apaga el fuego si hay un objeto relevante para este mod en la baldosa en la que se encuentra.
-- Usar setLife para apagar el fuego es más seguro, ya que permite que complete su ciclo de vida de forma consistente.
---@param fire IsoFire El fuego que se está instanciando.
function Functions.extinctFireInProtectedSquare(fire)

    -- Validar entorno, y fuego.
    if not ((isServer() or isClient()) and instanceof(fire, "IsoFire")
		and isCallSecure(fire.getSquare) and isCallSecure(fire.setLife)
    ) then
        return
    end

    local square = fire:getSquare()

    -- Validar baldosa.
    if not (instanceof(square, "IsoGridSquare") and isCallSecure(square.getObjects)) then
        return
    end

    local objects = square:getObjects()

    -- Validar la lista de los objetos en la baldosa.
	if not ((instanceof(objects, "List") or instanceof(objects, "PZArrayList"))
		and isCallSecure(objects.size) and isCallSecure(objects.get)
	) then
        return
    end

    -- Buscar si uno de los objetos en la lista está protegido, y extinguir el fuego si lo está.
	for i = 0, secureNumber(objects:size()) - 1 do

		if Functions.isObjectProtected(false, objects:get(i)) then
			fire:setLife(0)
            return
		end
	end
end

--------------
-- Parches: --
--------------

-- Se aplica a ISMoveablesAction:isValid.
-- Valida si un objeto puede recogerse, rotarse, o desmontarse, según el criterio de este mod.
---@param o ISMoveablesAction Una instancia de la clase a la que pertenece la función a la que parcha.
---@return boolean isValid Si la acción es válida.
function Functions.isMoveablesActionValid(o)
	local isValid = LegacyFunctions.moveables(o)

	-- Validar entorno, acción, y que el modo de funcionamiento sea de interés para este mod.
	if not (isClient() and isValid and BlockedMoveableModes[secureString(o.mode)]) or ISMoveableDefinitions.cheat then
		return isValid
	end

	local character = o.character

	-- Validar que el jugador no esté usando el MoveablesCheat.
	if instanceof(character, "IsoPlayer")
		and isCallSecure(character.isMovablesCheat) and character:isMovablesCheat()
	then
		return isValid
	end

	-- Si aún no se obtuvo un resultado, verificar si el objeto debería protegerse, y almacenar en caché.
	if o.isObjectProtected == nil then
		local moveProps = secureTable(o.moveProps)

		o.isObjectProtected = Functions.isObjectProtected(
			true, o.object, character, o.square, moveProps.object and moveProps or nil
		)
	end

	-- Validar que el objeto no esté protegido por este mod.
	if o.isObjectProtected and isCallSecure(o.stop) then
		o:stop()
		return false
	end

	-- Devolver verdadero.
	return isValid
end

-- Se aplica a ISDestroyStuffAction:isValid.
-- Valida si un objeto puede ser destruido con una almádena, según el criterio de este mod.
-- Aquí, por alguna razón decidieron nombrar como "item" el campo con el objeto que se destruirá.
---@param o ISDestroyStuffAction Una instancia de la clase a la que pertenece la función a la que parcha.
---@return boolean isValid Si la acción es válida.
function Functions.isDestroyActionValid(o)
	local isValid = LegacyFunctions.destroy(o)

	-- Validar entorno, y acción,
	if not (isClient() and isValid) then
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

	-- Verificar si el objeto debería protegerse, y almacenar resultado en caché,
	o.isObjectProtected = Functions.isObjectProtected(true, o.item, character)

	-- Devolver si el objeto está protegido por este mod.
	return not o.isObjectProtected
end

-- Se aplica a ISRemoveCampfireAction:isValid.
-- Valida si una hoguera puede ser recogida, según el criterio de este mod.
---@param o ISRemoveCampfireAction Una instancia de la clase a la que pertenece la función a la que parcha.
---@return boolean isValid Si la acción es válida.
function Functions.isRemoveCampfireActionValid(o)
	local isValid = LegacyFunctions.removeCampfire(o)

	-- Validar entorno, acción, y que el modo de funcionamiento sea de interés para este mod.
	if not (isClient() and isValid) or ISMoveableDefinitions.cheat then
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

	-- Verificar si el objeto debería protegerse, y almacenar resultado en caché.
	o.isObjectProtected = Functions.isObjectProtected(
		true, isCallSecure(campfire.getObject) and campfire:getObject(), character
	)

	-- Devolver si el objeto está protegido por este mod.
	return not o.isObjectProtected
end

-- Se aplica a ISMoveableSpriteProps:placeMoveableInternal y Actions.build.
-- Etiqueta los objetos de interes colocados si no se volvieron golpeables al colocarlos.
---@param square IsoGridSquare? La baldosa de mapa donde se colocará el objeto.
---@param args umbrella.Actions.BuildArgs? Los argumentos de la acción de construcción.
---@param callback fun(...):IsoObject? La función heredada. Se aceptan sus argumentos al final.
---@return IsoObject? object El objeto que fue colocado.
function Functions.tagNewObjectsOnSquare(square, args, callback, ...)
	local before, secureSquare = Functions.getObjectsBeforePlace(square, args)
	local result = callback(...)

	-- Validar mapa de objetos, y baldosa.
	---@cast secureSquare -? Si before existe secureSquare también.
	if not before then
		return result
	end

	local objects = secureSquare:getObjects()

	-- Validar la lista actualizada de los objetos en la baldosa.
	if not ((instanceof(objects, "List") or instanceof(objects, "PZArrayList"))
		and isCallSecure(objects.size) and isCallSecure(objects.get)
	) then
		return result
	end

	-- Buscar si apareció un nuevo objeto, y si lo hizo, intentar etiquetarlo.
	for i = 0, secureNumber(objects:size()) - 1 do
		local obj = objects:get(i)

		if not before[obj or {}]
			and Functions.isObjectProtected(false, obj) and isCallSecure(obj.getModData)
		then
			secureTable(obj:getModData()).isPlayerPlaced = true

			if isCallSecure(obj.transmitModData) then
				obj:transmitModData()
			end
		end
	end

	-- Devolver resultado.
	return result
end

----------------
-- Enganches: --
----------------

-- SOBRESCRIBIENDO FUNCIONES VANILLA:
-- En shared/ActionManager.lua
-- En shared/Moveables/ISMoveablesAction.lua
-- En shared/Moveables/ISMoveableSpriteProps.lua
-- En shared/TimedActions/ISDestroyStuffAction.lua
-- En shared/Camping/TimedActions/ISRemoveCampfireAction.lua

-- Si aún no se ha hecho, añadir callbacks, y aplicar los parches usando la técnica de monkey patching.
if not OpContainer.isHookedOnShared then
	addToNewFireEvent(function(...) Functions.extinctFireInProtectedSquare(...) end)

	function Actions.build(character, args)
		Functions.tagNewObjectsOnSquare(nil, args, LegacyFunctions.build, character, args)
	end; function ISMoveablesAction:isValid()
		return Functions.isMoveablesActionValid(self)
	end; function ISDestroyStuffAction:isValid()
		return Functions.isDestroyActionValid(self)
	end; function ISRemoveCampfireAction:isValid()
		return Functions.isRemoveCampfireActionValid(self)
	end; function ISMoveableSpriteProps:placeMoveableInternal(character, square, ...)
		return Functions.tagNewObjectsOnSquare(
			square, nil, LegacyFunctions.place, self, character, square, ...
		)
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

-- Aunque desde el inicio este mod ha prometido protección del lado del servidor, se removió accidentalmente hace muchas
--- versiones. Es probable que se retire formalmente pronto, ya que no veo una forma de reimplementarla sin empeorar
--- gravemente la compatibilidad con cualquier mod que necesite remover objetos del mundo.

-- Las exepciones personalizadas pueden dar falsos positivos en presencia de mods como el "Open All Containers", la mejor
--- forma de corregirlos parece ser remover el soporte para excepciones por categorías, o moverlas a otra opción.

---@meta

------------------------------
-- Originados por este mod: --
------------------------------

-- La excepción personalizada de Open Container Protection para un sprite.
---@class OCPSpriteException
---@field patterns string
---@field isExempt boolean
---@field exemptName string
---@field spriteName string
---@field isMoveable boolean

-- Las opciones de sandbox de Open Container Protection.
---@class OCPOptions
---@field customExceptions string -- "sprName1,sprName2,..."
---@field safeHouseCooldown integer
---@field safeHousePermission boolean
---@field vehicleInteriorPermission boolean

---@class ISBaseTimedAction
---@field isObjectProtected boolean? -- Injectado por Open Container Protection como caché.

----------------------------
-- Faltantes en Umbrella: --
----------------------------

---@class ISMoveableSpriteProps
---@field object true? -- Solo existe si se instancia desde un objeto.

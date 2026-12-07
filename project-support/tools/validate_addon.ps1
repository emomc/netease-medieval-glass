$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent $PSScriptRoot
$behaviorPack = Join-Path $repoRoot "behavior_pack"
$resourcePack = Join-Path $repoRoot "resource_pack"
$namespace = "emomcemczhshjbl"
$errors = New-Object System.Collections.Generic.List[string]

$verticalPanes = @(
    "leaded_glass_pane",
    "ring_leaded_glass_pane",
    "midland_leaded_glass_pane",
    "gufy_leaded_glass_pane",
    "avalon_leaded_glass_pane",
    "oakfield_leaded_glass_pane",
    "crystal_leaded_glass_pane",
    "coral_leaded_glass_pane",
    "sunrise_leaded_glass_pane",
    "sacred_leaded_glass_pane",
    "imperial_leaded_glass_pane"
)

$eightwayPanes = @(
    "white_leaded_glass_pane",
    "light_gray_leaded_glass_pane",
    "gray_leaded_glass_pane",
    "black_leaded_glass_pane",
    "brown_leaded_glass_pane",
    "red_leaded_glass_pane",
    "orange_leaded_glass_pane",
    "yellow_leaded_glass_pane",
    "lime_leaded_glass_pane",
    "green_leaded_glass_pane",
    "cyan_leaded_glass_pane",
    "light_blue_leaded_glass_pane",
    "blue_leaded_glass_pane",
    "purple_leaded_glass_pane",
    "magenta_leaded_glass_pane",
    "pink_leaded_glass_pane",
    "spruce_framed_glass_pane",
    "oak_framed_glass_pane",
    "birch_framed_glass_pane",
    "jungle_framed_glass_pane",
    "acacia_framed_glass_pane",
    "dark_oak_framed_glass_pane",
    "mangrove_framed_glass_pane",
    "cherry_framed_glass_pane",
    "crimson_framed_glass_pane",
    "warped_framed_glass_pane",
    "bamboo_framed_glass_pane",
    "pale_oak_framed_glass_pane"
)

$eightwayMasks = @(
    0, 4, 68, 64, 20, 80, 21, 84, 87, 93, 245, 215, 16, 28, 124, 112,
    5, 65, 69, 81, 213, 117, 125, 95, 17, 31, 255, 241, 29, 116, 23, 92,
    247, 223, 119, 221, 1, 7, 199, 193, 71, 209, 197, 113, 253, 127, 85
)

function Add-ValidationError {
    param([string]$Message)
    $errors.Add($Message)
}

function Read-JsonFile {
    param([string]$Path)
    try {
        return Get-Content -Raw -Encoding UTF8 -LiteralPath $Path | ConvertFrom-Json
    } catch {
        Add-ValidationError "Invalid JSON: $Path ($($_.Exception.Message))"
        return $null
    }
}

$jsonFiles = @(
    Get-ChildItem -LiteralPath $behaviorPack -Recurse -Filter "*.json" -File
    Get-ChildItem -LiteralPath $resourcePack -Recurse -Filter "*.json" -File
)
foreach ($jsonFile in $jsonFiles) {
    Read-JsonFile $jsonFile.FullName | Out-Null
}

$behaviorManifest = Read-JsonFile (Join-Path $behaviorPack "manifest.json")
$resourceManifest = Read-JsonFile (Join-Path $resourcePack "manifest.json")
if ($null -ne $behaviorManifest -and $null -ne $resourceManifest) {
    $dependency = $behaviorManifest.dependencies | Where-Object { $_.uuid -eq $resourceManifest.header.uuid }
    if ($null -eq $dependency) {
        Add-ValidationError "Behavior manifest does not depend on the resource pack UUID."
    } elseif (($dependency.version -join ".") -ne ($resourceManifest.header.version -join ".")) {
        Add-ValidationError "Behavior/resource dependency versions do not match."
    }
}

$blockFiles = @(Get-ChildItem -LiteralPath (Join-Path $behaviorPack "blocks") -Filter "*.json" -File)
$recipeFiles = @(Get-ChildItem -LiteralPath (Join-Path $behaviorPack "recipes") -Filter "*.json" -File)
$lootFiles = @(Get-ChildItem -LiteralPath (Join-Path $behaviorPack "loot_tables\blocks") -Filter "*.json" -File)
$textureFiles = @(Get-ChildItem -LiteralPath (Join-Path $resourcePack "textures\blocks\medieval_glass") -Filter "*.png" -File)
$ctmTextureDirectory = Join-Path $resourcePack "textures\blocks\medieval_glass\ctm"
$ctmTextureFiles = if (Test-Path -LiteralPath $ctmTextureDirectory) {
    @(Get-ChildItem -LiteralPath $ctmTextureDirectory -Filter "*.png" -File)
} else {
    @()
}

foreach ($entry in @(
    @{ Label = "blocks"; Count = $blockFiles.Count },
    @{ Label = "recipes"; Count = $recipeFiles.Count },
    @{ Label = "loot tables"; Count = $lootFiles.Count },
    @{ Label = "textures"; Count = $textureFiles.Count }
)) {
    if ($entry.Count -ne 45) {
        Add-ValidationError "Expected 45 $($entry.Label), found $($entry.Count)."
    }
}
if ($ctmTextureFiles.Count -ne 1360) {
    Add-ValidationError "Expected 1360 CTM state textures, found $($ctmTextureFiles.Count)."
}

$terrainTexture = Read-JsonFile (Join-Path $resourcePack "textures\terrain_texture.json")
$enUs = Get-Content -Raw -LiteralPath (Join-Path $resourcePack "texts\en_US.lang")
$zhCn = Get-Content -Raw -LiteralPath (Join-Path $resourcePack "texts\zh_CN.lang")
$blockIds = New-Object System.Collections.Generic.List[string]

foreach ($blockFile in $blockFiles) {
    $document = Read-JsonFile $blockFile.FullName
    if ($null -eq $document) {
        continue
    }

    $blockId = $blockFile.BaseName
    $identifier = $document.'minecraft:block'.description.identifier
    $expectedIdentifier = "$namespace`:$blockId"
    $blockIds.Add($expectedIdentifier)
    if ($identifier -ne $expectedIdentifier) {
        Add-ValidationError "Identifier mismatch in $($blockFile.Name): $identifier"
    }

    $ctmStateCount = if ($verticalPanes -contains $blockId) {
        4
    } elseif ($eightwayPanes -contains $blockId) {
        47
    } else {
        0
    }

    $material = $document.'minecraft:block'.components.'minecraft:material_instances'.'*'
    $expectedTextureKey = if ($ctmStateCount -gt 0) {
        "mg_$($blockId)_ctm_0"
    } else {
        "mg_$blockId"
    }
    if ($material.texture -ne $expectedTextureKey) {
        Add-ValidationError "Material texture mismatch for $expectedIdentifier."
    }
    if ($null -eq $terrainTexture.texture_data.PSObject.Properties[$expectedTextureKey]) {
        Add-ValidationError "Missing terrain texture key $expectedTextureKey."
    }

    $lootPath = Join-Path $behaviorPack ($document.'minecraft:block'.components.'minecraft:loot' -replace "/", "\")
    if (-not (Test-Path -LiteralPath $lootPath)) {
        Add-ValidationError "Missing loot table for $expectedIdentifier."
    }
    if ($enUs -notmatch [regex]::Escape("tile.$expectedIdentifier.name=")) {
        Add-ValidationError "Missing en_US name for $expectedIdentifier."
    }
    if ($zhCn -notmatch [regex]::Escape("tile.$expectedIdentifier.name=")) {
        Add-ValidationError "Missing zh_CN name for $expectedIdentifier."
    }

    $descriptionStates = $document.'minecraft:block'.description.states
    $ctmStateProperty = if ($null -ne $descriptionStates) {
        $descriptionStates.PSObject.Properties["$namespace`:ctm_index"]
    } else {
        $null
    }
    $ctmPageProperty = if ($null -ne $descriptionStates) {
        $descriptionStates.PSObject.Properties["$namespace`:ctm_page"]
    } else {
        $null
    }
    $ctmSlotProperty = if ($null -ne $descriptionStates) {
        $descriptionStates.PSObject.Properties["$namespace`:ctm_slot"]
    } else {
        $null
    }
    if ($null -ne $descriptionStates) {
        foreach ($stateProperty in $descriptionStates.PSObject.Properties) {
            if (@($stateProperty.Value).Count -gt 16) {
                Add-ValidationError "State $($stateProperty.Name) on $expectedIdentifier exceeds the NetEase 16-value limit."
            }
        }
    }
    $permutations = @($document.'minecraft:block'.permutations)
    if ($ctmStateCount -eq 0) {
        if ($null -ne $ctmStateProperty -or $null -ne $ctmPageProperty -or $null -ne $ctmSlotProperty) {
            Add-ValidationError "Unexpected CTM states on regular pane $expectedIdentifier."
        }
        if ($permutations.Count -ne 4) {
            Add-ValidationError "Expected 4 direction permutations for $expectedIdentifier, found $($permutations.Count)."
        }
        continue
    }

    $expectedStateValues = @(0..($ctmStateCount - 1))
    if ($verticalPanes -contains $blockId) {
        $actualStateValues = if ($null -ne $ctmStateProperty) { @($ctmStateProperty.Value) } else { @() }
        if (($actualStateValues -join ",") -ne ((0..3) -join ",")) {
            Add-ValidationError "Vertical CTM state values are incomplete for $expectedIdentifier."
        }
        if ($null -ne $ctmPageProperty -or $null -ne $ctmSlotProperty) {
            Add-ValidationError "Unexpected eight-way CTM states on $expectedIdentifier."
        }
    } else {
        $actualPageValues = if ($null -ne $ctmPageProperty) { @($ctmPageProperty.Value) } else { @() }
        $actualSlotValues = if ($null -ne $ctmSlotProperty) { @($ctmSlotProperty.Value) } else { @() }
        if (($actualPageValues -join ",") -ne ((0..2) -join ",")) {
            Add-ValidationError "Eight-way CTM page values are incomplete for $expectedIdentifier."
        }
        if (($actualSlotValues -join ",") -ne ((0..15) -join ",")) {
            Add-ValidationError "Eight-way CTM slot values are incomplete for $expectedIdentifier."
        }
        if ($null -ne $ctmStateProperty) {
            Add-ValidationError "Eight-way pane $expectedIdentifier still uses the oversized CTM index state."
        }
    }
    if ($permutations.Count -ne $ctmStateCount + 4) {
        Add-ValidationError "Expected $($ctmStateCount + 4) permutations for $expectedIdentifier, found $($permutations.Count)."
    }
    foreach ($eventComponent in @(
        "netease:listen_block_remove",
        "netease:neighborchanged_sendto_script"
    )) {
        $component = $document.'minecraft:block'.components.PSObject.Properties[$eventComponent]
        if ($null -eq $component -or $component.Value.value -ne $true) {
            Add-ValidationError "Missing enabled $eventComponent on $expectedIdentifier."
        }
    }

    foreach ($state in $expectedStateValues) {
        $stateTextureKey = "mg_$($blockId)_ctm_$state"
        $stateCondition = if ($verticalPanes -contains $blockId) {
            "q.block_state('$namespace`:ctm_index') == $state"
        } else {
            $page = [int][Math]::Floor($state / 16)
            $slot = $state % 16
            "q.block_state('$namespace`:ctm_page') == $page && q.block_state('$namespace`:ctm_slot') == $slot"
        }
        $statePermutations = @($permutations | Where-Object { $_.condition -eq $stateCondition })
        if ($statePermutations.Count -ne 1) {
            Add-ValidationError "Expected one CTM permutation for $expectedIdentifier state $state."
        } else {
            $stateMaterial = $statePermutations[0].components.'minecraft:material_instances'.'*'
            if ($stateMaterial.texture -ne $stateTextureKey) {
                Add-ValidationError "Wrong CTM material for $expectedIdentifier state $state."
            }
            $stateGeometry = $statePermutations[0].components.'minecraft:geometry'
            if ($stateGeometry.identifier -ne "geometry.$namespace.medieval_glass_pane") {
                Add-ValidationError "Wrong pane geometry for $expectedIdentifier state $state."
            }
            $expectedEdgeVisibility = if ($verticalPanes -contains $blockId) {
                [ordered]@{
                    edge_top = ($state -notin @(2, 3))
                    edge_right = $true
                    edge_bottom = ($state -notin @(1, 2))
                    edge_left = $true
                }
            } else {
                $mask = $eightwayMasks[$state]
                [ordered]@{
                    edge_top = (($mask -band 1) -eq 0)
                    edge_right = (($mask -band 4) -eq 0)
                    edge_bottom = (($mask -band 16) -eq 0)
                    edge_left = (($mask -band 64) -eq 0)
                }
            }
            foreach ($edgeName in $expectedEdgeVisibility.Keys) {
                $edgeProperty = $stateGeometry.bone_visibility.PSObject.Properties[$edgeName]
                if ($null -eq $edgeProperty -or $edgeProperty.Value -ne $expectedEdgeVisibility[$edgeName]) {
                    Add-ValidationError "Wrong $edgeName visibility for $expectedIdentifier state $state."
                }
            }
        }
        if ($null -eq $terrainTexture.texture_data.PSObject.Properties[$stateTextureKey]) {
            Add-ValidationError "Missing terrain texture key $stateTextureKey."
        }
        $stateTexturePath = Join-Path $ctmTextureDirectory "$($blockId)_$state.png"
        if (-not (Test-Path -LiteralPath $stateTexturePath)) {
            Add-ValidationError "Missing CTM texture for $expectedIdentifier state $state."
        }
    }
}

$recipeIdentifiers = New-Object System.Collections.Generic.List[string]
foreach ($recipeFile in $recipeFiles) {
    $document = Read-JsonFile $recipeFile.FullName
    if ($null -eq $document) {
        continue
    }
    $recipe = if ($null -ne $document.'minecraft:recipe_shaped') {
        $document.'minecraft:recipe_shaped'
    } else {
        $document.'minecraft:recipe_shapeless'
    }
    if ($null -eq $recipe) {
        Add-ValidationError "Unsupported recipe document: $($recipeFile.Name)"
        continue
    }
    if ($null -eq $recipe.unlock -or @($recipe.unlock).Count -eq 0) {
        Add-ValidationError "Recipe $($recipeFile.Name) is missing required unlock data."
    }
    $recipeIdentifiers.Add([string]$recipe.description.identifier)
    if ($blockIds -notcontains [string]$recipe.result.item) {
        Add-ValidationError "Recipe $($recipeFile.Name) does not produce a registered block."
    }
}
if (($recipeIdentifiers | Select-Object -Unique).Count -ne $recipeIdentifiers.Count) {
    Add-ValidationError "Duplicate recipe identifiers found."
}

Add-Type -AssemblyName System.Drawing
foreach ($textureFile in @($textureFiles + $ctmTextureFiles)) {
    $image = [System.Drawing.Image]::FromFile($textureFile.FullName)
    try {
        if ($image.Width -ne 16 -or $image.Height -ne 16) {
            Add-ValidationError "Texture is not 16x16: $($textureFile.Name) ($($image.Width)x$($image.Height))"
        }
    } finally {
        $image.Dispose()
    }
}

$studio = Read-JsonFile (Join-Path $repoRoot "studio.json")
if ($null -eq $studio -or $studio.CodeEnable -ne $true) {
    Add-ValidationError "studio.json must enable ModSDK code for connected textures."
}

$scriptDirectory = Join-Path $behaviorPack "medievalGlassScripts"
foreach ($scriptName in @("__init__.py", "modMain.py", "server.py")) {
    if (-not (Test-Path -LiteralPath (Join-Path $scriptDirectory $scriptName))) {
        Add-ValidationError "Missing ModSDK script: $scriptName"
    }
}
$serverScriptPath = Join-Path $scriptDirectory "server.py"
if (Test-Path -LiteralPath $serverScriptPath) {
    $serverScript = Get-Content -Raw -LiteralPath $serverScriptPath
    foreach ($requiredToken in @(
        "EntityPlaceBlockAfterServerEvent",
        "BlockRemoveServerEvent",
        "BlockNeighborChangedServerEvent",
        "OnScriptTickServer",
        "def _on_server_tick(self, args=None)",
        "_on_block_placed",
        "_queued_updates",
        "GetBlockStates",
        "SetBlockStates",
        "EIGHTWAY_CTM_PAGE",
        "EIGHTWAY_CTM_SLOT",
        "MASK_TO_INDEX"
    )) {
        if ($serverScript -notmatch [regex]::Escape($requiredToken)) {
            Add-ValidationError "ModSDK server script is missing $requiredToken."
        }
    }
    foreach ($directionMapping in @(
        @{ Direction = "south"; Steps = "((-1, 0, 0), (1, 0, 0))" },
        @{ Direction = "north"; Steps = "((1, 0, 0), (-1, 0, 0))" },
        @{ Direction = "east"; Steps = "((0, 0, 1), (0, 0, -1))" },
        @{ Direction = "west"; Steps = "((0, 0, -1), (0, 0, 1))" }
    )) {
        $mappingPattern = "if direction == `"$($directionMapping.Direction)`":\s+return " + [regex]::Escape($directionMapping.Steps)
        if ($serverScript -notmatch $mappingPattern) {
            Add-ValidationError "Wrong CTM direction mapping for $($directionMapping.Direction)."
        }
    }
}

$geometryPath = Join-Path $resourcePack "models\blocks\medieval_glass_pane.geo.json"
if (-not (Test-Path -LiteralPath $geometryPath)) {
    Add-ValidationError "Missing shared pane geometry."
} else {
    $geometryDocument = Read-JsonFile $geometryPath
    $geometryBones = @($geometryDocument.'minecraft:geometry'[0].bones | ForEach-Object { $_.name })
    foreach ($requiredBone in @("pane_surface", "edge_top", "edge_right", "edge_bottom", "edge_left")) {
        if ($geometryBones -notcontains $requiredBone) {
            Add-ValidationError "Shared pane geometry is missing bone $requiredBone."
        }
    }
}

if ($errors.Count -gt 0) {
    $errors | ForEach-Object { Write-Error $_ }
    exit 1
}

Write-Output "Validation passed: $($jsonFiles.Count) pack JSON files, 45 blocks, 45 recipes, 45 loot tables, 1360 CTM states, and ModSDK connection scripts."

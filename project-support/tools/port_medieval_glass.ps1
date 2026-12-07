param(
    [Parameter(Mandatory = $true)]
    [string]$SourceRoot
)

$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent $PSScriptRoot
$behaviorPack = Join-Path $repoRoot "behavior_pack"
$resourcePack = Join-Path $repoRoot "resource_pack"
$namespace = "emomcemczhshjbl"
$upstreamResources = Join-Path $SourceRoot "common\src\main\resources"
$upstreamAssets = Join-Path $upstreamResources "assets\medievalglass"
$upstreamData = Join-Path $upstreamResources "data\medievalglass"

if (-not (Test-Path -LiteralPath (Join-Path $upstreamAssets "lang\en_us.json"))) {
    throw "SourceRoot is not the MedievalGlass 26.1 source tree: $SourceRoot"
}

$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
Add-Type -AssemblyName System.Drawing

function Write-TextFile {
    param([string]$Path, [string]$Content)

    $parent = Split-Path -Parent $Path
    if ($parent) {
        New-Item -ItemType Directory -Force -Path $parent | Out-Null
    }
    [System.IO.File]::WriteAllText($Path, $Content, $utf8NoBom)
}

function Write-JsonFile {
    param([string]$Path, [object]$Value)

    $json = $Value | ConvertTo-Json -Depth 100
    Write-TextFile -Path $Path -Content ($json + "`n")
}

function Convert-UpstreamId {
    param([string]$Identifier)

    if ($Identifier.StartsWith("medievalglass:")) {
        return $namespace + ":" + $Identifier.Substring("medievalglass:".Length)
    }
    return $Identifier
}

function Get-CtmTileIndex {
    param([string]$ModelName)

    if ($ModelName -match "_([1-4])$") {
        return [int]$Matches[1]
    }
    return 0
}

function New-VerticalCtmTextures {
    param(
        [string]$BlockId,
        [string]$AtlasPath,
        [string]$DestinationDirectory
    )

    $atlas = New-Object System.Drawing.Bitmap -ArgumentList $AtlasPath
    try {
        if ($atlas.Width -ne 16 -or $atlas.Height -ne 64) {
            throw "Expected a 16x64 vertical CTM atlas for $BlockId, found $($atlas.Width)x$($atlas.Height)."
        }
        foreach ($state in 0..3) {
            $output = New-Object System.Drawing.Bitmap -ArgumentList 16, 16
            try {
                foreach ($y in 0..15) {
                    foreach ($x in 0..15) {
                        $output.SetPixel($x, $y, $atlas.GetPixel($x, $state * 16 + $y))
                    }
                }
                $output.Save(
                    (Join-Path $DestinationDirectory "$($BlockId)_$state.png"),
                    [System.Drawing.Imaging.ImageFormat]::Png
                )
            } finally {
                $output.Dispose()
            }
        }
    } finally {
        $atlas.Dispose()
    }
}

function New-EightwayCtmTextures {
    param(
        [string]$BlockId,
        [string]$AtlasPath,
        [string]$BlockStatePath,
        [string]$DestinationDirectory
    )

    $blockState = Get-Content -Raw -LiteralPath $BlockStatePath | ConvertFrom-Json
    $atlas = New-Object System.Drawing.Bitmap -ArgumentList $AtlasPath
    try {
        if ($atlas.Width -ne 80 -or $atlas.Height -ne 16) {
            throw "Expected an 80x16 eight-way CTM atlas for $BlockId, found $($atlas.Width)x$($atlas.Height)."
        }

        foreach ($state in 0..46) {
            $stateText = [string]$state
            $northItems = @($blockState.multipart | Where-Object {
                [string]$_.when.eightway_position -eq $stateText -and [string]$_.when.north -eq "true"
            })
            $southItems = @($blockState.multipart | Where-Object {
                [string]$_.when.eightway_position -eq $stateText -and [string]$_.when.south -eq "true"
            })

            $northUp = @($northItems | Where-Object { $_.apply.model -match "_sideup(?:_[1-4])?$" })
            $northDown = @($northItems | Where-Object { $_.apply.model -match "_sidedown(?:_[1-4])?$" })
            $southUp = @($southItems | Where-Object { $_.apply.model -match "_sideup_alt(?:_[1-4])?$" })
            $southDown = @($southItems | Where-Object { $_.apply.model -match "_sidedown_alt(?:_[1-4])?$" })
            if ($northUp.Count -ne 1 -or $northDown.Count -ne 1 -or $southUp.Count -ne 1 -or $southDown.Count -ne 1) {
                throw "Could not resolve all four CTM model slices for $BlockId state $state."
            }

            $topLeftTile = Get-CtmTileIndex ([string]$northUp[0].apply.model)
            $bottomLeftTile = Get-CtmTileIndex ([string]$northDown[0].apply.model)
            $topRightTile = Get-CtmTileIndex ([string]$southUp[0].apply.model)
            $bottomRightTile = Get-CtmTileIndex ([string]$southDown[0].apply.model)

            $output = New-Object System.Drawing.Bitmap -ArgumentList 16, 16
            try {
                foreach ($y in 0..15) {
                    $leftTile = if ($y -lt 8) { $topLeftTile } else { $bottomLeftTile }
                    $rightTile = if ($y -lt 8) { $topRightTile } else { $bottomRightTile }
                    foreach ($x in 0..6) {
                        $output.SetPixel($x, $y, $atlas.GetPixel($leftTile * 16 + $x, $y))
                    }
                    foreach ($x in 7..8) {
                        $output.SetPixel($x, $y, $atlas.GetPixel($x, $y))
                    }
                    foreach ($x in 9..15) {
                        $output.SetPixel($x, $y, $atlas.GetPixel($rightTile * 16 + $x, $y))
                    }
                }
                $output.Save(
                    (Join-Path $DestinationDirectory "$($BlockId)_$state.png"),
                    [System.Drawing.Imaging.ImageFormat]::Png
                )
            } finally {
                $output.Dispose()
            }
        }
    } finally {
        $atlas.Dispose()
    }
}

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

# Reverse lookup of MedievalGlass' OptiFine CTM index table. The cardinal
# bits are top=1, right=4, bottom=16, and left=64.
$eightwayMasks = @(
    0, 4, 68, 64, 20, 80, 21, 84, 87, 93, 245, 215, 16, 28, 124, 112,
    5, 65, 69, 81, 213, 117, 125, 95, 17, 31, 255, 241, 29, 116, 23, 92,
    247, 223, 119, 221, 1, 7, 199, 193, 71, 209, 197, 113, 253, 127, 85
)

$regularPanes = @(
    "heart_leaded_glass_pane",
    "pickaxe_leaded_glass_pane",
    "rose_leaded_glass_pane",
    "emerald_leaded_glass_pane",
    "diamond_leaded_glass_pane",
    "apple_leaded_glass_pane"
)

$blockIds = @($verticalPanes + $eightwayPanes + $regularPanes)
if ($blockIds.Count -ne 45 -or ($blockIds | Select-Object -Unique).Count -ne 45) {
    throw "The MedievalGlass block registry must contain 45 unique block identifiers."
}

$chineseNames = @{
    leaded_glass_pane = "哥特式铅框玻璃窗"
    ring_leaded_glass_pane = "元素纹铅框玻璃窗"
    midland_leaded_glass_pane = "鲑鱼纹铅框玻璃窗"
    gufy_leaded_glass_pane = "皇家纹铅框玻璃窗"
    avalon_leaded_glass_pane = "风暴纹铅框玻璃窗"
    oakfield_leaded_glass_pane = "橡木纹铅框玻璃窗"
    crystal_leaded_glass_pane = "水晶纹铅框玻璃窗"
    coral_leaded_glass_pane = "珊瑚纹铅框玻璃窗"
    sunrise_leaded_glass_pane = "日出纹铅框玻璃窗"
    sacred_leaded_glass_pane = "圣徽纹铅框玻璃窗"
    imperial_leaded_glass_pane = "帝国纹铅框玻璃窗"
    white_leaded_glass_pane = "菱形铅框玻璃窗"
    light_gray_leaded_glass_pane = "圆纹铅框玻璃窗"
    gray_leaded_glass_pane = "方菱纹铅框玻璃窗"
    black_leaded_glass_pane = "长菱纹铅框玻璃窗"
    brown_leaded_glass_pane = "维多利亚式铅框玻璃窗"
    red_leaded_glass_pane = "红色铅框玻璃窗"
    orange_leaded_glass_pane = "橙色铅框玻璃窗"
    yellow_leaded_glass_pane = "黄色铅框玻璃窗"
    lime_leaded_glass_pane = "黄绿色铅框玻璃窗"
    green_leaded_glass_pane = "绿色铅框玻璃窗"
    cyan_leaded_glass_pane = "青色铅框玻璃窗"
    light_blue_leaded_glass_pane = "淡蓝色铅框玻璃窗"
    blue_leaded_glass_pane = "蓝色铅框玻璃窗"
    purple_leaded_glass_pane = "紫色铅框玻璃窗"
    magenta_leaded_glass_pane = "品红色铅框玻璃窗"
    pink_leaded_glass_pane = "粉红色铅框玻璃窗"
    spruce_framed_glass_pane = "云杉木框玻璃窗"
    oak_framed_glass_pane = "橡木框玻璃窗"
    birch_framed_glass_pane = "白桦木框玻璃窗"
    jungle_framed_glass_pane = "丛林木框玻璃窗"
    acacia_framed_glass_pane = "金合欢木框玻璃窗"
    dark_oak_framed_glass_pane = "深色橡木框玻璃窗"
    mangrove_framed_glass_pane = "红树木框玻璃窗"
    cherry_framed_glass_pane = "樱花木框玻璃窗"
    crimson_framed_glass_pane = "绯红木框玻璃窗"
    warped_framed_glass_pane = "诡异木框玻璃窗"
    bamboo_framed_glass_pane = "竹木框玻璃窗"
    pale_oak_framed_glass_pane = "苍白橡木框玻璃窗"
    heart_leaded_glass_pane = "心形铅框玻璃窗"
    pickaxe_leaded_glass_pane = "镐形铅框玻璃窗"
    rose_leaded_glass_pane = "玫瑰纹铅框玻璃窗"
    emerald_leaded_glass_pane = "绿宝石纹铅框玻璃窗"
    diamond_leaded_glass_pane = "钻石纹铅框玻璃窗"
    apple_leaded_glass_pane = "苹果纹铅框玻璃窗"
}

$englishLang = Get-Content -Raw (Join-Path $upstreamAssets "lang\en_us.json") | ConvertFrom-Json

$behaviorManifest = [ordered]@{
    format_version = 2
    header = [ordered]@{
        description = "Bedrock/NetEase port of MedievalGlass 1.1.3 by elwood612."
        min_engine_version = @(1, 21, 40)
        name = "Medieval Glass - Behavior"
        uuid = "15fc61f5-c5d9-43cb-a588-4dbb9c4b8b1d"
        version = @(1, 1, 3)
    }
    modules = @(
        [ordered]@{
            type = "data"
            uuid = "d3f1cc43-e204-4290-b323-3b6064a5bb12"
            version = @(1, 1, 3)
        }
    )
    dependencies = @(
        [ordered]@{
            uuid = "77989de3-874f-44f8-acd5-275cdb2c8a13"
            version = @(1, 1, 3)
        }
    )
}

$resourceManifest = [ordered]@{
    format_version = 2
    header = [ordered]@{
        description = "Textures by elwood612 (CC BY 4.0), adapted for Bedrock/NetEase."
        min_engine_version = @(1, 21, 40)
        name = "Medieval Glass - Resources"
        uuid = "77989de3-874f-44f8-acd5-275cdb2c8a13"
        version = @(1, 1, 3)
    }
    modules = @(
        [ordered]@{
            type = "resources"
            uuid = "808711ed-f206-4911-9eeb-1557c84be087"
            version = @(1, 1, 3)
        }
    )
}

Write-JsonFile -Path (Join-Path $behaviorPack "manifest.json") -Value $behaviorManifest
Write-JsonFile -Path (Join-Path $resourcePack "manifest.json") -Value $resourceManifest

Copy-Item -LiteralPath (Join-Path $upstreamResources "medievalglass.png") -Destination (Join-Path $behaviorPack "pack_icon.png") -Force
Copy-Item -LiteralPath (Join-Path $upstreamResources "medievalglass.png") -Destination (Join-Path $resourcePack "pack_icon.png") -Force

$geometry = [ordered]@{
    format_version = "1.21.0"
    "minecraft:geometry" = @(
        [ordered]@{
            description = [ordered]@{
                identifier = "geometry.$namespace.medieval_glass_pane"
                texture_width = 16
                texture_height = 16
                visible_bounds_width = 2.0
                visible_bounds_height = 2.0
                visible_bounds_offset = @(0, 0.5, 0)
            }
            bones = @(
                [ordered]@{
                    name = "pane_surface"
                    pivot = @(0, 8, 0)
                    cubes = @(
                        [ordered]@{
                            origin = @(-8, 0, -1)
                            size = @(16, 16, 2)
                            uv = [ordered]@{
                                north = [ordered]@{ uv = @(0, 0); uv_size = @(16, 16) }
                                south = [ordered]@{ uv = @(16, 0); uv_size = @(-16, 16) }
                            }
                        }
                    )
                },
                [ordered]@{
                    name = "edge_left"
                    pivot = @(0, 8, 0)
                    cubes = @(
                        [ordered]@{
                            origin = @(-8, 0, -1)
                            size = @(16, 16, 2)
                            uv = [ordered]@{
                                west = [ordered]@{ uv = @(9, 0); uv_size = @(-2, 16) }
                            }
                        }
                    )
                },
                [ordered]@{
                    name = "edge_right"
                    pivot = @(0, 8, 0)
                    cubes = @(
                        [ordered]@{
                            origin = @(-8, 0, -1)
                            size = @(16, 16, 2)
                            uv = [ordered]@{
                                east = [ordered]@{ uv = @(7, 0); uv_size = @(2, 16) }
                            }
                        }
                    )
                },
                [ordered]@{
                    name = "edge_top"
                    pivot = @(0, 8, 0)
                    cubes = @(
                        [ordered]@{
                            origin = @(-8, 0, -1)
                            size = @(16, 16, 2)
                            uv = [ordered]@{
                                up = [ordered]@{ uv = @(0, 7); uv_size = @(16, 2) }
                            }
                        }
                    )
                },
                [ordered]@{
                    name = "edge_bottom"
                    pivot = @(0, 8, 0)
                    cubes = @(
                        [ordered]@{
                            origin = @(-8, 0, -1)
                            size = @(16, 16, 2)
                            uv = [ordered]@{
                                down = [ordered]@{ uv = @(0, 9); uv_size = @(16, -2) }
                            }
                        }
                    )
                }
            )
        }
    )
}
Write-JsonFile -Path (Join-Path $resourcePack "models\blocks\medieval_glass_pane.geo.json") -Value $geometry

$terrainTexture = [ordered]@{
    resource_pack_name = "medieval_glass"
    texture_name = "atlas.terrain"
    texture_data = [ordered]@{}
}
$ctmTextureDirectory = Join-Path $resourcePack "textures\blocks\medieval_glass\ctm"
New-Item -ItemType Directory -Force -Path $ctmTextureDirectory | Out-Null
$blocksJson = [ordered]@{
    format_version = "1.21.40"
}

$enLines = New-Object System.Collections.Generic.List[string]
$zhLines = New-Object System.Collections.Generic.List[string]

foreach ($blockId in $blockIds) {
    $textureKey = "mg_" + $blockId
    $terrainTexture.texture_data[$textureKey] = [ordered]@{
        textures = "textures/blocks/medieval_glass/$blockId"
    }
    $blocksJson["$namespace`:$blockId"] = [ordered]@{
        sound = "glass"
    }

    $itemTexture = Join-Path $upstreamAssets "textures\item\$($blockId)_item.png"
    $blockTexture = Join-Path $upstreamAssets "textures\block\$blockId.png"
    $sourceTexture = if (Test-Path -LiteralPath $itemTexture) { $itemTexture } else { $blockTexture }
    if (-not (Test-Path -LiteralPath $sourceTexture)) {
        throw "No 16x16 source texture found for $blockId"
    }
    $textureDestination = Join-Path $resourcePack "textures\blocks\medieval_glass\$blockId.png"
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $textureDestination) | Out-Null
    Copy-Item -LiteralPath $sourceTexture -Destination $textureDestination -Force

    $ctmStateCount = if ($verticalPanes -contains $blockId) {
        4
    } elseif ($eightwayPanes -contains $blockId) {
        47
    } else {
        0
    }
    if ($ctmStateCount -gt 0) {
        foreach ($state in 0..($ctmStateCount - 1)) {
            $stateTextureKey = "mg_$($blockId)_ctm_$state"
            $terrainTexture.texture_data[$stateTextureKey] = [ordered]@{
                textures = "textures/blocks/medieval_glass/ctm/$($blockId)_$state"
            }
        }

        $atlasPath = Join-Path $upstreamAssets "textures\block\atlas\$($blockId)_atlas.png"
        if ($verticalPanes -contains $blockId) {
            New-VerticalCtmTextures -BlockId $blockId -AtlasPath $atlasPath -DestinationDirectory $ctmTextureDirectory
        } else {
            $blockStatePath = Join-Path $upstreamAssets "blockstates\$blockId.json"
            New-EightwayCtmTextures `
                -BlockId $blockId `
                -AtlasPath $atlasPath `
                -BlockStatePath $blockStatePath `
                -DestinationDirectory $ctmTextureDirectory
        }
    }

    $translationKey = "block.medievalglass.$blockId"
    $englishProperty = $englishLang.PSObject.Properties[$translationKey]
    if ($null -eq $englishProperty) {
        throw "Missing upstream English translation for $blockId"
    }
    $enLines.Add("tile.$namespace`:$blockId.name=$($englishProperty.Value)")
    $zhLines.Add("tile.$namespace`:$blockId.name=$($chineseNames[$blockId])")

    $description = [ordered]@{
        identifier = "$namespace`:$blockId"
        menu_category = [ordered]@{
            category = "construction"
            group = "itemGroup.name.glassPane"
        }
        traits = [ordered]@{
            "minecraft:placement_direction" = [ordered]@{
                enabled_states = @("minecraft:cardinal_direction")
            }
        }
    }
    if ($verticalPanes -contains $blockId) {
        $description.states = [ordered]@{
            "$namespace`:ctm_index" = @(0..3)
        }
    } elseif ($eightwayPanes -contains $blockId) {
        # NetEase 3.9 limits each state enum to 16 values.
        $description.states = [ordered]@{
            "$namespace`:ctm_page" = @(0..2)
            "$namespace`:ctm_slot" = @(0..15)
        }
    }

    $defaultTextureKey = if ($ctmStateCount -gt 0) { "mg_$($blockId)_ctm_0" } else { $textureKey }
    $permutations = @(
        [ordered]@{
            condition = "q.block_state('minecraft:cardinal_direction') == 'south'"
            components = [ordered]@{
                "minecraft:transformation" = [ordered]@{ rotation = @(0, 0, 0) }
            }
        },
        [ordered]@{
            condition = "q.block_state('minecraft:cardinal_direction') == 'north'"
            components = [ordered]@{
                "minecraft:transformation" = [ordered]@{ rotation = @(0, 180, 0) }
            }
        },
        [ordered]@{
            condition = "q.block_state('minecraft:cardinal_direction') == 'west'"
            components = [ordered]@{
                "minecraft:transformation" = [ordered]@{ rotation = @(0, 270, 0) }
            }
        },
        [ordered]@{
            condition = "q.block_state('minecraft:cardinal_direction') == 'east'"
            components = [ordered]@{
                "minecraft:transformation" = [ordered]@{ rotation = @(0, 90, 0) }
            }
        }
    )
    if ($ctmStateCount -gt 0) {
        foreach ($state in 0..($ctmStateCount - 1)) {
            $stateCondition = if ($verticalPanes -contains $blockId) {
                "q.block_state('$namespace`:ctm_index') == $state"
            } else {
                $page = [int][Math]::Floor($state / 16)
                $slot = $state % 16
                "q.block_state('$namespace`:ctm_page') == $page && q.block_state('$namespace`:ctm_slot') == $slot"
            }
            $edgeVisibility = if ($verticalPanes -contains $blockId) {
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
            $permutations += [ordered]@{
                condition = $stateCondition
                components = [ordered]@{
                    "minecraft:geometry" = [ordered]@{
                        identifier = "geometry.$namespace.medieval_glass_pane"
                        bone_visibility = $edgeVisibility
                    }
                    "minecraft:material_instances" = [ordered]@{
                        "*" = [ordered]@{
                            texture = "mg_$($blockId)_ctm_$state"
                            render_method = "blend"
                            face_dimming = $false
                            ambient_occlusion = $false
                        }
                    }
                }
            }
        }
    }

    $blockDefinition = [ordered]@{
        format_version = "1.21.40"
        "minecraft:block" = [ordered]@{
            description = $description
            components = [ordered]@{
                "minecraft:geometry" = "geometry.$namespace.medieval_glass_pane"
                "minecraft:material_instances" = [ordered]@{
                    "*" = [ordered]@{
                        texture = $defaultTextureKey
                        render_method = "blend"
                        face_dimming = $false
                        ambient_occlusion = $false
                    }
                }
                "minecraft:collision_box" = [ordered]@{
                    origin = @(-8, 0, -1)
                    size = @(16, 16, 2)
                }
                "minecraft:selection_box" = [ordered]@{
                    origin = @(-8, 0, -1)
                    size = @(16, 16, 2)
                }
                "minecraft:destructible_by_mining" = [ordered]@{
                    seconds_to_destroy = 0.6
                }
                "minecraft:destructible_by_explosion" = [ordered]@{
                    explosion_resistance = 0.3
                }
                "minecraft:light_dampening" = 0
                "minecraft:friction" = 0.6
                "minecraft:loot" = "loot_tables/blocks/$blockId.json"
            }
            permutations = $permutations
        }
    }
    if ($ctmStateCount -gt 0) {
        $blockDefinition.'minecraft:block'.components["netease:listen_block_remove"] = [ordered]@{
            value = $true
        }
        $blockDefinition.'minecraft:block'.components["netease:neighborchanged_sendto_script"] = [ordered]@{
            value = $true
        }
    }
    Write-JsonFile -Path (Join-Path $behaviorPack "blocks\$blockId.json") -Value $blockDefinition

    $lootTable = [ordered]@{
        pools = @(
            [ordered]@{
                rolls = 1
                entries = @(
                    [ordered]@{
                        type = "item"
                        name = "$namespace`:$blockId"
                        weight = 1
                    }
                )
            }
        )
    }
    Write-JsonFile -Path (Join-Path $behaviorPack "loot_tables\blocks\$blockId.json") -Value $lootTable
}

Write-JsonFile -Path (Join-Path $resourcePack "textures\terrain_texture.json") -Value $terrainTexture
Write-JsonFile -Path (Join-Path $resourcePack "blocks.json") -Value $blocksJson
Write-JsonFile -Path (Join-Path $resourcePack "texts\languages.json") -Value @("en_US", "zh_CN")
Write-TextFile -Path (Join-Path $resourcePack "texts\en_US.lang") -Content (($enLines -join "`n") + "`n")
Write-TextFile -Path (Join-Path $resourcePack "texts\zh_CN.lang") -Content (($zhLines -join "`n") + "`n")

$recipeFiles = Get-ChildItem -LiteralPath (Join-Path $upstreamData "recipe") -Filter "*.json" -File
foreach ($recipeFile in $recipeFiles) {
    if ($blockIds -notcontains $recipeFile.BaseName) {
        continue
    }

    $sourceRecipe = Get-Content -Raw $recipeFile.FullName | ConvertFrom-Json
    $recipeId = "$namespace`:$($recipeFile.BaseName)"
    $resultCount = if ($null -eq $sourceRecipe.result.count) { 1 } else { [int]$sourceRecipe.result.count }
    $result = [ordered]@{
        item = Convert-UpstreamId ([string]$sourceRecipe.result.id)
        count = $resultCount
    }

    if ($sourceRecipe.type -eq "minecraft:crafting_shaped") {
        $key = [ordered]@{}
        $unlock = @()
        $unlockIds = New-Object System.Collections.Generic.HashSet[string]
        foreach ($property in $sourceRecipe.key.PSObject.Properties) {
            $ingredientId = if ($property.Value -is [string]) {
                [string]$property.Value
            } else {
                [string]$property.Value.item
            }
            $convertedIngredientId = Convert-UpstreamId $ingredientId
            $key[$property.Name] = [ordered]@{ item = $convertedIngredientId }
            if ($unlockIds.Add($convertedIngredientId)) {
                $unlock += [ordered]@{ item = $convertedIngredientId }
            }
        }
        $recipeBody = [ordered]@{
            description = [ordered]@{ identifier = $recipeId }
            tags = @("crafting_table")
            group = [string]$sourceRecipe.group
            unlock = $unlock
            pattern = @($sourceRecipe.pattern)
            key = $key
            result = $result
        }
        $recipeDocument = [ordered]@{
            format_version = "1.20.10"
            "minecraft:recipe_shaped" = $recipeBody
        }
    } elseif ($sourceRecipe.type -eq "minecraft:crafting_shapeless") {
        $ingredients = @()
        $unlock = @()
        $unlockIds = New-Object System.Collections.Generic.HashSet[string]
        foreach ($ingredient in $sourceRecipe.ingredients) {
            $ingredientId = if ($ingredient -is [string]) {
                [string]$ingredient
            } else {
                [string]$ingredient.item
            }
            $convertedIngredientId = Convert-UpstreamId $ingredientId
            $ingredients += [ordered]@{ item = $convertedIngredientId }
            if ($unlockIds.Add($convertedIngredientId)) {
                $unlock += [ordered]@{ item = $convertedIngredientId }
            }
        }
        $recipeBody = [ordered]@{
            description = [ordered]@{ identifier = $recipeId }
            tags = @("crafting_table")
            group = [string]$sourceRecipe.group
            unlock = $unlock
            ingredients = $ingredients
            result = $result
        }
        $recipeDocument = [ordered]@{
            format_version = "1.20.10"
            "minecraft:recipe_shapeless" = $recipeBody
        }
    } else {
        throw "Unsupported recipe type $($sourceRecipe.type) in $($recipeFile.Name)"
    }

    Write-JsonFile -Path (Join-Path $behaviorPack "recipes\$($recipeFile.Name)") -Value $recipeDocument
}

$generatedRecipeCount = (Get-ChildItem -LiteralPath (Join-Path $behaviorPack "recipes") -Filter "*.json" -File).Count
if ($generatedRecipeCount -ne 45) {
    throw "Expected 45 converted recipes, generated $generatedRecipeCount."
}

$licenseDirectory = Join-Path $repoRoot "LICENSES"
New-Item -ItemType Directory -Force -Path $licenseDirectory | Out-Null
Copy-Item -LiteralPath (Join-Path $SourceRoot "LICENSE") -Destination (Join-Path $licenseDirectory "MedievalGlass-MIT.txt") -Force
Copy-Item -LiteralPath (Join-Path $SourceRoot "LICENSE_ASSETS") -Destination (Join-Path $licenseDirectory "MedievalGlass-CC-BY-4.0.txt") -Force

Write-Output "Generated $($blockIds.Count) blocks, $generatedRecipeCount recipes, $($blockIds.Count) loot tables, 1360 CTM state textures, and localized resources."

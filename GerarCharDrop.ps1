param(
    [string]$CharGameDropPath = "CharGameDrop.lua",
    [string]$ItemNameFolder = (Join-Path $PSScriptRoot "Itemname")
)

$ErrorActionPreference = "Stop"

$knownCharTypes = @{
    "rey" = 20
    "decane" = 21
}

function Read-TextFile {
    param([string]$Path)

    $bytes = [System.IO.File]::ReadAllBytes($Path)
    $encoding = $null
    $bomLength = 0

    if ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) {
        $encoding = New-Object System.Text.UTF8Encoding($true)
        $bomLength = 3
    } else {
        $strictUtf8 = New-Object System.Text.UTF8Encoding($false, $true)
        try {
            [void]$strictUtf8.GetString($bytes)
            $encoding = New-Object System.Text.UTF8Encoding($false)
        } catch {
            $encoding = [System.Text.Encoding]::Default
        }
    }

    return [pscustomobject]@{
        Text = $encoding.GetString($bytes, $bomLength, $bytes.Length - $bomLength)
        Encoding = $encoding
    }
}

function Load-ItemNames {
    param([string]$Path)

    $file = Read-TextFile -Path $Path
    $idToName = @{}
    $nameToIds = @{}
    $keyToIds = @{}

    foreach ($line in ($file.Text -split "\r?\n")) {
        if ($line -match "^\s*(\d+)\s+(.+?)\s*$") {
            $id = [int]$matches[1]
            $name = $matches[2].Trim()
            $idToName[$id] = $name

            if (-not $nameToIds.ContainsKey($name)) {
                $nameToIds[$name] = New-Object System.Collections.Generic.List[int]
            }
            $nameToIds[$name].Add($id)

            $key = Get-ItemKey -Name $name
            if ($key -ne "") {
                if (-not $keyToIds.ContainsKey($key)) {
                    $keyToIds[$key] = New-Object System.Collections.Generic.List[int]
                }
                $keyToIds[$key].Add($id)
            }
        }
    }

    return [pscustomobject]@{
        IdToName = $idToName
        NameToIds = $nameToIds
        KeyToIds = $keyToIds
    }
}

function Normalize-Name {
    param([string]$Name)

    $text = $Name.ToLowerInvariant().Normalize([System.Text.NormalizationForm]::FormD)
    $builder = New-Object System.Text.StringBuilder
    foreach ($ch in $text.ToCharArray()) {
        $category = [System.Globalization.CharUnicodeInfo]::GetUnicodeCategory($ch)
        if ($category -ne [System.Globalization.UnicodeCategory]::NonSpacingMark) {
            [void]$builder.Append($ch)
        }
    }

    return ($builder.ToString().Normalize([System.Text.NormalizationForm]::FormC) -replace "\s+", " ").Trim()
}

function Normalize-ItemSuffix {
    param([string]$Suffix)

    $text = Normalize-Name -Name $Suffix
    $text = $text -replace "\bdas\b", "da"
    $text = $text -replace "\bdos\b", "do"
    $text = $text -replace "\bnas\b", "na"
    $text = $text -replace "\bnos\b", "no"
    $text = $text -replace "\bpelas\b", "pela"
    $text = $text -replace "\bpelos\b", "pelo"

    $keepPlural = @{
        "mas" = $true
    }

    $words = New-Object System.Collections.Generic.List[string]
    foreach ($word in ($text -split "\s+")) {
        if ($word -match "^(da|de|do|na|no|pela|pelo|ao|a|o|e)$") {
            $words.Add($word)
        } elseif ($keepPlural.ContainsKey($word)) {
            $words.Add($word)
        } elseif ($word -match "ais$" -and $word.Length -gt 4) {
            $words.Add($word.Substring(0, $word.Length - 3) + "al")
        } elseif ($word -match "eis$" -and $word.Length -gt 4) {
            $words.Add($word.Substring(0, $word.Length - 3) + "el")
        } elseif ($word.EndsWith("s") -and $word.Length -gt 3) {
            $singular = $word.Substring(0, $word.Length - 1)
            if ($singular.Length -gt 4 -and ($singular.EndsWith("a") -or $singular.EndsWith("o"))) {
                $singular = $singular.Substring(0, $singular.Length - 1)
            }
            $words.Add($singular)
        } else {
            if ($word.Length -gt 4 -and ($word.EndsWith("a") -or $word.EndsWith("o"))) {
                $words.Add($word.Substring(0, $word.Length - 1))
            } else {
                $words.Add($word)
            }
        }
    }

    return ($words -join " ").Trim()
}

function Get-ItemKey {
    param([string]$Name)

    $name = Normalize-Name -Name $Name
    $rules = @(
        @{ Piece = "package"; Pattern = "^(pacotes?|conjuntos?|caixas?)\s+(.+)$" },
        @{ Piece = "weapon"; Pattern = "^(endless|olho malefico|muramasa|chave(?:\s+visual)?\s+dos\s+ceus|esmagador ardente|tece-sonhos)\s+(.+)$" },
        @{ Piece = "gloves"; Pattern = "^(luvas?|punhos)\s+(.+)$" },
        @{ Piece = "boots"; Pattern = "^(botas|sapatos)\s+(.+)$" },
        @{ Piece = "pants"; Pattern = "^(calcas?|grevas?)\s+(.+)$" },
        @{ Piece = "chest"; Pattern = "^(cotas?|couracas?|armaduras?)\s+(.+)$" },
        @{ Piece = "helm"; Pattern = "^(elmo|capacete)\s+(.+)$" },
        @{ Piece = "cloak"; Pattern = "^(capa|manto)\s+(.+)$" }
    )

    foreach ($rule in $rules) {
        if ($name -match $rule.Pattern) {
            $suffix = Normalize-ItemSuffix -Suffix $matches[2]
            return "$($rule.Piece)|$suffix"
        }
    }

    return ""
}

function Find-BlockEnd {
    param(
        [string]$Text,
        [int]$Start
    )

    $depth = 0
    for ($i = $Start; $i -lt $Text.Length; $i++) {
        $ch = $Text[$i]
        if ($ch -eq "{") {
            $depth++
        } elseif ($ch -eq "}") {
            $depth--
            if ($depth -eq 0) {
                $end = $i + 1
                if ($end -lt $Text.Length -and $Text[$end] -eq ",") {
                    $end++
                }
                if ($end + 1 -lt $Text.Length -and $Text.Substring($end, 2) -eq "`r`n") {
                    $end += 2
                } elseif ($end -lt $Text.Length -and ($Text[$end] -eq "`n" -or $Text[$end] -eq "`r")) {
                    $end++
                }
                return $end
            }
        }
    }

    throw "Nao consegui encontrar o fim de um bloco iniciado em $Start."
}

function Get-CharBlocks {
    param(
        [string]$Text,
        [int]$CharType
    )

    $blocks = New-Object System.Collections.Generic.List[object]
    $pattern = "CharType\s*=\s*$CharType\s*,"
    foreach ($match in [regex]::Matches($Text, $pattern)) {
        $start = $Text.LastIndexOf("{", $match.Index)
        if ($start -lt 0) {
            continue
        }

        $end = Find-BlockEnd -Text $Text -Start $start
        $blocks.Add([pscustomobject]@{
            Start = $start
            End = $end
            Text = $Text.Substring($start, $end - $start)
        })
    }
    return $blocks
}

function Convert-DropBlock {
    param(
        [string]$BlockText,
        [int]$SourceCharType,
        [int]$TargetCharType,
        [hashtable]$SourceIdToName,
        [hashtable]$TargetNameToIds,
        [hashtable]$TargetKeyToIds,
        [hashtable]$TargetIdToName,
        [System.Collections.IDictionary]$Stats
    )

    $typeRegex = [regex]"CharType\s*=\s*$SourceCharType\s*,"
    $converted = $typeRegex.Replace($BlockText, "CharType = $TargetCharType,", 1)

    $itemRegex = [regex]"(?m)^(?<indent>\s*)\{(?<body>[^\r\n]*?ItemID\s*=\s*)(?<id>\d+)(?<tail>[^\r\n]*)(?<nl>\r?\n?)"
    $converted = $itemRegex.Replace($converted, {
        param($m)

        $oldId = [int]$m.Groups["id"].Value
        if (-not $SourceIdToName.ContainsKey($oldId)) {
            $Stats["SourceIdMissing"]++
            $Stats["Logs"].Add("! ID $oldId nao existe no itemname da origem. Mantido por seguranca no chartype $TargetCharType.")
            return $m.Value
        }

        $name = $SourceIdToName[$oldId]
        $targetIds = $null
        $matchMode = "nome"

        if ($TargetNameToIds.ContainsKey($name) -and $TargetNameToIds[$name].Count -gt 0) {
            $targetIds = $TargetNameToIds[$name]
        } else {
            $key = Get-ItemKey -Name $name
            if ($key -ne "" -and $TargetKeyToIds.ContainsKey($key) -and $TargetKeyToIds[$key].Count -gt 0) {
                $targetIds = $TargetKeyToIds[$key]
                $matchMode = "indice $key"
            }
        }

        if ($null -eq $targetIds -or $targetIds.Count -eq 0) {
            $Stats["TargetNameMissing"]++
            $Stats["TargetItemsSkipped"]++
            $Stats["Logs"].Add("- Ignorado $oldId $name no chartype $TargetCharType porque nao achei equivalente no itemname destino.")
            return ""
        }

        if ($targetIds.Count -gt 1) {
            $Stats["TargetNameDuplicated"]++
        }

        $newId = $targetIds[0]
        $targetName = if ($TargetIdToName.ContainsKey($newId)) { $TargetIdToName[$newId] } else { $name }
        $Stats["Logs"].Add("+ Adicionado $newId $targetName para o chartype $TargetCharType. Origem: $oldId $name. Modo: $matchMode.")
        if ($newId -ne $oldId) {
            $Stats["ItemIdsChanged"]++
        }
        return "$($m.Groups["indent"].Value){$($m.Groups["body"].Value)$newId$($m.Groups["tail"].Value)$($m.Groups["nl"].Value)"
    })

    return $converted
}

function Read-RequiredValue {
    param(
        [string]$Prompt,
        [string]$DefaultValue = ""
    )

    if ($DefaultValue -ne "") {
        $value = Read-Host "$Prompt [$DefaultValue]"
        if ([string]::IsNullOrWhiteSpace($value)) {
            return $DefaultValue
        }
        return $value.Trim()
    }

    do {
        $value = Read-Host $Prompt
    } while ([string]::IsNullOrWhiteSpace($value))

    return $value.Trim()
}

function Get-ItemNamePath {
    param(
        [string]$Folder,
        [string]$CharName
    )

    $direct = Join-Path $Folder "ItemName_$CharName.txt"
    if (Test-Path $direct) {
        return $direct
    }

    $matches = Get-ChildItem -Path $Folder -Filter "ItemName_*.txt" |
        Where-Object { $_.BaseName -replace "^ItemName_", "" -ieq $CharName }

    if ($matches.Count -gt 0) {
        return $matches[0].FullName
    }

    throw "Nao achei ItemName_$CharName.txt em $Folder."
}

function Read-CharType {
    param(
        [string]$Prompt,
        [string]$CharName
    )

    $default = ""
    $key = $CharName.ToLowerInvariant()
    if ($knownCharTypes.ContainsKey($key)) {
        $default = [string]$knownCharTypes[$key]
    }

    while ($true) {
        $value = Read-RequiredValue -Prompt $Prompt -DefaultValue $default
        $parsed = 0
        if ([int]::TryParse($value, [ref]$parsed)) {
            return $parsed
        }
        Write-Host "Digite um numero de CharType valido."
    }
}

function Write-Step {
    param([string]$Message)

    Write-Host ("[{0}] {1}" -f (Get-Date -Format "HH:mm:ss"), $Message)
}

Write-Host ""
Write-Host "=== Gerador de CharGameDrop por nome de item ==="
Write-Host "SnowDEV"
Write-Host ""

$sourceChar = Read-RequiredValue -Prompt "Personagem origem (ex: rey)" -DefaultValue "rey"
$sourceType = Read-CharType -Prompt "CharType origem" -CharName $sourceChar
$targetChar = Read-RequiredValue -Prompt "Personagem destino (ex: decane)" -DefaultValue "decane"
$targetType = Read-CharType -Prompt "CharType destino" -CharName $targetChar

$sourceItemPath = Get-ItemNamePath -Folder $ItemNameFolder -CharName $sourceChar
$targetItemPath = Get-ItemNamePath -Folder $ItemNameFolder -CharName $targetChar

Write-Host ""
Write-Host "Origem : $sourceItemPath (CharType $sourceType)"
Write-Host "Destino: $targetItemPath (CharType $targetType)"
Write-Host "Lua    : $CharGameDropPath"
Write-Host ""

$confirm = Read-Host "Criar/atualizar CharType $targetType a partir do CharType $sourceType? (S/N)"
if ($confirm -notmatch "^[sS]") {
    Write-Host "Cancelado."
    exit 0
}

Write-Host ""
Write-Step "Lendo nomes da origem..."
$sourceNames = Load-ItemNames -Path $sourceItemPath
Write-Step "Origem carregada: $($sourceNames.IdToName.Count) IDs."

Write-Step "Lendo nomes do destino..."
$targetNames = Load-ItemNames -Path $targetItemPath
Write-Step "Destino carregado: $($targetNames.IdToName.Count) IDs."

Write-Step "Lendo CharGameDrop.lua..."
$luaFile = Read-TextFile -Path $CharGameDropPath
$text = $luaFile.Text
Write-Step "Lua carregado: $([math]::Round($text.Length / 1MB, 2)) MB em memoria."

Write-Step "Procurando blocos CharType $sourceType..."
$sourceBlocks = @(Get-CharBlocks -Text $text -CharType $sourceType)
if ($sourceBlocks.Count -eq 0) {
    throw "Nao achei nenhum bloco CharType = $sourceType no $CharGameDropPath."
}
Write-Step "Blocos origem encontrados: $($sourceBlocks.Count)."

Write-Step "Procurando blocos CharType $targetType existentes..."
$targetBlocks = @(Get-CharBlocks -Text $text -CharType $targetType)
Write-Step "Blocos destino existentes encontrados: $($targetBlocks.Count)."

Write-Step "Relacionando origem com destino..."
$targetBySourceIndex = @{}
for ($i = 0; $i -lt $sourceBlocks.Count; $i++) {
    $source = $sourceBlocks[$i]
    $nextSourceStart = if ($i + 1 -lt $sourceBlocks.Count) { $sourceBlocks[$i + 1].Start } else { $text.Length }
    $nearTarget = $targetBlocks |
        Where-Object { $_.Start -gt $source.Start -and $_.Start -lt $nextSourceStart } |
        Select-Object -First 1
    if ($nearTarget) {
        $targetBySourceIndex[$i] = $nearTarget
    }
}

$stats = [ordered]@{
    BlocksSource = $sourceBlocks.Count
    BlocksReplaced = 0
    BlocksInserted = 0
    ItemIdsChanged = 0
    SourceIdMissing = 0
    TargetNameMissing = 0
    TargetNameDuplicated = 0
    TargetItemsSkipped = 0
    Logs = New-Object System.Collections.Generic.List[string]
}

$edits = New-Object System.Collections.Generic.List[object]
for ($i = 0; $i -lt $sourceBlocks.Count; $i++) {
    if (($i + 1) -eq 1 -or ($i + 1) % 100 -eq 0 -or ($i + 1) -eq $sourceBlocks.Count) {
        Write-Step "Convertendo bloco $($i + 1) de $($sourceBlocks.Count)..."
    }

    $source = $sourceBlocks[$i]
    $newBlock = Convert-DropBlock `
        -BlockText $source.Text `
        -SourceCharType $sourceType `
        -TargetCharType $targetType `
        -SourceIdToName $sourceNames.IdToName `
        -TargetNameToIds $targetNames.NameToIds `
        -TargetKeyToIds $targetNames.KeyToIds `
        -TargetIdToName $targetNames.IdToName `
        -Stats $stats

    if ($targetBySourceIndex.ContainsKey($i)) {
        $target = $targetBySourceIndex[$i]
        $edits.Add([pscustomobject]@{
            Start = $target.Start
            End = $target.End
            Text = $newBlock
        })
        $stats.BlocksReplaced++
    } else {
        $edits.Add([pscustomobject]@{
            Start = $source.End
            End = $source.End
            Text = $newBlock
        })
        $stats.BlocksInserted++
    }
}

Write-Step "Aplicando $($edits.Count) alteracoes no texto..."
foreach ($edit in ($edits | Sort-Object Start -Descending)) {
    $before = $text.Substring(0, $edit.Start)
    $after = $text.Substring($edit.End)
    $text = $before + $edit.Text + $after
}

$backupPath = "$CharGameDropPath.bak_$(Get-Date -Format yyyyMMdd_HHmmss)"
$logPath = "GerarCharDrop_$(Get-Date -Format yyyyMMdd_HHmmss).log"
Write-Step "Criando backup..."
Copy-Item -Path $CharGameDropPath -Destination $backupPath

Write-Step "Salvando CharGameDrop.lua atualizado..."
[System.IO.File]::WriteAllText((Resolve-Path $CharGameDropPath), $text, $luaFile.Encoding)

Write-Step "Salvando log dos itens adicionados..."
[System.IO.File]::WriteAllLines((Join-Path (Get-Location) $logPath), [string[]]$stats.Logs, [System.Text.Encoding]::UTF8)

Write-Host ""
Write-Host "Concluido."
Write-Host "Backup criado: $backupPath"
Write-Host "Log criado   : $logPath"
Write-Host "Blocos origem encontrados : $($stats.BlocksSource)"
Write-Host "Blocos destino substituidos: $($stats.BlocksReplaced)"
Write-Host "Blocos destino inseridos   : $($stats.BlocksInserted)"
Write-Host "ItemIDs alterados          : $($stats.ItemIdsChanged)"
Write-Host "IDs sem nome na origem     : $($stats.SourceIdMissing)"
Write-Host "Nomes sem ID no destino    : $($stats.TargetNameMissing)"
Write-Host "Itens ignorados sem destino: $($stats.TargetItemsSkipped)"
Write-Host "Nomes duplicados no destino: $($stats.TargetNameDuplicated)"
Write-Host ""
Write-Host "Primeiros itens adicionados:"
foreach ($line in ($stats.Logs | Select-Object -First 20)) {
    Write-Host $line
}
if ($stats.Logs.Count -gt 20) {
    Write-Host "... veja o restante em $logPath"
}
Write-Host ""
Read-Host "Pressione ENTER para sair"

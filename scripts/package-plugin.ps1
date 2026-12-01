param(
  [switch]$Verify,
  [string]$ReleaseTag = 'plugins-v1.2'
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$repository = Split-Path -Parent $PSScriptRoot
$pluginDirectory = Join-Path $repository 'examples/plugin-formatting-toolbar'
$manifestPath = Join-Path $pluginDirectory 'manifest.json'
$sourcePath = Join-Path $pluginDirectory 'plugin.js'
$manifest = [System.IO.File]::ReadAllText($manifestPath, [System.Text.Encoding]::UTF8) | ConvertFrom-Json

if ($manifest.schemaVersion -ne 1 -or $manifest.kind -ne 'command' -or
    $manifest.entry -ne 'plugin.js' -or $manifest.id -ne 'org.klucen.formatting-toolbar' -or
    $manifest.version -notmatch '^\d+\.\d+\.\d+$') {
  throw 'Formatting toolbar manifest is not a supported command plugin.'
}

$allowedActions = @(
  'format.bold', 'format.italic', 'format.underline', 'format.strike',
  'format.highlight', 'format.inline-code', 'format.link'
)
if ($manifest.formattingToolbar.Count -eq 0 -or
    @($manifest.formattingToolbar | Where-Object { $_ -notin $allowedActions }).Count -gt 0 -or
    @($manifest.formattingToolbar | Select-Object -Unique).Count -ne $manifest.formattingToolbar.Count -or
    $manifest.permissions.Count -ne 0) {
  throw 'Formatting toolbar contains unsupported actions, duplicates, or permissions.'
}

$filename = 'formatting-toolbar-' + $manifest.version + '.edplugin'
$archivePath = Join-Path (Join-Path $repository 'dist') $filename
$catalogPath = Join-Path $repository 'catalog.json'
$catalog = [System.IO.File]::ReadAllText($catalogPath, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
$catalogEntry = @($catalog.plugins | Where-Object id -eq $manifest.id)
$description = '选中文字后显示正文格式工具栏，提供粗体、斜体、下划线、删除线、==高亮==、行内代码和链接。'

function Get-PluginCrc32([byte[]]$Bytes) {
  [uint64]$crc = 4294967295
  [uint64]$polynomial = 3988292384
  foreach ($byte in $Bytes) {
    $crc = $crc -bxor [uint64]$byte
    for ($bit = 0; $bit -lt 8; $bit++) {
      if (($crc -band 1) -ne 0) {
        $crc = ($crc -shr 1) -bxor $polynomial
      } else {
        $crc = $crc -shr 1
      }
    }
  }
  return [uint32]($crc -bxor [uint64]4294967295)
}

function Write-PluginArchive([string]$Path, [string[]]$SourceFiles) {
  $date = [uint16]0x5021
  $centralEntries = @()
  $stream = [System.IO.File]::Open($Path, [System.IO.FileMode]::Create, [System.IO.FileAccess]::Write)
  $writer = [System.IO.BinaryWriter]::new($stream, [System.Text.Encoding]::UTF8, $true)
  try {
    foreach ($fileName in $SourceFiles) {
      $contents = [System.IO.File]::ReadAllBytes((Join-Path $pluginDirectory $fileName))
      $name = [System.Text.Encoding]::UTF8.GetBytes($fileName)
      $crc = Get-PluginCrc32 $contents
      $offset = [uint32]$stream.Position

      $writer.Write([uint32]0x04034b50)
      $writer.Write([uint16]20)
      $writer.Write([uint16]0x0800)
      $writer.Write([uint16]0)
      $writer.Write([uint16]0)
      $writer.Write($date)
      $writer.Write($crc)
      $writer.Write([uint32]$contents.Length)
      $writer.Write([uint32]$contents.Length)
      $writer.Write([uint16]$name.Length)
      $writer.Write([uint16]0)
      $writer.Write($name)
      $writer.Write($contents)

      $centralEntries += [pscustomobject]@{ Name = $name; Crc = $crc; Size = [uint32]$contents.Length; Offset = $offset }
    }

    $centralOffset = [uint32]$stream.Position
    foreach ($entry in $centralEntries) {
      $writer.Write([uint32]0x02014b50)
      $writer.Write([uint16]20)
      $writer.Write([uint16]20)
      $writer.Write([uint16]0x0800)
      $writer.Write([uint16]0)
      $writer.Write([uint16]0)
      $writer.Write($date)
      $writer.Write($entry.Crc)
      $writer.Write($entry.Size)
      $writer.Write($entry.Size)
      $writer.Write([uint16]$entry.Name.Length)
      $writer.Write([uint16]0)
      $writer.Write([uint16]0)
      $writer.Write([uint16]0)
      $writer.Write([uint16]0)
      $writer.Write([uint32]0)
      $writer.Write($entry.Offset)
      $writer.Write($entry.Name)
    }

    $centralSize = [uint32]($stream.Position - $centralOffset)
    $writer.Write([uint32]0x06054b50)
    $writer.Write([uint16]0)
    $writer.Write([uint16]0)
    $writer.Write([uint16]$centralEntries.Count)
    $writer.Write([uint16]$centralEntries.Count)
    $writer.Write($centralSize)
    $writer.Write($centralOffset)
    $writer.Write([uint16]0)
  } finally {
    $writer.Dispose()
    $stream.Dispose()
  }
}

if ($Verify) {
  if ($catalogEntry.Count -ne 1 -or $catalogEntry[0].version -ne $manifest.version -or
      $catalogEntry[0].tag -ne $ReleaseTag -or $catalogEntry[0].filename -ne $filename -or
      $catalogEntry[0].description -ne $description -or $catalogEntry[0].kind -ne $manifest.kind -or
      -not (Test-Path -LiteralPath $archivePath -PathType Leaf)) {
    throw 'The formatting toolbar package and catalog entry do not match.'
  }

  $hash = (Get-FileHash -LiteralPath $archivePath -Algorithm SHA256).Hash.ToLowerInvariant()
  if ($hash -ne $catalogEntry[0].sha256) {
    throw 'The formatting toolbar package SHA-256 does not match catalog.json.'
  }

  $archive = [System.IO.Compression.ZipFile]::OpenRead($archivePath)
  try {
    $entryNames = @($archive.Entries | ForEach-Object FullName | Sort-Object)
    if ($entryNames.Count -ne 2 -or $entryNames[0] -ne 'manifest.json' -or $entryNames[1] -ne 'plugin.js') {
      throw 'The formatting toolbar package must contain only manifest.json and plugin.js.'
    }

    $stream = $archive.GetEntry('manifest.json').Open()
    try {
      $reader = [System.IO.StreamReader]::new($stream, [System.Text.Encoding]::UTF8, $true)
      try {
        $packedManifest = $reader.ReadToEnd() | ConvertFrom-Json
      } finally {
        $reader.Dispose()
      }
    } finally {
      $stream.Dispose()
    }

    if (($packedManifest | ConvertTo-Json -Depth 20 -Compress) -cne
        ($manifest | ConvertTo-Json -Depth 20 -Compress)) {
      throw 'The packed manifest does not match the example source.'
    }

    $stream = $archive.GetEntry('plugin.js').Open()
    try {
      $reader = [System.IO.StreamReader]::new($stream, [System.Text.Encoding]::UTF8, $true)
      try {
        $packedSource = $reader.ReadToEnd()
      } finally {
        $reader.Dispose()
      }
    } finally {
      $stream.Dispose()
    }

    if ($packedSource -cne [System.IO.File]::ReadAllText($sourcePath, [System.Text.Encoding]::UTF8)) {
      throw 'The packaged plugin source does not match the example source.'
    }
  } finally {
    $archive.Dispose()
  }

  Write-Output "Verified $filename ($hash) for release $ReleaseTag."
  exit 0
}

New-Item -ItemType Directory -Force -Path (Split-Path -Parent $archivePath) | Out-Null
Write-PluginArchive $archivePath @('manifest.json', 'plugin.js')
$hash = (Get-FileHash -LiteralPath $archivePath -Algorithm SHA256).Hash.ToLowerInvariant()
$newEntry = [ordered]@{
  id = $manifest.id
  name = $manifest.name
  version = $manifest.version
  description = $description
  tag = $ReleaseTag
  filename = $filename
  sha256 = $hash
  kind = $manifest.kind
}

Write-Output "Created $archivePath"
Write-Output "SHA-256 $hash"
Write-Output 'Catalog entry'
Write-Output ($newEntry | ConvertTo-Json)
Write-Output 'Upload this exact archive to the matching GitHub Release, add the catalog entry, then run this script with -Verify.'

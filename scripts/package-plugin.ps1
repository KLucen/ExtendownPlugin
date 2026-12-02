param(
  [switch]$Verify,
  [string]$ReleaseTag,
  [ValidateSet('formatting-toolbar', 'github-markdown', 'whale-study')]
  [string]$Plugin = 'formatting-toolbar'
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$repository = Split-Path -Parent $PSScriptRoot
$package = switch ($Plugin) {
  'formatting-toolbar' {
    @{
      Directory = 'examples/plugin-formatting-toolbar'
      Id = 'org.klucen.formatting-toolbar'
      Kind = 'command'
      Entry = 'plugin.js'
      ReleaseTag = 'plugins-v1.2'
      Description = '选中文字后显示正文格式工具栏，提供粗体、斜体、下划线、删除线、==高亮==、行内代码和链接。'
    }
  }
  'github-markdown' {
    @{
      Directory = 'examples/theme-github-markdown'
      Id = 'org.klucen.github-markdown'
      Kind = 'theme'
      Entry = 'theme.json'
      ReleaseTag = 'plugins-v1.3'
      Description = 'GitHub 风格浅色主题，适合中英文 Markdown 混排，提供系统无衬线字体和清晰的链接、代码与表格配色。'
    }
  }
  'whale-study' {
    @{
      Directory = 'examples/theme-whale-study'
      Id = 'org.klucen.whale-study'
      Kind = 'theme'
      Entry = 'theme.json'
      ReleaseTag = 'plugins-v1.4'
      Description = '鲸蓝浅色主题，右下角的鲸尾角色会跟随当前窗口内的鼠标。需要 ExtenDown 0.1.16 或更新版本。'
      Assets = @('mascot.json', 'mascot.webp')
    }
  }
}
if (-not $PSBoundParameters.ContainsKey('ReleaseTag')) {
  $ReleaseTag = $package.ReleaseTag
}
$pluginDirectory = Join-Path $repository $package.Directory
$manifestPath = Join-Path $pluginDirectory 'manifest.json'
$manifest = [System.IO.File]::ReadAllText($manifestPath, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
$sourceFiles = @('manifest.json', $package.Entry)
if ($package.Assets) { $sourceFiles += $package.Assets }

if ($manifest.schemaVersion -ne 1 -or $manifest.kind -ne $package.Kind -or
    $manifest.entry -ne $package.Entry -or $manifest.id -ne $package.Id -or
    $manifest.version -notmatch '^\d+\.\d+\.\d+$') {
  throw "Invalid manifest for $Plugin."
}

if ($Plugin -eq 'formatting-toolbar') {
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
}

$filename = "$Plugin-$($manifest.version).edplugin"
$archivePath = Join-Path (Join-Path $repository 'dist') $filename
$catalogPath = Join-Path $repository 'catalog.json'
$catalog = [System.IO.File]::ReadAllText($catalogPath, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
$catalogEntry = @($catalog.plugins | Where-Object id -eq $manifest.id)
$description = $package.Description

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
    throw "The $Plugin package and catalog entry do not match."
  }

  $hash = (Get-FileHash -LiteralPath $archivePath -Algorithm SHA256).Hash.ToLowerInvariant()
  if ($hash -ne $catalogEntry[0].sha256) {
    throw "The $Plugin package SHA-256 does not match catalog.json."
  }

  $archive = [System.IO.Compression.ZipFile]::OpenRead($archivePath)
  try {
    $entryNames = @($archive.Entries | ForEach-Object FullName | Sort-Object)
    if ($entryNames.Count -ne $sourceFiles.Count -or (Compare-Object $sourceFiles $entryNames)) {
      throw "Unexpected files in the $Plugin package."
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

    $stream = $archive.GetEntry($package.Entry).Open()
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

    $sourcePath = Join-Path $pluginDirectory $package.Entry
    if ($packedSource -cne [System.IO.File]::ReadAllText($sourcePath, [System.Text.Encoding]::UTF8)) {
      throw 'The packaged plugin source does not match the example source.'
    }
    foreach ($name in $package.Assets) {
      $stream = $archive.GetEntry($name).Open()
      try {
        $packedHash = (Get-FileHash -InputStream $stream -Algorithm SHA256).Hash
        $sourceHash = (Get-FileHash -LiteralPath (Join-Path $pluginDirectory $name) -Algorithm SHA256).Hash
        if ($packedHash -cne $sourceHash) { throw "The packaged asset $name does not match its source." }
      } finally {
        $stream.Dispose()
      }
    }
  } finally {
    $archive.Dispose()
  }

  Write-Output "Verified $filename ($hash) for release $ReleaseTag."
  exit 0
}

New-Item -ItemType Directory -Force -Path (Split-Path -Parent $archivePath) | Out-Null
Write-PluginArchive $archivePath $sourceFiles
if ((Get-Item -LiteralPath $archivePath).Length -gt 512KB) { throw 'The plugin archive exceeds 512 KiB.' }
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

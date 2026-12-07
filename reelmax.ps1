#requires -Version 5.1
<#
  Alice in Cradle 转轮(reel)必出最大值 补丁
  原理: resources.assets 中的 TextAsset 里有一张明文轮盘表, 9 个 section, 每个 section 的每一行
        都是该 section 的一个可能结果; 游戏对该表做整表洗牌后取用, 所以把每一行都换成该 section
        的最大值, 就等于"必出最高"。所有替换保持字节长度完全一致, 不会破坏 assets 内部偏移。
  用法:
    .\reelmax.ps1                 # 自动找游戏并打补丁(会先备份 resources.assets.bak)
    .\reelmax.ps1 -DryRun         # 只看会改什么, 不写文件
    .\reelmax.ps1 -Restore        # 用 .bak 还原
#>
param(
  [string]$Assets,
  [switch]$DryRun,
  [switch]$Restore
)

$ErrorActionPreference = 'Stop'
$script:Enc = [System.Text.Encoding]::GetEncoding(28591)   # ISO-8859-1: 1 字节 <-> 1 字符, 无损往返

# 每个家族在该 section 里的最大值候选; 只有长度相同的才替换, 保证字节数不变
$script:FamMax = [ordered]@{
  'GRADE'     = 'GRADE4'
  'COUNT_ADD' = 'COUNT_ADD5'
  'COUNT_MUL' = 'COUNT_MUL2'
  'ADD_MONEY' = 'ADD_MONEY30'
}

function Find-Assets {
  $dll = $null
  $saved = Join-Path $PSScriptRoot 'settings.json'
  if (Test-Path -LiteralPath $saved) { try { $dll = (Get-Content -LiteralPath $saved -Raw | ConvertFrom-Json).Path } catch { } }
  $cands = @()
  if ($dll -and (Test-Path -LiteralPath $dll)) {
    $cands += (Join-Path (Split-Path (Split-Path (Split-Path $dll -Parent) -Parent) -Parent) 'resources.assets')
  }
  foreach ($p in @(
      'C:\Users\ma173\Desktop\ZzqoQrtW_AliceInCradle Win ver030i\AliceInCradle Win ver030\AliceInCradle_ver030\AliceInCradle_Data\resources.assets'
    )) { $cands += $p }
  $hit = @($cands | Where-Object { Test-Path -LiteralPath $_ })
  if ($hit.Count -eq 0) { throw "找不到 resources.assets, 请用 -Assets 手动指定" }
  return $hit[0]
}

function Get-ReelSpan([string]$text) {
  $start = $text.IndexOf('/* ___ GRADE1 ___ */')
  if ($start -lt 0) { throw "该文件里没有轮盘表(未找到 GRADE1 section), 可能不是本作或版本不同" }
  $end = $text.IndexOf('td107.fatal', $start)
  if ($end -lt 0) { $end = [Math]::Min($start + 20000, $text.Length) }
  return @($start, $end)
}

function Get-ReelPlan([string]$text) {
  $span = Get-ReelSpan $text
  $chunk = $text.Substring($span[0], $span[1] - $span[0])
  $rx = [regex]'(?m)^(GRADE\d+|COUNT_ADD\d+|COUNT_MUL\d+|ADD_MONEY\d+)([ \t\r]*)$'
  $plan = New-Object System.Collections.ArrayList
  foreach ($m in $rx.Matches($chunk)) {
    $code = $m.Groups[1].Value
    $fam = ($code -replace '\d+$', '')
    if (-not $script:FamMax.Contains($fam)) { continue }
    $want = $script:FamMax[$fam]
    if ($want.Length -ne $code.Length) { continue }        # 长度不同不能换, 否则破坏偏移
    if ($want -eq $code) { continue }
    [void]$plan.Add([pscustomobject]@{
      Offset   = $span[0] + $m.Groups[1].Index
      Old      = $code
      New      = $want
    })
  }
  return $plan
}

function Show-Sections([string]$text) {
  $span = Get-ReelSpan $text
  $chunk = $text.Substring($span[0], $span[1] - $span[0])
  [regex]'(?m)^/\* ___ (\w+) ___ \*/[ \t]*$' | Out-Null
  $secs = [regex]::Matches($chunk, '(?m)^/\* ___ (\w+) ___ \*/')
  $plan = Get-ReelPlan $text
  $rows = foreach ($s in $secs) {
    $name = $s.Groups[1].Value
    $from = $s.Index
    $next = $secs | Where-Object { $_.Index -gt $from } | Sort-Object Index | Select-Object -First 1
    $to = if ($next) { $next.Index } else { $chunk.Length }
    $body = $chunk.Substring($from, $to - $from)
    $codes = [regex]::Matches($body, '(?m)^(GRADE\d+|COUNT_ADD\d+|COUNT_MUL\d+|ADD_MONEY\d+)([ \t\r]*)$') | ForEach-Object { $_.Groups[1].Value }
    [pscustomobject]@{
      Section = $name
      Entries = $codes.Count
      Values  = (($codes | Sort-Object -Unique) -join ',')
    }
  }
  $rows | Format-Table -AutoSize | Out-String -Width 200
}

# ---------------- main ----------------
if (-not $Assets) { $Assets = Find-Assets }
"目标: $Assets"
if ($Restore) {
  $bak = "$Assets.bak"
  if (-not (Test-Path -LiteralPath $bak)) { throw "没有备份: $bak" }
  Copy-Item -LiteralPath $bak -Destination $Assets -Force
  "已用备份还原: $bak"
  exit 0
}

$bytes = [IO.File]::ReadAllBytes($Assets)
$text  = $script:Enc.GetString($bytes)
$plan  = Get-ReelPlan $text
"改前分布:"
Show-Sections $text | Write-Host
"计划替换 {0} 处" -f $plan.Count
$byPair = $plan | Group-Object { "$($_.Old) -> $($_.New)" } | Sort-Object Count -Descending
foreach ($g in $byPair) { "  {0,-28} x {1}" -f $g.Name, $g.Count }

if ($DryRun) { "DryRun: 未写入"; exit 0 }
if ($plan.Count -eq 0) { "已经是最大值表, 无需修改"; exit 0 }

$bak = "$Assets.bak"
if (-not (Test-Path -LiteralPath $bak)) { Copy-Item -LiteralPath $Assets -Destination $bak; "已备份: $bak" }

$sb = New-Object System.Text.StringBuilder $text
for ($i = $plan.Count - 1; $i -ge 0; $i--) {
  $p = $plan[$i]
  [void]$sb.Remove($p.Offset, $p.Old.Length)
  [void]$sb.Insert($p.Offset, $p.New)
}
$new = $script:Enc.GetBytes($sb.ToString())
if ($new.Length -ne $bytes.Length) { throw ("长度变化 {0} -> {1}, 已中止(文件未改动)" -f $bytes.Length, $new.Length) }
[IO.File]::WriteAllBytes($Assets, $new)
"已写入 {0} 处, 文件大小不变 ({1} 字节)" -f $plan.Count, $new.Length
"改后分布:"
Show-Sections ($script:Enc.GetString($new)) | Write-Host
<#
  Alice in Cradle 数值编辑器 (ver0.30) - 单文件 GUI
  用法: powershell -ExecutionPolicy Bypass -STA -File AliceValueEditor.ps1
        加 -DryRun 只在控制台打印当前数值(不打开窗口)
#>
param(
  [switch]$DryRun,
  [switch]$SelfTest,
  [string]$DllPath = ''
)
$ErrorActionPreference = 'Stop'
$script:CecilPath = Join-Path $PSScriptRoot 'lib\Mono.Cecil.dll'
if (-not (Test-Path -LiteralPath $script:CecilPath)) { throw ("缺少依赖: " + $script:CecilPath + " (请确认 lib 目录完整)") }
if (-not ('Mono.Cecil.AssemblyDefinition' -as [type])) { Add-Type -Path $script:CecilPath }
$script:TolFactor = 4        # 范围容差倍数: 允许 [默认/factor, 默认*factor]
$script:UnlockRange = $false  # 关闭范围检查(设置里可开)
$script:HdrMap = @{ '默认' = '默认(原值)'; '最小' = '最小(下限)'; '最大' = '最大(上限)'; '当前' = '当前(写入)' }
$script:DefaultWidths = [ordered]@{ '分类' = 112; '数值项' = 132; '单位' = 46; '默认' = 86; '当前' = 96; '说明' = 400; '恢复' = 62 }
$script:ColWidths = @{}
foreach ($k in $script:DefaultWidths.Keys) { $script:ColWidths[$k] = $script:DefaultWidths[$k] }
$script:SettingsPath = Join-Path $PSScriptRoot 'settings.json'

# 读取上次保存的设置(容差倍数 / 列宽)
if (Test-Path -LiteralPath $script:SettingsPath) {
  try {
    $j = Get-Content -LiteralPath $script:SettingsPath -Raw | ConvertFrom-Json
    if ($null -ne $j.TolFactor) { $script:TolFactor = [single]$j.TolFactor }
    if ($j.Path) { $script:SavedDll = [string]$j.Path }
    if ($null -ne $j.Widths) {
      foreach ($prop in $j.Widths.PSObject.Properties) {
        if ($script:ColWidths.ContainsKey($prop.Name)) { $script:ColWidths[$prop.Name] = [int]$prop.Value }
      }
    }
  } catch { }
}

function Save-Settings {
  try {
    $o = [pscustomobject]@{ TolFactor = [single]$script:TolFactor; Path = [string]$script:SavedDll; Widths = [pscustomobject]$script:ColWidths }
    ($o | ConvertTo-Json -Depth 4) | Set-Content -LiteralPath $script:SettingsPath -Encoding UTF8
  } catch { }
}


# ============================ 游戏路径自动检测 ============================
$script:SkipDirNames = @('Windows','$Recycle.Bin','System Volume Information','WindowsApps','WinSxS','.git','.svn','node_modules','AppData','ProgramData','Temp','Cache','CacheData','MSOCache','Recovery','PerfLogs')

# 结构校验: 必须是 <...>_Data\Managed\Assembly-CSharp.dll
function Test-GameDll([string]$dll) {
  if ([string]::IsNullOrWhiteSpace($dll)) { return $false }
  if (-not (Test-Path -LiteralPath $dll -PathType Leaf)) { return $false }
  if ((Split-Path -Leaf $dll) -ne 'Assembly-CSharp.dll') { return $false }
  return ((Split-Path -Leaf (Split-Path -Parent $dll)) -eq 'Managed')
}

# 内容校验: 是否真的是 Alice in Cradle (排除其它 Unity 游戏)
function Test-AliceDll([string]$dll) {
  if (-not (Test-GameDll $dll)) { return $false }
  $managed = Split-Path -Parent $dll
  $dataDir = Split-Path -Parent $managed
  $root = Split-Path -Parent $dataDir
  $names = @((Split-Path -Leaf $root), (Split-Path -Leaf $dataDir))
  foreach ($n in $names) { if ($n -match 'alice|cradle') { return $true } }
  try {
    foreach ($f in [IO.Directory]::EnumerateFiles($root, '*.exe')) {
      if ((Split-Path -Leaf $f) -match 'alice|cradle') { return $true }
    }
  } catch { }
  return $false
}

function Get-DllUnder([string]$folder) {
  $out = @()
  try {
    foreach ($d in [IO.Directory]::EnumerateDirectories($folder)) {
      if ((Split-Path -Leaf $d) -like '*_Data') {
        $cand = Join-Path $d 'Managed\Assembly-CSharp.dll'
        if (Test-Path -LiteralPath $cand -PathType Leaf) { $out += $cand }
      }
    }
  } catch { }
  return $out
}

# 向下找(限层数), 兼容 <下载>/<游戏名>/<版本>/<根目录> 这种多层结构
function Get-DllsUnderTree([string]$folder, [int]$depth) {
  $out = @()
  $out += @(Get-DllUnder $folder)
  if ($depth -le 0) { return $out }
  try {
    foreach ($sub in [IO.Directory]::EnumerateDirectories($folder)) {
      $leaf = Split-Path -Leaf $sub
      if ($script:SkipDirNames -contains $leaf) { continue }
      if ($leaf -like '*_Data') { continue }
      $out += @(Get-DllsUnderTree $sub ($depth - 1))
    }
  } catch { }
  return $out
}

# 方案1: 抓正在运行的游戏进程(开着游戏就能直接定位)
function Get-RunningGameDll {
  foreach ($n in @('AliceInCradle','AliceInCradle_ver030')) {
    foreach ($p in @(Get-Process -Name $n -ErrorAction SilentlyContinue)) {
      try {
        $path = $p.Path
        if (-not $path) {
          $ci = Get-CimInstance Win32_Process -Filter ("ProcessId = {0}" -f $p.Id) -ErrorAction SilentlyContinue
          if ($ci) { $path = $ci.ExecutablePath }
        }
        if (-not $path) { continue }
        $hit = @(Get-DllUnder (Split-Path -Parent $path))
        if ($hit.Count -gt 0) { return $hit[0] }
      } catch { }
    }
  }
  return $null
}

# 方案2: 读 Steam 库配置, 在 steamapps\common 下找 Alice in Cradle
function Get-SteamGameDll {
  $libs = @()
  foreach ($v in @('C:\Program Files (x86)\Steam\steamapps\libraryfolders.vdf','C:\Program Files\Steam\steamapps\libraryfolders.vdf')) {
    if (-not (Test-Path -LiteralPath $v)) { continue }
    try {
      $txt = Get-Content -LiteralPath $v -Raw
      foreach ($m in [regex]::Matches($txt, '"path"\s+"([^"]+)"')) { $libs += ($m.Groups[1].Value -replace '\\\\', '\') }
    } catch { }
  }
  foreach ($lib in ($libs | Select-Object -Unique)) {
    $common = Join-Path $lib 'steamapps\common'
    if (-not (Test-Path -LiteralPath $common)) { continue }
    try {
      foreach ($gd in [IO.Directory]::EnumerateDirectories($common)) {
        if ((Split-Path -Leaf $gd) -notmatch 'alice|cradle') { continue }
        foreach ($d in @(Get-DllsUnderTree $gd 3)) { if (Test-AliceDll $d) { return $d } }
      }
    } catch { }
  }
  return $null
}

# 方案3: 常用目录 + 各盘浅层 BFS(深度 4), 只认 Alice in Cradle
function Find-GameDll([int]$TimeoutSec = 25) {
  $found = New-Object System.Collections.ArrayList
  $seen = New-Object 'System.Collections.Generic.HashSet[string]'
  $add = {
    param($p)
    if (-not (Test-AliceDll $p)) { return }
    if ($seen.Add($p.ToLower())) { [void]$found.Add($p) }
  }

  $quick = @(
    (Join-Path $env:USERPROFILE 'Desktop'),
    (Join-Path $env:USERPROFILE 'Downloads'),
    (Join-Path $env:USERPROFILE 'Documents'),
    (Join-Path $env:USERPROFILE 'OneDrive\Desktop'),
    (Join-Path $env:PUBLIC 'Desktop'),
    'C:\Games', 'C:\Game', 'D:\Games', 'D:\Game', 'E:\Games', 'E:\Game',
    'C:\Program Files', 'C:\Program Files (x86)'
  )
  foreach ($q in $quick) {
    if (-not (Test-Path -LiteralPath $q)) { continue }
    $cands = @($q)
    foreach ($pat in @('*Alice*','*Cradle*','*alice*')) {
      try {
        $cands += @(Get-ChildItem -LiteralPath $q -Directory -Filter $pat -Depth 2 -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName })
      } catch { }
    }
    foreach ($c in ($cands | Select-Object -Unique)) {
      foreach ($d in @(Get-DllsUnderTree $c 3)) { & $add $d }
    }
  }
  if ($found.Count -gt 0) { return @($found) }

  $sw = [Diagnostics.Stopwatch]::StartNew()
  foreach ($drv in (Get-PSDrive -PSProvider FileSystem -ErrorAction SilentlyContinue)) {
    if (-not $drv.Root) { continue }
    $queue = New-Object System.Collections.Queue
    $queue.Enqueue(@($drv.Root, 0))
    while ($queue.Count -gt 0) {
      if ($sw.Elapsed.TotalSeconds -gt $TimeoutSec) { break }
      $item = $queue.Dequeue()
      $path = $item[0]; $depth = [int]$item[1]
      if ($depth -gt 4) { continue }
      $leaf = Split-Path -Leaf $path
      if ($script:SkipDirNames -contains $leaf) { continue }
      if ($leaf -like '*_Data') { continue }
      if ($leaf -match 'alice|cradle') {
        foreach ($d in @(Get-DllsUnderTree $path 3)) { & $add $d }
        if ($found.Count -gt 0) { return @($found) }
      }
      if ($depth -eq 4) { continue }
      try {
        $di = New-Object IO.DirectoryInfo $path
        if ($di.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
        foreach ($sub in [IO.Directory]::EnumerateDirectories($path)) { $queue.Enqueue(@($sub, $depth + 1)) }
      } catch { }
    }
    if ($sw.Elapsed.TotalSeconds -gt $TimeoutSec) { break }
  }
  return @($found)
}

# 综合定位顺序: 指定路径 > 上次保存的路径 > 运行中的进程 > Steam > 常用目录/浅层扫描
function Resolve-GameDll([string]$Preferred) {
  if (Test-GameDll $Preferred) { return (Resolve-Path -LiteralPath $Preferred).Path }
  if ($script:SavedDll -and (Test-GameDll $script:SavedDll)) { return $script:SavedDll }
  $r = Get-RunningGameDll
  if ($r) { return $r }
  $r = Get-SteamGameDll
  if ($r) { return $r }
  $list = @(Find-GameDll)
  if ($list.Count -gt 0) { return $list[0] }
  return $null
}
# ============================ 数值项定义 ============================
# Pattern: 在指定方法中按顺序匹配的 IL 指令正则列表, 含 (?<v>...) 的那条就是被修改的常量
$script:Items = @(
  [pscustomobject]@{Id='jg_window'; Group='完美防御'; Name='受付窗口'; Unit='帧'; Default=[single]10
    Type='nel.M2Shield'; Method='initJustGuardPrepare'
    Pattern=@('ldfld .*t_justguard_prepare','ldc\.r4 (?<v>[-\d.]+)','XX\.X::Mx\(','stfld .*t_justguard_prepare')
    Desc='松开护盾键后多少帧内被击中算完美防御(判定区间)'}
  [pscustomobject]@{Id='jg_nodam'; Group='完美防御'; Name='无伤时间下限'; Unit='帧'; Default=[single]67.2
    Type='nel.M2PrSkillShieldEvade'; Method='initJustGuard'
    Pattern=@('ldc\.r4 (?<v>[-\d.]+)','XX\.X::Mx\(','addNoDamage')
    Desc='完美防御成功后至少无敌的帧数(与攻击自带无伤时间取大)'}
  [pscustomobject]@{Id='jg_hitlock'; Group='完美防御'; Name='位移锁'; Unit='帧'; Default=[single]144
    Type='nel.M2PrSkillShieldEvade'; Method='initJustGuard'
    Pattern=@('ldc\.r4 (?<v>[-\d.]+)','addLockMoverHitting')
    Desc='完美防御成功后禁止位移的帧数'}
  [pscustomobject]@{Id='jg_sink'; Group='完美防御'; Name='下沉锁'; Unit='帧'; Default=[single]120
    Type='nel.M2PrSkillShieldEvade'; Method='initJustGuard'
    Pattern=@('ldc\.r4 (?<v>[-\d.]+)','ldc\.i4\.1','lockSink')
    Desc='完美防御成功后禁止蹲伏/下沉的帧数'}
  [pscustomobject]@{Id='jg_slow_len'; Group='完美防御'; Name='慢动作时长'; Unit='帧'; Default=[single]84
    Type='nel.M2PrSkillShieldEvade'; Method='initJustGuard'
    Pattern=@('ldc\.r4 (?<v>[-\d.]+)','ldc\.r4 [-\d.]+','ldc\.i4\.0','setSlow')
    Desc='完美防御慢动作持续帧数'}
  [pscustomobject]@{Id='jg_slow_rate'; Group='完美防御'; Name='慢动作倍率'; Unit='倍'; Default=[single]0.03125
    Type='nel.M2PrSkillShieldEvade'; Method='initJustGuard'
    Pattern=@('ldc\.r4 [-\d.]+','ldc\.r4 (?<v>[-\d.]+)','ldc\.i4\.0','setSlow')
    Desc='慢动作时世界流速(1=正常, 0.03125=1/32 速)'}
  [pscustomobject]@{Id='ev_window'; Group='轮舞斩击'; Name='输入窗口'; Unit='帧'; Default=[single]25
    Type='nel.M2PrSkillShieldEvade'; Method='initEvadeCounter'
    Pattern=@('ldc\.r4 (?<v>[-\d.]+)','ldarg\.0','ldfld .*evadecounter_t','XX\.X::Mx\(','stfld .*evadecounter_t')
    Desc='弹反/完美防御成功后多少帧内可输入 方向+Z 发动轮舞'}
  [pscustomobject]@{Id='ev_attack'; Group='轮舞斩击'; Name='攻击判定帧'; Unit='帧'; Default=[single]39
    Type='nel.M2PrSkill'; Method='runEvadeCounter'
    Pattern=@('ldc\.r4 (?<v>[-\d.]+)','blt\.un ','ldarg\.0','ldc\.i4\.s 64')
    Desc='第几帧开始发出攻击判定'}
  [pscustomobject]@{Id='ev_finish'; Group='轮舞斩击'; Name='收招帧'; Unit='帧'; Default=[single]43
    Type='nel.M2PrSkill'; Method='runEvadeCounter'
    Pattern=@('ldc\.r4 (?<v>[-\d.]+)','blt\.un\.s','ldarg\.0','ldc\.i4 67108864')
    Desc='第几帧判定结束并转入收招'}
  [pscustomobject]@{Id='ev_release'; Group='轮舞斩击'; Name='释放帧'; Unit='帧'; Default=[single]79
    Type='nel.M2PrSkill'; Method='runEvadeCounter'
    Pattern=@('ldc\.r4 (?<v>[-\d.]+)','blt\.un ','ldarg\.0','ldc\.i4\.1','hasD')
    Desc='第几帧进入可取消的后摇'}
  [pscustomobject]@{Id='ev_end'; Group='轮舞斩击'; Name='动作结束帧'; Unit='帧'; Default=[single]94
    Type='nel.M2PrSkill'; Method='runEvadeCounter'
    Pattern=@('ldc\.r4 (?<v>[-\d.]+)','blt\.un\.s','ldarg\.0','ldfld .*::Pr','ldc\.i4\.0','changeState')
    Desc='第几帧动作彻底结束'}
  [pscustomobject]@{Id='sb_parry'; Group='护盾冲击'; Name='反弹判定帧'; Unit='帧'; Default=[single]18
    Type='nel.M2PrSkillShieldEvade'; Method='runShieldBush'
    Pattern=@('ldc\.r4 (?<v>[-\d.]+)','set_parry_t')
    Desc='冲击前多少帧内可弹开正面可弹攻击(本技能无独立无敌帧)'}
  [pscustomobject]@{Id='sb_len'; Group='护盾冲击'; Name='动作总长'; Unit='帧'; Default=[single]70
    Type='nel.M2PrSkillShieldEvade'; Method='runShieldBush'
    Pattern=@('ldstr "maxt"','ldc\.r4 (?<v>[-\d.]+)')
    Desc='护盾冲击动作总帧数'}
  [pscustomobject]@{Id='sb_apply'; Group='护盾冲击'; Name='攻击生效时间'; Unit='帧'; Default=[single]18
    Type='nel.M2PrSkillShieldEvade'; Method='runShieldBush'
    Pattern=@('ldstr "applyt"','ldc\.r4 (?<v>[-\d.]+)')
    Desc='护盾冲击特效/判定生效帧数'}
  [pscustomobject]@{Id='sb_radius'; Group='护盾冲击'; Name='判定半径'; Unit='倍'; Default=[single]1.5
    Type='nel.M2PrSkillShieldEvade'; Method='runShieldBush'
    Pattern=@('ldstr "radius"','ldc\.r4 (?<v>[-\d.]+)')
    Desc='扩散判定半径(乘 CLENB)'}
  [pscustomobject]@{Id='sb_cost'; Group='护盾冲击'; Name='护盾消耗'; Unit='点'; Default=[single]90
    Type='nel.M2PrSkillShieldEvade'; Method='runShieldBush'
    Pattern=@('ldc\.r4 (?<v>[-\d.]+)','applyDamage')
    Desc='每次冲击消耗的护盾能量'}
  [pscustomobject]@{Id='sb_recover'; Group='护盾冲击'; Name='护盾恢复锁'; Unit='帧'; Default=[single]90
    Type='nel.M2PrSkillShieldEvade'; Method='runShieldBush'
    Pattern=@('ldc\.r4 (?<v>[-\d.]+)','set_recover_lock_t')
    Desc='冲击后护盾停止回复的帧数'}
  [pscustomobject]@{Id='sb_stand'; Group='护盾冲击'; Name='起身帧'; Unit='帧'; Default=[single]47
    Type='nel.M2PrSkillShieldEvade'; Method='runShieldBush'
    Pattern=@('ldc\.r4 (?<v>[-\d.]+)','blt\.un\.s','ldarg\.0','ldc\.i4\.2','remD')
    Desc='第几帧切回站姿(可闪避)'}
)

# ============================ PE / IL 读写 ============================
function New-PeContext([string]$path) {
  $bytes = [IO.File]::ReadAllBytes($path)
  $pe = [BitConverter]::ToInt32($bytes, 0x3C)
  $numSects = [BitConverter]::ToUInt16($bytes, $pe + 6)
  $optSize  = [BitConverter]::ToUInt16($bytes, $pe + 20)
  $sectStart = $pe + 24 + $optSize
  $sects = New-Object System.Collections.ArrayList
  for ($i = 0; $i -lt $numSects; $i++) {
    $o = $sectStart + $i * 40
    [void]$sects.Add([pscustomobject]@{
      Name    = [Text.Encoding]::ASCII.GetString($bytes, $o, 8).Trim([char]0)
      VSize   = [BitConverter]::ToUInt32($bytes, $o + 8)
      VA      = [BitConverter]::ToUInt32($bytes, $o + 12)
      RawSize = [BitConverter]::ToUInt32($bytes, $o + 16)
      Raw     = [BitConverter]::ToUInt32($bytes, $o + 20)
    })
  }
  [pscustomobject]@{ Path = $path; Bytes = $bytes; Sections = $sects }
}

function Convert-RvaToOffset($ctx, [uint32]$rva) {
  foreach ($s in $ctx.Sections) {
    $size = [Math]::Max($s.VSize, $s.RawSize)
    if ($rva -ge $s.VA -and $rva -lt ($s.VA + $size)) { return [int]($s.Raw + ($rva - $s.VA)) }
  }
  throw ("无法把 RVA 0x{0:X} 映射到文件偏移" -f $rva)
}

function Get-OperandOffset($ctx, $methodRva, $ins) {
  $hdrOff = Convert-RvaToOffset $ctx $methodRva
  $hdr = 12
  if (($ctx.Bytes[$hdrOff] -band 3) -eq 2) { $hdr = 1 }
  return $hdrOff + $hdr + [int]$ins.Offset + 1
}

function Resolve-ItemTarget($asm, $ctx, $item) {
  $t = $asm.MainModule.GetType($item.Type)
  if (-not $t) { throw "找不到类型 $($item.Type) ($($item.Name))" }
  $m = $t.Methods | Where-Object { $_.Name -eq $item.Method -and $_.HasBody } | Select-Object -First 1
  if (-not $m) { throw "找不到方法 $($item.Type)::$($item.Method) ($($item.Name))" }
  $ins = @($m.Body.Instructions)
  $txt = @($ins | ForEach-Object { $_.ToString() -replace '^IL_[0-9a-f]+: ', '' })
  $n = $item.Pattern.Count
  $hits = New-Object System.Collections.ArrayList
  for ($i = 0; $i -le ($txt.Count - $n); $i++) {
    $ok = $true; $vIdx = -1
    for ($k = 0; $k -lt $n; $k++) {
      if (-not [regex]::IsMatch($txt[$i + $k], $item.Pattern[$k])) { $ok = $false; break }
      if ($item.Pattern[$k] -match '\(\?<v>') { $vIdx = $i + $k }
    }
    if ($ok) { [void]$hits.Add(@($i, $vIdx)) }
  }
  if ($hits.Count -eq 0) { throw "锚点未命中: $($item.Name) ($($item.Type)::$($item.Method))" }
  if ($hits.Count -gt 1) { throw "锚点不唯一($($hits.Count) 处): $($item.Name)" }
  $hit = $hits[0]
  $vIns = $ins[$hit[1]]
  [pscustomobject]@{
    Item   = $item
    Offset = Get-OperandOffset $ctx $m.RVA $vIns
    IlText = $vIns.ToString()
  }
}

function Read-AllValues([string]$dll) {
  $ctx = New-PeContext $dll
  $asm = [Mono.Cecil.AssemblyDefinition]::ReadAssembly($dll, [Mono.Cecil.ReaderParameters]@{ InMemory = $true })
  $rows = foreach ($it in $script:Items) {
    $tg = Resolve-ItemTarget $asm $ctx $it
    [pscustomobject]@{
      Item    = $it
      Offset  = $tg.Offset
      Current = [BitConverter]::ToSingle($ctx.Bytes, $tg.Offset)
      IlText  = $tg.IlText
    }
  }
  $asm.Dispose()
  [pscustomobject]@{ Context = $ctx; Rows = @($rows) }
}

function Write-Values([string]$dll, $changes) {
  $ctx = New-PeContext $dll
  $asm = [Mono.Cecil.AssemblyDefinition]::ReadAssembly($dll, [Mono.Cecil.ReaderParameters]@{ InMemory = $true })
  foreach ($c in $changes) {
    $tg = Resolve-ItemTarget $asm $ctx $c.Item
    [Array]::Copy([BitConverter]::GetBytes([single]$c.Value), 0, $ctx.Bytes, $tg.Offset, 4)
  }
  $asm.Dispose()
  $bak = "$dll.bak"
  if (-not (Test-Path -LiteralPath $bak)) { Copy-Item -LiteralPath $dll -Destination $bak -Force }
  try {
    $fs = [IO.File]::Open($dll, 'Open', 'ReadWrite', 'None')
    $fs.Write($ctx.Bytes, 0, $ctx.Bytes.Length); $fs.Close()
  } catch {
    throw "写入失败(游戏可能正在运行，请先关闭游戏): $($_.Exception.Message)"
  }
  return $bak
}

function Format-Row($row) {
  $it = $row.Item
  $note = $it.Desc
  if ($it.Unit -eq '帧' -and $row.Current -ge 0) {
    $note += ('  [{0} 帧 = {1} ms]' -f $row.Current, [Math]::Round($row.Current * 1000 / 60, 0))
  }
  [pscustomobject]@{
    Group = $it.Group; Name = $it.Name; Unit = $it.Unit
    Default = ('{0}' -f $it.Default); Current = ('{0}' -f $row.Current); Note = $note
    Min = ('{0}' -f [Math]::Round($it.Default / $script:TolFactor, 4))
    Max = ('{0}' -f [Math]::Round($it.Default * $script:TolFactor, 4))
    Tag = $row
  }
}


# ---------- 启动时定位游戏 DLL ----------
$requestedDll = $DllPath
$script:DllPath = ''
if (Test-GameDll $requestedDll) { $script:DllPath = (Resolve-Path -LiteralPath $requestedDll).Path }
if (-not $script:DllPath -and $script:SavedDll -and (Test-GameDll $script:SavedDll)) { $script:DllPath = $script:SavedDll }
if (-not $script:DllPath) { $script:DllPath = Get-RunningGameDll }
if (-not $script:DllPath) { $script:DllPath = Get-SteamGameDll }

if ($DryRun) {
  if (-not $script:DllPath) { "未指定游戏路径, 开始自动检测..."; $script:DllPath = @(Find-GameDll)[0] }
  if (-not $script:DllPath) { "未找到 AliceInCradle, 请用 -DllPath 手动指定 Assembly-CSharp.dll"; exit 1 }
  $res = Read-AllValues $script:DllPath
  "DLL: $script:DllPath"
  $res.Rows | ForEach-Object { Format-Row $_ } | Format-Table Group, Name, Unit, Default, Current -AutoSize
  "共 $($res.Rows.Count) 项, 锚点全部解析成功"
  exit 0
}










if ($SelfTest) {
  $res = Read-AllValues $script:DllPath
  $t = $res.Rows | Where-Object { $_.Item.Id -eq 'jg_window' }
  "before = $($t.Current)"
  $null = Write-Values $script:DllPath @([pscustomobject]@{ Item = $t.Item; Value = [single]12.5 })
  $chk = (Read-AllValues $script:DllPath).Rows | Where-Object { $_.Item.Id -eq 'jg_window' }
  "after  = $($chk.Current)"
  $null = Write-Values $script:DllPath @([pscustomobject]@{ Item = $t.Item; Value = [single]$t.Item.Default })
  $chk2 = (Read-AllValues $script:DllPath).Rows | Where-Object { $_.Item.Id -eq 'jg_window' }
  "restored = $($chk2.Current)"
  if ($chk.Current -eq 12.5 -and $chk2.Current -eq 10) { "SELFTEST OK" } else { "SELFTEST FAIL" }
  exit 0
}

# ============================ i18n / 版本 ============================
Add-Type -AssemblyName System.Windows.Forms, System.Drawing

$script:LangList  = @('zh-cn', 'zh-tw', 'en', 'ja')
$script:LangLabel = [ordered]@{ 'zh-cn' = '简体中文'; 'zh-tw' = '繁體中文'; 'en' = 'English'; 'ja' = '日本語' }
$script:ItemIdOrder = @('jg_window','jg_nodam','jg_hitlock','jg_sink','jg_slow_len','jg_slow_rate',
                        'ev_window','ev_attack','ev_finish','ev_release','ev_end',
                        'sb_parry','sb_len','sb_apply','sb_radius','sb_cost','sb_recover','sb_stand')

$script:LD = $null
try {
  $script:LD = Invoke-Expression ([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'lang.ps1')))
  foreach ($lk in @($script:LD.Keys)) {
    $rt = $script:LD[$lk].Ui.SetRiskText
    if ($rt) { $script:LD[$lk].Ui.SetRiskText = $rt.Replace('`r`n', "`r`n") }
  }
} catch { $script:LD = $null }

function Get-DefaultLang {
  $c = [System.Globalization.CultureInfo]::CurrentUICulture.Name
  if ($c -like 'zh-TW*' -or $c -like 'zh-HK*' -or $c -like 'zh-Hant*') { return 'zh-tw' }
  if ($c -like 'zh*') { return 'zh-cn' }
  if ($c -like 'ja*') { return 'ja' }
  return 'en'
}

function Get-LangPack([string]$code) {
  if ($script:LD) {
    if ($script:LD.ContainsKey($code)) { return $script:LD[$code] }
    if ($script:LD.ContainsKey('en')) { return $script:LD['en'] }
    return $script:LD[(@($script:LD.Keys))[0]]
  }
  return $null
}

# 从路径推断游戏版本: ...\AliceInCradle_ver030\... 或 ...ver0.30...
function Get-GameVersion([string]$dllPath) {
  if (-not $dllPath) { return '' }
  if ($dllPath -match '(?i)ver[._ ]?(\d{2,3})\b') {
    $n = [int]$Matches[1]
    if ($n -ge 1000) { return ('{0}.{1}.{2}' -f [int]($n/100), [int](($n/10)%10), ($n%10)) }
    if ($n -ge 100)  { return ('{0}.{1}' -f [int]($n/10), ($n%10)) }
    return ('0.{0}' -f $n)
  }
  return ''
}

# 从游戏自带语言包提取技能官方名称 (不内置, 保持体积)
function Get-GameSkillNames([string]$dllPath) {
  $out = @{}
  if (-not $dllPath) { return $out }
  try {
    $managed = Split-Path $dllPath -Parent
    $dataDir = Split-Path $managed -Parent
    $root = Split-Path $dataDir -Parent
    $locRoot = Join-Path $dataDir 'StreamingAssets\localization'
    if (-not (Test-Path -LiteralPath $locRoot)) { $locRoot = Join-Path $root 'AliceInCradle_Data\StreamingAssets\localization' }
    if (-not (Test-Path -LiteralPath $locRoot)) { return $out }
    $dirs = @{ 'zh-cn' = 'zh-cn'; 'zh-tw' = 'zh-tc'; 'en' = 'en'; 'ja' = '_' }
    $d = $dirs[$script:LangCode]
    $file = Join-Path $locRoot ((Join-Path $d ((@($d) -replace '_', '__') + '_tx_skill.txt')))
    if (-not (Test-Path -LiteralPath $file)) {
      $alt = Get-ChildItem -LiteralPath $locRoot -Recurse -Filter '*_tx_skill.txt' -ErrorAction SilentlyContinue |
             Where-Object { $_.Directory.Name -eq $d } | Select-Object -First 1
      if ($alt) { $file = $alt.FullName }
    }
    if (-not (Test-Path -LiteralPath $file)) { return $out }
    $txt = [IO.File]::ReadAllText($file)
    foreach ($mm in [regex]::Matches($txt, '(?m)^&&Skill_title_(\w+)[ \t]+([^\r\n]+)')) {
      $out[$mm.Groups[1].Value] = $mm.Groups[2].Value.Trim()
    }
  } catch { }
  return $out
}

# ============================ 语言/列宽状态 ============================
$script:LangCode = ''
$script:S = $null
$script:IT = @{}
$script:SkillNames = @{}
$script:SeenIntro = $false
$script:GroupKey = @{ '完美防御' = 'justguard'; '轮舞斩击' = 'evade_dancing'; '护盾冲击' = 'guard_bush' }
$script:WidMin  = @{ '分类' = 96; '数值项' = 96; '单位' = 40; '默认' = 64; '当前' = 70; '说明' = 160; '恢复' = 50 }
$script:WidPref = [ordered]@{}
$script:WidMax  = @{ '分类' = 200; '数值项' = 250; '单位' = 80; '默认' = 130; '当前' = 140; '说明' = 900; '恢复' = 90 }
foreach ($k in $script:DefaultWidths.Keys) { $script:WidPref[$k] = [int]$script:DefaultWidths[$k] }

function Save-Settings {
  try {
    $wid = [ordered]@{}
    foreach ($k in $script:WidPref.Keys) { $wid[$k] = @([int]$script:WidMin[$k], [int]$script:WidPref[$k], [int]$script:WidMax[$k]) }
    $o = [pscustomobject]@{
      TolFactor = [single]$script:TolFactor
      Path      = [string]$script:SavedDll
      Lang      = [string]$script:LangCode
      SeenIntro = [bool]$script:SeenIntro
      Wid       = [pscustomobject]$wid
    }
    ($o | ConvertTo-Json -Depth 5) | Set-Content -LiteralPath $script:SettingsPath -Encoding UTF8
  } catch { }
}

# 读取本版本新增的设置项
if (Test-Path -LiteralPath $script:SettingsPath) {
  try {
    $j2 = Get-Content -LiteralPath $script:SettingsPath -Raw | ConvertFrom-Json
    if ($j2.Lang) { $script:LangCode = [string]$j2.Lang }
    if ($null -ne $j2.SeenIntro) { $script:SeenIntro = [bool]$j2.SeenIntro }
    if ($null -ne $j2.Wid) {
      foreach ($prop in $j2.Wid.PSObject.Properties) {
        if (-not $script:WidPref.Contains($prop.Name)) { continue }
        $a = @($prop.Value)
        if ($a.Count -ge 3) {
          $script:WidMin[$prop.Name]  = [int]$a[0]
          $script:WidPref[$prop.Name] = [int]$a[1]
          $script:WidMax[$prop.Name]  = [int]$a[2]
        }
      }
    }
  } catch { }
}
if (-not $script:LangCode -or -not $script:LangLabel.Contains($script:LangCode)) { $script:LangCode = Get-DefaultLang }

<<<<<<< HEAD
# 插件界面的多语言文案(不放进 lang.ps1, 加载后合并进当前语言表)
$script:PluginText = @{
  'PluginTab'            = @{ 'zh-cn' = '插件'; 'zh-tw' = '外掛'; 'en' = 'Plugins'; 'ja' = 'プラグイン' }
  'PluginReel'           = @{ 'zh-cn' = '轮盘最大值(只影响下方轮盘, 不影响随机产物)'; 'zh-tw' = '輪盤最大值(只影響下方輪盤, 不影響隨機產物)'; 'en' = 'Max-value reels (spinner only, random loot unaffected)'; 'ja' = 'リール最大値(下のリールのみ, ランダム入手には影響なし)' }
  'PluginRestore'        = @{ 'zh-cn' = '还原原版表'; 'zh-tw' = '還原原版表'; 'en' = 'Restore original'; 'ja' = '元の表に戻す' }
  'PluginNoAssets'       = @{ 'zh-cn' = '未找到 resources.assets, 请先设置游戏路径'; 'zh-tw' = '找不到 resources.assets, 請先設定遊戲路徑'; 'en' = 'resources.assets not found; set the game path first'; 'ja' = 'resources.assets が見つかりません。先にゲームパスを設定してください' }
  'PluginNoTable'        = @{ 'zh-cn' = '这个 resources.assets 里没有轮盘表, 可能版本不同'; 'zh-tw' = '這個 resources.assets 裡沒有輪盤表, 可能版本不同'; 'en' = 'No reel table in this resources.assets (different version?)'; 'ja' = 'この resources.assets にリール表がありません(バージョン違い?)' }
  'PluginNoBackup'       = @{ 'zh-cn' = '没有原版备份 resources.assets.bak, 无法换回原版表'; 'zh-tw' = '沒有原版備份 resources.assets.bak, 無法換回原版表'; 'en' = 'Original backup resources.assets.bak is missing; cannot revert'; 'ja' = 'バックアップ resources.assets.bak がないため戻せません' }
  'PluginBackupMismatch' = @{ 'zh-cn' = '备份与当前文件的轮盘表长度不一致, 已中止(文件未改动)'; 'zh-tw' = '備份與目前檔案的輪盤表長度不一致, 已中止(檔案未改動)'; 'en' = 'Backup reel table length differs; aborted (file unchanged)'; 'ja' = 'バックアップのリール表長が一致しません。中止しました(未変更)' }
  'PluginFailLen'        = @{ 'zh-cn' = '写入后文件长度发生变化, 已中止:'; 'zh-tw' = '寫入後檔案長度發生變化, 已中止:'; 'en' = 'File length would change; aborted:'; 'ja' = '書き込み後にファイル長が変わるため中止:' }
  'PluginStateOn'        = @{ 'zh-cn' = '状态: 已启用 (轮盘必出最高) | 原版表已备份为 resources.assets.bak'; 'zh-tw' = '狀態: 已啟用 (輪盤必出最高) | 原版表已備份為 resources.assets.bak'; 'en' = 'State: enabled (reels always max) | original backed up as resources.assets.bak'; 'ja' = '状態: 有効(リール常に最大) | 元の表は resources.assets.bak に保存' }
  'PluginStateOff'       = @{ 'zh-cn' = '状态: 未启用 (读取游戏原版表)'; 'zh-tw' = '狀態: 未啟用 (讀取遊戲原版表)'; 'en' = 'State: disabled (using the original table)'; 'ja' = '状態: 無効(元の表を使用)' }
  'PluginApplied'        = @{ 'zh-cn' = '插件已启用: 轮盘已全部替换为最大值'; 'zh-tw' = '外掛已啟用: 輪盤已全部替換為最大值'; 'en' = 'Plugin enabled: all reels now give max values'; 'ja' = 'プラグイン有効: リールは全て最大値に' }
  'PluginRemoved'        = @{ 'zh-cn' = '插件已卸载: 已换回游戏原版轮盘表'; 'zh-tw' = '外掛已卸載: 已換回遊戲原版輪盤表'; 'en' = 'Plugin removed: original reel table restored'; 'ja' = 'プラグイン無効: 元のリール表に戻しました' }
}

=======
>>>>>>> 510c292a48a875d18152ab1afee28234fa93c3d2
function Use-Language([string]$code) {
  if (-not $script:LangLabel.Contains($code)) { $code = 'en' }
  $script:LangCode = $code
  $pack = Get-LangPack $code
  if ($pack) { $script:S = $pack.Ui; $script:IT = $pack.Items; $script:Groups = $pack.Groups }
  else { $script:S = @{}; $script:IT = @{}; $script:Groups = @{} }
<<<<<<< HEAD
  foreach ($pk in $script:PluginText.Keys) { if ($script:PluginText[$pk].ContainsKey($code)) { $script:S[$pk] = $script:PluginText[$pk][$code] } }
=======
>>>>>>> 510c292a48a875d18152ab1afee28234fa93c3d2
  $script:SkillNames = Get-GameSkillNames $script:DllPath
}
Use-Language $script:LangCode

function T([string]$key) {
  if ($script:S -and $script:S.ContainsKey($key)) { return [string]$script:S[$key] }
  return $key
}
function TF([string]$key, [object[]]$fmtArgs) {
  $f = T $key
  try { if ($fmtArgs) { return [string]::Format($f, $fmtArgs) } else { return $f } } catch { return $f }
}
function Get-ItemName($it) {
  if ($script:IT.ContainsKey($it.Id)) { return [string]$script:IT[$it.Id][0] }
  return [string]$it.Name
}
function Get-ItemDesc($it) {
  if ($script:IT.ContainsKey($it.Id)) { return [string]$script:IT[$it.Id][1] }
  return [string]$it.Desc
}
function Get-GroupName($it) {
  $key = $script:GroupKey[$it.Group]
  if ($key -and $script:SkillNames.ContainsKey($key)) { return [string]$script:SkillNames[$key] }
  if ($key -and $script:Groups -and $script:Groups.ContainsKey($key)) { return [string]$script:Groups[$key] }
  return [string]$it.Group
}
function Get-UnitText([string]$unit) {
  switch ($unit) {
    '帧' { return (T 'UnitF') }
    '倍' { return (T 'UnitX') }
    '点' { return (T 'UnitPt') }
    default { return $unit }
  }
}
function Format-Row($row) {
  $it = $row.Item
  $unit = [string]$it.Unit
  $note = Get-ItemDesc $it
  if ($unit -eq '帧') {
    $note = $note + (TF 'NoteFrames' @([single]$row.Current, [Math]::Round([single]$row.Current / 60.0 * 1000)))
  }
  return [pscustomobject]@{
    Group   = (Get-GroupName $it)
    Name    = (Get-ItemName $it)
    Unit    = (Get-UnitText $unit)
    Default = ('{0}' -f $it.Default)
    Current = ('{0}' -f $row.Current)
    Note    = $note
  }
}

# 范围校验(列已删除, 这里即时计算)
function Test-Range($row, [single]$val) {
  if ($script:UnlockRange) { return $null }
  $it = $row.Tag.Item
  $d = [single]$it.Default
  $lo = [single]([Math]::Round($d / $script:TolFactor, 4))
  $hi = [single]([Math]::Round($d * $script:TolFactor, 4))
  if ($val -lt $lo -or $val -gt $hi) {
    return (TF 'MsgOutRange' @($lo, $hi, (Get-ItemName $it), $script:TolFactor))
  }
  return $null
}

<<<<<<< HEAD
# ============================ 插件: 轮盘最大值 ============================
$script:L1 = [System.Text.Encoding]::GetEncoding(28591)
$script:AssetsPath = ''
$script:pluginBusy = $false
$script:ReelFamMax = [ordered]@{
  'GRADE'     = 'GRADE4'
  'COUNT_ADD' = 'COUNT_ADD5'
  'COUNT_MUL' = 'COUNT_MUL2'
  'ADD_MONEY' = 'ADD_MONEY30'
}
$script:ReelRx = [regex]'(?m)^(GRADE\d+|COUNT_ADD\d+|COUNT_MUL\d+|ADD_MONEY\d+)([ \t\r]*)$'

function Get-AssetsPath {
  if ($script:AssetsPath) { return $script:AssetsPath }
  if ($script:DllPath) {
    $dataDir = Split-Path (Split-Path $script:DllPath -Parent) -Parent
    $p = Join-Path $dataDir 'resources.assets'
    if (Test-Path -LiteralPath $p) { $script:AssetsPath = $p; return $p }
  }
  return ''
}

function Get-ReelSpan([string]$text) {
  $start = $text.IndexOf('/* ___ GRADE1 ___ */')
  if ($start -lt 0) { throw (T 'PluginNoTable') }
  $end = $text.IndexOf('td107.fatal', $start)
  if ($end -lt 0) { $end = [Math]::Min($start + 20000, $text.Length) }
  return @($start, $end)
}

function Get-ReelPlan2([string]$text) {
  $span = Get-ReelSpan $text
  $chunk = $text.Substring($span[0], $span[1] - $span[0])
  $plan = New-Object System.Collections.ArrayList
  foreach ($m in $script:ReelRx.Matches($chunk)) {
    $code = $m.Groups[1].Value
    $fam = ($code -replace '\d+$', '')
    if (-not $script:ReelFamMax.Contains($fam)) { continue }
    $want = $script:ReelFamMax[$fam]
    if ($want.Length -ne $code.Length) { continue }
    if ($want -eq $code) { continue }
    [void]$plan.Add([pscustomobject]@{ Offset = $span[0] + $m.Groups[1].Index; Old = $code; New = $want })
  }
  return $plan
}

function Test-ReelMax([string]$assets) {
  if (-not $assets -or -not (Test-Path -LiteralPath $assets)) { return $false }
  $text = $script:L1.GetString([IO.File]::ReadAllBytes($assets))
  return ((Get-ReelPlan2 $text).Count -eq 0)
}

function Set-ReelMax([string]$assets, [bool]$enable) {
  if (-not $assets) { throw (T 'PluginNoAssets') }
  if (-not (Test-Path -LiteralPath $assets)) { throw ((T 'PluginNoAssets') + ' ' + $assets) }
  $bytes = [IO.File]::ReadAllBytes($assets)
  $text = $script:L1.GetString($bytes)
  $span = Get-ReelSpan $text
  $bak = "$assets.bak"

  if ($enable) {
    $plan = Get-ReelPlan2 $text
    if ($plan.Count -eq 0) { return 0 }
    if (-not (Test-Path -LiteralPath $bak)) { Copy-Item -LiteralPath $assets -Destination $bak }
    $sb = New-Object System.Text.StringBuilder $text
    for ($i = $plan.Count - 1; $i -ge 0; $i--) {
      $p = $plan[$i]
      [void]$sb.Remove($p.Offset, $p.Old.Length)
      [void]$sb.Insert($p.Offset, $p.New)
    }
    $new = $script:L1.GetBytes($sb.ToString())
    if ($new.Length -ne $bytes.Length) { throw ((T 'PluginFailLen') + " $($bytes.Length) -> $($new.Length)") }
    [IO.File]::WriteAllBytes($assets, $new)
    return $plan.Count
  }

  if (-not (Test-Path -LiteralPath $bak)) { throw (T 'PluginNoBackup') }
  $btext = $script:L1.GetString([IO.File]::ReadAllBytes($bak))
  $bspan = Get-ReelSpan $btext
  if (($bspan[1] - $bspan[0]) -ne ($span[1] - $span[0])) { throw (T 'PluginBackupMismatch') }
  $current = $text.Substring($span[0], $span[1] - $span[0])
  $origin = $btext.Substring($bspan[0], $bspan[1] - $bspan[0])
  if ($current -eq $origin) { return 0 }
  $newText = $text.Substring(0, $span[0]) + $origin + $text.Substring($span[1])
  $new = $script:L1.GetBytes($newText)
  if ($new.Length -ne $bytes.Length) { throw ((T 'PluginFailLen') + " $($bytes.Length) -> $($new.Length)") }
  [IO.File]::WriteAllBytes($assets, $new)
  return 1
}
=======
>>>>>>> 510c292a48a875d18152ab1afee28234fa93c3d2
# ============================ 主窗口 ============================
[System.Windows.Forms.Application]::EnableVisualStyles()
$form = New-Object System.Windows.Forms.Form
$form.Text = (T 'Title')
$form.Size = New-Object System.Drawing.Size(1120, 700)
$form.MinimumSize = New-Object System.Drawing.Size(760, 420)
$form.StartPosition = 'CenterScreen'
$form.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 9)

$top = New-Object System.Windows.Forms.Panel
$top.Dock = 'Top'; $top.Height = 96; $top.Padding = New-Object System.Windows.Forms.Padding(0)

$lblHint = New-Object System.Windows.Forms.Label
$lblHint.SetBounds(10, 6, 900, 18); $lblHint.AutoEllipsis = $true
$lblTarget = New-Object System.Windows.Forms.Label
$lblTarget.SetBounds(10, 26, 18, 20)
$lblPath = New-Object System.Windows.Forms.Label
$lblPath.SetBounds(28, 26, 720, 20); $lblPath.AutoEllipsis = $true
$lblPath.ForeColor = [System.Drawing.Color]::FromArgb(70, 70, 70)
$btnBrowse = New-Object System.Windows.Forms.Button
$btnBrowse.SetBounds(760, 24, 92, 26)
$btnDetect = New-Object System.Windows.Forms.Button
$btnDetect.SetBounds(858, 24, 104, 26)
$lblLang = New-Object System.Windows.Forms.Label
$lblLang.SetBounds(10, 54, 60, 20)
$cmbLang = New-Object System.Windows.Forms.ComboBox
$cmbLang.SetBounds(72, 52, 130, 24)
$cmbLang.DropDownStyle = 'DropDownList'
foreach ($lc in $script:LangLabel.Keys) { [void]$cmbLang.Items.Add(($script:LangLabel[$lc])) }
$cmbLang.SelectedIndex = [array]::IndexOf(@($script:LangLabel.Keys), $script:LangCode)
$lblLegend = New-Object System.Windows.Forms.Label
$lblLegend.SetBounds(216, 54, 880, 20); $lblLegend.AutoEllipsis = $true
$lblLegend.ForeColor = [System.Drawing.Color]::FromArgb(100, 100, 100)
$lblVer = New-Object System.Windows.Forms.Label
$lblVer.SetBounds(10, 74, 1080, 18); $lblVer.AutoEllipsis = $true
$lblVer.ForeColor = [System.Drawing.Color]::FromArgb(90, 90, 90)
[void]$top.Controls.AddRange(@($lblHint, $lblTarget, $lblPath, $btnBrowse, $btnDetect, $lblLang, $cmbLang, $lblLegend, $lblVer))
[void]$form.Controls.Add($top)

$grid = New-Object System.Windows.Forms.DataGridView
$grid.Dock = 'Fill'
$grid.AllowUserToAddRows = $false
$grid.AllowUserToDeleteRows = $false
$grid.RowHeadersVisible = $false
$grid.SelectionMode = 'FullRowSelect'
$grid.MultiSelect = $false
$grid.AutoSizeColumnsMode = 'None'
$grid.EditMode = 'EditOnEnter'
$grid.BackgroundColor = [System.Drawing.Color]::White
$grid.BorderStyle = 'FixedSingle'
$grid.CellBorderStyle = 'SingleHorizontal'
$grid.RowTemplate.Height = 23
$grid.DefaultCellStyle.WrapMode = 'False'
$grid.ColumnHeadersHeightSizeMode = 'EnableResizing'
$grid.ColumnHeadersHeight = 30
$grid.ColumnHeadersVisible = $true
$grid.EnableHeadersVisualStyles = $false
$grid.AllowUserToResizeColumns = $false
$grid.ScrollBars = 'Vertical'
$grid.DefaultCellStyle.SelectionBackColor = [System.Drawing.Color]::FromArgb(226, 240, 255)
$grid.DefaultCellStyle.SelectionForeColor = [System.Drawing.Color]::Black
$grid.ColumnHeadersDefaultCellStyle.BackColor = [System.Drawing.Color]::FromArgb(240, 240, 240)
$grid.ColumnHeadersDefaultCellStyle.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 9, [System.Drawing.FontStyle]::Bold)

$defs = @(
  @{ N = '分类'; RO = $true },
  @{ N = '数值项'; RO = $true },
  @{ N = '单位'; RO = $true },
  @{ N = '默认'; RO = $true },
  @{ N = '当前'; RO = $false },
  @{ N = '说明'; RO = $true }
)
foreach ($d in $defs) {
  $col = New-Object System.Windows.Forms.DataGridViewTextBoxColumn
  $col.Name = $d.N; $col.ReadOnly = $d.RO; $col.SortMode = 'NotSortable'
  $col.MinimumWidth = 20
  [void]$grid.Columns.Add($col)
}
$btnCol = New-Object System.Windows.Forms.DataGridViewButtonColumn
$btnCol.Name = 'btnReset'; $btnCol.Width = 56
$btnCol.FlatStyle = 'Flat'
$btnCol.UseColumnTextForButtonValue = $true
[void]$grid.Columns.Add($btnCol)

# 自适应列宽: 窗口窄时压到最小, 宽时拉到最大, 永不出现横向滚动条
function Layout-Columns {
  if ($grid.IsDisposed) { return }
  $avail = $grid.ClientSize.Width - 4
  if ($avail -lt 200) { return }
  if ($grid.Controls) {
    foreach ($sb in $grid.Controls) {
      if ($sb -is [System.Windows.Forms.VScrollBar] -and $sb.Visible) { $avail -= ($sb.Width + 2); break }
    }
  }
  $items = @()
  foreach ($col in $grid.Columns) {
    if ($col.Name -eq 'btnReset') { continue }
    if (-not $script:WidPref.Contains($col.Name)) { continue }
    $items += [pscustomobject]@{
      Col = $col
      Min = [double]$script:WidMin[$col.Name]
      Pref = [double]$script:WidPref[$col.Name]
      Max = [double]$script:WidMax[$col.Name]
    }
  }
  if ($items.Count -eq 0) { return }
  $sumMin = ($items | Measure-Object -Property Min -Sum).Sum
  $sumPref = ($items | Measure-Object -Property Pref -Sum).Sum
  $sumMax = ($items | Measure-Object -Property Max -Sum).Sum
  $btn = [double]$btnCol.Width
  $need = [double]$avail - $btn
  if ($need -le $sumMin) {
    foreach ($it in $items) { $it.Col.Width = [int]$it.Min }
    return
  }
  if ($need -ge $sumMax) {
    # 有富余: 按 (Max-Pref) 权重放大, 剩余给说明列
    $extra = $need - $sumPref
    foreach ($it in $items) { $it.Col.Width = [int]$it.Pref }
    $owner = $items | Where-Object { $_.Col.Name -eq '说明' }
    if ($owner -and ($owner.Max - $owner.Pref) -gt 0) {
      $add = [Math]::Min($extra, $owner.Max - $owner.Pref)
      $owner.Col.Width = [int]($owner.Pref + $add); $extra -= $add
    }
    foreach ($it in $items) {
      if ($extra -le 0) { break }
      $room = $it.Max - $it.Col.Width
      if ($room -le 0) { continue }
      $add = [Math]::Min($extra, $room)
      $it.Col.Width = [int]($it.Col.Width + $add); $extra -= $add
    }
    return
  }
  if ($need -lt $sumPref) {
    $t = ($need - $sumMin) / [double]($sumPref - $sumMin)
    foreach ($it in $items) { $it.Col.Width = [int][Math]::Round($it.Min + ($it.Pref - $it.Min) * $t) }
  } else {
    $t = ($need - $sumPref) / [double]($sumMax - $sumPref)
    foreach ($it in $items) { $it.Col.Width = [int][Math]::Round($it.Pref + ($it.Max - $it.Pref) * $t) }
  }
  # 修正取整误差, 保证总宽不超过可用宽度
  $total = 0
  foreach ($it in $items) { $total += $it.Col.Width }
  $over = ($total - [int]$need)
  if ($over -gt 0) {
    foreach ($it in @($items | Sort-Object { $_.Col.Width - $_.Min } -Descending)) {
      if ($over -le 0) { break }
      $cut = [Math]::Min($over, ($it.Col.Width - $it.Min))
      if ($cut -lt 0) { $cut = 0 }
      $it.Col.Width = [int]($it.Col.Width - $cut); $over -= $cut
    }
  }
}
$grid.add_SizeChanged({ Layout-Columns })
$grid.add_ColumnHeadersHeightChanged({ })
[void]$form.Controls.Add($grid)

$bottom = New-Object System.Windows.Forms.Panel
$bottom.Dock = 'Bottom'; $bottom.Height = 58
$btnApply = New-Object System.Windows.Forms.Button
$btnApply.SetBounds(8, 12, 116, 32)
$btnResetAll = New-Object System.Windows.Forms.Button
$btnResetAll.SetBounds(130, 12, 128, 32)
$btnReload = New-Object System.Windows.Forms.Button
$btnReload.SetBounds(264, 12, 96, 32)
$btnRestore = New-Object System.Windows.Forms.Button
$btnRestore.SetBounds(366, 12, 96, 32)
$btnSettings = New-Object System.Windows.Forms.Button
$btnSettings.SetBounds(468, 12, 76, 32)
$btnAbout = New-Object System.Windows.Forms.Button
$btnAbout.SetBounds(550, 12, 76, 32)
$lblStatus = New-Object System.Windows.Forms.Label
$lblStatus.SetBounds(636, 18, 460, 20); $lblStatus.AutoEllipsis = $true
[void]$bottom.Controls.AddRange(@($btnApply, $btnResetAll, $btnReload, $btnRestore, $btnSettings, $btnAbout, $lblStatus))
[void]$form.Controls.Add($bottom)
<<<<<<< HEAD
# ---------- 插件栏 ----------
$script:pnlPlugin = New-Object System.Windows.Forms.Panel
$script:pnlPlugin.Dock = 'Bottom'; $script:pnlPlugin.Height = 84; $script:pnlPlugin.Padding = New-Object System.Windows.Forms.Padding(8, 4, 8, 4)
$script:gbPlugin = New-Object System.Windows.Forms.GroupBox
$script:gbPlugin.SetBounds(8, 2, 1088, 76)
$script:chkReel = New-Object System.Windows.Forms.CheckBox
$script:chkReel.SetBounds(14, 30, 380, 24)
$script:btnPluginRestore = New-Object System.Windows.Forms.Button
$script:btnPluginRestore.SetBounds(404, 28, 130, 28)
$script:lblPlugin = New-Object System.Windows.Forms.Label
$script:lblPlugin.SetBounds(548, 14, 528, 50)
$script:lblPlugin.AutoEllipsis = $true
[void]$script:gbPlugin.Controls.AddRange(@($script:chkReel, $script:btnPluginRestore, $script:lblPlugin))
[void]$script:pnlPlugin.Controls.Add($script:gbPlugin)
[void]$form.Controls.Add($script:pnlPlugin)

function Update-PluginUi {
  $a = Get-AssetsPath
  $script:pluginBusy = $true
  try {
    if (-not $a) {
      $script:chkReel.Enabled = $false
      $script:btnPluginRestore.Enabled = $false
      $script:chkReel.Checked = $false
      $script:lblPlugin.Text = (T 'PluginNoAssets')
    } else {
      $on = Test-ReelMax $a
      $script:chkReel.Enabled = $true
      $script:btnPluginRestore.Enabled = $true
      $script:chkReel.Checked = $on
      $script:lblPlugin.Text = $(if ($on) { T 'PluginStateOn' } else { T 'PluginStateOff' })
    }
  } catch {
    $script:chkReel.Enabled = $false
    $script:lblPlugin.Text = $_.Exception.Message
  } finally {
    $script:pluginBusy = $false
  }
}

$script:chkReel.add_CheckedChanged({
  param($s1, $e1)
  if ($script:pluginBusy) { return }
  try {
    $a = Get-AssetsPath
    $n = Set-ReelMax $a ([bool]$s1.Checked)
    Update-PluginUi
    if ($n -gt 0) { $lblStatus.Text = $(if ($s1.Checked) { T 'PluginApplied' } else { T 'PluginRemoved' }) }
  } catch {
    $script:pluginBusy = $true
    $s1.Checked = -not $s1.Checked
    $script:pluginBusy = $false
    [void][System.Windows.Forms.MessageBox]::Show($_.Exception.Message, (T 'DlgError'), 'OK', 'Error')
  }
})

$script:btnPluginRestore.add_Click({
  try {
    $a = Get-AssetsPath
    $n = Set-ReelMax $a $false
    Update-PluginUi
    $lblStatus.Text = $(if ($n -gt 0) { T 'PluginRemoved' } else { T 'PluginStateOff' })
  } catch {
    [void][System.Windows.Forms.MessageBox]::Show($_.Exception.Message, (T 'DlgError'), 'OK', 'Error')
  }
})
=======
>>>>>>> 510c292a48a875d18152ab1afee28234fa93c3d2
$form.Controls.SetChildIndex($grid, 0)

function Set-Status([string]$text, [string]$color) {
  $lblStatus.Text = $text
  $lblStatus.ForeColor = [System.Drawing.Color]::FromName($color)
}

$script:HdrKeys = [ordered]@{ '分类' = 'ColGroup'; '数值项' = 'ColName'; '单位' = 'ColUnit'
                              '默认' = 'ColDefault'; '当前' = 'ColCurrent'; '说明' = 'ColNote'; 'btnReset' = 'ColReset'; '恢复' = 'ColReset' }

function Resize-BottomButtons {
  $x = 8
  foreach ($b in @($btnApply, $btnResetAll, $btnReload, $btnRestore, $btnSettings, $btnAbout)) {
    $sz = [System.Windows.Forms.TextRenderer]::MeasureText($b.Text, $b.Font)
    $w = [Math]::Max(76, ($sz.Width + 26))
    $b.SetBounds($x, 12, $w, 32)
    $x += $w + 6
  }
  $lblStatus.SetBounds(($x + 2), 18, [Math]::Max(120, ($bottom.Width - $x - 12)), 20)
}

function Apply-Texts {
  $form.Text = (T 'Title')
  $lblHint.Text = (T 'Hint')
  $lblTarget.Text = (T 'Target')
  $lblLang.Text = (T 'Lang')
  $lblLegend.Text = (T 'Legend')
  $gv = Get-GameVersion $script:DllPath
  $verMsg = (TF 'IntroTested' @('0.30')) + '  '
  if ($gv) { $verMsg += (TF 'IntroFound' @($gv)) } else { $verMsg += (T 'IntroUnknown') }
  $lblVer.Text = $verMsg
  if ($gv -and ($gv -ne '0.30')) { $lblVer.ForeColor = [System.Drawing.Color]::Firebrick } else { $lblVer.ForeColor = [System.Drawing.Color]::FromArgb(90, 90, 90) }
  $btnBrowse.Text = (T 'Browse')
  $btnDetect.Text = (T 'Detect')
  $btnApply.Text = (T 'Apply')
  $btnResetAll.Text = (T 'ResetAll')
  $btnReload.Text = (T 'Reload')
  $btnRestore.Text = (T 'Restore')
  $btnSettings.Text = (T 'Settings')
  $btnAbout.Text = (T 'About')
  foreach ($k in $script:HdrKeys.Keys) {
    if ($grid.Columns.Contains($k)) { $grid.Columns[$k].HeaderText = (T $script:HdrKeys[$k]) }
  }
  $btnCol.Text = (T 'BtnReset')
  $cmbLang.SelectedIndex = [array]::IndexOf(@($script:LangLabel.Keys), $script:LangCode)
  $lblPath.Text = [string]$script:DllPath
<<<<<<< HEAD
  $script:gbPlugin.Text = (T 'PluginTab')
  $script:chkReel.Text = (T 'PluginReel')
  $script:btnPluginRestore.Text = (T 'PluginRestore')
  Update-PluginUi
=======
>>>>>>> 510c292a48a875d18152ab1afee28234fa93c3d2
  Resize-BottomButtons
}

function Load-Grid {
  $grid.Rows.Clear()
  try {
    $res = Read-AllValues $script:DllPath
    foreach ($r in $res.Rows) {
      $f = Format-Row $r
      $idx = $grid.Rows.Add($f.Group, $f.Name, $f.Unit, $f.Default, $f.Current, $f.Note, (T 'BtnReset'))
      $row = $grid.Rows[$idx]
      $row.Tag = $r
      if ($r.Item.Group -eq '完美防御') { $row.DefaultCellStyle.BackColor = [System.Drawing.Color]::FromArgb(243, 247, 255) }
      elseif ($r.Item.Group -eq '轮舞斩击') { $row.DefaultCellStyle.BackColor = [System.Drawing.Color]::FromArgb(246, 255, 244) }
      else { $row.DefaultCellStyle.BackColor = [System.Drawing.Color]::FromArgb(255, 251, 241) }
    }
    Set-Status (TF 'StLoaded' @($res.Rows.Count)) 'Green'
    Layout-Columns
  } catch {
    Set-Status ((T 'DlgError') + ': ' + $_.Exception.Message) 'Red'
    [void][System.Windows.Forms.MessageBox]::Show($_.Exception.Message, (T 'DlgError'), 'OK', 'Error')
  }
}

# ============================ 表格事件 ============================
$grid.add_CellContentClick({
  param($s, $e)
  if ($e.RowIndex -ge 0 -and $e.ColumnIndex -eq $grid.Columns['btnReset'].Index) {
    $row = $grid.Rows[$e.RowIndex]
    $row.Cells['当前'].Value = ('{0}' -f $row.Tag.Item.Default)
    $row.Cells['当前'].Style.BackColor = [System.Drawing.Color]::FromArgb(214, 240, 220)
  }
})

$grid.add_CellEndEdit({
  param($s, $e)
  if ($e.ColumnIndex -ne $grid.Columns['当前'].Index) { return }
  $row = $grid.Rows[$e.RowIndex]
  $cell = $row.Cells[$e.ColumnIndex]
  $val = [single]0
  if (-not [single]::TryParse([string]$cell.Value, [ref]$val)) {
    [void][System.Windows.Forms.MessageBox]::Show((TF 'MsgBadNumber' @([string]$cell.Value)), (T 'DlgWarn'))
    $cell.Value = ('{0}' -f $row.Tag.Current)
    $cell.Style.BackColor = [System.Drawing.Color]::White
    return
  }
  $msg = Test-Range $row $val
  if ($msg) {
    [void][System.Windows.Forms.MessageBox]::Show($msg, (T 'DlgWarn'))
    $cell.Value = ('{0}' -f $row.Tag.Current)
    $cell.Style.BackColor = [System.Drawing.Color]::White
    return
  }
  $cell.Style.BackColor = [System.Drawing.Color]::FromArgb(214, 240, 220)
})

# ============================ 路径 ============================
function Set-TargetDll([string]$dll) {
  $script:DllPath = $dll
  $script:SavedDll = $dll
  $lblPath.Text = $dll
  $script:SkillNames = Get-GameSkillNames $dll
<<<<<<< HEAD
  $script:AssetsPath = ''
  Load-Grid
  Apply-Texts
=======
  Load-Grid
>>>>>>> 510c292a48a875d18152ab1afee28234fa93c3d2
  Save-Settings
}

$btnBrowse.add_Click({
  $fbd = New-Object System.Windows.Forms.FolderBrowserDialog
  $fbd.Description = (T 'MsgNoDll')
  $fbd.ShowNewFolderButton = $false
  if ($fbd.ShowDialog() -ne 'OK') { return }
  try {
    $hit = @(Get-DllsUnderTree $fbd.SelectedPath 3)
    $hit = @($hit | Where-Object { $_ -and (Test-AliceDll $_) })
    if ($hit.Count -eq 0) {
      [void][System.Windows.Forms.MessageBox]::Show((T 'MsgNoDll'), (T 'DlgInfo'))
      return
    }
    Set-TargetDll $hit[0]
  } catch {
    [void][System.Windows.Forms.MessageBox]::Show($_.Exception.Message, (T 'DlgError'), 'OK', 'Error')
  }
})

$btnDetect.add_Click({
  $old = $btnDetect.Text
  $btnDetect.Enabled = $false
  Set-Status (T 'StScanning') 'DarkOrange'
  try {
    $hits = @(Find-GameDll 25)
    $hits = @($hits | Where-Object { $_ })
    if ($hits.Count -eq 0) {
      Set-Status (T 'StNoTarget') 'Red'
      [void][System.Windows.Forms.MessageBox]::Show((T 'StNoTarget'), (T 'DlgInfo'))
      return
    }
    $seen = @{}
    $uniq = @()
    foreach ($h in $hits) {
      $full = [IO.Path]::GetFullPath($h)
      if (-not $seen.ContainsKey($full)) { $seen[$full] = 1; $uniq += $full }
    }
    Set-TargetDll $uniq[0]
    if ($uniq.Count -gt 1) { Set-Status (TF 'StMulti' @($uniq.Count, $uniq[0])) 'DarkOrange' }
    else { Set-Status (TF 'StAutoFound' @($uniq[0])) 'Green' }
  } catch {
    Set-Status $_.Exception.Message 'Red'
  } finally {
    $btnDetect.Enabled = $true
    $btnDetect.Text = $old
  }
})

$cmbLang.add_SelectedIndexChanged({
  $code = @($script:LangLabel.Keys)[$cmbLang.SelectedIndex]
  if ($code -eq $script:LangCode) { return }
  Use-Language $code
  Apply-Texts
  Load-Grid
  Save-Settings
})

$btnReload.add_Click({
  if (-not $script:DllPath) { Set-Status (T 'StNoTarget') 'Red'; return }
  $script:SkillNames = Get-GameSkillNames $script:DllPath
  Load-Grid
})

$btnApply.add_Click({
  try {
    $changes = @()
    for ($i = 0; $i -lt $grid.Rows.Count; $i++) {
      $row = $grid.Rows[$i]
      $val = [single]0
      if (-not [single]::TryParse([string]$row.Cells['当前'].Value, [ref]$val)) {
        throw (TF 'MsgBadNumber' @([string]$row.Cells['当前'].Value))
      }
      if ([Math]::Abs($val - [single]$row.Tag.Current) -gt 0.0005) {
        $msg = Test-Range $row $val
        if ($msg) { throw $msg }
        $changes += [pscustomobject]@{ Item = $row.Tag.Item; Value = $val }
      }
    }
    if ($changes.Count -eq 0) { Set-Status (T 'StNoChange') 'Gray'; return }
    $bak = Write-Values $script:DllPath $changes
    foreach ($c in $changes) {
      for ($i = 0; $i -lt $grid.Rows.Count; $i++) {
        $row = $grid.Rows[$i]
        if ($row.Tag.Item.Id -eq $c.Item.Id) {
          $row.Tag.Current = $c.Value
          $row.Cells['当前'].Value = ('{0}' -f $c.Value)
          $row.Cells['当前'].Style.BackColor = [System.Drawing.Color]::White
        }
      }
    }
    $f = Format-Row $changes[0]
    Set-Status (TF 'StWritten' @($changes.Count, (Split-Path $bak -Leaf))) 'Green'
    Load-Grid
  } catch {
    $msg = $_.Exception.Message
    Set-Status $msg 'Red'
    [void][System.Windows.Forms.MessageBox]::Show($msg, (T 'DlgError'), 'OK', 'Error')
  }
})

$btnResetAll.add_Click({
  for ($i = 0; $i -lt $grid.Rows.Count; $i++) {
    $row = $grid.Rows[$i]
    $row.Cells['当前'].Value = ('{0}' -f $row.Tag.Item.Default)
    $row.Cells['当前'].Style.BackColor = [System.Drawing.Color]::FromArgb(214, 240, 220)
  }
  Set-Status (T 'StNoChange') 'DarkOrange'
})

$btnRestore.add_Click({
  $bak = "$($script:DllPath).bak"
  if (-not (Test-Path -LiteralPath $bak)) {
    [void][System.Windows.Forms.MessageBox]::Show($bak, (T 'DlgInfo'))
    return
  }
  $ans = [System.Windows.Forms.MessageBox]::Show(($bak), (T 'Restore'), 'YesNo', 'Question')
  if ($ans -ne 'Yes') { return }
  try {
    Copy-Item -LiteralPath $bak -Destination $script:DllPath -Force
    Load-Grid
    Set-Status (T 'Reload') 'Green'
  } catch {
    [void][System.Windows.Forms.MessageBox]::Show($_.Exception.Message, (T 'DlgError'), 'OK', 'Error')
  }
})

# ============================ 权限 / 对话框 ============================
function Get-IsAdmin {
  try {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $pr = New-Object Security.Principal.WindowsPrincipal($id)
    return $pr.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
  } catch { return $false }
}

function Test-DllWritable([string]$dll) {
  if (-not $dll -or -not (Test-Path -LiteralPath $dll)) { return @($false, 'missing') }
  try {
    $fs = [IO.File]::Open($dll, [IO.FileMode]::Open, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None)
    $fs.Close()
    return @($true, 'ok')
  } catch {
    return @($false, $_.Exception.Message)
  }
}

function Restart-Elevated {
  $args = "-NoProfile -ExecutionPolicy Bypass -STA -File `"$PSCommandPath`""
  Start-Process powershell -Verb RunAs -ArgumentList $args
  $form.Close()
}

function Show-ColumnWidths {
  $dlg = New-Object System.Windows.Forms.Form
  $dlg.Text = (T 'WidTitle')
  $dlg.Size = New-Object System.Drawing.Size(520, 520)
  $dlg.StartPosition = 'CenterParent'
  $dlg.FormBorderStyle = 'FixedDialog'
  $dlg.MaximizeBox = $false; $dlg.MinimizeBox = $false
  $dlg.TopMost = $true
  $tip = New-Object System.Windows.Forms.Label
  $tip.SetBounds(12, 10, 480, 46); $tip.Text = (T 'WidTip')
  [void]$dlg.Controls.Add($tip)
  $hMin = New-Object System.Windows.Forms.Label; $hMin.SetBounds(330, 62, 46, 18); $hMin.Text = (T 'WidMin')
  $hPref = New-Object System.Windows.Forms.Label; $hPref.SetBounds(382, 62, 46, 18); $hPref.Text = (T 'WidPref')
  $hMax = New-Object System.Windows.Forms.Label; $hMax.SetBounds(434, 62, 46, 18); $hMax.Text = (T 'WidMax')
  [void]$dlg.Controls.AddRange(@($hMin, $hPref, $hMax))
  $y = 84
  $spins = @{}
  foreach ($k in $script:WidPref.Keys) {
    $lbl = New-Object System.Windows.Forms.Label
    $lbl.SetBounds(14, ($y + 3), 120, 20)
    $lbl.Text = if ($script:HdrKeys.Contains($k)) { T $script:HdrKeys[$k] } else { $k }
    $box = @()
    $x = 140
    foreach ($pair in @(@('Min', 0), @('Pref', 1), @('Max', 2))) {
      $nm = New-Object System.Windows.Forms.NumericUpDown
      $nm.SetBounds($x, $y, 74, 24)
      $nm.Minimum = 24; $nm.Maximum = 1600; $nm.Increment = 4
      $src = switch ($pair[0]) { "Min" { $script:WidMin } "Pref" { $script:WidPref } default { $script:WidMax } }
      $nm.Value = [decimal]$src[$k]
      [void]$dlg.Controls.Add($nm)
      $box += $nm
      $x += 78
    }
    $b = New-Object System.Windows.Forms.Button
    $b.SetBounds(384, $y, 60, 24); $b.Text = (T 'WidResetOne')
    $b.Tag = $k
    $b.add_Click({
      param($s, $e)
      $kk = $s.Tag
      $script:spinRefs[$kk][0].Value = [decimal]$script:WidMin[$kk]
      $script:spinRefs[$kk][1].Value = [decimal]$script:WidPref[$kk]
      $script:spinRefs[$kk][2].Value = [decimal]$script:WidMax[$kk]
    })
    [void]$dlg.Controls.Add($b)
    [void]$dlg.Controls.Add($lbl)
    $spins[$k] = $box
    $y += 30
  }
  $btnSave = New-Object System.Windows.Forms.Button
  $btnSave.SetBounds(110, ($y + 12), 120, 32); $btnSave.Text = (T 'WidOk')
  $btnCancel = New-Object System.Windows.Forms.Button
  $btnCancel.SetBounds(248, ($y + 12), 120, 32); $btnCancel.Text = (T 'WidCancel')
  $script:spinRefs = $spins
  $btnCancel.add_Click({ param($s2, $e2) $s2.FindForm().Close() })
  $btnSave.add_Click({
    param($s2, $e2)
    foreach ($k in @($script:spinRefs.Keys)) {
      $mn = [int]$script:spinRefs[$k][0].Value; $pf = [int]$script:spinRefs[$k][1].Value; $mx = [int]$script:spinRefs[$k][2].Value
      if ($pf -lt $mn) { $pf = $mn }
      if ($mx -lt $pf) { $mx = $pf }
      $script:WidMin[$k] = $mn; $script:WidPref[$k] = $pf; $script:WidMax[$k] = $mx
    }
    Save-Settings
    Layout-Columns
    $s2.FindForm().Close()
  })
  [void]$dlg.Controls.AddRange(@($btnSave, $btnCancel))
  [void]$dlg.ShowDialog($form)
}

function Show-About {
  $dlg = New-Object System.Windows.Forms.Form
  $dlg.Text = (T 'IntroTitle')
  $dlg.Size = New-Object System.Drawing.Size(560, 300)
  $dlg.StartPosition = 'CenterScreen'
  $dlg.FormBorderStyle = 'FixedDialog'
  $dlg.MaximizeBox = $false; $dlg.MinimizeBox = $false
  $dlg.TopMost = $true
  $tested = '0.30'
  $found = Get-GameVersion $script:DllPath
  $lines = @()
  $lines += (TF 'IntroTested' @($tested))
  if ($found) { $lines += (TF 'IntroFound' @($found)) } else { $lines += (T 'IntroUnknown') }
  $warn = ($found -and $found -ne $tested)
  $tb = New-Object System.Windows.Forms.TextBox
  $tb.SetBounds(14, 12, 516, 150)
  $tb.Multiline = $true; $tb.ReadOnly = $true; $tb.ScrollBars = 'Vertical'; $tb.TabStop = $false
  $tb.BackColor = [System.Drawing.Color]::White
  $tb.Text = ($lines -join "`r`n")
  $tb.Select(0, 0)
  $lblW = New-Object System.Windows.Forms.Label
  $lblW.SetBounds(14, 168, 516, 44)
  $lblW.Text = if ($warn) { (T 'IntroMismatch') } else { '' }
  $lblW.ForeColor = [System.Drawing.Color]::FromArgb(180, 60, 0)
  $btnOk = New-Object System.Windows.Forms.Button
  $btnOk.SetBounds(212, 220, 120, 32); $btnOk.Text = (T 'IntroOk')
  $btnOk.add_Click({ param($s2, $e2) $s2.FindForm().Close() })
  [void]$dlg.Controls.AddRange(@($tb, $lblW, $btnOk))
  $dlg.add_FormClosed({ $script:SeenIntro = $true; Save-Settings; $script:dlgAbout = $null })
  $script:dlgAbout = $dlg
  [void]$dlg.Show($form)
}
$btnAbout.add_Click({ Show-About })

function Show-Settings {
  $dlg = New-Object System.Windows.Forms.Form
  $dlg.Text = (T 'SetTitle')
  $dlg.Size = New-Object System.Drawing.Size(620, 560)
  $dlg.StartPosition = 'CenterParent'
  $dlg.FormBorderStyle = 'FixedDialog'
  $dlg.MaximizeBox = $false; $dlg.MinimizeBox = $false
  $dlg.TopMost = $true

  $lAdmin = New-Object System.Windows.Forms.Label
  $lAdmin.SetBounds(14, 14, 580, 22)
  $isAdmin = Get-IsAdmin
  $wr = Test-DllWritable $script:DllPath
  $adminText = T 'AdminNo'
  if ($isAdmin) { $adminText = T 'AdminYes' }
  $wrText = T 'WritableNo'
  if ($wr[0]) { $wrText = T 'WritableYes' }
  $lAdmin.Text = (TF 'SetStatus' @($adminText, $wrText))
  $lAdmin.ForeColor = if ($wr[0]) { [System.Drawing.Color]::DarkGreen } else { [System.Drawing.Color]::Firebrick }

  $lLang = New-Object System.Windows.Forms.Label
  $lLang.SetBounds(14, 44, 100, 22); $lLang.Text = (T 'SetLang')
  $cbLang = New-Object System.Windows.Forms.ComboBox
  $cbLang.SetBounds(120, 42, 180, 24); $cbLang.DropDownStyle = 'DropDownList'
  foreach ($lc in $script:LangLabel.Keys) { [void]$cbLang.Items.Add($script:LangLabel[$lc]) }
  $cbLang.SelectedIndex = [array]::IndexOf(@($script:LangLabel.Keys), $script:LangCode)

  $lTol = New-Object System.Windows.Forms.Label
  $lTol.SetBounds(14, 80, 190, 22); $lTol.Text = (T 'SetTol')
  $numTol = New-Object System.Windows.Forms.NumericUpDown
  $numTol.SetBounds(210, 78, 80, 24); $numTol.DecimalPlaces = 1
  $numTol.Minimum = 1; $numTol.Maximum = 100; $numTol.Increment = 0.5
  $numTol.Value = [decimal]$script:TolFactor
  $chkUnlock = New-Object System.Windows.Forms.CheckBox
  $chkUnlock.SetBounds(14, 108, 360, 24); $chkUnlock.Text = (T 'SetUnlock')
  $chkUnlock.Checked = $script:UnlockRange

  $bWidth = New-Object System.Windows.Forms.Button
  $bWidth.SetBounds(14, 140, 140, 30); $bWidth.Text = (T 'SetWidthDlg')
  $bTest = New-Object System.Windows.Forms.Button
  $bTest.SetBounds(162, 140, 140, 30); $bTest.Text = (T 'SetTestWrite')
  $bAdmin = New-Object System.Windows.Forms.Button
  $bAdmin.SetBounds(310, 140, 160, 30); $bAdmin.Text = (T 'SetElevate')
  if ($isAdmin) { $bAdmin.Enabled = $false }

  $lRisk = New-Object System.Windows.Forms.Label
  $lRisk.SetBounds(14, 182, 200, 22); $lRisk.Text = (T 'SetRisk')
  $tbRisk = New-Object System.Windows.Forms.TextBox
  $tbRisk.SetBounds(14, 206, 580, 220)
  $tbRisk.Multiline = $true; $tbRisk.ReadOnly = $true; $tbRisk.ScrollBars = 'Vertical'
  $tbRisk.BackColor = [System.Drawing.Color]::White
  $tbRisk.Text = (T 'SetRiskText')

  $bOk = New-Object System.Windows.Forms.Button
  $bOk.SetBounds(360, 440, 110, 32); $bOk.Text = (T 'WidOk')
  $bCancel = New-Object System.Windows.Forms.Button
  $bCancel.SetBounds(482, 440, 110, 32); $bCancel.Text = (T 'SetClose')

  $script:uiNumTol = $numTol
  $script:uiChkUnlock = $chkUnlock
  $script:uiCbLang = $cbLang
  $script:uiRiskBox = $tbRisk
  $chkUnlock.add_CheckedChanged({
    if ($script:uiChkUnlock.Checked) {
      $ans = [System.Windows.Forms.MessageBox]::Show((T 'SetUnlockRisk'), (T 'DlgWarn'), 'YesNo', 'Warning')
      if ($ans -ne 'Yes') { $script:uiChkUnlock.Checked = $false; return }
      $script:uiRiskBox.BackColor = [System.Drawing.Color]::MistyRose
    } else {
      $script:uiRiskBox.BackColor = [System.Drawing.Color]::White
    }
  })
  $bTest.add_Click({
    $r = Test-DllWritable $script:DllPath
    if ($r[0]) { [void][System.Windows.Forms.MessageBox]::Show(((T 'WritableYes') + "`r`n" + [string]$script:DllPath), (T 'DlgInfo')) }
    else { [void][System.Windows.Forms.MessageBox]::Show(((T 'WritableNo') + "`r`n" + [string]$r[1]), (T 'DlgError'), 'OK', 'Error') }
  })
  $bAdmin.add_Click({ Restart-Elevated })
  $bWidth.add_Click({ Show-ColumnWidths })
  $bCancel.add_Click({ param($s2, $e2) $s2.FindForm().Close() })
  $bOk.add_Click({
    param($s2, $e2)
    $script:TolFactor = [single]$script:uiNumTol.Value
    $script:UnlockRange = [bool]$script:uiChkUnlock.Checked
    $script:SeenIntro = $true
    Save-Settings
    $s2.FindForm().Close()
    Use-Language @($script:LangLabel.Keys)[$script:uiCbLang.SelectedIndex]
    Apply-Texts
    Load-Grid
  })
  [void]$dlg.Controls.AddRange(@($lAdmin, $lLang, $cbLang, $lTol, $numTol, $chkUnlock, $bWidth, $bTest, $bAdmin, $lRisk, $tbRisk, $bOk, $bCancel))
  [void]$dlg.ShowDialog($form)
}
$btnSettings.add_Click({ Show-Settings })

# ============================ 启动流程 ============================
$form.add_Shown({
  Apply-Texts
  if (-not $script:DllPath -or -not (Test-Path -LiteralPath $script:DllPath)) {
    Set-Status (T 'StScanning') 'DarkOrange'
    $hits = @(Find-GameDll 20) | Where-Object { $_ }
    $hits = @($hits)
    if ($hits.Count -gt 0) {
      Set-TargetDll $hits[0]
      Set-Status (TF 'StAutoFound' @($hits[0])) 'Green'
    } else {
      $fbd = New-Object System.Windows.Forms.FolderBrowserDialog
      $fbd.Description = (T 'MsgNoDll')
      $fbd.ShowNewFolderButton = $false
      if ($fbd.ShowDialog() -eq 'OK') {
        $found = @(Get-DllsUnderTree $fbd.SelectedPath 3) | Where-Object { $_ -and (Test-AliceDll $_) }
        $found = @($found)
        if ($found.Count -gt 0) { Set-TargetDll $found[0] }
        else { Set-Status (T 'MsgNoDll') 'Red' }
      } else {
        Set-Status (T 'StNoTarget') 'Red'
      }
    }
  } else {
    $script:SkillNames = Get-GameSkillNames $script:DllPath
    Load-Grid
  }
  Layout-Columns
  $script:tmrIntro = New-Object System.Windows.Forms.Timer
  $script:tmrIntro.Interval = 500
  $script:tmrIntro.add_Tick({
    $script:tmrIntro.Stop()
    if (-not $script:SeenIntro) { Show-About }
  })
  $script:tmrIntro.Start()
})

$form.add_FormClosed({ Save-Settings })
[void]$form.ShowDialog()

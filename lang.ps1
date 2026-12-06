# 语言包: 4 种语言 (zh-cn / zh-tw / en / ja)
# 结构与用法: $script:LD = & (Join-Path $PSScriptRoot 'lang.ps1')
@{
'zh-cn' = @{
  Ui = @{
    Title = 'Alice in Cradle 数值编辑器 (ver.030)'
    Hint = '操作: 双击[当前]单元格改值 -> 点[应用/保存]。改的是 DLL 常量，需重启游戏生效。'
    Legend = '列含义: 默认=游戏原值 | 当前=即将写入 DLL 的值 | 单位: 帧(1/60 秒)/倍/点'
    Target = '目标: '
    Browse = '浏览...'
    Detect = '自动检测'
    Lang = '语言'
    Apply = '应用 / 保存'
    ResetAll = '全部恢复默认'
    Reload = '重新读取'
    Restore = '还原备份'
    Settings = '设置'
    About = '关于'
    ColGroup = '分类'; ColName = '数值项'; ColUnit = '单位'
    ColDefault = '默认(原值)'; ColCurrent = '当前(写入)'; ColNote = '说明'; ColReset = '恢复'
    BtnReset = '默认'
    UnitF = '帧'; UnitX = '倍'; UnitPt = '点'
    NoteFrames = '  [{0} 帧 = {1} ms]'
    StLoaded = '已读取 {0} 项'
    StNoChange = '没有改动'
    StWritten = '已写入 {0} 项 (备份 {1})'
    StAutoFound = '已自动找到: {0}'
    StScanning = '正在自动检测游戏目录(最多 25 秒)...'
    StMulti = '找到 {0} 个副本，已用第一个: {1}'
    StNoTarget = '未设置目标 DLL，可点[浏览...]或[自动检测]'
    DlgInfo = '提示'; DlgWarn = '警告'; DlgError = '错误'
    MsgBadNumber = '请输入数字: {0}'
    MsgOutRange = '超出允许范围 [{0} ~ {1}] {2}（当前容差 {3} 倍，可在[设置]里调整或解除限制）'
    MsgNoDll = '该目录下没有找到 *_Data\Managed\Assembly-CSharp.dll，请选到游戏根目录或版本目录。'
    MsgAnchor = '锚点未命中: {0} ({1}::{2})'
    MsgWriteFail = '写入失败(游戏可能正在运行，请先关闭游戏): {0}'
    SetTitle = '设置'
    SetLang = '界面语言'
    SetTol = '输入范围容差倍数'
    SetUnlock = '解除输入范围限制'
    SetUnlockRisk = '解除后可以填入任意数值，极端值可能导致游戏崩溃、存档异常或成就失效。确定解除?'
    SetWidthDlg = '列宽(间距)...'
    SetTestWrite = '测试写入权限'
    SetElevate = '以管理员身份重启'
    SetRisk = '风险说明与还原'
    SetRiskText = '1) 每次写入前会自动备份为 Assembly-CSharp.dll.bak，且只在备份不存在时创建，所以备份永远是原版。`r`n2) 主界面[还原备份]可一键恢复原版 DLL。`r`n3) 数值越界可能导致动作卡死、无敌时间异常或游戏崩溃。`r`n4) 修改前请退出游戏，否则 DLL 被占用无法写入。`r`n5) 单位约定: 1 帧 = 1/60 秒; 倍 = 倍率; 点 = 护盾能量。'
    SetClose = '关闭'
    SetStatus = '当前权限: {0} | DLL 状态: {1}'
    AdminYes = '管理员'; AdminNo = '普通用户'
    WritableYes = '可写入'; WritableNo = '不可写入'
    WidTitle = '列宽设置'
    WidTip = '每列可设 最小 / 首选 / 最大 宽度(像素)。窗口变窄时先压到最小，变宽时最多拉到最大；首选是默认显示宽度。'
    WidMin = '最小'; WidPref = '首选'; WidMax = '最大'
    WidResetOne = '默认'; WidResetAll = '全部恢复默认'
    WidOk = '确定'; WidCancel = '取消'
    IntroTitle = '关于 / 版本说明'
    IntroTested = '本程序在 Alice in Cradle v{0} 上测试通过。'
    IntroFound = '检测到的游戏版本: v{0}'
    IntroUnknown = '未能从路径判断游戏版本'
    IntroMismatch = '注意: 版本与测试版本不一致，方法/数值可能已经变化，若提示[锚点未命中]请勿强行写入。'
    IntroOk = '知道了'
  }
  Items = @{
    jg_window   = @('受付窗口','松开护盾键后多少帧内被击中算完美防御(判定区间)')
    jg_nodam    = @('无伤时间下限','完美防御成功后至少无敌的帧数(与攻击自带无伤时间取大)')
    jg_hitlock  = @('位移锁','完美防御成功后禁止位移的帧数')
    jg_sink     = @('下沉锁','完美防御成功后禁止蹲伏/下沉的帧数')
    jg_slow_len = @('慢动作时长','完美防御慢动作持续帧数')
    jg_slow_rate= @('慢动作倍率','慢动作时世界流速(1=正常, 0.03125=1/32 速)')
    ev_window   = @('输入窗口','弹反/完美防御成功后多少帧内可输入 方向+Z 发动轮舞')
    ev_attack   = @('攻击判定帧','第几帧开始发出攻击判定')
    ev_finish   = @('收招帧','第几帧判定结束并转入收招')
    ev_release  = @('释放帧','第几帧进入可取消的后摇')
    ev_end      = @('动作结束帧','第几帧动作彻底结束')
    sb_parry    = @('反弹判定帧','冲击前多少帧内可弹开正面可弹攻击(本技能无独立无敌帧)')
    sb_len      = @('动作总长','护盾冲击动作总帧数')
    sb_apply    = @('攻击生效时间','护盾冲击特效/判定生效帧数')
    sb_radius   = @('判定半径','扩散判定半径(乘 CLENB)')
    sb_cost     = @('护盾消耗','每次冲击消耗的护盾能量')
    sb_recover  = @('护盾恢复锁','冲击后护盾停止回复的帧数')
    sb_stand    = @('起身帧','第几帧切回站姿(可闪避)')
  }
  Groups = @{
    justguard = '完美防御'; evade_dancing = '轮舞斩击'; guard_bush = '护盾冲击'
  }
}
'zh-tw' = @{
  Ui = @{
    Title = 'Alice in Cradle 數值編輯器 (ver.030)'
    Hint = '操作: 雙擊[當前]儲存格改值 -> 點[套用/儲存]。改的是 DLL 常數，需重啟遊戲生效。'
    Legend = '欄位意義: 預設=遊戲原值 | 當前=即將寫入 DLL 的值 | 單位: 幀(1/60 秒)/倍/點'
    Target = '目標: '
    Browse = '瀏覽...'
    Detect = '自動偵測'
    Lang = '語言'
    Apply = '套用 / 儲存'
    ResetAll = '全部還原預設'
    Reload = '重新讀取'
    Restore = '還原備份'
    Settings = '設定'
    About = '關於'
    ColGroup = '分類'; ColName = '數值項'; ColUnit = '單位'
    ColDefault = '預設(原值)'; ColCurrent = '當前(寫入)'; ColNote = '說明'; ColReset = '還原'
    BtnReset = '預設'
    UnitF = '幀'; UnitX = '倍'; UnitPt = '點'
    NoteFrames = '  [{0} 幀 = {1} ms]'
    StLoaded = '已讀取 {0} 項'
    StNoChange = '沒有變更'
    StWritten = '已寫入 {0} 項 (備份 {1})'
    StAutoFound = '已自動找到: {0}'
    StScanning = '正在自動偵測遊戲目錄(最多 25 秒)...'
    StMulti = '找到 {0} 個副本，已使用第一個: {1}'
    StNoTarget = '未設定目標 DLL，可點[瀏覽...]或[自動偵測]'
    DlgInfo = '提示'; DlgWarn = '警告'; DlgError = '錯誤'
    MsgBadNumber = '請輸入數字: {0}'
    MsgOutRange = '超出允許範圍 [{0} ~ {1}] {2}（目前容差 {3} 倍，可在[設定]裡調整或解除限制）'
    MsgNoDll = '此目錄下找不到 *_Data\Managed\Assembly-CSharp.dll，請選到遊戲根目錄或版本目錄。'
    MsgAnchor = '錨點未命中: {0} ({1}::{2})'
    MsgWriteFail = '寫入失敗(遊戲可能正在執行，請先關閉遊戲): {0}'
    SetTitle = '設定'
    SetLang = '介面語言'
    SetTol = '輸入範圍容差倍數'
    SetUnlock = '解除輸入範圍限制'
    SetUnlockRisk = '解除後可以填入任意數值，極端值可能導致遊戲崩潰、存檔異常或成就失效。確定解除?'
    SetWidthDlg = '欄寬(間距)...'
    SetTestWrite = '測試寫入權限'
    SetElevate = '以系統管理員身分重啟'
    SetRisk = '風險說明與還原'
    SetRiskText = '1) 每次寫入前會自動備份為 Assembly-CSharp.dll.bak，且只在備份不存在時建立，所以備份永遠是原版。`r`n2) 主介面[還原備份]可一鍵還原原版 DLL。`r`n3) 數值越界可能導致動作卡死、無敵時間異常或遊戲崩潰。`r`n4) 修改前請關閉遊戲，否則 DLL 被占用無法寫入。`r`n5) 單位約定: 1 幀 = 1/60 秒; 倍 = 倍率; 點 = 護盾能量。'
    SetClose = '關閉'
    SetStatus = '目前權限: {0} | DLL 狀態: {1}'
    AdminYes = '系統管理員'; AdminNo = '一般使用者'
    WritableYes = '可寫入'; WritableNo = '不可寫入'
    WidTitle = '欄寬設定'
    WidTip = '每欄可設 最小 / 首選 / 最大 寬度(像素)。視窗變窄時先壓到最小，變寬時最多拉到最大；首選是預設顯示寬度。'
    WidMin = '最小'; WidPref = '首選'; WidMax = '最大'
    WidResetOne = '預設'; WidResetAll = '全部還原預設'
    WidOk = '確定'; WidCancel = '取消'
    IntroTitle = '關於 / 版本說明'
    IntroTested = '本程式在 Alice in Cradle v{0} 上測試通過。'
    IntroFound = '偵測到的遊戲版本: v{0}'
    IntroUnknown = '無法從路徑判斷遊戲版本'
    IntroMismatch = '注意: 版本與測試版本不一致，方法/數值可能已經變動，若提示[錨點未命中]請勿強行寫入。'
    IntroOk = '知道了'
  }
  Items = @{
    jg_window   = @('受付窗口','放開護盾鍵後多少幀內被擊中算完美防禦(判定區間)')
    jg_nodam    = @('無傷時間下限','完美防禦成功後至少無敵的幀數(與攻擊自帶無傷時間取大)')
    jg_hitlock  = @('位移鎖','完美防禦成功後禁止位移的幀數')
    jg_sink     = @('下沉鎖','完美防禦成功後禁止蹲伏/下沉的幀數')
    jg_slow_len = @('慢動作時長','完美防禦慢動作持續幀數')
    jg_slow_rate= @('慢動作倍率','慢動作時世界流速(1=正常, 0.03125=1/32 速)')
    ev_window   = @('輸入窗口','彈開/完美防禦成功後多少幀內可輸入 方向+Z 發動輪舞')
    ev_attack   = @('攻擊判定幀','第幾幀開始發出攻擊判定')
    ev_finish   = @('收招幀','第幾幀判定結束並轉入收招')
    ev_release  = @('釋放幀','第幾幀進入可取消的後搖')
    ev_end      = @('動作結束幀','第幾幀動作徹底結束')
    sb_parry    = @('反彈判定幀','衝擊前多少幀內可彈開正面可彈攻擊(本技能無獨立無敵幀)')
    sb_len      = @('動作總長','護盾衝擊動作總幀數')
    sb_apply    = @('攻擊生效時間','護盾衝擊特效/判定生效幀數')
    sb_radius   = @('判定半徑','擴散判定半徑(乘 CLENB)')
    sb_cost     = @('護盾消耗','每次衝擊消耗的護盾能量')
    sb_recover  = @('護盾回復鎖','衝擊後護盾停止回復的幀數')
    sb_stand    = @('起身幀','第幾幀切回站姿(可閃避)')
  }
  Groups = @{
    justguard = '完美防禦'; evade_dancing = '輪舞斬擊'; guard_bush = '護盾衝擊'
  }
}
'en' = @{
  Ui = @{
    Title = 'Alice in Cradle Value Editor (ver.030)'
    Hint = 'Double-click a [Current] cell to edit, then press [Apply / Save]. These are DLL constants; restart the game to take effect.'
    Legend = 'Columns: Default = original value | Current = value to be written | Units: frames (1/60 s) / x (multiplier) / pt (shield energy)'
    Target = 'Target: '
    Browse = 'Browse...'
    Detect = 'Auto-detect'
    Lang = 'Language'
    Apply = 'Apply / Save'
    ResetAll = 'Reset all'
    Reload = 'Reload'
    Restore = 'Restore backup'
    Settings = 'Settings'
    About = 'About'
    ColGroup = 'Group'; ColName = 'Value'; ColUnit = 'Unit'
    ColDefault = 'Default'; ColCurrent = 'Current'; ColNote = 'Description'; ColReset = 'Reset'
    BtnReset = 'Default'
    UnitF = 'frames'; UnitX = 'x'; UnitPt = 'pt'
    NoteFrames = '  [{0} frames = {1} ms]'
    StLoaded = 'Loaded {0} entries'
    StNoChange = 'No changes'
    StWritten = 'Wrote {0} entries (backup: {1})'
    StAutoFound = 'Auto-detected: {0}'
    StScanning = 'Auto-detecting game folder (up to 25 s)...'
    StMulti = 'Found {0} copies, using the first one: {1}'
    StNoTarget = 'No target DLL set. Use [Browse...] or [Auto-detect].'
    DlgInfo = 'Info'; DlgWarn = 'Warning'; DlgError = 'Error'
    MsgBadNumber = 'Please enter a number: {0}'
    MsgOutRange = 'Out of allowed range [{0} ~ {1}] {2} (tolerance {3}x; change it in [Settings])'
    MsgNoDll = 'No *_Data\Managed\Assembly-CSharp.dll found here. Pick the game root folder or its version folder.'
    MsgAnchor = 'Anchor not found: {0} ({1}::{2})'
    MsgWriteFail = 'Write failed (the game may be running, please close it first): {0}'
    SetTitle = 'Settings'
    SetLang = 'Language'
    SetTol = 'Input range tolerance (x)'
    SetUnlock = 'Remove input range limit'
    SetUnlockRisk = 'Any value will be accepted. Extreme values may crash the game or break saves/achievements. Continue?'
    SetWidthDlg = 'Column widths...'
    SetTestWrite = 'Test write access'
    SetElevate = 'Restart as administrator'
    SetRisk = 'Risk and restore'
    SetRiskText = '1) The original DLL is backed up as Assembly-CSharp.dll.bak before the first write (created once, never overwritten).`r`n2) [Restore backup] in the main window puts the original back in one click.`r`n3) Extreme values can freeze animations, break invulnerability timing, or crash the game.`r`n4) Close the game before writing, otherwise the DLL is locked.`r`n5) Units: 1 frame = 1/60 s; x = multiplier; pt = shield energy.'
    SetClose = 'Close'
    SetStatus = 'Privilege: {0} | DLL: {1}'
    AdminYes = 'Administrator'; AdminNo = 'Standard user'
    WritableYes = 'writable'; WritableNo = 'not writable'
    WidTitle = 'Column widths'
    WidTip = 'Per column: Min / Preferred / Max width in pixels. Widths shrink to Min when the window gets narrow, and grow up to Max when it gets wide.'
    WidMin = 'Min'; WidPref = 'Pref'; WidMax = 'Max'
    WidResetOne = 'Default'; WidResetAll = 'Reset all'
    WidOk = 'OK'; WidCancel = 'Cancel'
    IntroTitle = 'About / Version'
    IntroTested = 'This tool was tested on Alice in Cradle v{0}.'
    IntroFound = 'Detected game version: v{0}'
    IntroUnknown = 'Could not determine the game version from the path'
    IntroMismatch = 'Warning: the version differs from the tested one. Method layout may have changed; do not force a write if [Anchor not found] appears.'
    IntroOk = 'Got it'
  }
  Items = @{
    jg_window   = @('Parry window','Frames after releasing the shield key in which a hit still counts as a perfect guard')
    jg_nodam    = @('Min. invuln frames','Minimum invulnerability after a perfect guard (max of this and the attack own value)')
    jg_hitlock  = @('Move lock','Frames of movement lock after a perfect guard')
    jg_sink     = @('Crouch lock','Frames in which crouch/sink is blocked after a perfect guard')
    jg_slow_len = @('Slow-mo length','Duration of the slow motion after a perfect guard')
    jg_slow_rate= @('Slow-mo rate','World time scale during slow motion (1 = normal, 0.03125 = 1/32 speed)')
    ev_window   = @('Input window','Frames after a parry/perfect guard in which direction+Z starts Dancing Slash')
    ev_attack   = @('Hit frame','Frame at which the hitbox appears')
    ev_finish   = @('Recovery frame','Frame at which the hitbox ends and recovery starts')
    ev_release  = @('Release frame','Frame at which the action becomes cancellable')
    ev_end      = @('Action end','Frame at which the action fully ends')
    sb_parry    = @('Parry window','Frames in which a frontal parryable attack is deflected (no real invulnerability)')
    sb_len      = @('Total length','Total frames of the Shield Bash action')
    sb_apply    = @('Active frame','Frame at which the effect/hitbox becomes active')
    sb_radius   = @('Radius','Spread hitbox radius (x CLENB)')
    sb_cost     = @('Shield cost','Shield energy consumed per bash')
    sb_recover  = @('Recover lock','Frames in which shield recovery is stopped after a bash')
    sb_stand    = @('Stand-up frame','Frame at which Noel returns to standing (can dodge)')
  }
  Groups = @{
    justguard = 'Perfect Guard'; evade_dancing = 'Dancing Slash'; guard_bush = 'Shield Bash'
  }
}
'ja' = @{
  Ui = @{
    Title = 'Alice in Cradle 数値エディタ (ver.030)'
    Hint = '操作: [現在]セルをダブルクリックで編集 -> [適用 / 保存] を押す。DLL の定数を書き換えるため、反映にはゲーム再起動が必要。'
    Legend = '列の意味: デフォルト=ゲーム本来の値 | 現在=DLL に書き込む値 | 単位: フレーム(1/60 秒)/倍/ポイント'
    Target = '対象: '
    Browse = '参照...'
    Detect = '自動検出'
    Lang = '言語'
    Apply = '適用 / 保存'
    ResetAll = '全て初期値に戻す'
    Reload = '再読み込み'
    Restore = 'バックアップを復元'
    Settings = '設定'
    About = '情報'
    ColGroup = '分類'; ColName = '項目'; ColUnit = '単位'
    ColDefault = 'デフォルト'; ColCurrent = '現在値'; ColNote = '説明'; ColReset = '戻す'
    BtnReset = '初期値'
    UnitF = 'F'; UnitX = '倍'; UnitPt = 'pt'
    NoteFrames = '  [{0} フレーム = {1} ms]'
    StLoaded = '{0} 項目を読み込みました'
    StNoChange = '変更はありません'
    StWritten = '{0} 項目を書き込みました (バックアップ: {1})'
    StAutoFound = '自動検出: {0}'
    StScanning = 'ゲームフォルダを自動検出中 (最大 25 秒)...'
    StMulti = '{0} 個のコピーが見つかりました。最初のものを使用: {1}'
    StNoTarget = '対象 DLL が未設定です。[参照...] か [自動検出] を使ってください'
    DlgInfo = '情報'; DlgWarn = '警告'; DlgError = 'エラー'
    MsgBadNumber = '数値を入力してください: {0}'
    MsgOutRange = '許容範囲 [{0} ~ {1}] {2} を超えています (現在の許容倍率 {3} 倍、[設定] で変更可)'
    MsgNoDll = 'このフォルダに *_Data\Managed\Assembly-CSharp.dll が見つかりません。ゲームのルートかバージョンフォルダを選んでください。'
    MsgAnchor = 'アンカーが見つかりません: {0} ({1}::{2})'
    MsgWriteFail = '書き込み失敗 (ゲームが起動中の可能性があります。先に終了してください): {0}'
    SetTitle = '設定'
    SetLang = '表示言語'
    SetTol = '入力許容倍率'
    SetUnlock = '入力範囲の制限を解除'
    SetUnlockRisk = '任意の値を入力できるようになります。極端な値はゲームのフリーズやセーブ破損を招く恐れがあります。解除しますか?'
    SetWidthDlg = '列幅...'
    SetTestWrite = '書き込み権限をテスト'
    SetElevate = '管理者として再起動'
    SetRisk = 'リスクと復元'
    SetRiskText = '1) 初回書き込み前に Assembly-CSharp.dll.bak として自動バックアップされます (一度だけ作成、上書きなし)。`r`n2) メイン画面の [バックアップを復元] で一発で元に戻せます。`r`n3) 極端な値は動作の停止、無敵時間の異常、ゲームのクラッシュを招く恐れがあります。`r`n4) 書き込み前にゲームを終了してください (DLL がロックされます)。`r`n5) 単位: 1 フレーム = 1/60 秒、倍 = 倍率、pt = シールド値。'
    SetClose = '閉じる'
    SetStatus = '権限: {0} | DLL: {1}'
    AdminYes = '管理者'; AdminNo = '一般ユーザー'
    WritableYes = '書き込み可'; WritableNo = '書き込み不可'
    WidTitle = '列幅の設定'
    WidTip = '列ごとに 最小 / 標準 / 最大 の幅(ピクセル)を設定できます。ウィンドウが狭いときは最小まで縮み、広いときは最大まで広がります。'
    WidMin = '最小'; WidPref = '標準'; WidMax = '最大'
    WidResetOne = '初期値'; WidResetAll = '全て初期値に戻す'
    WidOk = 'OK'; WidCancel = 'キャンセル'
    IntroTitle = '情報 / バージョン'
    IntroTested = 'このツールは Alice in Cradle v{0} で動作確認しています。'
    IntroFound = '検出したゲームのバージョン: v{0}'
    IntroUnknown = 'パスからゲームのバージョンを判定できませんでした'
    IntroMismatch = '注意: 確認したバージョンと異なります。メソッド構成が変わっている可能性があるため、[アンカーが見つかりません] が出た場合は書き込まないでください。'
    IntroOk = 'OK'
  }
  Items = @{
    jg_window   = @('受付フレーム','シールドキーを離してから何フレーム以内の被弾がジャストガードになるか')
    jg_nodam    = @('無敵フレーム下限','ジャストガード成功後の最低無敵フレーム(攻撃側の値と大きい方を採用)')
    jg_hitlock  = @('移動ロック','ジャストガード成功後に移動を禁止するフレーム数')
    jg_sink     = @('しゃがみロック','ジャストガード成功後にしゃがみ/沈み込みを禁止するフレーム数')
    jg_slow_len = @('スローモーション長','ジャストガード時のスロー継続フレーム数')
    jg_slow_rate= @('スローモーション倍率','スロー中の世界速度(1=通常, 0.03125=1/32 速)')
    ev_window   = @('入力受付','弾き/ジャストガード成功後、方向+Z で輪舞を出せるフレーム数')
    ev_attack   = @('攻撃判定フレーム','何フレーム目で攻撃判定が出るか')
    ev_finish   = @('収招フレーム','何フレーム目で判定が終わり収招に入るか')
    ev_release  = @('解放フレーム','何フレーム目でキャンセル可能な後隙に入るか')
    ev_end      = @('動作終了フレーム','何フレーム目で動作が完全に終わるか')
    sb_parry    = @('弾き判定フレーム','シールドバッシュ開始から何フレーム以内で正面の弾ける攻撃を弾けるか(この技に独立した無敵は無い)')
    sb_len      = @('動作総フレーム','シールドバッシュ動作の総フレーム数')
    sb_apply    = @('効果発生日','エフェクト/判定が有効になるフレーム')
    sb_radius   = @('判定半径','拡散判定の半径 (CLENB 倍)')
    sb_cost     = @('シールド消費','1 回のバッシュで消費するシールド値')
    sb_recover  = @('回復停止フレーム','バッシュ後にシールド回復が止まるフレーム数')
    sb_stand    = @('立ち復帰フレーム','何フレーム目で立ち姿勢に戻るか(回避可能)')
  }
  Groups = @{
    justguard = 'ジャストガード'; evade_dancing = '輪舞斬撃'; guard_bush = 'シールドバッシュ'
  }
}
}

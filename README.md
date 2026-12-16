# 版本v0.2 新增輪盤插件(修復版)
# Alice in Cradle 数值编辑器 (ver.030)

给单机游戏 Alice in Cradle 修改判定帧数值的小工具（PowerShell + WinForms 图形界面）。

- 不是内存修改器，直接改 `Assembly-CSharp.dll` 里的 IL 常量，改完重启游戏生效。
- 首次写入前自动备份为 `Assembly-CSharp.dll.bak`（只创建一次，永远是原版）。
- 18 项数值：完美防御 / 轮舞斩击 / 护盾冲击 的判定帧、位移锁、护盾消耗等。
- 4 种界面语言：简体中文 / 繁體中文 / English / 日本語（设置里切换，或跟随系统）。
- 自动检测游戏目录：带运行中进程抓取、Steam 库扫描和磁盘搜索。

## 用法

1. 关闭游戏（DLL 被占用时无法写入）。
2. 双击 `运行.bat`（需要 Windows 自带的 PowerShell 5.1，无需安装任何东西）。
3. 程序会自动找游戏；找不到就点 [浏览...] 选到游戏根目录（含 `AliceInCradle_Data` 的那一层）。
4. 双击表格 [当前] 单元格改数值，点 [应用 / 保存]。
5. 想还原：主界面 [还原备份]，或把 `Assembly-CSharp.dll.bak` 改回 `Assembly-CSharp.dll`。

## 单位

| 单位 | 含义 |
| --- | --- |
| 帧 | 1/60 秒（游戏按 60 帧固定步长跑逻辑），界面里会同时给出毫秒换算 |
| 倍 | 倍率，例如慢动作 0.03125 = 1/32 速 |
| 点 | 护盾能量数值 |

## 数值项

| 分组 | 数值项 | 默认 |
| --- | --- | --- |
| 完美防御 | 受付窗口 | 10 帧（166 ms，松手后判定） |
| 完美防御 | 无伤时间下限 | 67.2 帧 |
| 完美防御 | 位移锁 / 下沉锁 | 144 / 120 帧 |
| 完美防御 | 慢动作时长 / 倍率 | 84 帧 / 0.03125 |
| 轮舞斩击 | 输入窗口 | 25 帧（417 ms） |
| 轮舞斩击 | 攻击判定 / 收招 / 释放 / 结束 | 39 / 43 / 79 / 94 帧 |
| 护盾冲击 | 反弹判定帧 / 动作总长 | 18 / 70 帧 |
| 护盾冲击 | 攻击生效 / 判定半径 | 18 帧 / 1.5 倍 CLENB |
| 护盾冲击 | 护盾消耗 / 恢复锁 / 起身帧 | 90 / 90 / 47 |

## 输入范围

默认按「默认值的 1/4 ~ 4 倍」限制输入，防止手滑写成 100000 把游戏搞崩。
在 [设置] 里可以改容差倍数，或勾选 [解除输入范围限制]（会先弹风险提示）。

## 列宽自适应

表格不会出现横向滚动条：窗口变窄时各列自动压到「最小宽度」，变宽时最多拉到「最大宽度」。
[设置] -> [列宽...] 可以逐列调整 最小 / 首选 / 最大 三档，配置存在 `settings.json`。

## 自动检测原理

按顺序尝试：

1. `settings.json` 里上次用过的路径
2. 正在运行的 `AliceInCradle*.exe` 所在目录（抓进程，最准）
3. Steam `libraryfolders.vdf` 里所有库的 `steamapps/common`（只查名字含 alice / cradle 的目录）
4. 磁盘搜索：常见目录优先，然后各盘 BFS（深度 4，跳过系统目录），最多 25 秒

候选必须有 `*_Data\Managed\Assembly-CSharp.dll` 结构，并额外校验目录名或 exe 名含 alice / cradle，
避免误认其它 Unity 游戏。

## 界面语言

`lang.ps1` 内置简体中文 / 繁體中文 / English / 日本語 四套文案。
表格里的技能分类名会尝试从游戏自己的语言包 `StreamingAssets/localization/<lang>/<lang>_tx_skill.txt`
读取官方译名（例如日文「ジャストガード」「輪舞斬撃」），读不到就用内置文案兜底。

## 文件结构

```
AliceValueEditor.ps1   主程序（界面 + PE/IL 读写）
lang.ps1               四语言文案
lib/Mono.Cecil.dll     解析 .NET 程序集的依赖（MIT）
运行.bat               启动脚本
settings.json          运行后生成：路径 / 语言 / 容差 / 列宽
```

## 注意

- 只对 **Alice in Cradle v0.30** 的 `Assembly-CSharp.dll` 做过测试；其它版本方法布局可能不同，
  若提示「锚点未命中」请勿强行写入。
- 修改常量属于本地单机玩法调整，请勿用于联机或传播修改后的游戏本体。
- 游戏本体与资源版权归原作者（Nanolith / ひなゆめ）所有，本工具与作者无关。

## License

MIT。见 `LICENSE`。
## 转轮必出最高 (reelmax.ps1)

游戏左下角「转轮」抽的不是写死的代码，而是 `resources.assets` 里一张明文数据表（TextAsset），结构如下：

```
/* ___ GRADE1 ___ */        品质轮盘 1：每行一个可能结果
GRADE0 / GRADE1 / GRADE2
%RARE 1                     该轮盘的稀有度(影响出现概率)
/* ___ COUNT_ADD2 ___ */
COUNT_ADD1 ... COUNT_ADD4
/* ___ COUNT_MUL1 ___ */
COUNT_MUL1 / COUNT_MUL2
/* ___ ADD_MONEY ___ */
ADD_MONEY10 / 20 / 30
/* ___ RANDOM ___ */        混合轮盘
```

`nel.ReelManager.initReelScript()` 读出每个 section 后调用 `ItemReelContainer.shuffle()`
（内部是 `XX.X.shuffle()`，位于 `unsafeAssem.dll`）对该表做**整表洗牌**，再从中取结果。
所以「让每一行都是最大值」就等于「必出最高」。

```powershell
.\reelmax.ps1 -DryRun     # 预览会改哪些行
.\reelmax.ps1             # 打补丁(先备份 resources.assets.bak)
.\reelmax.ps1 -Restore    # 还原
```

替换规则（全部等长，字节数不变，不会破坏 assets 偏移）：

| 家族 | 原值 | 改为 |
|---|---|---|
| GRADE0~3 | 6 字节 | `GRADE4` |
| COUNT_ADD0~4 | 10 字节 | `COUNT_ADD5` |
| COUNT_MUL1 | 10 字节 | `COUNT_MUL2` |
| ADD_MONEY10/20 | 11 字节 | `ADD_MONEY30` |

只改 86 个字节（每个数字位 1 字节），`RANDOM` 混合轮盘也会一起变成最大值。
物品本身的掉落（`itemreel` 表、品质抽取 `obtainInfo.getRandomGrade()`）不受影响。

## 插件: 轮盘最大值 (界面内开关)

主界面底部「插件」栏: 勾选 **轮盘最大值(只影响下方轮盘, 不影响随机产物)** 即生效, 取消勾选或点
「还原原版表」即可复原。全部操作只动 `resources.assets` 里的轮盘表字节。

原理与"两个表"的模型:

| 文件 | 内容 | 用途 |
|---|---|---|
| `resources.assets` | 当前生效的表 | 游戏实际读取 |
| `resources.assets.bak` | 原版表(首次启用时自动生成) | 卸载时写回 |

两种表长度完全相同(每个数字位 1 字节), 所以"启用/卸载"就是把这段字节在两个状态之间互换,
不会破坏 assets 的内部偏移, 也不会影响其它资源。写入前后都会校验文件长度不变。

勾选 = 把每个 section 的每一行换成该 section 的最大值: `GRADE*`→`GRADE4`,
`COUNT_ADD*`→`COUNT_ADD5`, `COUNT_MUL1`→`COUNT_MUL2`, `ADD_MONEY10/20`→`ADD_MONEY30`。
取消勾选 = 从 `.bak` 取出原始表字节覆盖回去(逐字节与原版一致)。

命令行等价物: `reelmax.ps1`(参数 `-DryRun` / `-Restore`)。

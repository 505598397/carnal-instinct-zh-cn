# Carnal Instinct 简体中文汉化

非官方独立汉化 **v0.3.4-qwen4（2026-12-29，修复 3D 书籍/字条等 5 个缺失中文回退字体的 `UFont` 空白显示热修版）**，面向 **Carnal Instinct Steam Build v0.7.95.16435 / UE 5.5.4 (CL-40574608)**（`DefaultGame.ini` `ProjectVersion=0.5.01`）。

本版在 `v0.2.0-reviewed` 基线上，使用本地 **Qwen4 (`qwen4-35b-a3b-ud-q8_k_xl`, `reasoning_effort=low`)** 完成了：
1. **全部 15,720 条语言资源**（含 15,629 条基线 + **91 条新增玩家可见 `FText`**）的整体润色与新译，彻底替换原有 10,660 条 Argos 机翻。
2. **全部 3 张任务数据表（930 个 `NameProperty` 显示字段 + 54 个嵌入 `FText`）** 的整体润色与重新打包；所有非显示字节、导入导出表与内部引用与原版游戏 100% 逐字节一致。
3. **系统性根因排查**：确认了“已有任务说明仍显示英文”的五大技术原因（详见下文）。

## 下载与安装

下载独立发布包 `CarnalInstinct_Independent_zhCN_v0.3.4-qwen4.zip`（或直接从仓库 [patch](patch/) 目录获取）。

### 方式一：一键安装（推荐）

1. 退出游戏，并备份自己的存档。
2. 将压缩包**完整解压**到普通文件夹（不要在压缩软件内直接双击运行）。
3. 双击根目录下的 `一键安装汉化.bat`：
   - 脚本会自动检测 `CarnalInstinct` 游戏目录（未找到时弹窗选择包含 `Carnal_Instinct_UE5` 的根目录）。
   - 自动读取并校验 [SHA256SUMS](SHA256SUMS) 与游戏主程序 SHA-256，复制全部 10 个补丁文件后逐文件复核并写入回执 `.ci-zh-installed.json`。
   - 可选静默命令行参数：
     ```powershell
     powershell -NoProfile -ExecutionPolicy Bypass -File _installer\install.ps1 -GameDir "<游戏根目录>" -NonInteractive
     ```

### 方式二：手动安装

1. 退出游戏，并备份自己的存档。
2. 如果安装过其他汉化，将其补丁文件移出游戏的 `Paks` 文件夹，避免覆盖冲突。保留游戏本体文件。
3. 将压缩包内 `patch` 文件夹中的 `Carnal_Instinct_UE5` 复制到游戏根目录。
4. 确认以下**十个文件**位于 `Carnal_Instinct_UE5/Content/Paks/`，然后启动游戏。

```text
pakchunk998-IndependentText_P.pak
pakchunk997-IndependentQuests_P.pak
pakchunk997-IndependentQuests_P.utoc
pakchunk997-IndependentQuests_P.ucas
pakchunk996-IndependentForms_P.pak
pakchunk996-IndependentForms_P.utoc
pakchunk996-IndependentForms_P.ucas
pakchunk994-IndependentFonts_P.pak
pakchunk994-IndependentFonts_P.utoc
pakchunk994-IndependentFonts_P.ucas
```

补丁同时提供 `en` 和 `zh-Hans-CN` 两份完全一致的 `Game.locres`（v3），一般无需额外切换游戏语言。文件校验值见 [SHA256SUMS](SHA256SUMS)。本包不附带字体，依赖游戏环境自带的中文字体回退。

## v0.3.4-qwen4 热修说明

- **修复 3D 书籍 / 字条翻开后整页不显示中文（空白页）Bug（如 `马厩主管的字条`、`苍白高墙之下` 及全部 26 本可读文本）**：
  - 根因：全量扫描游戏内全部 12 个 `UFont` 资产发现，**恰有 5 个 `UFont` 缺少 `FCompositeFont.FallbackTypeface`**（无中文回退字体）：
    - `BlueprintSystems/Books/Fonts/EagleLake-Regular_Font`（仅 367 个拉丁字形，且其 TTF `.notdef` 字形轮廓为 0 字节，导致缺失的中文字符被直接绘制成纯空白而非方框）
    - `BlueprintSystems/Books/Fonts/Sabuthian_Font`（仅 144 个字形，用于 `BP_Book_BeneathThePaleWall`）
    - `HQUI/ProHUDV2/Fonts/F_Roboto` 与 `HQUI/ProHUDV2/Fonts/F_RobotoCondensed`（`WB_ProHUDV2` 通知控件引用）
    - `MSL_Toolkit/localization_system/data/fonts/roboto/Roboto`
  - 修复：新增独立 Zen 字体回退补丁 **`pakchunk994-IndependentFonts_P.{pak,utoc,ucas}`**（`ContainerId=0xebc516ebeaf724f9`），为上述 5 个 `UFont` 写入游戏本体已自带的 `/Game/HQUI/ProHUDV2/DemoContent/Fonts/BarlowCondensed/NotoSansSC-Medium`（30,892 个字形，覆盖本项目全部 3,057 个唯一非 ASCII 字符、缺字 0）作为 `FallbackTypeface`，**零嵌入任何外部字体二进制文件**。5/5 均通过 `retoc verify` 与 `retoc to-legacy --version UE5_5` 回读校验（每项精确 `+30 B` `.uexp`、`+174 B` `CookedHeaderSize`）。

## v0.3.3-qwen4 紧急热修说明

- **修复 NiceSettings 延迟/帧生成选项 4 个关键词被破坏（影响 `v0.3.0` / `v0.3.1` / `v0.3.2`）**：
  - 根因：`WB_Master_SettingsMenu::ExecuteUbergraph` 读取 `WB_Master_OptionSwitcher` 本地化文本执行 `Contains("nvidia")` / `Contains("reflex")` / `Contains("boost")` / `Contains("intel")` / `Contains("xell")` / `Contains("amd")` / `Contains("anti lag")` / `Contains("dlss")` / `Contains("fsr")` / `Contains("xess")` / `Contains("tsr")` / `Contains("dlaa")`。此前 `NVIDIA Reflex`（误译 `英伟达 Reflex` 缺 `nvidia`）、`NVIDIA Reflex with Boost`（缺 `boost`）、`Intel XeLL 2`（缺 `intel`）、`AMD Anti Lag 2`（缺 `anti lag`）破坏了蓝图判定，导致 RTX 4060 在开启 `r.Streamline.Load.DLSSG=1` 时可能异常关闭 Reflex。
  - 修复：将上述 4 键与 `NVIDIA DLSS` / `AMD FSR` / `Intel XeSS` / `TSR` 共 8 键纳入精确逻辑键保护（总计 **704 个精确键**）；将 `Native AA (DLAA)`、`NVIDIA DLSS Frame Generation`、`AMD FSR Frame Generation`、`Intel XeFG` 纳入子串守卫（总计 **7 个子串守卫**），并接入校验器硬拦截。
- **修复 `pakchunk996-IndependentForms_P` 的 `FIoContainerHeader.ContainerId` 与 `.utoc` 头不一致**：
  - 对齐为 `TocHeader.ContainerId == FIoContainerHeader.ContainerId == ContainerHeaderChunkId[0..8]`（`0x99bde291e3f700b9`），并在 `build_forms_patch.py --verify` 中新增硬校验。
- **关于玩家提交的两份 D3D12 崩溃诊断包（诚实说明）**：
  - 崩溃 #1（`FSceneViewState_Destroy` `+0x28b19e3` 读取 `0xffffffffffffffff`，同时 `GameThread` 位于 Streamline DLSS-G `190_E658703`）；崩溃 #2（`FMallocBinned2` `+0x11268f1` 堆空闲链表损坏）。上述堆栈同时高度吻合 UE 5.5 D3D12 + NVIDIA Streamline DLSS 帧生成（`r.Streamline.Load.DLSSG=1`）在双显卡笔记本/虚拟显示器/电池供电模式下的稳定性问题。建议先升级至 `v0.3.3-qwen4`；若仍闪退，请尝试暂时关闭帧生成、插电运行或添加 `-d3d11` 启动参数。

## v0.3.2-qwen4 紧急热修说明

- **修复形态神龛（`WB_FormScreen`）“无法解锁或变形任何角色”Bug（影响 `v0.2.0` / `v0.3.0` / `v0.3.1`）**：
  - 根因：点击 `Button_UnlockTransform` 时，原版蓝图读取 `Text_UnlockTransform->GetText()` 并转为字符串，先后执行两次不区分大小写的 Kismet `Contains` 判断：`Contains(..., "UNLOCK")`（触发消耗精华解锁弹窗与 `Unlock Form`）和 `Contains(..., "TRANSFORM")`（触发 `Transform`）。纯中文译文不含上述英文子串，导致点击按钮无响应。
  - 修复：将 3 条键改为保留所需英文子串的双语安全译文：
    - `CED3C6504D9DFC2410A2CB874560B0CB` / `EA902E5E45B5DCA8A3AC53AB546EF9D7`（`UNLOCK FORM`）→ **`解锁形态 (UNLOCK)`**
    - `5313C83347B4DAAF04E66FA8204FC4E6`（`TRANSFORM AND CUSTOMISE`）→ **`变形与自定义 (TRANSFORM)`**
  - 同步将 `20D1A2844E4BCDE8FF3EE9B9A9B32774`（`[Additonal Options to Add]`，编辑器占位符）加入精确逻辑键保护列表；受保护规则总计 **696 个精确键 + 3 个子串守卫 = 699 条**，并接入自动化校验器硬拦截。
- **修复 `export_diagnostics.ps1` 导出完成后误报 `Access is denied`（退出码 `1`）**：
  - 根因：`ZipFile::CreateFromDirectory` 刚生成诊断包后，`finally` 块在 `$ErrorActionPreference = 'Stop'` 下删除临时目录 `$StageRoot` 时偶发被杀软/资源管理器短暂占用，引发原生 `Win32Exception` 绕过 `-ErrorAction SilentlyContinue`。
  - 修复：在 `finally` 中重置 `$ErrorActionPreference = 'Continue'`、等待 `150ms` 并以 `try/catch` 兜底清理。
- **关于“任务地图图标残留 / 死亡后消失”反馈的核验结论**：
  - 经排查原版 `bp_quest_actor` / `bp_quest_component` / `bp_quest_marker` / `Minimap_Widget` 与 930 个任务表字段，地图标记生命周期仅依赖 Actor 对象引用，与汉化文本无关；属于 *Carnal Instinct* 原版抢先体验已知 Bug（临时缓解：在任务日志中重新追踪任务，或存档回主菜单重进）。

## v0.3.1-qwen4 紧急热修说明

- **修复“左键无法攻击、只能右键格挡”致命 Bug（同时修复上游 `v0.2.0` 潜伏缺陷）**：
  - 根因：`MontageManagerComponent` 调用 `GetEnumeratorUserFriendlyName(E_MontageAction)` → `Conv_StringToName` → `GetDataTableRowFromName(DT_Player_* / DT_*AI*)`，而原版 DataTable `RowName` 为英文原名（`LightAttack`、`HeavyAttack`、`RollForward`、`DrawWeapon`、`Block`、`Parry`、`Death`、`Execute` 等）。`v0.2.0` 已误译 12 个单词条目，`v0.3.0` 补译了其余 17 个驼峰条目，导致第一次左键攻击就无法查到攻击蒙太奇。
  - 修复：保留全部 **134 个内部 `UserDefinedEnum`**（共 **676 个键**，含 `E_MontageAction` 29、`E_WeaponSubtype` 11、`E_GraphicsCommandTemplates` 8、`E_Menus` 3、`E_Sounds` 5、`E_Gender` 3、`E_DynamicSex_Progress` 5、`E_ClimaxValueType` 4、`e_cageID` 5、`enum_quest_result` 3、`E_Activity` 8、`E_ApplyEffectMethod` 2、`E_EffectType` 10、`E_SaveType` 4、`E_AutosaveTimer` 4、`E_FormTreeTypes` 11、`E_ItemSlot` 22 等）及 **19 个非枚举蓝图逻辑键**（`r.DepthOfFieldQuality {1}`、`[user desktop resolution]`、`Custom`、`Unlimited`、以及 `DT_Menu` 中被 `AC_RadialMenu::HandleItemSelected` / `W_MenuItem` 用作 `SwitchString` / `RowName` 查找的 7+7 个 `DisplayName` 键）为**英文原文**；合计 **695 个受保护逻辑键**（其中 669 个由中文回退为英文、26 个原为英文）。
  - 保留 **4 个经核验为纯 UI 展示的枚举**（共 68 键）继续显示中文：`E_StatType`（46）、`E_ItemRarity`（7）、`E_ItemType`（11）、`E_BuffEffectCategory`（4）。径向菜单**说明文本（Description）**仍保持中文。
  - 新增自动化守卫校验：若后续译文再次误译上述 695 个逻辑键，校验器直接报错拦截。

## v0.3.0-qwen4 更新日志

- **全量 Qwen4 整体润色**：基于 `v0.2.0-reviewed` 与 3,387 条术语表，对全部 `localization.jsonl`（14,998 条润色 + 422 条新译 + 300 条纯数字/占位符透传）和全部任务表字段（984 条润色 + 13 条新译 + 2 条透传）完成单并发整体润色。
  - 修复典型 Argos 机翻硬伤，如 `Preloading Shaders`：`预装阴影` → **`预载着色器`**，`DURABILITY CUSTOMIZER`：`监狱长` → **`耐久自定义器`**。
  - 统一核心专名与 UI 术语：`费尔雷克`（Felreq）、`法拉克`（Farak）、`金辉牧团`（Gilded Fold）、`莫斯温`（Moswen）、`特法拉`（Tefahra）、`达玛瑞斯`（Damaris）、`凯斯拉`（Kethra）、`妮努`（Nenu）、`卡哈`（Khaa）、`库玛`（Khoomah）、`克泰什`（Q'tesh）、`克塔维`（Q'Tawi）、`阿迪兽`（Aadi）、`技能`（Ability）、`设备`（Lovense 硬件 Toy），并保留 `Lovense` 品牌名。
  - 保留 100% 占位符、富文本/方括号前缀标签（修复上游 135 处丢失 `[tag]` 前缀问题）、换行符与首尾拼接空格。
  - 人工复核并修正 22 处夹杂英文/错别字细节（含任务表 `basics` 残留与句式语病），并追加复核修正 24 处残留英文/专名不统一（`Q'tesh`/`克特什`/`奎特什`→`克泰什`、`Q'Tawi`→`克塔维`、`Aadi`→`阿迪兽`、`though`/`surely`/拟声词与 `EEDE9880` 残缺提示句）以及 `5829FD1F` `CARNAL`→`欲望`（保留主标题 logo `CARNAL INSTINCT` 不变），最终校验 `errors=0`、`quarantined=0`、`refusals=0`。
- **补齐 91 条玩家可见 `FText`**：从全量 13,913 个 cooked `.uasset` 离线扫描中筛选出 91 条此前遗漏的玩家可见文字（`DSS2` 界面与提示 76 条、`DynamicSex` 提示 8 条、世界交互提示 7 条），排除 ASR 唇形文本、开发日志与插件内部枚举。
- **任务包纯净重构**：直接从原版游戏 `quest_list`、`quest_objectives`、`quest_sub_objectives` 的 Zen `.uasset` 出发，仅追加新译 `FName`（通过 UE 5.5 `CityHash64` 校验）并更新 930 个已验证的显示槽位索引，导入导出表、依赖表与所有非显示字节与原版 100% 一致，并通过 `retoc verify` 与 `retoc to-legacy --version UE5_5` 回读校验。
- **补齐 125 个形态与生殖器表纯展示 `StrProperty`（`pakchunk996-IndependentForms_P.{pak,utoc,ucas}`）**：从 `pakchunk1014-Windows.utoc` 中无损提取并重构 `DT_FormUnlocks`（53 个 `FormName_3` + 48 个 `SidePanelDescription_54` 完整种族背景介绍 = **101** 项）与 `DT_DongUnlocks`（11 个 `FormName_3` + 13 个 `Skins_71[].Name_13` = **24** 项）。79 个独立原文全部复用已过审的 Qwen4 终版译文（UTF-16LE 负长度编码），更新 `CookedSerialSize` 与 `ContainerHeader` v4 `ImportedPackages`（6+26），所有非显示字段与导入导出表 100% 逐字节一致，通过 `retoc verify` 与 `retoc to-legacy --version UE5_5`（2/2）。
- **同类问题全量排查（1,158 张精确 DataTable + 13,913 个 `.uasset`）**：
  - Gap B：10 张自定义外观 `NameProperty` 表（如 `DT_MakeupColours`、`DT_tattooColours`、`DT_tattooTable` 等）被蓝图直接用于 `EqualEqual_NameName` 比较，属于混合/查找键，本版严格排除以防逻辑损坏。
  - Gap C：扫描发现 35 个 UI 控件中含 149 处无键 `CultureInvariant` `FText`（其中角色界面可见 `Points Available:`、`Arcana`、`Presence` 等，另有大量未使用的 HQUI 模板默认值）；作为独立后续事项跟踪。
  - Gap D：未发现遗漏的玩家可见非 32 位十六进制 `FText` 键（0 项）。

## 当前范围与校验统计

| 内容 | 数量 |
| --- | ---: |
| 语言资源条目（`Game.locres` v3） | 15,720 |
| 包含中文的条目 | 14,717 |
| 受保护的内部枚举 / 蓝图逻辑键（保持英文） | 704 精确键 + 7 子串守卫（134 个枚举 676 键 + 28 个非枚举键 + 7 个子串守卫） |
| 相对 v0.2.0 净新增玩家可见 `FText` | 91 |
| 任务表 `quest_list`（68 行） | 100/100 显示字段 + 54 个嵌入 `FText` |
| 任务表 `quest_objectives`（333 行） | 654/654 显示字段 |
| 任务表 `quest_sub_objectives`（123 行） | 176/176 显示字段 |
| 形态表 `DT_FormUnlocks`（53 行，绕过 `Game.locres`） | 101/101 `StrProperty`（53 名称 + 48 介绍） |
| 形态表 `DT_DongUnlocks`（12 行，绕过 `Game.locres`） | 24/24 `StrProperty`（11 名称 + 13 皮肤名） |
| `translations/quests.jsonl` / `forms.json` | 822 / 125 |
| `translations/reviewed.json` | 12,385 |
| 字体回退补丁 `pakchunk994-IndependentFonts_P`（零嵌入字体） | 5/5 缺失 CJK 回退的 `UFont` 指向内置 `NotoSansSC-Medium`（3,057 字 0 缺字） |
| 校验脚本错误 / 隔离 / 拒答 | 0 / 0 / 0 |

### 实机验证范围（诚实说明）

- **已实机验证（`v0.3.1-qwen4`）**：在 `Steam Build v0.7.95.16435`（`-d3d11`、新存档、跳过序章进入大世界）下正常挂载无崩溃，完成启动、着色器预载（`预载着色器`）、主菜单、存档栏选择、新游戏设置、世界加载、HUD 指南针与初始任务追踪（`假面` / `寻找幸存者` / `调查奇怪的方尖碑` / `搜索西部·北部·南部·中部`）、**完整战斗循环**（左键第 1 下自动拔剑 `DrawWeapon` → 连续左键挥砍 #2/#3/#4 并伴随耐力下降与前移 → 右键格挡防御姿态 → 松开格挡后立即左键挥砍 #5 → `Space` 翻滚闪避）、**径向菜单**（`Tab`，8 个受保护英文条目名 + 中文中心说明 `此处显示当前悬停项目的描述。`）、物品栏、暂停菜单与角色界面（`无形者`、`欲望 1`、`可用点数：3`、`奥术`、`存在感`、`E_StatType` 中文属性面板、`金辉牧团声望 中立`）验证，无方框乱码；`WM_CLOSE` 正常退出码 `0`；卸载全部补丁后通过原包归档一致性校验。
- **尚未覆盖**：完整通关游玩、全量 NPC 对话实机逐句复核、实地打开世界内的形态神龛（`WB_FormScreen` 背景介绍面板）实机截图核验，以及已有旧存档的缓存对比实机复测（见下文）。

## 为什么少数任务说明或提示仍可能显示英文？

1. **旧存档缓存（主要原因）**：游戏的 `s_quest_savegame` 结构会把已接取任务的 `quest_data_11`、`description_list_15`、`objective_list_17` 与 `objective_data_20` 快照写入存档 `.sav` 文件。仅安装资源补丁**无法刷新已接取任务的旧缓存文本**。请在新接取的任务或新建存档中验证中文；不要为了刷新文字删除自己的进度。
2. **原游戏 `FText` GUID 碰撞（6 组）**：原游戏在多个不同资源中复用了相同的 `(namespace, key)` GUID（例如 `46F3B5964E1F608B3CC452907AF88D84` 被 `Return to Damaris` / `Return to Moswen` / `Return to mission area` 共用，`5727918746AD848557F5F983DE227854` 被 4 条径向/外观解锁提示共用）。单个 `Game.locres` 文件对同一 `(namespace, key)` 只能保存一条 `sourceHash`，因此其余变体会回退为英文。
3. **15 条蓝图硬编码字面量**：全量扫描发现 3 条 `EX_TextConst`（`CultureInvariant`）与 12 条玩家可见蓝图 `EX_StringConst` 字面量无法由 `Game.locres` 覆盖。为避免修改 cooked 蓝图字节码引发跳转偏移崩溃风险，本版未直接改写这些蓝图资源。

## 崩溃排查与一键导出诊断日志

### 遇到 Bug 一键导出诊断日志

如果遇到攻击/交互异常、闪退、界面错乱或与其他 Mod 冲突，双击根目录下的 `一键导出诊断日志.bat`（或静默执行 `powershell -NoProfile -ExecutionPolicy Bypass -File _installer\export_diagnostics.ps1 -GameDir "<游戏根目录>" -OutDir "<输出目录>" -NonInteractive`）：
- **100% 只读**：不修改游戏文件或存档。
- **自动脱敏与隐私保护**：严格排除 `.sav` 存档、`.dmp` 内存转储与截图；所有日志/配置/JSON 中的用户名、电脑名与个人目录路径均自动脱敏。
- 在当前目录生成 `CarnalInstinct-Diag-时间.zip`（含系统信息、主程序哈希、Paks/冲突 Mod 清单、补丁校验状态、最新日志/配置/崩溃 XML 文本与可选玩家备注），提交 Issue 时附上该压缩包即可。

### 历史崩溃记录

沿用 `v0.2.0-reviewed` 的记录：曾有玩家反馈在旧版中击败费尔雷克后进入对话动画时偶发崩溃，但后续使用独立存档副本复测已完成过场且未复现。**未确认偶发崩溃根因，本版不宣称修复崩溃。** 如遇崩溃，请保留自己的 `SaveGames` 并附带游戏版本、触发操作与报错信息反馈。

## 卸载

- **方式一：一键卸载（推荐）**：退出游戏后，双击根目录下的 `一键卸载汉化.bat`（或静默执行 `powershell -NoProfile -ExecutionPolicy Bypass -File _installer\uninstall.ps1 -GameDir "<游戏根目录>" -NonInteractive`）。仅移除 `pakchunk*-Independent*_P.{pak,utoc,ucas}` 与 `.ci-zh-installed.json`，绝不触碰原始游戏文件或存档。
- **方式二：手动卸载**：退出游戏，将安装时添加的十个 `Independent` 文件（`pakchunk994*`、`pakchunk996*`、`pakchunk997*`、`pakchunk998*`）移出 `Paks` 文件夹即可。不要移除原始 `pakchunk0`、`global` 等游戏文件。若此前通过其他方式修改过存档中的任务文字，卸载资源补丁不会还原这些存档文字。

## 校对与贡献

- [translations/localization.jsonl](translations/localization.jsonl)：15,720 条语言资源的原文、译文、键、哈希与翻译方式。
- [translations/quests.jsonl](translations/quests.jsonl)：822 条任务相关独立译文。
- [translations/forms.json](translations/forms.json)：125 条 `DT_FormUnlocks` + `DT_DongUnlocks` 纯展示 `StrProperty` 映射与译文。
- [translations/reviewed.json](translations/reviewed.json)：12,385 条合并后的英文→中文对照词典。
- [manifest.json](manifest.json)：本版覆盖统计、引擎限制与校验结果。

欢迎通过 Issue 或 Pull Request 提交英文原文、建议译文和出现位置。修改译文文件不会直接改变已打包的二进制补丁，需要重新构建。

仓库不包含游戏本体、个人存档、解密密钥、API Key、翻译模型或本机绝对路径。游戏原始内容的权利归原权利人所有，本项目与官方无关。

## 使用的工具

- **Qwen4 (`qwen4-35b-a3b-ud-q8_k_xl`)**：本地 OpenAI 兼容服务，`reasoning_effort=low`，单并发全量润色与新译。
- [Argos Translate](https://github.com/argosopentech/argos-translate) / GPT-6.1-sol：`v0.2.0-reviewed` 基线来源。
- [repak](https://github.com/trumank/repak)（v0.2.3）、[retoc](https://github.com/trumank/retoc)（v0.1.5）：容器打包、回读与校验。
- [PyLocres](https://pypi.org/project/pylocres/0.2/)：`Game.locres` v3 编译与回读校验。

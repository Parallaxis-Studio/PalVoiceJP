# PalVoice JP

为《幻兽帕鲁》的佐伊、莉莉、纱夜、苍璃和维克托添加逐页日语 AI 配音。保留游戏当前字幕语言，可以用中文字幕听日语对白。翻页、跳过或关闭对话框时，上一段语音会停止。

本次新增维克托的 82 段日语配音，覆盖 27 个台词 ID，包含战前对话、研究委托与招募剧情。已平衡响度，原有角色的配音和映射保持不变。

[Steam 创意工坊版](https://steamcommunity.com/sharedfiles/filedetails/?id=3857835813) 已通过游戏内验证。工坊版与下方手动版请二选一。

**适用版本**　Steam Windows 64 位 · 游戏 1.1.1.106792（Build 27405241）· PalVoice JP v0.3.1-beta.3

## 下载

| 文件 | 何时需要 |
| --- | --- |
| [PalVoice JP 完整包](https://github.com/Parallaxis-Studio/PalVoiceJP/releases/download/v0.3.1-beta.3/PalVoiceJP-v0.3.1-beta.3-win64-full-ja.zip) | 玩家下载这个包。内含播放器和全部 570 个 WAV，无需 Python、模型或联网合成。 |
| [UE4SS Palworld 4.0.0 · 普通版 ZIP](https://github.com/Okaetsu/RE-UE4SS/releases/download/palworld-4.0.0/UE4SS-Palworld.zip) | 首次安装加载器时下载。已装兼容的手动版可跳过。 |

直链打不开时，请在 [Mod 发布页](https://github.com/Parallaxis-Studio/PalVoiceJP/releases/tag/v0.3.1-beta.3) 的 **Assets** 中选择 `PalVoiceJP-v0.3.1-beta.3-win64-full-ja.zip`，在 [UE4SS 发布页](https://github.com/Okaetsu/RE-UE4SS/releases/tag/palworld-4.0.0) 选择 `UE4SS-Palworld.zip`。带 `_zDev` 的包供开发使用。GitHub 的 `Source code` 归档需要自行编译。

> **请先检查加载器。** 如果已启用 Steam 创意工坊版 UE4SS，请勿再安装手动版。两份加载器同时运行可能导致游戏崩溃。本教程仅覆盖手动版。

**[源码中的全部配音](Audio/)** · [维克托样例](Audio/0498.wav) · [佐伊样例](Audio/0132.wav) · [莉莉样例](Audio/0001.wav) · [纱夜样例](Audio/0236.wav) · [苍璃样例](Audio/0341.wav)

## 安装步骤

### 1. 找到游戏目录

完全退出游戏。在 Steam 库中右键《幻兽帕鲁》，选择 **管理 → 浏览本地文件**。在打开的目录中依次进入 `Pal → Binaries → Win64`。能看到 `Palworld-Win64-Shipping.exe` 就找对了。

### 2. 安装 UE4SS

- **首次安装**　解压 `UE4SS-Palworld.zip`，将里面的 **`dwmapi.dll` 和整个 `ue4ss` 文件夹**复制到 `Win64`，与游戏的 EXE 放在同一层。
- **已有兼容手动版**　确认 `Win64\ue4ss\UE4SS.dll` 和 `Win64\ue4ss\Mods\mods.txt` 存在，直接进入下一步。
- **遇到覆盖提示**　先取消复制，核实已有加载器和其他 Mod 的版本并备份。不要覆盖已有的 `mods.txt`。

### 3. 安装配音插件

解压完整包，将里面的 **`PalVoiceJP` 文件夹**复制到 `Win64\ue4ss\Mods\`。升级前先把旧的 `PalVoiceJP` 整个移到游戏目录外备份，保留自己修改过的配置或音频。

检查下列关键文件。若看到 `PalVoiceJP\PalVoiceJP\Scripts`，请把内层文件夹移上一层。

```text
Pal\Binaries\Win64\
├── Palworld-Win64-Shipping.exe
├── dwmapi.dll
└── ue4ss\
    ├── UE4SS.dll
    └── Mods\
        ├── mods.txt
        └── PalVoiceJP\
            └── Scripts\
                ├── main.lua
                ├── pv_audio.lua
                ├── pv_config.lua
                ├── pv_core.lua
                ├── pv_map.lua
                ├── PalVoiceAudio.dll
                └── Audio\
                    ├── 0001.wav
                    ├── …
                    └── 0570.wav
```

### 4. 启用插件

备份 `Win64\ue4ss\Mods\mods.txt`，用记事本打开原文件，在最上方单独添加一行并保存。

```text
PalVoiceJP : 1
```

如果已经有 `PalVoiceJP : 0`，把 0 改成 1 即可。只保留一条 PalVoiceJP 记录，其他行保持原样。注意文件名应为 `mods.txt`，避免另存成 `mods.txt.txt`。

### 5. 进游戏确认

通过 Steam 启动游戏，进入单机世界。在声音设置中将 **NPC 音量** 调到 100% 并应用，再与任意一位已支持的塔主进行剧情对话。可保持简体中文字幕。选一段有对白的页面测试翻页和退出，纯动作页可能静音。

若没有声音，先确认 Windows 默认播放设备和 NPC 音量，再检查 `Win64\ue4ss\UE4SS.log` 中是否出现 `[PalVoice] ready`。若已加载但某页无声，查看 `PalVoiceJP\Scripts\PalVoice.log` 中的 `missing` 或 `invalid`。

[设置、排查和卸载](docs/INSTALL.md) · [自制语音包](docs/VOICE_PACK.md) · [参与开发](docs/DEVELOPMENT.md) · [版本记录](CHANGELOG.md) · [分发说明](NOTICE.md)

## 映射范围

| 塔主 | 角色 ID | 台词 ID 数 | WAV 编号数 |
| --- | --- | ---: | ---: |
| 佐伊 Zoe | GrassBoss | 23 | 104 |
| 莉莉 Lily | ForestBoss | 38 | 131 |
| 纱夜 Saya | SakurajimaBoss | 29 | 105 |
| 苍璃 Auri | SorajimaBoss | 36 | 148 |
| 维克托 Victor | SnowBoss | 27 | 82 |
| 合计 | | **153** | **570** |

一个台词 ID 可以跨多页。同一句在不同字幕布局下可能需要不同长度的片段。表中统计的是映射所需的文件编号，对应文件见 Audio 目录，仓库不含游戏台词正文。

## 自制配音与源码构建

1. 源码根目录的 Audio 文件夹包含与完整包一致的 570 个 WAV。自行编译纯运行时后，可把整个 Audio 文件夹复制到 PalVoiceJP/Scripts/ 下。
2. 想自制配音时，对照 [routes.json](data/routes.json) 准备 WAV。可以只做一个角色或一页，缺失的编号会静音。
3. 需要从源码构建时，在 Windows x64 使用 Python 3.14，执行以下命令。完整步骤见[开发说明](docs/DEVELOPMENT.md)。

```powershell
python -m pip install -r requirements-dev.txt
python -X utf8 build.py --test --release --with-audio Audio
```

## 测试状态

本版已在 Windows 通过 Lua 模拟窗口、分页映射、PCM 音量和系统播放接口测试。NPC 音量的实际游戏联动、不同语言的逐页同步和其他游戏版本仍需实机验证。出现问题时请通过 [Issues](https://github.com/Parallaxis-Studio/PalVoiceJP/issues) 提供版本、角色、语言和复现步骤，避免上传完整日志、音频或存档。

本项目为非官方社区 Mod，语音由 AI 合成。维克托的语音由 Qwen3-TTS VoiceDesign 生成，经 DIO RVC 转换音色。详见分发说明。

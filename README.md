# PalVoice JP

为《幻兽帕鲁》塔主剧情对话播放逐页日语配音的非官方客户端 Mod。可保留中文字幕，使用游戏原有的 **NPC 音量** 调整配音。

**含配音的完整包为 `win64-full-ja.zip`**，内含播放器和四位塔主的 488 个日语合成语音片段。安装完整包后无需另配音频。UE4SS 需单独安装。

**[源码中的全部配音](Audio/)** · [佐伊样例](Audio/0132.wav) · [莉莉样例](Audio/0001.wav) · [纱夜样例](Audio/0236.wav) · [苍璃样例](Audio/0341.wav)

源码 ZIP 包含与完整包一致的 488 个 WAV。使用纯运行时包时，可直接把源码中的 `Audio` 文件夹复制到 `PalVoiceJP/Scripts/` 下。语音公开分发权限尚未确认，含语音的版本目前仅供本地测试。

| 适用环境 | 目标版本 |
| --- | --- |
| 游戏 | Palworld Steam Windows x64 · 1.1.0.106683 · Build 27199634 |
| 加载器 | [UE4SS Palworld 4.0.0](https://github.com/Okaetsu/RE-UE4SS/releases/tag/palworld-4.0.0)，单独安装 |
| 插件 | v0.3.1-beta.1 · 手动安装 · 未验证工坊兼容性 |

[安装及卸载](docs/INSTALL.md) · [自行制作语音包](docs/VOICE_PACK.md) · [参与开发](docs/DEVELOPMENT.md) · [版本记录](CHANGELOG.md) · [分发说明](NOTICE.md)

## 游戏中会发生什么

- 对话框显示新一页时，插件读取台词 ID、说话人和分页信息。快速翻页、跳过、退出对话或切换说话人会停止上一段音频。
- 映射不依赖字幕文字或固定剧情顺序。日语和简体中文各有一套分页表。其他语言按窗口段落分配音频，长译文可能出现错位。
- 缺少文件或文件格式不符时跳过该段。纯动作页可以只显示原字幕。插件不改动游戏文本、任务或存档。
- 语音从本地播放。玩家无需 Python、语音模型、合成服务或 API Key。

## 映射范围

| 塔主 | 角色 ID | 台词 ID 数 | WAV 编号数 |
| --- | --- | ---: | ---: |
| 佐伊 Zoe | GrassBoss | 23 | 104 |
| 莉莉 Lily | ForestBoss | 38 | 131 |
| 纱夜 Saya | SakurajimaBoss | 29 | 105 |
| 苍璃 Auri | SorajimaBoss | 36 | 148 |
| 合计 | | **126** | **488** |

一个台词 ID 可以跨多页。同一句在不同字幕布局下可能需要不同长度的片段。表中统计的是映射所需的文件编号，对应文件见 Audio 目录，仓库不含游戏台词正文。

## 如何使用

1. 选择完整包或搭配自备 WAV 的纯运行时包，按[安装说明](docs/INSTALL.md)安装其中一个即可。
2. 想自制配音时，对照 [routes.json](data/routes.json) 准备 WAV。可以只做一个角色或一页，缺失的编号会静音。
3. 需要从源码构建时，在 Windows x64 使用 Python 3.14，执行以下命令。完整步骤见[开发说明](docs/DEVELOPMENT.md)。

```powershell
python -m pip install -r requirements-dev.txt
python -X utf8 build.py --test --release --with-audio Audio
```

## 测试状态

本版已在 Windows 通过 Lua 模拟窗口、分页映射、PCM 音量和系统播放接口测试。NPC 音量的实际游戏联动、不同语言的逐页同步和其他游戏版本仍需实机验证。出现问题时请通过 Issues 提供版本、角色、语言和复现步骤，避免上传完整日志、音频或存档。

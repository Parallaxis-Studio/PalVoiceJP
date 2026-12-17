# PalVoice JP 安装说明

适用 Windows 64 位 Steam 客户端 Build 27199634。需要单独安装 UE4SS。下列两种包选一即可。

- **full-ja 完整包** 已包含四位塔主的 488 个日语 WAV，保留 Audio 目录即可。
- runtime-only 纯运行时包可搭配源码根目录的 Audio 文件夹，或自行提供匹配的 WAV。

## 安装

1. 退出游戏。确认已安装兼容的 UE4SS Palworld 4.0.0 手动版。不要重复安装加载器或混用创意工坊版。依赖项目见 [UE4SS Palworld](https://github.com/Okaetsu/RE-UE4SS/releases/tag/palworld-4.0.0)。
2. 解压所选 ZIP，将其中的 PalVoiceJP 文件夹复制到游戏的 Pal\Binaries\Win64\ue4ss\Mods 下。如果已有同名文件夹，先在游戏目录外完整备份，保留自己的 Audio 和配置文件。
3. 完整包请确认已复制整个 Audio 文件夹。仅使用纯运行时包时，才需将自备的 WAV 放入 PalVoiceJP\Scripts\Audio。检查目录层次，避免多套一层 PalVoiceJP。只信任来源明确的插件，语音包只需 WAV。
4. 备份 ue4ss\Mods\mods.txt，添加一行 PalVoiceJP : 1。已有同名行时修改那一行，不要重复添加或覆盖其他 Mod 的设置。
5. 通过 Steam 启动，进入单机测试世界。触发一段音频已就位的塔主对话，在声音设置中调整 NPC 音量并应用。

~~~text
ue4ss/Mods/
├── mods.txt
└── PalVoiceJP/
    └── Scripts/
        ├── main.lua
        ├── pv_config.lua
        ├── pv_core.lua
        ├── pv_audio.lua
        ├── pv_map.lua
        ├── PalVoiceAudio.dll
        └── Audio/          ← 完整包内置 488 个 WAV
            ├── 0001.wav
            └── …
~~~

## 设置与排查

NPC 音量为 0 时静音，50% 对应约 −6 dB，100% 为文件原始振幅。插件使用 Windows 默认输出设备，未额外绑定游戏主音量。读取 NPC 音量失败时沿用最近一次读数，首次失败默认 100%。请用可重复的同一页对话核对。

要单独静音佐伊，在游戏退出后将 Scripts/pv_config.lua 中的 muted 改为 {GrassBoss=true}。其他角色可填写 ForestBoss、SakurajimaBoss、SorajimaBoss。strictSpeaker=true 要求识别出姓名，省略说话人时可能漏播。修改配置或替换音频后请重启游戏。

| 现象 | 检查方法 |
| --- | --- |
| 完全无声 | 确认 WAV 就位、音量非零，检查 ue4ss/UE4SS.log 是否出现 [PalVoice] ready。没有时检查加载器、目录和启用状态。 |
| 个别页无声 | 查看 [PalVoice] page 中的 slots。空值可能是静默页。编号 13 对应 Audio/0013.wav。检查 Scripts/PalVoice.log 中的 missing、invalid 或 device_failed。 |
| 滑杆无效 | 应用后重听，检查 UE4SS.log 中 NPCVoice 或 NPCVoice unavailable。PalVoice.log 中 npc_permille 的 code=500 对应 50%。 |
| 翻页错位 | 记录游戏版本、显示语言、角色、page 行和实际翻页操作。partition 表示当前布局需要近似分配。 |

## 禁用和卸载

退出游戏，将 mods.txt 中本插件一行改成 PalVoiceJP : 0 即可禁用。卸载时先备份自备音频，再移走 PalVoiceJP 目录并删除本插件对应的一行。保留其他 Mod 与共享的 UE4SS 文件。游戏更新后建议先禁用，确认兼容再启用。

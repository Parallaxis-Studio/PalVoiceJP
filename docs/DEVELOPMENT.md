# 构建与验证

使用 Windows x64、Python 3.14、Zig 0.13.0 和 Lupa 2.9（Lua 5.4）。构建不需要安装游戏。建议在独立虚拟环境操作。

```powershell
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements-dev.txt
.\.venv\Scripts\python.exe -X utf8 build.py --test --release --with-audio Audio
```

build.py 校验 data/routes.json，生成 pv_map.lua，编译 Windows x64 播放器，并将运行文件写入 build/PalVoiceJP/Scripts。--test 运行模拟对话事件和 PCM 测试。--release 在 dist 写出 ZIP 和 SHA-256，只取四个 Lua 源文件、生成的映射、播放器 DLL、安装说明和分发说明。上述命令用 `--with-audio Audio` 从仓库根目录读取配音。去掉该选项可只生成纯运行时包。程序会校验所需的 488 个 WAV 并另外生成 full-ja 包，只纳入映射中的文件。两种模式均不会安装或上传。

在配有 Windows 默认音频设备的机器上，可在构建后另行测试真实播放接口。脚本只写临时静音和损坏样本，工作目录在 work 下。

```powershell
.\.venv\Scripts\python.exe -X utf8 tests/test_audio.py
```

## 代码路径

| 文件 | 职责 |
| --- | --- |
| src/main.lua | 通过 UE4SS 观察 WBP_TalkWindow_C、读台词 ID 和页码、接收切图通知、查询 NPCVoice |
| src/pv_core.lua | 匹配 ID、角色与分页，避免同页反复播放，处理暂停、关闭和切换 |
| src/pv_audio.lua | 从当前 Scripts 目录加载播放器并提交编号序列和千分比音量 |
| src/audio.c | 后台单路 waveOut，最多缓存 32 个文件或 32 MiB，音量变化使用 5 ms 过渡 |
| src/pv_config.lua | 开关、诊断日志、角色静音与严格姓名匹配 |

游戏更新后需要重新核实 DisplayTextIdList、DisplayTextIndex、CurrentDIsplaySplittedTextIndex、PageParagraphNumbers 和 PalOptionSubsystem.GetAudioSettings 返回的 NPCVoice。映射中的 build 是适配目标，运行时不会替玩家校验游戏版本。

## 手动验收

- 在单机测试世界轮流触发四位角色，对比字幕语言、说话人、分支和首尾页。快速连点、退出再进、切图后确认没有叠音。
- 同一页用 NPC 音量 100%、50%、0% 重听。检查应用、暂停恢复和游戏重启后的读数。
- 仅对自备的测试文件模拟缺失和损坏，确认对话继续。禁用再启用，检查其他 Mod 不受影响。

模拟测试无法确认真实 UI 的字段生命周期、语音表演或翻译分页。反馈时只附经过脱敏的必要信息。

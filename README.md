# Pasty

一个轻量的 macOS AI 归档工具：选中任意文本，按快捷键，AI 自动整理成结构化 Markdown，追加到你的本地知识库。

## 功能

- 全局快捷键（默认 `⌥⌘C`）捕捉当前选中文本
- 弹窗选择「归档位置」和「内容形式」
  - 归档位置：可配置多个 Markdown 文件，或临时输入自定义路径
  - 内容形式：原文 / AI 精炼 / 精炼 + 原文
- 归档完成后底部 toast 显示新增章节标题与要点摘要
- 可配置不同归档位置使用不同 AI Prompt
- 不依赖剪贴板历史，捕捉完成后自动还原剪贴板

## 系统要求

- macOS 13 (Ventura) 或更高
- 不需要 Xcode，只要 Swift Command Line Tools（系统自带）

## 构建运行

```bash
swift run -c release

./build.sh
cp -R Pasty.app /Applications/
open /Applications/Pasty.app
```

## 权限

首次启动后请到 **系统设置 → 隐私与安全性 → 辅助功能** 勾选 Pasty。
归档功能需要这个权限来模拟 `⌘C` 捕捉当前选中文本。

## 使用流程

1. 在任何 App 中选中一段文本
2. 按 `⌥⌘C`（可在设置里改）
3. 弹窗里选择「归档位置」和「内容形式」
4. 点「归档」，AI 整理后会追加到对应 Markdown 文件
5. 屏幕底部出现 toast，显示文件路径、新增章节标题和要点

## 设置窗口

菜单栏点 **打开设置…**，包含四个 Tab：

- **常规**：归档快捷键、默认内容形式
- **归档位置**：管理弹窗里出现的位置（名称、路径、AI 精炼 Prompt），可新增/删除
- **LLM**：API Key、Endpoint、Model（OpenAI 兼容 Chat Completions，需支持 JSON 输出）
- **高级**：辅助功能权限、日志级别、打开日志/配置目录、重置所有设置

## 配置文件

位置：

```text
~/Library/Application Support/Pasty/capture-config.json
```

新版本示例：

```json
{
  "provider": {
    "apiKey": "",
    "endpoint": "https://api.openai.com/v1/chat/completions",
    "model": "gpt-4o-mini"
  },
  "slots": [
    {
      "id": "knowledge",
      "name": "顺手买知识库",
      "path": "~/work/历史记录/顺手买信息.md",
      "prompt": ""
    }
  ],
  "captureHotKey": {
    "displayName": "⌥⌘C",
    "keyCode": 8,
    "modifiers": 2304
  },
  "defaultMode": "refined",
  "logging": {
    "level": "info",
    "retentionDays": 7
  }
}
```

如果你之前已经有旧格式的配置文件，启动时会自动迁移到新格式，并尽量保留你的路径与 Prompt。

## 项目结构

```
Sources/Pasty/
├── PastyApp.swift                  主入口
├── Core/
│   └── KnowledgeCaptureConfig.swift 配置模型
├── Features/
│   ├── HotKeyManager.swift          全局快捷键
│   ├── SelectedTextCapture.swift    模拟 ⌘C 捕捉选中文本
│   ├── KnowledgeCaptureService.swift AI 精炼 + Markdown 追加
│   ├── CapturePanel.swift           归档弹窗
│   ├── ToastPresenter.swift         底部归档 toast
│   ├── SettingsStore.swift          设置数据
│   └── SettingsWindow.swift         设置窗口
└── Utils/
    ├── Permissions.swift            辅助功能权限
    └── AppLogger.swift              日志
```

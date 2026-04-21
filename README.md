# 日历 / Rili

简洁的中国日历，支持农历、节假日、调休信息。提供网页版和 macOS 原生应用。

## 特性

- **农历显示** — 每日农历日期、节气、传统节日（春节、中秋、端午等）
- **节假日调休** — 实时获取国务院公布的法定节假日与调休安排
- **工作/休息一目了然** — 粉色底 = 休息日，蓝色角标 = 调休上班
- **月度统计** — 当月工作日、休息日天数统计
- **深色模式** — 自动跟随系统
- **极致轻量** — 网页仅 14KB，macOS 应用安装包 129KB

## 项目结构

```
rili/
├── index.html              # 网页版（单文件，可直接打开）
├── README.md
└── macos/
    ├── main.swift           # macOS 原生应用（Swift + WKWebView）
    ├── Info.plist           # 应用配置
    ├── AppIcon.icns         # 应用图标
    ├── build.sh             # 编译脚本
    └── 日历.dmg             # macOS 安装包
```

## 使用方式

### 网页版

直接用浏览器打开 `index.html`，或部署到任意静态托管服务。

### macOS 应用

**方式一：安装包**

打开 `macos/日历.dmg`，将「日历」拖入 Applications 文件夹。安装后可通过 Spotlight（⌘ Space）搜索「日历」快速启动。

**方式二：从源码编译**

```bash
cd macos
bash build.sh
```

要求：macOS 12+，Apple Silicon（M1/M2/M3/M4），Xcode Command Line Tools。

编译产物为 `macos/日历.app`，可直接运行或拷贝到 `/Applications/`。

## 节假日数据来源

节假日和调休数据通过 jsDelivr CDN 实时获取自 [NateScarlet/holiday-cn](https://github.com/NateScarlet/holiday-cn)，该仓库跟踪国务院每年发布的节假日安排通知，数据可靠且持续更新。

农历计算使用 [lunar-javascript](https://github.com/6tail/lunar-javascript) 库。

## 技术栈

| 组件 | 技术 |
|------|------|
| 网页 | 纯 HTML/CSS/JS，单文件，无构建工具 |
| 农历 | lunar-javascript（ESM via esm.sh CDN） |
| 节假日 | holiday-cn（JSON via jsDelivr CDN） |
| macOS 应用 | Swift + WKWebView，ARM64 原生编译 |

## License

MIT

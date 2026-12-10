# 日历 / Rili

简洁的中国日历，支持农历、节假日、调休、生日提醒。提供网页版和 macOS 原生应用。

<img src="docs/calendar.png" width="420" alt="日历主界面">

**休息日**铺成粉色药丸、**调休上班**打橙色角标，扫一眼就知道这周哪几天要上班。农历、节气、节日、当月工休天数都在同一屏里。

## 特性

- **农历显示** — 每日农历日期、节气、传统节日（春节、中秋、端午等）
- **节假日调休** — 实时获取国务院公布的法定节假日与调休安排
- **工作/休息一目了然** — 粉色底 = 休息日，蓝色角标 = 调休上班
- **月度统计** — 当月工作日、休息日天数统计
- **生日提醒** — 支持公历/农历生日，日历上打粉点，30 天内临近才浮现提醒；一键直接写入系统「日历」app（也支持导出 `.ics`）
- **深色模式** — 自动跟随系统
- **原生手感** — macOS 系统色板与字体、可中断弹簧动效、锚定 popover、跟随系统深浅色/降低动态/增强对比
- **多端** — macOS 原生应用，Windows/Linux 可安装为 PWA
- **极致轻量** — 网页仅 46KB，macOS 安装包 164KB

## 生日功能

点右上角 🎂 打开管理面板，可以添加公历或农历生日，列表支持拖拽排序。

<table>
<tr>
<td><img src="docs/birthdays.png" width="330" alt="生日列表"></td>
<td><img src="docs/birthday-form.png" width="330" alt="添加生日"></td>
</tr>
<tr>
<td align="center"><sub>生日列表 · 拖拽排序 / ⌥↑⌥↓</sub></td>
<td align="center"><sub>公历 / 农历两种输入</sub></td>
</tr>
</table>

**农历是怎么算的**

农历生日每年对应的公历日期都不一样，程序在渲染时用 `lunar-javascript` 实时换算，并处理了三个坑：

| 情况 | 处理 |
|------|------|
| 腊月生日跨公历年 | 农历腊月落在**下一年**的公历上，取「农历今年 ±1」三个候选扫描，不假设农历年 = 公历年 |
| 三十不存在的年份 | 该农历月只有 29 天时退到月末（三十 → 廿九） |
| 公历 2 月 29 日 | 非闰年退到 2 月 28 日 |

**提醒的三层呈现**

| 位置 | 触发条件 |
|------|----------|
| 日历格子左上角粉点 | 始终显示 |
| 统计行 `🎂 妈妈 18天` | 仅 30 天内临近才浮现，点击直接跳到那天 |
| 详情面板粉色标签 | 选中那天有生日时显示姓名与年龄 |

**写入系统日历**

| 运行环境 | 按钮 | 行为 |
|---|---|---|
| macOS 应用 | 添加到系统日历 | 通过 EventKit **直接写入系统「日历」app**，无弹窗、无需手动导入。首次点击会请求一次日历权限 |
| 网页版 | 导出日历 | 下载标准 `.ics`，自己导入 |

写入是**同步**而非追加：每条事件带 `[rili:bday:<id>]` 标记，重复点击会先清掉上次写入的条目再重铺，不会叠加出重复事件。事件写入专用的「生日」日历，全天事件 + 两个提醒（前一天 09:00、当天 09:00）。

拿不到权限时自动退回「用系统「日历」打开 .ics」，并提示去「系统设置 → 隐私与安全性 → 日历」开启。

`.ics` 路径同样可用：导入 macOS 日历 / iOS 之后由系统提醒（锁屏、Apple Watch），跨设备自动同步。

- 每个生日用**固定 UID**（`bday-<id>@rili`），改了生日重新导入是「更新」而不是「新增一条」
- 农历不能直接用 `RRULE=FREQ=YEARLY`（会漂移），改为预生成**未来 20 年的 RDATE**
- 每个事件带两个 `VALARM`：前一天 09:00、当天 09:00

列表支持手动排序：直接拖动某一行，或用 `⌥↑ / ⌥↓` 移动聚焦的那一行，顺序持久化到本地。

生日数据存在 `localStorage`（key `rili_bdays_v1`）。网页版和 App 的存储互相独立，可用面板里的「导出数据 / 导入数据」在两者之间搬。

## 键盘操作

| 按键 | 作用 |
|------|------|
| ← → | 选中前后一天 |
| ↑ ↓ | 选中前后一周 |
| PageUp / PageDown | 上/下一月 |
| T 或 Cmd+T | 回到今天 |
| Esc | 关闭生日面板 |
| Cmd+B | 打开生日面板 |
| Cmd+Shift+E | 导出日历 |

## 设计规范

视觉与交互按 Apple HIG 与 WWDC *Designing Fluid Interfaces* 实现：

- **系统色板** — `#007AFF` / `#FF3B30` / `#34C759` 等 macOS 原生色，而非框架调色板
- **弹簧动效** — 月份切换是可中断的临界阻尼弹簧（`response 0.36`），不是 CSS transition；`prefers-reduced-motion` 时降级为直接切换
- **圆角药丸代替网格线** — 休息日不再是整格铺色，而是内缩 4px 的圆角块，去掉表格感
- **锚定 popover** — 生日面板从右上角 🎂 按钮展开（scale + 位移 + 材质），符合 macOS 对「设置类面板」的预期，而不是居中 modal
- **等宽数字** — 全站 `font-variant-numeric: tabular-nums`，日期列对齐
- **无障碍** — 响应 `prefers-reduced-motion` / `prefers-reduced-transparency` / `prefers-contrast`

## 项目结构

```
rili/
├── index.html              # 网页版（单文件，可直接打开）
├── manifest.webmanifest    # PWA：安装到桌面/开始菜单
├── sw.js                   # PWA：外壳离线缓存
├── icons/                  # PWA 图标 180/192/512
├── docs/                   # 截图
├── .github/workflows/      # 推标签自动构建并发布 Release
├── release-notes.md        # Release 正文
├── README.md
└── macos/
    ├── main.swift           # macOS 原生应用（Swift + WKWebView）
    ├── Info.plist           # 应用配置
    ├── AppIcon.icns         # 应用图标
    ├── build.sh             # 编译脚本
    └── 日历.dmg             # macOS 安装包
```

## 下载安装

| 平台 | 方式 |
|---|---|
| **macOS**（Apple Silicon） | [下载最新版 DMG](https://github.com/pidongqianqian/rili/releases/latest) → 拖进 Applications |
| **Windows / Linux** | 打开在线版 [pidongqianqian.github.io/rili](https://pidongqianqian.github.io/rili/)，用浏览器「安装」成桌面应用 |

macOS 包没有 Apple 开发者签名与公证，**首次打开会被拦下**。右键点「日历」→ 打开，或执行：

```bash
xattr -dr com.apple.quarantine /Applications/日历.app
```

仅支持 macOS 12+ / arm64。Intel Mac 请用在线版。

### Windows / Linux / Android：安装成应用

本项目是 Swift + WKWebView 应用，源码层面只支持 macOS，**没有 Windows 原生安装包**。其他平台走 PWA：

1. 打开 https://pidongqianqian.github.io/rili/
2. Edge 点地址栏右侧的「安装」图标；桌面 Chrome 点 ⋮ → 投放、保存和分享 → **安装页面**；Android Chrome 点 ⋮ → **安装应用**
3. 装好后是独立窗口

**Android 装不上**时先确认是在 **Chrome** 里打开的——微信 / QQ / 微博等内置浏览器不支持安装 PWA。若 ⋮ 里只有「添加到主屏幕」，说明 Chrome 退回了快捷方式模式（Service Worker 没装上或 Chrome 过旧）。没有 Google Play 服务的机型无法生成 WebAPK，用「添加到主屏幕」功能一致，只是以标签形式打开。

代价是没有「一键写入系统日历」——网页拿不到本地日历 API，只能导出 `.ics` 自行导入。

### 网页版（本地）

直接用浏览器打开 `index.html`，或部署到任意静态托管服务。

### macOS 应用

**方式一：安装包**

打开 Releases 里的 DMG，将「日历」拖入 Applications 文件夹。安装后可通过 Spotlight（⌘ Space）搜索「日历」快速启动。

**方式二：从源码编译**

```bash
cd macos
bash build.sh
```

要求：macOS 12+，Apple Silicon（M1/M2/M3/M4），Xcode Command Line Tools。

编译脚本末尾会对 `.app` 做 **ad-hoc 签名**（`codesign --sign -`）。这一步是必需的——没有签名的 app 拿不到日历权限（TCC 无法归因，授权会静默失败）。

> 注意：ad-hoc 签名每次重新编译都会变，macOS 可能重新询问日历权限。装到 `/Applications/` 后长期不重编就不会反复提示。

编译产物为 `macos/日历.app`，可直接运行或拷贝到 `/Applications/`。

重新打包 DMG：

```bash
cd macos
bash build.sh
STAGE=$(mktemp -d) && cp -r 日历.app "$STAGE/" && ln -s /Applications "$STAGE/Applications"
hdiutil create -volname "日历" -srcfolder "$STAGE" -ov -format UDZO 日历.dmg && rm -rf "$STAGE"
```

## 发布流程

推 `v*` 标签即触发 GitHub Actions：在 `macos-15-intel` runner 上交叉编译 arm64 二进制、ad-hoc 签名、打包 DMG，挂到对应 Release。

```bash
git tag -a v1.0.2 -m "..." && git push origin v1.0.2
```

> runner 说明：本仓库拿不到 arm64 macOS 镜像（`macos-14` 会解析成 `macos-14-arm64-us-default` 后报 `not supported`），`macos-13` 又长期排队无容量，所以固定在 `macos-15-intel` 上用 `swiftc -target arm64-apple-macos12` 交叉编译。

## 节假日数据来源

节假日和调休数据通过 jsDelivr CDN 实时获取自 [NateScarlet/holiday-cn](https://github.com/NateScarlet/holiday-cn)，该仓库跟踪国务院每年发布的节假日安排通知，数据可靠且持续更新。

农历计算使用 [lunar-javascript](https://github.com/6tail/lunar-javascript) 库。

## 技术栈

| 组件 | 技术 |
|------|------|
| 网页 | 纯 HTML/CSS/JS，单文件，无构建工具 |
| 农历 | lunar-javascript（ESM via esm.sh CDN） |
| 节假日 | holiday-cn（JSON via jsDelivr CDN） |
| macOS 应用 | Swift + WKWebView + EventKit，ARM64 原生编译，ad-hoc 签名 |

## License

MIT

# 托予净化 (TuoYu Cleaner)

<p align="center">
  <img src="Assets/AppIcon-1024.png" width="128" alt="TuoYu Cleaner icon">
</p>

一个用 SwiftUI 从零编写的本地 macOS 清理与系统监控工具。中文名“托予净化”，英文名 TuoYu Cleaner；不包含任何第三方商业代码，不联网、无遥测、无需登录账号。

- 仓库：https://github.com/ZoharZhao/TuoYu-Cleaner-For-Mac
- 下载：[Releases](https://github.com/ZoharZhao/TuoYu-Cleaner-For-Mac/releases)

## 功能

| 模块 | 说明 |
| --- | --- |
| 概览 | 磁盘总量/可用空间，垃圾、大文件、重复文件与应用的统计卡片，一键扫描 |
| 系统垃圾 | `~/Library/Caches`、`~/Library/Logs`、崩溃报告、Xcode DerivedData、CoreSimulator 缓存、iOS 设备备份、90 天前的下载、废纸篓 |
| 大文件 | 在桌面、文稿、下载、影片、音乐、图片目录中查找 ≥100 MB 的文件，支持在 Finder 中显示 |
| 重复文件 | 先按大小分组，再用 SHA-256 校验内容，默认保留每组中修改时间最早的文件 |
| 应用卸载 | 枚举 `/Applications` 与 `~/Applications`，读取 Bundle ID，匹配 `~/Library` 下的缓存、偏好设置、容器、日志、启动代理等残留 |
| 主题 | 侧边栏底部可切换「跟随系统 / 日间 / 夜间」，选择会持久化；侧边栏图标与 Dock 图标在夜间模式下自动切换为黑底白标版本 |
| 语言 | 侧边栏底部可切换「中文 / English」，默认中文；全界面（含窗口标题、应用菜单名称、菜单栏面板）实时切换并持久化；英文模式下左上角中英文名称互换 |
| 菜单栏监控 | 白底太阳图标下拉面板：实时内存占用曲线与压力状态、磁盘可用空间、实时上下行网速、按内存排序的滚动应用列表；可对应用「强退」（右侧 popconfirm 确认），底部有「打开面板」和「退出托予净化」；所有退出操作都会确认 |
| 交互 | 全部自绘按钮鼠标悬停显示手型指针；侧边栏与列表行有轻微悬停高亮；侧边栏标题显示版本号，主界面与菜单栏面板底部居中显示「版权所有 © 2026 托予」署名 |

## 安全策略

- 除“废纸篓”分类外，所有删除都是移到废纸篓（`FileManager.trashItem`），可恢复。
- “废纸篓”分类与清空操作属于永久删除，界面会明确提示并二次确认。
- 卸载应用前会检查该 Bundle ID 是否正在运行。
- 不扫描系统目录（`/System`、`/Library` 等），不修改文件权限。
- 不联网、不上传数据、无遥测。

## 运行要求

- macOS 14 Sonoma 或更高版本
- Apple Silicon（arm64）

## 下载与安装

从 [Releases](https://github.com/ZoharZhao/TuoYu-Cleaner-For-Mac/releases) 下载 `TuoYu-Cleaner-*.zip` 或 `.dmg`，解压后把 `托予净化.app` 拖入“应用程序”。

发布包为 ad-hoc 签名、未经过 Apple 公证，macOS 首次打开会被 Gatekeeper 拦截，按下面任一方式放行：

- 双击一次 App，然后到「系统设置 → 隐私与安全性」底部点「仍要打开」（macOS 15 及以后）。
- 旧版系统可右键 App → 打开。
- 终端执行：`xattr -dr com.apple.quarantine "/Applications/托予净化.app"`

## 构建

需要 macOS 14+ 与 Xcode Command Line Tools：

```bash
./build.sh
open "build/托予净化.app"
```

编译产物位于 `build/托予净化.app`。脚本会自动在钥匙串中查找 `Developer ID Application` 或 `Apple Development` 证书进行签名；找不到时回退为 ad-hoc 签名（`-`）。也可以用环境变量指定：

```bash
SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" ./build.sh
SIGN_IDENTITY="-" ./build.sh   # 强制 ad-hoc
```

## 权限

首次扫描“桌面 / 文稿 / 下载”等受 TCC 保护的目录时，macOS 会请求授权；若跳过授权，对应目录扫描不到内容。可在“系统设置 → 隐私与安全性 → 完全磁盘访问权限”中为“托予净化”开启后重新扫描。

## 自检

```bash
"build/托予净化.app/Contents/MacOS/TuoYuCleaner" --selftest
```

自检会在临时目录创建重复/大文件样例，校验大小扫描、SHA-256 去重与残留匹配逻辑。

## 源码结构

```
Sources/
  Models.swift          数据模型与格式化工具
  CleanScanner.swift    目录大小、垃圾/大文件/重复/应用/残留扫描
  AppModel.swift        扫描与清理状态、后台任务调度
  SystemStats.swift     内存/网速/磁盘/进程读取
  Theme.swift           外观模式、图标加载、手型指针修饰器
  ContentView.swift     应用入口、侧边栏、概览页
  JunkView.swift        系统垃圾页
  LargeView.swift       大文件页
  DuplicatesView.swift  重复文件页
  AppsView.swift        应用卸载页
  MenuBarModel.swift    菜单栏监控数据与强退
  MenuBarView.swift     菜单栏下拉面板（内存曲线/磁盘/网速/应用排行/popconfirm）
  AppDelegate.swift     退出确认
Info.plist
build.sh
Assets/                应用图标与菜单栏图标资源
```

## 许可证

本项目采用 [MIT License](LICENSE)。

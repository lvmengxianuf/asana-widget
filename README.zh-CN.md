# macOS 版 Asana 桌面小组件

[English](README.md) | 简体中文

macOS 原生的 Asana 桌面小组件，样式仿滴答清单的列表组件。Asana 官方没有提供桌面组件。

> 本项目与 Asana 公司无关。

## 功能

- **组件尺寸**：小、中、大、特大，以及 macOS 27 新增的竖长特大尺寸
- **每个组件单独设置**（右键 → 编辑小组件）：选工作区，再选显示内容——我的任务、今天和逾期、本周到期，或者某个项目
- **在组件上直接勾选完成**，会同步回 Asana
- **子任务**缩进显示在父任务下面；任务按截止日期排序，逾期的日期标红
- **快速新建**：点组件上的「＋」，或者在任何地方按 **⌃⌥A**
- **点击任务**会在 Asana 桌面版里打开；没装桌面版就用浏览器打开
- **点组件其他空白处**会在 Asana 里打开同一个列表：选了项目就开项目，否则开这个工作区的「我的任务」
- 支持英文和简体中文，跟随系统语言

## 环境要求

- macOS 27 及以上
- Xcode 27 及以上
- 在 Xcode 里登录一个 Apple ID（免费的 Personal Team 就够了）
- 一个 Asana 个人访问令牌

不依赖任何第三方库，只用 Apple 自带的框架。

## 编译和安装

1. 复制一份本地签名配置：

   ```bash
   cp Config/Local.xcconfig.example Config/Local.xcconfig
   ```

   然后编辑 `Config/Local.xcconfig`：
   - `DEVELOPMENT_TEAM`：你的团队 ID（Xcode → 设置 → Apple Accounts → 选你的团队）
   - `BUNDLE_ID_PREFIX`：换成你自己独有的值，比如 `com.yourname.asanawidget`

2. 编译：在 Xcode 里打开 `AsanaWidget.xcodeproj`，选 **AsanaWidget** scheme 和 **My Mac**，然后 Product → Build。也可以用命令行：

   ```bash
   xcodebuild -project AsanaWidget.xcodeproj -scheme AsanaWidget -configuration Release \
     -destination 'platform=macOS' -allowProvisioningUpdates -allowProvisioningDeviceRegistration \
     -derivedDataPath build
   ```

   第一次编译会把你的 Mac 登记到你的开发者团队，因为 App 和组件要通过钥匙串共享令牌。

3. 把 `build/Build/Products/Release/AsanaWidget.app` 复制到「应用程序」文件夹再打开，菜单栏会出现一个清单图标。

## 设置

1. 在 Asana 里：头像 → **设置 → 应用 → 管理开发者应用 → 新建访问令牌**。
2. 点菜单栏图标 → **设置…**，粘贴令牌，点「保存并验证」，再选一个默认工作区。
3. 右键桌面 → **编辑小组件** → 搜索「Asana」，把组件拖到桌面上。
4. 右键组件 → **编辑小组件**，选这个组件的工作区和显示内容。

如果想让 ⌃⌥A 在重启后也能用，就在设置里打开「开机自动启动」。组件本身不需要这个程序运行。

如果系统是英文、但想让这个 App 显示中文：系统设置 → 通用 → 语言与地区 → 应用程序 → 添加 Asana 小组件 → 简体中文。

## 隐私

- 令牌存放在你的钥匙串里，只有这个 App 和它自带的组件能读取。
- 只连接 `app.asana.com`，没有统计，也没有其他服务器。

## 代码结构

| 文件夹 | 内容 |
|---|---|
| `Shared/` | Asana 接口、令牌存储、任务列表整理、多语言字符串，App 和组件共用 |
| `Widget/` | WidgetKit 组件：数据刷新、组件界面、组件设置和勾选完成用的 App Intents |
| `App/` | 菜单栏程序：设置窗口、快速新建窗口、全局快捷键、在 Asana 里打开任务 |
| `Config/` | Info.plist、权限文件、xcconfig 配置 |

组件多久刷新一次由系统决定，大约 15 分钟一次。在组件上勾选或者快速新建之后会马上刷新。

## 许可协议

MIT

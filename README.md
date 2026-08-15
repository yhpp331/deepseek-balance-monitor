# DeepSeek 余额监控 · DeepSeekBalance

macOS 菜单栏小工具：常驻显示你的 DeepSeek API 余额，余额低于阈值时变红并弹系统通知。**同时集成 DeepSeek Harness 一键启停**，一个菜单栏格子管两件事。

**零依赖 · 极省资源 · 隐私友好**（CPU 占用 0%，只调用余额查询接口）

## 特性

- 菜单栏常驻显示余额（¥xx.xx），低于阈值变红 + 系统通知
- **DeepSeek Harness 集成**：菜单栏绿点 `●` = Harness 运行中，灰点 `○` = 已停止；菜单一键开启/关闭（快捷键 ⌘H），开启后自动打开网页
- 点击菜单查看：总余额 / 赠送余额 / 充值余额 / 上次刷新时间
- 「修改 API Key…」菜单内直接更换（快捷键 ⌘K）
- 低余额阈值可选 ¥5 / ¥10 / ¥20 / ¥50
- 每 30 分钟自动刷新，手动刷新 ⌘R
- 无 Dock 图标，不驻留后台线程，几乎不耗电

## 安装

1. 从 [Releases](https://github.com/yhpp331/deepseek-balance-monitor/releases) 下载最新的 `DeepSeekBalance-v*.zip`
2. 解压，把 `DeepSeekBalance.app` 拖入「应用程序」文件夹
3. 双击打开

> ⚠️ 首次打开提示「无法验证开发者」是正常的（未购买 Apple 开发者签名，$99/年）：
>
> - 右键 `DeepSeekBalance.app` → 点「打开」→ 再点一次「打开」
> - 或终端执行：`xattr -cr "/Applications/DeepSeekBalance.app"`

## 首次使用

1. 菜单栏（时钟左侧）出现 `¥--`
2. 点击 → 「修改 API Key…」
3. 粘贴你的 DeepSeek API Key（[platform.deepseek.com](https://platform.deepseek.com) → API Keys，`sk-` 开头）
4. 「保存并刷新」，立即显示余额

## DeepSeek Harness 开关

菜单里的「DeepSeek Harness」区块可以一键开启/关闭 Harness 网页（默认端口 `127.0.0.1:3080`）：

- 菜单栏余额前的圆点实时反映状态：**绿点 `●` = 运行中，灰点 `○` = 已停止**
- 「开启 Harness」：后台启动 + 自动打开浏览器；「关闭 Harness」：结束进程，释放端口
- Harness 日志写在 `~/Library/Logs/DeepSeekBalance/dsh.log`

> ⚠️ **前置条件**：Harness 开关需要本机已安装 **Node.js**（`npm` 命令）——本工具会自动探测常见安装位置（Homebrew / nvm / volta / fnm / bun / Hermes）。未安装时点「开启」会失败，请先到 [nodejs.org](https://nodejs.org) 安装；安装后首次开启会自动拉取 `@deepseek-ai/dsh` 包（需联网）。

## 自行编译（可选）

需要 macOS 13+ 与 Xcode Command Line Tools：

```bash
mkdir -p DeepSeekBalance.app/Contents/MacOS DeepSeekBalance.app/Contents/Resources
cp Info.plist DeepSeekBalance.app/Contents/Info.plist
cp AppIcon.icns DeepSeekBalance.app/Contents/Resources/AppIcon.icns
swiftc -O -swift-version 5 main.swift -o DeepSeekBalance.app/Contents/MacOS/DeepSeekBalance
codesign --force -s - DeepSeekBalance.app
```

## 隐私

- 只请求 `https://api.deepseek.com/user/balance`，不发任何其他数据
- API Key 仅存储在本机：`~/Library/Application Support/DeepSeekBalance/apikey.txt`

## 卸载

把 `DeepSeekBalance.app` 拖入废纸篓即可；如需彻底清理，删除 `~/Library/Application Support/DeepSeekBalance/`。

## License

MIT © yhpp331

<p align="center"><img src="docs/IconSource.svg" width="88" alt="咔嚓应用图标"></p>
<h1 align="center">咔嚓 · Kacha</h1>
<p align="center">常驻 Mac 菜单栏的截图工具。框选、标注、贴图和中英文识别，全程在本机处理。</p>
<p align="center"><code>macOS 14+</code> · <code>Apple Silicon</code> · <code>Swift + AppKit</code> · <a href="LICENSE">MIT</a></p>
<p align="center"><a href="README.en.md">English</a> · <a href="CHANGELOG.md">更新日志</a> · <a href="#安装与升级">安装</a> · <a href="#常见问题">常见问题</a></p>

**[直接下载咔嚓 v1.0.3 体验版（DMG，1.6 MB）](https://github.com/SbDonger/Kacha/releases/download/v1.0.3/Kacha-1.0.3-arm64.dmg)** · [发布说明](https://github.com/SbDonger/Kacha/releases/tag/v1.0.3)

适用于运行 macOS 14 或更高版本的 Apple Silicon（M 系列）Mac，不支持 Intel Mac。

> [!WARNING]
> **体验版尚未通过 Apple 公证。** 应用使用本机临时签名（Ad Hoc），没有 Developer ID 签名。macOS 可能阻止打开。若遇到拦截，请查看 [Apple 的安全说明](https://support.apple.com/zh-cn/102445) 或 [从源码构建](#从源码构建)。

按 **⌥A** 框选或单击窗口，双击选区复制。要对照原文时按 **P** 把截图贴到桌面上，要提取文字时按 **O**。

![在合成日历上使用矩形、箭头、文字、编号，再撤销和重做](docs/Demo.gif)

[查看静态大图](docs/Preview.png) · 演示使用合成日历和应用实际绘制的工具栏。

## 安装与升级

1. **已有旧版时**，请先保存需要的贴图和识别结果，退出咔嚓并备份旧版。首次安装可直接从第 2 步开始。
2. 双击 `Kacha-1.0.3-arm64.dmg`，把「咔嚓」拖到「应用程序」。升级时选择替换。推出磁盘镜像后，从「应用程序」打开咔嚓，菜单栏会出现取景框图标。
3. 按 **⌥A**，根据提示在「系统设置 → 隐私与安全性」中允许咔嚓录制屏幕。系统提示时退出并重新打开。如果开关已开却仍提示授权，请看[常见问题](#常见问题)。
4. 按 **⌥A** 框选一小块区域，按回车，再到支持图片的应用按 **⌘V** 粘贴。

<details>
<summary>校验下载文件的 SHA-256（可选）</summary>

在下载目录运行 `shasum -a 256 Kacha-1.0.3-arm64.dmg`，结果应与下方一致。如果不同，请勿安装。校验值用于比对文件内容，无法替代 Apple 公证。

```text
9c562e503eed72786c7fd6273c50722c4c82575085f4f7d2b107cca5c5acf73e
```

</details>

### 从源码构建

需要带 macOS 15 或更高版本 SDK 的 Xcode 或 Apple Command Line Tools。没有第三方运行时依赖。以下命令构建主分支。要复现体验版，请在构建前执行 `git switch --detach v1.0.3`。

```sh
git clone https://github.com/SbDonger/Kacha.git
cd Kacha
bash build.sh
open -R build/咔嚓.app
```

访达会选中生成的应用。将它拖入「应用程序」，再按上面的步骤打开、授权并试截。后续更新源码时，可在干净的主分支执行 `git pull --ff-only` 后重新构建。

## 常用操作

| 操作 | 效果 |
|---|---|
| ⌥A | 开始截图，支持在偏好设置中修改 |
| 单击窗口或拖动 | 对齐窗口或自由框选，每次在一块屏幕内选择 |
| 拖动四边或四角 | 按光标方向缩放选区 |
| ⌘A / 方向键 | 选满当前屏幕 / 逐像素移动选区或所选标注 |
| 双击选区、回车、⌘C | 复制截图。写入失败时保留选区，可重试或保存 |
| ⌘S | 保存到指定目录，默认桌面 PNG，也可选 JPG |
| ⌘Z / ⇧⌘Z | 撤销 / 重做。拖动中撤销会取消当前动作 |
| 右键 / Esc | 逐步返回 / 退出截图。文字编辑时 Esc 取消当前输入 |
| P | 置顶贴图。拖动移动，滚轮缩放，右键调透明度、复制或保存，双击关闭 |
| O | 用 Apple Vision 离线识别中英文，可校对后复制 |

**标注**支持矩形、椭圆、箭头、画笔、文字、马赛克和连续编号。切回指针工具后可选中、移动或按 Delete 删除。移动选区和其中的标注可以一起撤销。最多保留当前截图的 100 步编辑记录。

**文字**会在选区内自动换行，回车确认。若剩余空间不够，咔嚓会提示，过长的粘贴不会部分写入。可取消当前输入、扩大选区或选择较小字号后重试。

## 常见问题

### 升级后开关已打开，为什么仍提示需要授权？

[临时签名与具体构建绑定](https://developer.apple.com/documentation/technotes/tn3127-inside-code-signing-requirements)。先确认运行的是「应用程序」中的新版，退出再打开。如果仍不能截图，请按以下步骤检查。

1. 菜单栏选择「屏幕录制权限」，也可以从偏好设置进入。
2. 先使用「打开系统设置」核对开关。确认旧授权失效后，保存并关闭贴图和识别窗口，选择「修复旧授权…」。
3. 阅读提示后选择「重置并退出」。这只[重置当前用户对咔嚓的屏幕录制选择](https://developer.apple.com/documentation/xcode/resetting-access-to-protected-resources-in-macos)，需要本人再次允许。
4. 双击访达选中的应用，按截图快捷键并按系统提示授权。

### 快捷键冲突或找不到菜单栏图标怎么办？

退出占用该组合键的应用，点偏好设置中的「重新注册」，或录制新组合键。隐藏菜单栏图标后，双击正在运行的咔嚓可重新打开偏好设置。

### 如何退出或取消开机启动？

在偏好设置取消「登录时启动咔嚓」。选择「退出咔嚓」即可结束进程。退出后不会恢复贴图。

## 隐私与资源

- 不上传截图、不自动保存截图历史。复制内容交给系统剪贴板管理。贴图和识别结果会留在对应窗口中，直到关闭。
- 马赛克是视觉模糊。敏感材料建议直接裁掉隐私区域，发送前检查导出图。
- 在一台 Apple Silicon Mac（macOS 26.5.2）上，1.0.3 启动后约 1 分钟、尚未截图时，两次采样的物理内存占用为 11.3 MiB（`vmmap` 的 Physical footprint），CPU 均为 0.0%（`ps`）。贴图、识别和多屏截图会增加占用，其他设备表现可能不同。

## 开发、签名与测试

版本号取自 `Info.plist`。如果钥匙串已有有效的代码签名身份，可将其名称或指纹设为环境变量 `KACHA_SIGN_IDENTITY`，之后持续使用同一身份构建。设置 `KACHA_REQUIRE_IDENTITY=1` 可禁止临时签名。指定身份失败时构建会停止。默认与 `/Applications/咔嚓.app` 比较签名要求，可用 `KACHA_PREVIOUS_APP` 指向实际旧版。匹配结果只用于诊断，系统决定是否授权。

| 命令 | 检查内容 |
|---|---|
| `bash test.sh` | 合成图裁剪、OCR、导出、手势中断、撤销重做、工具栏复用、独立剪贴板和权限重置参数 |
| `bash annotation-test.sh` | 四档字号的编辑、换行、提交、导出和超长输入 |
| `bash overlay-test.sh` | 真实显示器上的切换位移和缩放光标，需要终端屏幕录制权限，只记录位置，不保存屏幕帧 |
| `bash run-tests.sh basic interactions annotations overlay` | 编译一次后连续运行上述测试，需要图形桌面 |
| `bash Tests/signing-test.sh` | 先构建再测试。验证缺失签名身份时旧构建不被替换 |
| `bash Tests/package-test.sh` | 先构建再测试。在临时目录模拟创建和校验失败、签名损坏 |
| `bash package.sh` | 构建后生成并校验 DMG，成功后才替换同名安装包并打印 SHA-256。脚本不执行公证 |

[提交 Bug](https://github.com/SbDonger/Kacha/issues/new?template=bug_report.md) 时请写明版本、步骤、预期和实际结果。请勿附带未脱敏的截图、日志或识别文本。

[MIT License](LICENSE) © 2026 SbDonger

# Kacha · 咔嚓

一款常驻 macOS 菜单栏的轻量截图工具。按 **⌥A** 框选，双击复制，按 **P** 把截图贴在桌面上，按 **O** 离线识别中英文。

A native macOS screenshot utility built with Swift and AppKit. Capture a region or window, annotate it, pin it above other windows, or extract text locally with Apple Vision.

![咔嚓的选区、标注和悬浮工具栏，使用合成测试图](docs/Preview.png)

## 1.0.2

- 添加编号时，标注工具栏保持可见，像素放大镜不再闪现。
- 文字标注采用透明输入框，编辑和确认时使用相同的字体和定位。按回车确认，按 Esc 取消当前文字。

## 从源码构建 · Build from source

当前构建脚本面向 Apple Silicon 和 macOS 14 及以上版本。需要 Apple Command Line Tools 或 Xcode，建议使用 macOS 15 或更高版本的 SDK。无第三方依赖。

```sh
git clone https://github.com/SbDonger/Kacha.git
cd Kacha
bash build.sh
open build/咔嚓.app
```

For Apple Silicon Macs running macOS 14 or later. Use a recent Xcode or Command Line Tools with the macOS 15+ SDK. The build signs the app locally. Move it to Applications before granting Screen Recording access if you plan to keep it there.

建议把生成的 `build/咔嚓.app` 拖到「应用程序」后再授权。应用使用本机临时签名，重新构建后可能需要重新授权。

## 使用方法

按 **⌥A** 开始，或点击菜单栏取景框图标。首次使用，在「系统设置 → 隐私与安全性 → 屏幕与系统音频录制」允许咔嚓，按系统提示重新打开。无需开启麦克风。若快捷键冲突，退出占用该组合的应用，点击偏好设置中的「重新注册」，或点快捷键按钮，按新的修饰键与字母或数字组合。

## 截图

移动鼠标预览窗口，单击选中窗口，拖动框选。每次在一块显示器内选择，⌘A 选满当前屏幕。悬停在四边或四角时会显示方向箭头，拖动可调整大小。放大镜显示屏幕内像素坐标和颜色。

从左到右依次为选择、矩形、椭圆、箭头、画笔、文字、马赛克、编号、识别、贴图、撤销、重做、保存、取消和复制。画完后切回左侧指针，可移动或删除标注。方向键逐像素移动当前标注或选区。

|操作|效果|
|---|---|
|双击选区、回车、⌘C|复制截图，随后在目标应用按 ⌘V|
|⌘S|直接保存到设定目录，默认桌面 PNG|
|⌘Z、⇧⌘Z|撤销、重做标注|
|右键、Esc|逐步返回、退出截图|
|P|悬浮贴图，拖动移动，滚轮缩放，右键调透明度、保存或复制，双击关闭|
|O|本机识别中文和英文，校对后点「复制全部」|

隐藏菜单栏图标后，重新双击「应用程序」中的咔嚓可打开偏好设置。可在设置中选择登录时启动。默认没有登录项。退出后贴图不保留。无截图历史和联网服务。复制内容交给系统剪贴板管理。马赛克是视觉模糊效果，敏感材料建议直接裁掉隐私区域并核对导出结果。

## 测试与打包

| 命令 | 用途 |
|---|---|
| `bash test.sh` | 用合成图检查裁剪、标注、图像导出与本机 OCR。测试会短暂显示偏好设置。 |
| `bash annotation-test.sh` | 用合成图检查编号时的放大镜、工具栏和四档字号下的文字定位。 |
| `bash overlay-test.sh` | 在图形桌面测试选区缩放和覆盖窗口的位置。需要终端的屏幕录制权限，会短暂显示测试色块并读取屏幕帧，不保存桌面截图。 |
| `bash package.sh` | 构建应用后生成本机使用的 DMG，未经 Developer ID 签名和公证。 |

## License

[MIT](LICENSE) © 2026 SbDonger

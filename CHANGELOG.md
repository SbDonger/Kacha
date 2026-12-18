# 更新日志 · Changelog

## 1.0.4 · 2026-12-18

- 应用图标改用矢量小鱼：从 `docs/IconSource.svg` 直接绘制全部十种 macOS 图标尺寸，保留纯白底和透明圆角，小尺寸更清晰。
- 菜单栏状态图标改为线条小鱼模板，在深浅菜单栏下自动适配；中英文 README 直接显示矢量应用图标。
- 功能与 1.0.3 保持一致，仅更新图标与文档。

New vector fish app icon drawn directly from `docs/IconSource.svg` for all ten macOS icon sizes, a new line-art fish menu bar status icon, and vector app icons in both READMEs.

## 1.0.3 · 2026-12-16

- 修复画笔等工具拖动时按 ⌘Z 后继续移动鼠标导致的崩溃。
- 选区位置、尺寸和标注一起撤销或重做，避免马赛克等标注回到旧坐标。仅选中标注、无效拖动或取消手势不会清空重做记录。
- 文字自动换行，选区空间不足时阻止截断并提示。截图复制失败后保留选区，贴图和 OCR 的复制结果也会反馈。
- 工具栏复用按钮、突出当前工具，按历史状态启用撤销和重做。选区确定后悬停不再重绘所有标注。
- 支持指定固定签名身份，构建时核对旧版签名要求，新增屏幕录制权限检查和手动修复入口。临时签名升级仍可能需要重新授权。
- DMG 版本取自应用，创建或校验失败时保留原安装包。新增交互、排版、签名和打包失败测试。

Gesture-safe undo, synchronized crop and annotation history, wrapped text, clipboard failure recovery, reusable controls, opt-in permission repair and verified packaging.

## 1.0.2 · 2026-12-16

- 添加编号时不再闪现放大镜。
- 文字输入框改为透明背景和细边框，编辑和确认共用字重与定位。

Fixed magnifier flicker and aligned the transparent inline editor with committed text.

## 1.0.1 · 2026-12-16

- 关闭截图覆盖窗口的系统动画，消除进入和退出时的画面跳动。
- 四边四角都可拖动，并显示对应方向的缩放光标。

Disabled overlay animations and added directional resize cursors across the entire selection border.

## 1.0 · 2026-12-16

- 初版本机交付。支持框选、窗口截图、标注、贴图、离线中英文 OCR、PNG/JPG 保存和自定义快捷键。

Initial local build with region and window capture, annotation, floating pins, offline OCR and export.

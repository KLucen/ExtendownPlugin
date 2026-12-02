# ExtenDown 插件仓库

此仓库提供 ExtenDown 的可选官方组件及独立插件。进入 ExtenDown 的「设置 → 插件」即可下载、安装或卸载。独立主题和命令插件也可以从 Release 下载 `.edplugin`，再用「安装插件文件」导入。

## 独立插件

| 插件 | 功能 | 源码 |
| --- | --- | --- |
| 鲸蓝 · 书房 1.0.0 | 鲸蓝浅色主题和可跟随窗口内鼠标的鲸尾角色，支持静态或关闭。需要 ExtenDown 0.1.16 或更新版本 | [主题源码](examples/theme-whale-study) |
| GitHub 风格 1.0.0 | GitHub 风格的浅色阅读主题，使用适合中英文混排的无衬线字体及 ExtenDown 的 GFM 预览 | [主题源码](examples/theme-github-markdown) |
| 正文格式工具栏 1.0.1 | 选中文字后显示横向格式工具栏。高亮使用 `==文本==` 语法 | [格式工具栏](examples/plugin-formatting-toolbar) |
| Markdown 文本工具 1.0.1 | 「统计字符」「补充文末换行」两个命令 | [命令示例](examples/plugin-markdown-tools) |
| Aurora | 浅绿色界面与阅读配色 | [主题示例](examples/theme-aurora) |

应用读取 `main` 分支的 [catalog.json](catalog.json)，通过其中的标签和文件名下载对应 Release 附件。每项登记稳定的插件 ID、版本号、类型和附件 SHA-256。运行 `scripts/package-plugin.ps1` 会生成 `.edplugin`，并输出 SHA-256 与 catalog 记录。将精确生成的附件上传到对应 GitHub Release，再登记输出的 catalog 记录。运行 `scripts/package-plugin.ps1 -Verify` 校验本地附件、包内清单和 catalog 中登记的 SHA-256。

使用 `scripts/package-plugin.ps1 -Plugin github-markdown` 打包 GitHub 风格主题，追加 `-Verify` 校验主题包。
使用 `scripts/package-plugin.ps1 -Plugin whale-study` 打包「鲸蓝 · 书房」，追加 `-Verify` 校验主题包及角色图集。

命令插件的入口为 `plugin.js`，主题的入口为 `theme.json`。两类都需要 `manifest.json`。命令插件按插件清单申请文档权限，安装后由用户启用。`formattingToolbar` 可声明宿主允许的正文格式操作，并且不需要文档权限。[命令插件开发与打包](https://github.com/KLucen/ExtenDown/blob/main/docs/PLUGIN-DEVELOPMENT.zh-CN.md) · [主题格式](https://github.com/KLucen/ExtenDown/blob/main/docs/TAURI-GUIDE.zh-CN.md#主题包)

## 官方组件

主仓库维护官方组件的实现及原生应用。这里的 `v<应用版本>` Release 存放相同版本的 Windows 可选组件资源，例如 HTML 内容渲染、HTML/PDF/PNG/JPG 导出、额外代码语言、专注视图和 Midnight 主题。数学公式与 Mermaid 随核心应用提供。组件资源与当版安装包由 ExtenDown 的同一次构建生成，应用按内置清单检查资源的 SHA-256。[ExtenDown 主仓库](https://github.com/KLucen/ExtenDown)

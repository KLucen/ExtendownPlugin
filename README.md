# ExtenDown 插件仓库

此仓库提供 ExtenDown 的可选官方组件及独立插件。进入 ExtenDown 的「设置 → 插件」即可下载、安装或卸载。独立主题和命令插件也可以从 Release 下载 `.edplugin`，再用「安装插件文件」导入。

## 独立插件

| 插件 | 功能 | 源码 |
| --- | --- | --- |
| Markdown 文本工具 1.0.1 | 「统计字符」「补充文末换行」两个命令 | [命令示例](examples/plugin-markdown-tools) |
| Aurora | 浅绿色界面与阅读配色 | [主题示例](examples/theme-aurora) |

应用读取 `main` 分支的 [catalog.json](catalog.json)，通过其中的标签和文件名下载对应 Release 附件。每项登记稳定的插件 ID、版本号、类型和附件 SHA-256。发布新版时上传经验证的 `.edplugin`，再更新对应目录条目。

命令插件的入口为 `plugin.js`，主题的入口为 `theme.json`。两类都需要 `manifest.json`。命令插件按插件清单申请文档权限，安装后由用户启用。示例源自 ExtenDown 主仓库，沿用原项目的授权状态。[命令插件开发与打包](https://github.com/KLucen/ExtenDown/blob/main/docs/PLUGIN-DEVELOPMENT.zh-CN.md) · [主题格式](https://github.com/KLucen/ExtenDown/blob/main/docs/TAURI-GUIDE.zh-CN.md#主题包)

## 官方组件

主仓库维护官方组件的实现及原生应用。这里的 `v<应用版本>` Release 存放相同版本的 Windows 可选组件资源，例如数学公式、Mermaid 和 PDF 导出。组件资源与当版安装包由 ExtenDown 的同一次构建生成，应用按内置清单检查资源的 SHA-256。[ExtenDown 主仓库](https://github.com/KLucen/ExtenDown)

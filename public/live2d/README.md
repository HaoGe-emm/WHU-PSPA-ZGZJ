# 晓劲的 Live2D 模型（可选）

默认使用仓库内置的 SVG 卡通猫形象，无需任何文件即可显示。

如果你有 Live2D Cubism（免费版）导出的模型：

1. 将模型文件夹内容放在本目录下，确保可通过 `/live2d/model.json` 访问：

```
public/live2d/
├── model.json          ← 必需，Cubism 导出的模型配置
├── model.moc3
├── textures/
└── motions/  (可选)
```

2. 刷新页面即可自动加载（组件会先 HEAD 请求 `/live2d/model.json`，存在才加载 SDK）。
3. 加载失败会自动回退到 SVG 形象，不影响页面。

模型来源请确保获得授权；Live2D Cubism SDK 免费版的使用条款请以官方为准。

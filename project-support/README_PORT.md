# Medieval Glass 网易基岩版移植

本附加包移植自 [elwood612/MedievalGlass](https://github.com/elwood612/MedievalGlass/tree/26.1) 的 `26.1` 分支，对应上游版本 `1.1.3`。

## 已移植内容

- 45 种中世纪铅框、彩色和木框玻璃窗格。
- 全部上游合成配方，包括 39 个有序配方和 6 个无序配方。
- 原始透明像素材质、自定义薄窗格几何、碰撞箱和玻璃音效。
- 放置时按玩家朝向自动旋转。
- 11 种纵向连接窗格，每种包含 4 个连接状态。
- 28 种八向连接窗格，每种包含 47 个连接状态。
- 简体中文和英文名称。

行为包与资源包已通过 UUID 依赖自动关联。可以从创造栏“建筑 > 玻璃板”取得方块，也可以使用命令：

```text
/give @s emomcemczhshjbl:leaded_glass_pane 64
```

## 连接纹理实现

资源生成器从 Java 版图集生成 1360 张基岩版状态纹理。连接型方块启用网易的移除和邻块脚本事件，服务端 ModSDK 脚本在放置、拆除和邻块变化时计算连接状态。纵向窗格写入 `emomcemczhshjbl:ctm_index`；八向窗格使用 `ctm_page` 和 `ctm_slot` 两个状态编码 47 种图案，以满足网易单个状态最多 16 个枚举值的限制。

窗格仅与相同种类且处于同一轴向的窗格连接。八向纹理会检查上、下、左、右以及满足直边连接条件的四个对角；纵向纹理只检查上、下。

网易编辑器工程必须保持 `studio.json` 中的 `CodeEnable` 为 `true`，否则状态计算脚本不会加载。

## 维护

从上游源码重新生成并校验：

```powershell
.\tools\port_medieval_glass.ps1 -SourceRoot C:\path\to\MedievalGlass-26.1
.\tools\validate_addon.ps1
```

导出网易审核包（压缩包根目录只包含标准的 `behavior_pack` 和 `resource_pack`）：

```powershell
.\tools\export_mcaddon.ps1
```

## 许可

上游代码由 elwood612 以 MIT 许可证发布；纹理和素材以 CC BY 4.0 发布。完整许可文本位于 `LICENSES`，署名与修改说明见 `THIRD_PARTY_NOTICES.md`。

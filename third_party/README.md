# third_party：第三方源码

这里存放 `environment/bootstrap.sh` 构建隔离环境所需的源码。目录内容是上游 release tarball 解压后的结果，没有改源码；构建参数统一放在 `environment/bootstrap.sh`。仓库已包含固定版本的源码，`fetch.sh` 用于恢复被误删的目录。

| 目录 | 版本 | 上游 | 用途 |
| --- | --- | --- | --- |
| `Pangolin/` | 0.9.6 | https://github.com/stevenlovegrove/Pangolin | 3D 可视化 |
| `Sophus/` | 1.24.6 | https://github.com/strasdat/Sophus | SO(3) / SE(3) 李群 |
| `Ceres/` | 2.2.0 | https://github.com/ceres-solver/ceres-solver | 非线性最小二乘 |
| `g2o/` | 20230806 | https://github.com/RainerKuemmerle/g2o | 图优化；`g2o_viewer` 需要 Qt5 + QGLViewer |

## 缺失时重新下载

如果某个目录被删除，可以从仓库根目录执行：

```bash
bash third_party/fetch.sh
```

脚本只下载缺失的目录，已存在的会跳过；需要 `wget`。下载地址与上表一致，使用固定 tag，保证版本可复现。`environment/bootstrap.sh` 在发现源码缺失时也会自动调用它。

## 构建

源码本身不直接编译到仓库根目录，构建和安装由 `environment/bootstrap.sh` 完成：

```bash
bash environment/bootstrap.sh          # 全部组件
bash environment/bootstrap.sh base     # Pangolin / Sophus
bash environment/bootstrap.sh lecture06 # Ceres / g2o
```

中间构建目录在 `environment/build/<组件>`，安装结果在 `environment/{include,lib,share}`。

## 许可证

各目录保留上游的 LICENSE / LICENCE 文件。使用和分发时遵循对应项目的许可证。

# Ceres 与 g2o

> 返回 [速查索引](README.md)。对应第 6 讲。

## 1. 环境与验证

```bash
cd ~/桌面/SLAM_Learning_for_myself
bash environment/bootstrap.sh lecture06
source environment/setup.bash
```

| 内容 | 路径 |
| --- | --- |
| Ceres 配置 | `environment/lib/cmake/Ceres/CeresConfig.cmake` |
| g2o 配置 | `environment/lib/cmake/g2o/g2oConfig.cmake` |
| Ceres 库 | `environment/lib/libceres.a` |
| g2o 库 | `environment/lib/libg2o_*.so` |

## 2. 概念对应

| 概念 | Ceres | g2o |
| --- | --- | --- |
| 待优化变量 | `double abc[3]` / `Eigen::VectorXd` | 继承 `BaseVertex` |
| 残差块 | 代价函数结构体 + `AutoDiffCostFunction` | 继承 `BaseUnaryEdge` / `BaseBinaryEdge` |
| 雅可比 | 自动微分，或实现 `Evaluate` | `computeError()` + 可选 `linearizeOplus()` |
| 信息矩阵 | 残差块权重（`LossFunction` / `Problem::SetParameterization`） | `edge->setInformation()` |
| 正规方程求解 | `Solver::Options::linear_solver_type` | `LinearSolverDense` / `LinearSolverEigen` |
| 迭代策略 | 信赖域 / LM | `OptimizationAlgorithmGaussNewton` / `Levenberg` / `Dogleg` |

## 3. Ceres 常用 API

```cpp
struct Cost {
  Cost(double x, double y) : x_(x), y_(y) {}
  template <typename T>
  bool operator()(const T* const abc, T* residual) const {
    residual[0] = T(y_) - ceres::exp(abc[0] * T(x_) * T(x_) +
                                     abc[1] * T(x_) + abc[2]);
    return true;
  }
  double x_, y_;
};

ceres::Problem problem;
for (int i = 0; i < N; ++i) {
  problem.AddResidualBlock(
      new ceres::AutoDiffCostFunction<Cost, 1, 3>(new Cost(x[i], y[i])),
      nullptr, abc);
}

ceres::Solver::Options options;
options.linear_solver_type = ceres::DENSE_NORMAL_CHOLESKY;
options.minimizer_progress_to_stdout = true;

ceres::Solver::Summary summary;
ceres::Solve(options, &problem, &summary);
```

关键点：

- `AutoDiffCostFunction<Cost, 残差维数, 参数块维数...>`
- `nullptr` 位置是鲁棒核；不需要时传空
- `summary.BriefReport()` 给出迭代次数和终止原因

## 4. g2o 常用 API

```cpp
using BlockSolverType = g2o::BlockSolver<g2o::BlockSolverTraits<3, 1>>;
using LinearSolverType =
    g2o::LinearSolverDense<BlockSolverType::PoseMatrixType>;

auto* solver = new g2o::OptimizationAlgorithmGaussNewton(
    std::make_unique<BlockSolverType>(std::make_unique<LinearSolverType>()));

g2o::SparseOptimizer optimizer;
optimizer.setAlgorithm(solver);
optimizer.setVerbose(false);

auto* vertex = new CurveFittingVertex();
vertex->setEstimate(Eigen::Vector3d(2, -1, 5));
vertex->setId(0);
optimizer.addVertex(vertex);

for (int i = 0; i < N; ++i) {
  auto* edge = new CurveFittingEdge(x[i]);
  edge->setVertex(0, vertex);
  edge->setMeasurement(y[i]);
  edge->setInformation(Eigen::Matrix<double, 1, 1>::Identity());
  optimizer.addEdge(edge);
}

optimizer.initializeOptimization();
optimizer.optimize(10);
```

关键点：

- 顶点负责 `oplusImpl()`；边负责 `computeError()`
- 不写 `linearizeOplus()` 时用数值雅可比；写了解析雅可比更快
- `setInformation()` 是协方差逆，等价于残差权重
- 求解器可以换成 `OptimizationAlgorithmLevenberg` / `Dogleg`

## 5. 曲线拟合示例

| 文件 | 内容 |
| --- | --- |
| `code/lecture_06/ceres_curve_fitting/` | Ceres 2.2.0 + 自动微分 |
| `code/lecture_06/g2o_curve_fitting/` | g2o 20230806 + 解析雅可比 |

```bash
source environment/setup.bash

cmake -S code/lecture_06/ceres_curve_fitting \
      -B code/lecture_06/ceres_curve_fitting/build -DCMAKE_BUILD_TYPE=Release
cmake --build code/lecture_06/ceres_curve_fitting/build --parallel 8
./code/lecture_06/ceres_curve_fitting/build/ceresCurveFitting

cmake -S code/lecture_06/g2o_curve_fitting \
      -B code/lecture_06/g2o_curve_fitting/build -DCMAKE_BUILD_TYPE=Release
cmake --build code/lecture_06/g2o_curve_fitting/build --parallel 8
./code/lecture_06/g2o_curve_fitting/build/g2oCurveFitting
```

## 6. g2o 内置优化算法

g2o 20230806 的 `g2o/core` 提供三种可直接切换的优化算法：

| 算法 | 类 | 特点 |
| --- | --- | --- |
| 高斯牛顿 | `g2o::OptimizationAlgorithmGaussNewton` | 近解收敛快， $J^\top J$ 病态时不稳定 |
| Levenberg | `g2o::OptimizationAlgorithmLevenberg` | 加阻尼，通常更稳 |
| Dogleg | `g2o::OptimizationAlgorithmDogleg` | 信赖域，在 GN 步与梯度步之间插值 |

最速下降和牛顿法**没有**对应的 g2o 类；需要在 `OptimizationAlgorithm::solve()` 里自己实现，或直接写迭代循环。

```cpp
using BlockSolverType = g2o::BlockSolver<g2o::BlockSolverTraits<3, 1>>;
using LinearSolverType =
    g2o::LinearSolverDense<BlockSolverType::PoseMatrixType>;

// GN（当前示例）
auto solver = new g2o::OptimizationAlgorithmGaussNewton(
    std::make_unique<BlockSolverType>(std::make_unique<LinearSolverType>()));

// LM
// auto solver = new g2o::OptimizationAlgorithmLevenberg(
//     std::make_unique<BlockSolverType>(std::make_unique<LinearSolverType>()));

// Dogleg
// auto solver = new g2o::OptimizationAlgorithmDogleg(
//     std::make_unique<BlockSolverType>(std::make_unique<LinearSolverType>()));
```

完整示例见 [第 6 讲](../lecture_06/README.md)。

## 7. 常见问题

- **`Ceres not found` / `CHECK_FUNCTION_EXISTS`**：不要用 `cmake --find-package` 验证；用真实 CMake 工程。
- **`Could NOT find METIS`**：可选依赖，不影响求解；需要时安装 `libmetis-dev`。
- **`g2oConfig.cmake` 找不到**：确认已 `source environment/setup.bash`，包名是小写 `g2o`。
- **`g2o_viewer` 找不到 Qt5**：Qt5/QGLViewer 已包含在基础依赖中；重新执行 `bash setup.sh` 或 `FORCE=1 bash environment/bootstrap.sh lecture06`。

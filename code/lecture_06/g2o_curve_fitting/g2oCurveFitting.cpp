//
// Created by xiang on 18-11-19.
//
// 源码取自高翔《视觉 SLAM 十四讲》slambook2/ch6/g2oCurveFitting.cpp。
// 本地适配：C++17；g2o 20230806 用 std::make_unique；
// CMake 使用 g2o::core / g2o::stuff / g2o::solver_dense。
//

#include <iostream>
#include <g2o/core/g2o_core_api.h>
#include <g2o/core/base_vertex.h>
#include <g2o/core/base_unary_edge.h>
#include <g2o/core/block_solver.h>
#include <g2o/core/sparse_optimizer.h>
#include <g2o/core/optimization_algorithm_levenberg.h>
#include <g2o/core/optimization_algorithm_gauss_newton.h>
#include <g2o/core/optimization_algorithm_dogleg.h>
#include <g2o/solvers/dense/linear_solver_dense.h>
#include <Eigen/Core>
#include <opencv2/core/core.hpp>
#include <cmath>
#include <chrono>
#include <memory>
#include <vector>

using namespace std;

// 曲线模型的顶点，模板参数：优化变量维度和数据类型
class CurveFittingVertex : public g2o::BaseVertex<3, Eigen::Vector3d>
// 定义的顶点类别从g2o::BaseVertex派生，维度为3，数据类型为Eigen::Vector3d。该顶点表示曲线拟合问题中的参数向量abc，其中a、b、c分别是二次函数的系数。
{
public:
  EIGEN_MAKE_ALIGNED_OPERATOR_NEW
  // EIGEN_MAKE_ALIGNED_OPERATOR_NEW 是一个宏定义，用于在使用 Eigen 库时确保对象在内存中对齐，以提高性能和避免潜在的内存访问错误。
  // 定义如下虚函数：

  // 重置
  virtual void setToOriginImpl() override {
    _estimate << 0, 0, 0;
  }

  // 更新
  virtual void oplusImpl(const double *update) override {
    _estimate += Eigen::Vector3d(update);
  }

  // 存盘和读盘：留空
  virtual bool read(istream &) override { return false; }

  virtual bool write(ostream &) const override { return false; }
};

// 误差模型 模板参数：观测值维度，类型，连接顶点类型
class CurveFittingEdge : public g2o::BaseUnaryEdge<1, double, CurveFittingVertex>
{
  // CurveFittingEdge 是一个从 g2o::BaseUnaryEdge 派生的类，表示曲线拟合问题中的误差模型。它的模板参数包括：
  // 1. 观测值维度：1，表示每个数据点的观测值是一维的，即 y 值。
  // 2. 类型：double，表示观测值的数据类型为双精度浮点数。
  // 3. 连接顶点类型：CurveFittingVertex，表示该误差模型与 CurveFittingVertex 顶点相连，该顶点包含曲线拟合的参数向量 abc。

  public:
    EIGEN_MAKE_ALIGNED_OPERATOR_NEW

    CurveFittingEdge(double x) : BaseUnaryEdge(), _x(x) {}

    // 计算曲线模型误差
    virtual void computeError() override
    {
      const CurveFittingVertex *v = static_cast<const CurveFittingVertex *> (_vertices[0]);
      const Eigen::Vector3d abc = v->estimate();
      _error(0, 0) = _measurement - std::exp(abc(0, 0) * _x * _x + abc(1, 0) * _x + abc(2, 0));
    }

    // 计算雅可比矩阵
    virtual void linearizeOplus() override
    {
      const CurveFittingVertex *v = static_cast<const CurveFittingVertex *> (_vertices[0]);
      const Eigen::Vector3d abc = v->estimate();
      double y = exp(abc[0] * _x * _x + abc[1] * _x + abc[2]);
      _jacobianOplusXi[0] = -_x * _x * y;
      _jacobianOplusXi[1] = -_x * y;
      _jacobianOplusXi[2] = -y;
    }

    virtual bool read(istream &) override { return false; }

    virtual bool write(ostream &) const override { return false; }

  public:
    double _x;  // x 值， y 值为 _measurement
};

int main() {
  double ar = 1.0, br = 2.0, cr = 1.0;         // 真实参数值
  double ae = 2.0, be = -1.0, ce = 5.0;        // 估计参数值
  int N = 100;                                 // 数据点
  double w_sigma = 1.0;                        // 噪声Sigma值
  cv::RNG rng;                                 // OpenCV随机数产生器

  vector<double> x_data, y_data;      // 数据
  for (int i = 0; i < N; i++) {
    double x = i / 100.0;
    x_data.push_back(x);
    y_data.push_back(exp(ar * x * x + br * x + cr) + rng.gaussian(w_sigma * w_sigma));
  }

  // 构建图优化，先设定g2o
  typedef g2o::BlockSolver<g2o::BlockSolverTraits<3, 1>> BlockSolverType;  // 每个误差项优化变量维度为3，误差值维度为1
  typedef g2o::LinearSolverDense<BlockSolverType::PoseMatrixType> LinearSolverType; // 线性求解器类型

  // g2o 20230806 内置三种：GN / LM / Dogleg。
  // 最速下降和牛顿法没有现成类；伪代码见下方注释和 README 第八节。
  // 当前启用 GN；取消注释 LM 或 Dogleg 时，记得把 GN 这一行注释掉。
  auto solver = new g2o::OptimizationAlgorithmGaussNewton(
      std::make_unique<BlockSolverType>(std::make_unique<LinearSolverType>()));

  // // LM
  // auto solver = new g2o::OptimizationAlgorithmLevenberg(
  //     std::make_unique<BlockSolverType>(std::make_unique<LinearSolverType>()));

  // // Dogleg
  // auto solver = new g2o::OptimizationAlgorithmDogleg(
  //     std::make_unique<BlockSolverType>(std::make_unique<LinearSolverType>()));

  // 最速下降（g2o 无内置类，伪代码）：
  // dx = -alpha * J.transpose() * f;
  // 牛顿法（g2o 无内置类，伪代码）：
  // dx = -H.inverse() * J.transpose() * f;
  g2o::SparseOptimizer optimizer;     // 图模型
  optimizer.setAlgorithm(solver);   // 设置求解器
  optimizer.setVerbose(true);       // 打开调试输出

  // 往图中增加顶点
  CurveFittingVertex *v = new CurveFittingVertex(); // 创建顶点
  // CurveFittingVertex *v 是一个指向 CurveFittingVertex 类型的指针，用于在图中增加顶点。该指针可能用于曲线拟合算法中，以表示和操作图形中的顶点。
  v->setEstimate(Eigen::Vector3d(ae, be, ce)); // 设置初始值，初始值选取(ae = 2.0, be = -1.0, ce = 5.0;)
  v->setId(0); // 设置顶点id
  optimizer.addVertex(v); // 将顶点加入图中

  // 往图中增加边
  for (int i = 0; i < N; i++) {
    CurveFittingEdge *edge = new CurveFittingEdge(x_data[i]);
    edge->setId(i);
    edge->setVertex(0, v);                // 设置连接的顶点
    edge->setMeasurement(y_data[i]);      // 观测数值
    edge->setInformation(Eigen::Matrix<double, 1, 1>::Identity() * 1 / (w_sigma * w_sigma)); // 信息矩阵：协方差矩阵之逆
    optimizer.addEdge(edge);
  }

  // 该模型是一个有一个节点和一百条边的图优化问题，节点是曲线模型的参数，边是每个数据点的观测值。优化的目标是调整节点的参数，使得曲线模型尽可能拟合观测数据。

  // 执行优化
  cout << "start optimization" << endl;
  chrono::steady_clock::time_point t1 = chrono::steady_clock::now();
  optimizer.initializeOptimization();
  optimizer.optimize(10);
  chrono::steady_clock::time_point t2 = chrono::steady_clock::now();
  chrono::duration<double> time_used = chrono::duration_cast<chrono::duration<double>>(t2 - t1);
  cout << "solve time cost = " << time_used.count() << " seconds. " << endl;

  // 输出优化值
  Eigen::Vector3d abc_estimate = v->estimate();
  cout << "estimated model: " << abc_estimate.transpose() << endl;

  return 0;
}

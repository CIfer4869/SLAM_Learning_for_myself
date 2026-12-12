// 源码取自高翔《视觉 SLAM 十四讲》slambook2/ch6/ceresCurveFitting.cpp。
// 本地适配：C++17；Ceres 2.2.0 由 environment/ 提供，CMake 使用 Ceres::ceres。

#include <iostream>
#include <opencv2/core/core.hpp>
#include <ceres/ceres.h>
#include <chrono>
#include <vector>

using namespace std;

// 代价函数的计算模型——给定参数 a,b,c，计算误差 y-exp(ax^2+bx+c)
struct CURVE_FITTING_COST
{
  CURVE_FITTING_COST(double x, double y) : _x(x), _y(y) {}
  // 定义了一个结构体 CURVE_FITTING_COST，用于定义曲线拟合问题中的代价函数
  // 它包含一个构造函数，用于初始化数据点的 x 和 y 坐标，并存储在成员变量 _x 和 _y 中

  // 残差的计算
  template<typename T> // 定义了一个模板函数 operator()，模板参数 T 允许该函数在编译时根据传入的类型参数生成不同的实例。
  // 模板函数是 C++ 中的一种编程技术，它允许函数或类在编译时根据传入的类型参数生成不同的实例，从而实现代码的复用性和灵活性。在这里，模板函数用于支持自动求导，使得残差的计算可以适应不同的数据类型（如 double、float 等），从而提高代码的通用性和可扩展性。
  // T 是一个模板类型参数，表示残差计算中使用的数值类型。通过使用模板，CURVE_FITTING_COST 可以在编译时根据不同的数值类型生成相应的残差计算函数，从而支持自动求导和不同精度的计算。

  bool operator()(const T *const abc, T *residual) const
  // abc (输入)：Ceres 当前猜测的 a,b,c的值。它是一个长度为 3 的数组，abc[0]=a, abc[1]=b, abc[2]=c。const 表示你在计算时不能修改它。
  // residual (输出)：你要把算好的误差写进这个数组。因为只有一个误差，所以写进 residual[0]
  {
    residual[0] = T(_y) - ceres::exp(abc[0] * T(_x) * T(_x) + abc[1] * T(_x) + abc[2]); // y-exp(ax^2+bx+c)
    return true;
  }

  const double _x, _y;    // x,y数据
};

int main() {
  double ar = 1.0, br = 2.0, cr = 1.0;         // 真实参数值
  double ae = 0.0, be = 0.0, ce = 0.0;         // 估计参数值，初始值设置为0
  int N = 100;                                 // 数据点
  double w_sigma = 1.0;                        // 噪声Sigma值
  cv::RNG rng;                                 // OpenCV随机数产生器——生成一个0均值、标准差为1的高斯分布随机数

  // cv::RNG 是一个随机数生成器类，它封装了状态（当前为64位整数），并提供方法返回标量随机值或填充随机值数组。
  // 该生成器支持均匀和高斯（正态）分布，使用了 G. Marsaglia 提出的乘法与进位算法和 Ziggurat 算法。

  vector<double> x_data, y_data;      // 数据
  // std::vector<double, std::allocator<double>>
  // x_data 是一个双精度浮点数的动态数组，使用默认的分配器进行内存管理。
  // 该向量可以存储和操作一系列的双精度数值，适用于需要动态大小数组的场景。

  for (int i = 0; i < N; i++)
  {
    double x = i / 100.0; // i的范围在0~100之间，则x的范围在0~1之间
    x_data.push_back(x);
    // std::vector<double, std::allocator<double>>::push_back 是一个内联函数
    // 用于将一个 double 类型的元素添加到 std::vector 容器的末尾。该函数接受一个常量引用参数，表示要添加的元素。

    y_data.push_back(exp(ar * x * x + br * x + cr) + rng.gaussian(w_sigma * w_sigma));
    // rng.gaussian(w_sigma * w_sigma) 生成一个高斯分布的随机数，均值为0，方差为w_sigma^2
    // y_data 的值是根据真实参数 ar、br、cr 计算的指数函数值，并加上一个随机的高斯噪声，以模拟实际测量数据中的噪声
  }

  double abc[3] = {ae, be, ce}; // abc 为待估计参数，初始值为0

  // 构建最小二乘问题
  ceres::Problem problem;
  // ceres::Problem 是 Ceres Solver 中的一个类，用于表示和管理优化问题。
  // 它封装了参数块、残差块、损失函数等信息，并提供接口来添加、移除和评估这些组件。

  for (int i = 0; i < N; i++)
  {
    problem.AddResidualBlock(     // 向问题中添加误差项
    // ceres::Problem::AddResidualBlock 是一个模板函数，用于向整体代价函数中添加残差块
    // 该函数会检查参数块的大小是否与代价函数所需的匹配，并在不匹配时终止程序，同时支持通过指针直接列出参数块
    // 误差项的计算在 struct CURVE_FITTING_COST 中定义，使用了自动求导的方式计算雅可比矩阵

      // 使用自动求导，模板参数：误差类型，输出维度，输入维度，维数要与前面struct中一致
      new ceres::AutoDiffCostFunction<CURVE_FITTING_COST, 1, 3>
      // ceres::AutoDiffCostFunction 是 C++ 中用于自动微分的成本函数类的构造函数。
      // 它接受一个指向 CURVE_FITTING_COST 函数对象的指针和一个可选的所有权参数，默认值为 ceres::TAKE_OWNERSHIP。
      // 在这里相当于将 CURVE_FITTING_COST 封装为一个可以自动微分的成本函数对象，以便在优化过程中计算残差和雅可比矩阵。
      (
        new CURVE_FITTING_COST(x_data[i], y_data[i]) // 构造误差项，传入观测数据 x,y
      ),
      nullptr,            // 核函数，这里不使用，为空
      abc                 // 待估计参数，abc为一个长度为3的double类型的h数组
    );
  }

  // 配置求解器
  ceres::Solver::Options options;     // 这里有很多配置项可以填，这里使用默认参数
  options.linear_solver_type = ceres::DENSE_NORMAL_CHOLESKY;  // 增量方程如何求解，这里使用稠密的Normal Cholesky分解器
  options.minimizer_progress_to_stdout = true;   // 输出到cout

  ceres::Solver::Summary summary;                // 优化信息
  chrono::steady_clock::time_point t1 = chrono::steady_clock::now();
  ceres::Solve(options, &problem, &summary);  // 开始优化
  chrono::steady_clock::time_point t2 = chrono::steady_clock::now();
  chrono::duration<double> time_used = chrono::duration_cast<chrono::duration<double>>(t2 - t1);
  cout << "solve time cost = " << time_used.count() << " seconds. " << endl;

  // 输出结果
  cout << summary.BriefReport() << endl;
  cout << "estimated a,b,c = ";
  for (auto a:abc) cout << a << " ";
  cout << endl;

  return 0;
}

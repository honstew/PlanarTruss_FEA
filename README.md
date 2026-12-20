# PlanarTruss FEA

通用平面桁架线弹性静力有限元分析 MATLAB 工具与交互式桌面应用（**0 附加工具箱依赖**，支持**公制 SI / 英制 US** 双向无损换算、**交互式手动绘图建模**、物理守恒自检以及 **ANSYS Mechanical APDL** 对标脚本自动导出）。

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
![MATLAB](https://img.shields.io/badge/MATLAB-R2020a%2B-orange.svg)
![Toolboxes](https://img.shields.io/badge/Toolboxes-None%20Required-brightgreen.svg)

---

## 核心特性

* **零附加工具箱依赖**：纯基础 MATLAB 实现，无 `Statistics and Machine Learning Toolbox` 等额外依赖。
* **公制 / 英制自由切换**：
  * 输入端支持 `SI (m, N, Pa, m²)` 与 `US (in, lbf, psi, in²)` 双向无损换算（采用 NIST 精确定义：`1 in = 0.0254 m`、`1 lbf = 4.4482216152605 N`）；
  * 结果显示端可独立切换：`工程公制 (m, mm, kN, MPa)`、`标准公制 (m, m, N, Pa)`、`工程英制 (in, in, kip, ksi)`、`标准英制 (in, in, lbf, psi)`。
* **交互式手动建模画布（`PlanarTrussApp`）**：
  * 支持 6 种操作模式：`查看 / 平移缩放`、`添加结点`（支持网格吸附与步长自动换算）、`连接杆件`（防重边/零长杆）、`删除结点 / 杆件`、`施加约束`（固定铰/竖向滚支/水平滚支/移除）、`施加载荷`（`Fx`/`Fy`）。
  * 画布与左侧 6 张可编辑参数表（结点/材料/截面/单元/约束/载荷）双向实时同步，修改后自动清除过期结果并自适应视野。
* **清晰工程可视化**：
  * 绿色支座符号区分固定铰、竖向滚支与水平滚支；
  * 红色合力载荷箭头仅标注正值大小（`%.4g` 精度，方向由箭头表示），交叉斜腹杆编号自动错开；
  * `变形对比图` 支持开关叠加支座与外载荷；支持导出 `300 dpi` PNG / PDF；
  * Windows 下自动启用 `Microsoft YaHei` 清晰字体，macOS / Linux 自动回退系统字体。
* **设定文件与 ANSYS 闭环对标**：
  * 支持 `打开设定文件(.txt)`、`保存当前设定文件(.txt)`、`导出设定文件模板`，兼容 UTF-8 与带 BOM 文本；
  * 求解器内置刚度对称性、条件数 `condest`、整体静力平衡及通用能量守恒校验（支持非零支座沉降 `W_ext = 0.5 * (F + R)' * U`）；
  * 自动生成纯 7-bit ASCII、顶格 `*VWRITE` 格式的 ANSYS Mechanical APDL（`LINK180`、`KEYOPT,1,2,1`、`NLGEOM,OFF`、`D,ALL,UZ,0.0`）批处理宏文件；
  * **App 内置 `ANSYS 对比` 选项卡**：一键自动读取 `results/` 或手动选择任意 `*_ansys_*.csv`，实时展示位移/应力/轴力逐项误差表、**两位小数相似度（`100.00%`）**、分级对比结论，支持公英制切换与导出对比 CSV。

---

## 环境要求

* **MATLAB**：R2020a 及以上（已于 MATLAB R2025b 实测通过）
* **工具箱**：无需任何附加工具箱
* **操作系统**：Windows / macOS / Linux

---

## 快速开始

### 方式一：安装 MATLAB App（推荐）

从本仓库 **[Releases](https://github.com/honstew/PlanarTruss_FEA/releases)** 下载 `PlanarTruss_FEAvb.mlappinstall`，在 MATLAB 中双击安装后即可从 **APPS** 工具栏启动。

### 方式二：源码运行 GUI

```matlab
cd path/to/PlanarTruss_FEA
PlanarTrussApp
```

### 方式三：批处理求解与导出

```matlab
cd path/to/PlanarTruss_FEA
run_all_cases
```

运行后将在 `results/` 下生成各算例的位移/反力与轴力/应力 CSV、300 dpi 变形对比图与轴向应力分布图，以及对应 ANSYS APDL 宏文件（`*_ansys.mac`）。

---

## 目录结构

```text
PlanarTruss_FEA/
├── PlanarTrussApp.m          % 交互式桌面应用（GUI + 手动绘图 + 单位换算）
├── truss_units.m             % SI / US 精确单位制换算模块
├── read_truss_input.m        % 通用文本输入文件解析器（UTF-8 / BOM 安全）
├── solve_planar_truss.m      % 稀疏矩阵有限元求解与平衡/能量自检
├── plot_truss_results.m      % 变形对比图与轴向应力分布图导出（300 dpi）
├── export_ansys_apdl.m       % 纯 ASCII ANSYS APDL（LINK180）宏生成器
├── compare_with_ansys.m      % ANSYS 导出 CSV 自动误差对标脚本
├── run_all_cases.m           % 三算例批处理主控脚本
├── build_matlab_app.m        % MATLAB App (.mlappinstall) 打包脚本
├── PlanarTruss_FEA.prj       % MATLAB App 打包工程配置
├── inputs/
│   ├── case1_10bar.txt       % 10 杆超静定平面桁架
│   ├── case2_11bar.txt       % 11 杆芬克式屋架（静定）
│   └── case3_18bar.txt       % 18 杆悬臂桁架（静定）
└── results/                  % 求解输出 CSV、300 dpi 图片及 *_ansys.mac
```

---

## 内置算例与 ANSYS 2023 R2 对标汇总

### 求解自检与极值

| 算例 | 拓扑特征 | 最大合位移 | 最大拉应力 | 最大压应力 | 刚度对称误差 | 条件数 `condest` |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **结构 1（10 杆）** | 6 结点 10 单元（2 次超静定） | `69.000446 mm`（结点 2） | `91.8876 MPa`（E7） | `-78.1089 MPa`（E3） | `0.000e+00` | `1.304e+02` |
| **结构 2（11 杆）** | 7 结点 11 单元（静定） | `9.926765 mm`（结点 3） | `82.2724 MPa`（E11） | `-95.0000 MPa`（E10） | `0.000e+00` | `2.650e+02` |
| **结构 3（18 杆）** | 11 结点 18 单元（静定） | `71.380979 mm`（结点 1） | `88.9700 MPa`（E5） | `-133.4550 MPa`（E10） | `0.000e+00` | `2.678e+03` |

### MATLAB vs ANSYS Mechanical APDL 2023 R2 (`LINK180`) 对标结果

| 算例 | 日志 ERROR / WARNING | 最大位移绝对误差（`ux`, `uy`） | 位移相对峰值误差 | 最大应力绝对误差 | 应力相对峰值误差 | 综合相似度 |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **结构 1（10 杆）** | `0 / 0` | `4.909e-16 m`, `5.412e-16 m` | `7.999e-13%` | `3.581 Pa` | `3.897e-06%` | **`100.00%`** |
| **结构 2（11 杆）** | `0 / 0` | `4.640e-17 m`, `9.541e-17 m` | `9.938e-13%` | `2.640 Pa` | `2.779e-06%` | **`100.00%`** |
| **结构 3（18 杆）** | `0 / 0` | `5.031e-17 m`, `5.759e-16 m` | `8.095e-13%` | `1.807 Pa` | `1.354e-06%` | **`100.00%`** |

> 静定算例（结构 2、结构 3）与手算解析解的最大轴力相对偏差分别为 `2.336e-15` 与 `6.455e-15`；三算例位移与 ANSYS 双精度结果达到 `~10^-13%`（14 位有效数字一致），应力 `~10^-6%` 微差（仅 `1.8 ~ 3.6 Pa`）系 ANSYS 内部将 `ETABLE` 的 `LS,1` / `SMISC,1` 以单精度 `float32` 存储于 `.rst` 数据库所致。

### 结果预览

| 变形对比图 | 轴向应力分布图 |
| :---: | :---: |
| ![case1 deform](results/case1_10bar_deform.png) | ![case1 stress](results/case1_10bar_stress.png) |
| ![case2 deform](results/case2_11bar_deform.png) | ![case2 stress](results/case2_11bar_stress.png) |
| ![case3 deform](results/case3_18bar_deform.png) | ![case3 stress](results/case3_18bar_stress.png) |

---

## ANSYS Mechanical APDL 批处理对标

确保工作路径不含中文字符与空格，在 `results/` 目录下依次执行：

```powershell
& "<MAPDL.exe>" -b -i case1_10bar_ansys.mac -o case1_10bar.out
& "<MAPDL.exe>" -b -i case2_11bar_ansys.mac -o case2_11bar.out
& "<MAPDL.exe>" -b -i case3_18bar_ansys.mac -o case3_18bar.out
```

完成后返回根目录重新运行 `run_all_cases`，`compare_with_ansys.m` 将自动检测 `*_ansys_*.csv` 并生成逐项对比表 `*_compare_*.csv`。

---

## License

本项目采用 [MIT License](LICENSE) 开源许可。

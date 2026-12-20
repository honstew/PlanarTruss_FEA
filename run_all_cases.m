%% 平面桁架静力有限元分析主程序
clear; clc; close all;

out_dir = 'results';
if ~exist(out_dir, 'dir'), mkdir(out_dir); end

cases = {
    'case1_10bar', 'inputs/case1_10bar.txt', '结构1：10杆平面桁架';
    'case2_11bar', 'inputs/case2_11bar.txt', '结构2：11杆芬克式屋架';
    'case3_18bar', 'inputs/case3_18bar.txt', '结构3：18杆悬臂桁架'
};

for k = 1:size(cases, 1)
    tag        = cases{k, 1};
    input_file = cases{k, 2};
    title_str  = cases{k, 3};

    fprintf('\n============================================================\n');
    fprintf(' 正在求解 %s (%s)\n', title_str, input_file);
    fprintf('============================================================\n');

    % 1. 读取通用输入文件
    model = read_truss_input(input_file);

    % 2. 有限元求解与自检
    res = solve_planar_truss(model);

    % 3. 命令行打印关键结果并导出 MATLAB 结果表
    print_and_save_results(model, res, out_dir, tag);

    % 4. 绘制变形放大图与轴向应力分布图 (300 dpi)
    plot_truss_results(model, res, out_dir, tag, title_str);

    % 5. 自动生成 ANSYS APDL 对标脚本
    apdl_file = fullfile(out_dir, [tag '_ansys.mac']);
    export_ansys_apdl(model, apdl_file, tag);
    fprintf('已生成 ANSYS APDL 脚本: %s\n', apdl_file);

    % 6. 若 results/ 中已有 ANSYS 输出的 CSV，则自动完成误差对标
    compare_with_ansys(model, res, out_dir, tag);
end

fprintf('\n全部算例 MATLAB 求解与 APDL 脚本导出完成。\n');

%% 辅助函数：终端输出并保存 CSV
function print_and_save_results(model, res, out_dir, tag)
    fprintf('刚度矩阵对称误差: %.3e | 缩减刚度条件数: %.3e\n', ...
        res.sym_err, res.cond_Kff);
    fprintf('静力平衡残差: sumFx=%.3e N, sumFy=%.3e N, sumMz=%.3e N·m\n', ...
        res.eq_res(1), res.eq_res(2), res.eq_res(3));
    fprintf('能量守恒校验: 外力功=%.6f J, 应变能=%.6f J, 相对差=%.3e\n', ...
        res.W_ext, res.U_int, abs(res.W_ext - res.U_int) / max(abs(res.W_ext), eps));

    fprintf('\n--- 结点位移与支座反力 ---\n');
    fprintf('%6s %14s %14s %14s %14s\n', 'NodeID', 'ux(mm)', 'uy(mm)', 'Rx(kN)', 'Ry(kN)');
    for i = 1:model.num_nodes
        fprintf('%6d %14.6f %14.6f %14.4f %14.4f\n', ...
            model.nodes(i,1), res.ux(i)*1e3, res.uy(i)*1e3, res.Rx(i)/1e3, res.Ry(i)/1e3);
    end

    fprintf('\n--- 单元轴力与轴向应力 ---\n');
    fprintf('%6s %8s %12s %14s %14s\n', 'ElemID', 'I-J', 'L(m)', 'Force(kN)', 'Stress(MPa)');
    for e = 1:model.num_elems
        fprintf('%6d %3d-%-4d %12.4f %14.4f %14.4f\n', ...
            model.elems(e,1), model.elems(e,2), model.elems(e,3), ...
            res.L(e), res.force(e)/1e3, res.stress(e)/1e6);
    end

    T_disp = table(model.nodes(:,1), res.ux, res.uy, res.Rx, res.Ry, ...
        'VariableNames', {'NodeID', 'UX_m', 'UY_m', 'RX_N', 'RY_N'});
    writetable(T_disp, fullfile(out_dir, [tag '_matlab_disp.csv']));

    T_elem = table(model.elems(:,1), model.elems(:,2), model.elems(:,3), ...
        res.L, res.stress, res.force, ...
        'VariableNames', {'ElemID', 'NodeI', 'NodeJ', 'Length_m', 'Stress_Pa', 'Force_N'});
    writetable(T_elem, fullfile(out_dir, [tag '_matlab_stress.csv']));
end

function compare_with_ansys(model, res, out_dir, tag)
% COMPARE_WITH_ANSYS 自动比对 MATLAB 与 ANSYS 导出的位移、应力结果

    f_disp   = fullfile(out_dir, [tag '_ansys_disp.csv']);
    f_stress = fullfile(out_dir, [tag '_ansys_stress.csv']);
    if ~exist(f_disp, 'file') || ~exist(f_stress, 'file')
        fprintf('[提示] 未检测到 ANSYS 导出结果 (%s_ansys_*.csv)，跑完 APDL 后再运行本脚本即可自动对标。\n', tag);
        return;
    end

    A_disp   = readtable(f_disp, 'PreserveVariableNames', true);
    A_stress = readtable(f_stress, 'PreserveVariableNames', true);

    [~, locN] = ismember(model.nodes(:,1), A_disp.NodeID);
    assert(all(locN > 0), 'ANSYS 位移 CSV 缺少部分结点 ID (%s)。', tag);
    err_ux = abs(res.ux - A_disp.UX_m(locN));
    err_uy = abs(res.uy - A_disp.UY_m(locN));
    u_ref  = max([abs(A_disp.UX_m(locN)); abs(A_disp.UY_m(locN)); eps]);

    [~, locE] = ismember(model.elems(:,1), A_stress.ElemID);
    assert(all(locE > 0), 'ANSYS 应力 CSV 缺少部分单元 ID (%s)。', tag);
    err_s = abs(res.stress - A_stress.StressPa(locE));
    s_ref = max([abs(A_stress.StressPa(locE)); eps]);

    fprintf('\n>>> 与 ANSYS 对标误差汇总 (%s) <<<\n', tag);
    fprintf('最大位移绝对误差: ux=%.3e m, uy=%.3e m (相对峰值 %.3e%%)\n', ...
        max(err_ux), max(err_uy), max([err_ux; err_uy]) / u_ref * 100);
    fprintf('最大应力绝对误差: %.3e Pa (相对峰值 %.3e%%)\n', ...
        max(err_s), max(err_s) / s_ref * 100);

    T_cmp_disp = table(model.nodes(:,1), ...
        res.ux*1e3, A_disp.UX_m(locN)*1e3, err_ux*1e3, ...
        res.uy*1e3, A_disp.UY_m(locN)*1e3, err_uy*1e3, ...
        'VariableNames', {'NodeID', 'MATLAB_ux_mm', 'ANSYS_ux_mm', 'AbsErr_ux_mm', ...
                          'MATLAB_uy_mm', 'ANSYS_uy_mm', 'AbsErr_uy_mm'});
    writetable(T_cmp_disp, fullfile(out_dir, [tag '_compare_disp.csv']));

    T_cmp_stress = table(model.elems(:,1), ...
        res.stress/1e6, A_stress.StressPa(locE)/1e6, err_s/1e6, ...
        res.force/1e3,  A_stress.ForceN(locE)/1e3, ...
        'VariableNames', {'ElemID', 'MATLAB_Stress_MPa', 'ANSYS_Stress_MPa', ...
                          'AbsErr_Stress_MPa', 'MATLAB_Force_kN', 'ANSYS_Force_kN'});
    writetable(T_cmp_stress, fullfile(out_dir, [tag '_compare_stress.csv']));
end

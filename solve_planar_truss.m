function res = solve_planar_truss(model)
% SOLVE_PLANAR_TRUSS 平面桁架线弹性静力有限元求解（精确划行划列法）

    n_node = model.num_nodes;
    n_elem = model.num_elems;
    n_dof  = 2 * n_node;

    node_ids = model.nodes(:, 1);
    mat_ids  = model.materials(:, 1);
    sec_ids  = model.sections(:, 1);

    K = sparse(n_dof, n_dof);
    L_vec = zeros(n_elem, 1);
    c_vec = zeros(n_elem, 1);
    s_vec = zeros(n_elem, 1);
    E_vec = zeros(n_elem, 1);
    A_vec = zeros(n_elem, 1);
    elem_dofs = zeros(n_elem, 4);

    for e = 1:n_elem
        ni = find(node_ids == model.elems(e, 2), 1);
        nj = find(node_ids == model.elems(e, 3), 1);
        im = find(mat_ids  == model.elems(e, 4), 1);
        is = find(sec_ids  == model.elems(e, 5), 1);

        if isempty(ni) || isempty(nj) || isempty(im) || isempty(is)
            error('单元 %d 引用了不存在的结点/材料/截面编号。', model.elems(e, 1));
        end

        dx = model.nodes(nj, 2) - model.nodes(ni, 2);
        dy = model.nodes(nj, 3) - model.nodes(ni, 3);
        L  = hypot(dx, dy);
        if L <= 0
            error('单元 %d 长度为零。', model.elems(e, 1));
        end

        c = dx / L;
        s = dy / L;
        E = model.materials(im, 2);
        A = model.sections(is, 2);

        k_local = (E * A / L) * [ ...
             c^2,  c*s, -c^2, -c*s;
             c*s,  s^2, -c*s, -s^2;
            -c^2, -c*s,  c^2,  c*s;
            -c*s, -s^2,  c*s,  s^2];

        dofs = [2*ni-1, 2*ni, 2*nj-1, 2*nj];
        K(dofs, dofs) = K(dofs, dofs) + k_local;

        L_vec(e) = L;  c_vec(e) = c;  s_vec(e) = s;
        E_vec(e) = E;  A_vec(e) = A;
        elem_dofs(e, :) = dofs;
    end

    F = zeros(n_dof, 1);
    for k = 1:size(model.loads, 1)
        ni  = find(node_ids == model.loads(k, 1), 1);
        dof = 2*(ni - 1) + model.loads(k, 2);
        F(dof) = F(dof) + model.loads(k, 3);
    end

    fixed_dofs = zeros(size(model.bcs, 1), 1);
    fixed_vals = zeros(size(model.bcs, 1), 1);
    for k = 1:size(model.bcs, 1)
        ni = find(node_ids == model.bcs(k, 1), 1);
        fixed_dofs(k) = 2*(ni - 1) + model.bcs(k, 2);
        fixed_vals(k) = model.bcs(k, 3);
    end
    free_dofs = setdiff((1:n_dof)', fixed_dofs);

    K_ff = K(free_dofs, free_dofs);
    cond_Kff = condest(K_ff);
    if cond_Kff > 1e12 || isnan(cond_Kff)
        error('缩减刚度矩阵奇异或病态 (condest = %.3e)，请检查约束是否欠定！', cond_Kff);
    end

    U = zeros(n_dof, 1);
    U(fixed_dofs) = fixed_vals;
    F_eff = F(free_dofs) - K(free_dofs, fixed_dofs) * U(fixed_dofs);
    U(free_dofs) = K_ff \ F_eff;

    R = full(K * U - F);

    strain = zeros(n_elem, 1);
    stress = zeros(n_elem, 1);
    force  = zeros(n_elem, 1);
    for e = 1:n_elem
        ue = U(elem_dofs(e, :));
        strain(e) = ([-c_vec(e), -s_vec(e), c_vec(e), s_vec(e)] * ue) / L_vec(e);
        stress(e) = E_vec(e) * strain(e);
        force(e)  = stress(e) * A_vec(e);
    end

    F_tot  = F + R;
    Fx_all = F_tot(1:2:end);
    Fy_all = F_tot(2:2:end);
    x_all  = model.nodes(:, 2);
    y_all  = model.nodes(:, 3);

    eq_res  = [sum(Fx_all), sum(Fy_all), sum(x_all .* Fy_all - y_all .* Fx_all)];
    W_ext   = 0.5 * ((F + R)' * U);
    U_int   = sum(0.5 * (force.^2) .* L_vec ./ (E_vec .* A_vec));
    sym_err = norm(K - K', 'fro') / norm(K, 'fro');

    res.U        = U;
    res.ux       = U(1:2:end);
    res.uy       = U(2:2:end);
    res.Rx       = R(1:2:end);
    res.Ry       = R(2:2:end);
    res.L        = L_vec;
    res.strain   = strain;
    res.stress   = stress;
    res.force    = force;
    res.eq_res   = eq_res;
    res.W_ext    = W_ext;
    res.U_int    = U_int;
    res.sym_err  = sym_err;
    res.cond_Kff = cond_Kff;
end

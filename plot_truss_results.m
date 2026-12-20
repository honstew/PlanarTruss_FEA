function plot_truss_results(model, res, out_dir, tag, title_str)
% PLOT_TRUSS_RESULTS 导出变形前后叠加图与单元轴向应力分布图（300 dpi）

    node_ids = model.nodes(:, 1);
    X = model.nodes(:, 2);
    Y = model.nodes(:, 3);

    span  = max([max(X) - min(X), max(Y) - min(Y), 1]);
    u_mag = hypot(res.ux, res.uy);
    u_max = max(u_mag);
    scale = 0.08 * span / max(u_max, eps);

    Xd = X + scale * res.ux;
    Yd = Y + scale * res.uy;

    x_all = [X; Xd];
    y_all = [Y; Yd];
    span_x = max(max(x_all) - min(x_all), 1);
    span_y = max(max(y_all) - min(y_all), 1);
    pad_x = 0.07 * span_x;
    pad_y = 0.16 * span_y;

    % 图1：变形前后对比图
    fig1 = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 900 580]);
    hold on; axis equal; grid on; box on;
    for e = 1:model.num_elems
        i = find(node_ids == model.elems(e, 2), 1);
        j = find(node_ids == model.elems(e, 3), 1);
        h1 = plot([X(i), X(j)], [Y(i), Y(j)], '--', 'Color', [0.65 0.65 0.65], 'LineWidth', 1.2);
        h2 = plot([Xd(i), Xd(j)], [Yd(i), Yd(j)], '-', 'Color', [0.05 0.35 0.70], 'LineWidth', 2.0);
    end
    plot(X, Y, 'o', 'MarkerSize', 5, 'MarkerEdgeColor', [0.4 0.4 0.4], 'MarkerFaceColor', 'w');
    plot(Xd, Yd, 'ko', 'MarkerSize', 5, 'MarkerFaceColor', [0.05 0.35 0.70]);

    for n = 1:model.num_nodes
        dx_lbl = 0.015 * span_x;
        dy_lbl = 0.055 * span_y;
        halign = 'left';
        if X(n) <= min(X) + 1e-6 && Y(n) <= min(Y) + 1e-6
            dx_lbl = -0.015 * span_x;
            dy_lbl = -0.060 * span_y;
            halign = 'right';
        end
        text(X(n) + dx_lbl, Y(n) + dy_lbl, sprintf('(%d)', node_ids(n)), ...
            'FontSize', 9, 'FontWeight', 'bold', 'Color', [0.15 0.15 0.15], ...
            'HorizontalAlignment', halign, 'BackgroundColor', 'w', ...
            'Margin', 0.5, 'EdgeColor', 'none');
    end

    xlim([min(x_all) - pad_x, max(x_all) + pad_x]);
    ylim([min(y_all) - pad_y, max(y_all) + pad_y]);
    xlabel('X (m)', 'FontSize', 11);
    ylabel('Y (m)', 'FontSize', 11);
    title(sprintf('%s - 变形对比图 (放大 %.1f 倍，最大合位移 %.3f mm)', ...
        title_str, scale, u_max*1e3), 'FontSize', 12);
    legend([h1, h2], {'变形前', '变形后'}, 'Location', 'northoutside', 'Orientation', 'horizontal');
    exportgraphics(fig1, fullfile(out_dir, [tag '_deform.png']), 'Resolution', 300);
    close(fig1);

    % 图2：单元轴向应力分布图（拉红/压蓝）
    fig2 = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 900 580]);
    hold on; axis equal; grid on; box on;
    s_MPa = res.stress / 1e6;
    s_lim = max(abs(s_MPa));

    % 预计算单元中点以识别交叉腹杆（如结构1的E7/E8与E9/E10），自动错开标注位置
    mid_xy = zeros(model.num_elems, 2);
    for e = 1:model.num_elems
        i = find(node_ids == model.elems(e, 2), 1);
        j = find(node_ids == model.elems(e, 3), 1);
        mid_xy(e, :) = [0.5*(X(i) + X(j)), 0.5*(Y(i) + Y(j))];
    end
    label_t = 0.5 * ones(model.num_elems, 1);
    visited = false(model.num_elems, 1);
    for e = 1:model.num_elems
        if visited(e), continue; end
        dists = hypot(mid_xy(:,1) - mid_xy(e,1), mid_xy(:,2) - mid_xy(e,2));
        grp = find(dists < 0.03 * span);
        if numel(grp) > 1
            for g = 1:numel(grp)
                if mod(g, 2) == 1
                    label_t(grp(g)) = 0.30;
                else
                    label_t(grp(g)) = 0.70;
                end
            end
            visited(grp) = true;
        end
    end

    for e = 1:model.num_elems
        i = find(node_ids == model.elems(e, 2), 1);
        j = find(node_ids == model.elems(e, 3), 1);
        if abs(s_MPa(e)) < 1e-4
            col = [0.55 0.55 0.55];
        elseif s_MPa(e) > 0
            col = [0.85 0.15 0.15];
        else
            col = [0.10 0.35 0.80];
        end
        lw = 1.5 + 2.5 * abs(s_MPa(e)) / max(s_lim, eps);
        plot([X(i), X(j)], [Y(i), Y(j)], '-', 'Color', col, 'LineWidth', lw);

        t_pos = label_t(e);
        xm = (1 - t_pos) * X(i) + t_pos * X(j);
        ym = (1 - t_pos) * Y(i) + t_pos * Y(j);
        text(xm, ym, sprintf('E%d: %.1f', model.elems(e,1), s_MPa(e)), ...
            'FontSize', 8, 'HorizontalAlignment', 'center', ...
            'BackgroundColor', 'w', 'Margin', 1, 'EdgeColor', 'none');
    end
    plot(X, Y, 'ko', 'MarkerSize', 5, 'MarkerFaceColor', 'w');

    pad_sx = 0.08 * max(max(X) - min(X), 1);
    pad_sy = 0.12 * max(max(Y) - min(Y), 1);
    xlim([min(X) - pad_sx, max(X) + pad_sx]);
    ylim([min(Y) - pad_sy, max(Y) + pad_sy]);

    p_t = plot(nan, nan, '-', 'Color', [0.85 0.15 0.15], 'LineWidth', 2.5);
    p_c = plot(nan, nan, '-', 'Color', [0.10 0.35 0.80], 'LineWidth', 2.5);
    p_z = plot(nan, nan, '-', 'Color', [0.55 0.55 0.55], 'LineWidth', 1.8);
    legend([p_t, p_c, p_z], {'受拉 (+MPa)', '受压 (-MPa)', '零杆'}, ...
        'Location', 'northoutside', 'Orientation', 'horizontal');

    xlabel('X (m)', 'FontSize', 11);
    ylabel('Y (m)', 'FontSize', 11);
    title(sprintf('%s - 单元轴向应力分布 (单位: MPa)', title_str), 'FontSize', 12);
    exportgraphics(fig2, fullfile(out_dir, [tag '_stress.png']), 'Resolution', 300);
    close(fig2);
end

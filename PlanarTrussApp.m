classdef PlanarTrussApp < matlab.apps.AppBase
    % PLANARTRUSSAPP 平面桁架静力有限元分析交互式桌面应用（支持公制 SI / 英制 US）
    %
    % 启动方式：
    %   app = PlanarTrussApp;
    %
    % 核心求解器内部统一采用 SI 国际单位制 (m, N, Pa, m^2)，
    % 输入与结果展示均支持公制/英制自由切换与无损自动换算。

    properties (Access = public)
        UIFigure            matlab.ui.Figure
    end

    properties (Access = private)
        % 顶部工具栏控件
        PresetDropDown      matlab.ui.control.DropDown
        LoadPresetButton    matlab.ui.control.Button
        OpenFileButton      matlab.ui.control.Button
        SaveFileButton      matlab.ui.control.Button
        ExportTemplateButton matlab.ui.control.Button
        InputUnitDropDown   matlab.ui.control.DropDown
        AutoConvertCheck    matlab.ui.control.CheckBox
        DisplayUnitDropDown matlab.ui.control.DropDown
        SolveButton         matlab.ui.control.Button
        ExportCSVButton     matlab.ui.control.Button
        ExportAPDLButton    matlab.ui.control.Button
        ExportFigButton     matlab.ui.control.Button

        % 左侧输入表格
        InputTabGroup       matlab.ui.container.TabGroup
        NodesTable          matlab.ui.control.Table
        MatsTable           matlab.ui.control.Table
        SecsTable           matlab.ui.control.Table
        ElemsTable          matlab.ui.control.Table
        BCsTable            matlab.ui.control.Table
        LoadsTable          matlab.ui.control.Table

        % 右侧结果区
        ResultTabGroup       matlab.ui.container.TabGroup
        TabModel             matlab.ui.container.Tab
        TabDeform            matlab.ui.container.Tab
        TabStress            matlab.ui.container.Tab
        TabCompare           matlab.ui.container.Tab
        ModelAxes            matlab.ui.control.UIAxes
        DrawModeDropDown     matlab.ui.control.DropDown
        SnapCheck            matlab.ui.control.CheckBox
        GridStepEdit         matlab.ui.control.NumericEditField
        DefMatEdit           matlab.ui.control.NumericEditField
        DefSecEdit           matlab.ui.control.NumericEditField
        BCTypeDropDown       matlab.ui.control.DropDown
        LoadFxLabel          matlab.ui.control.Label
        LoadFxEdit           matlab.ui.control.NumericEditField
        LoadFyLabel          matlab.ui.control.Label
        LoadFyEdit           matlab.ui.control.NumericEditField
        DrawContextHint      matlab.ui.control.Label
        DeformAxes           matlab.ui.control.UIAxes
        StressAxes           matlab.ui.control.UIAxes
        ScaleEdit            matlab.ui.control.NumericEditField
        AutoScaleCheck       matlab.ui.control.CheckBox
        ShowDeformLoadsCheck matlab.ui.control.CheckBox
        DispTable            matlab.ui.control.Table
        ElemResTable         matlab.ui.control.Table
        CompareDispTable     matlab.ui.control.Table
        CompareStressTable   matlab.ui.control.Table
        CompareSummaryLabel  matlab.ui.control.Label
        LogArea              matlab.ui.control.TextArea

        % 状态栏
        StatusLabel          matlab.ui.control.Label

        % 状态数据
        AppDir               char
        CurrentInputUnit     struct
        CurrentDispUnit      struct
        LastModelSI          struct
        LastResSI            struct
        HasSolution          logical = false
        LastAnsysDisp        table
        LastAnsysStress      table
        HasAnsysCmp          logical = false
        CurrentTag           char    = 'custom_truss'
        CurrentTitle         char    = '自定义平面桁架'
        PendingNodeI         double  = []
        ModelXLim            double  = [0, 12]
        ModelYLim            double  = [0, 8]
        HasModelLim          logical = false
        UIFont               char    = 'Microsoft YaHei'
    end

    methods (Access = private)

        function createComponents(app)
            app.AppDir = fileparts(mfilename('fullpath'));
            if ~isempty(app.AppDir) && exist(app.AppDir, 'dir')
                addpath(app.AppDir);
            end

            if ispc
                app.UIFont = 'Microsoft YaHei';
            else
                app.UIFont = get(0, 'DefaultAxesFontName');
            end

            app.CurrentInputUnit = truss_units('SI');
            app.CurrentDispUnit  = truss_units('SI_eng');

            % 主窗口（按屏幕可用尺寸自适应并居中，兼容 1280×720 / 高 DPI 缩放）
            scr = get(0, 'ScreenSize');
            winW = min(1360, max(1080, scr(3) - 60));
            winH = min(820,  max(640,  scr(4) - 90));
            winX = max(10, round((scr(3) - winW) / 2));
            winY = max(35, round((scr(4) - winH) / 2));
            app.UIFigure = uifigure('Visible', 'off');
            app.UIFigure.Name = 'PlanarTruss FEA - 平面桁架静力有限元分析 (公制/英制)';
            app.UIFigure.Position = [winX, winY, winW, winH];
            app.UIFigure.Color = [0.96, 0.97, 0.98];

            % 根网格：顶部工具栏 / 主体左右分栏 / 底部状态栏
            rootGrid = uigridlayout(app.UIFigure, [3, 1]);
            rootGrid.RowHeight = {88, '1x', 28};
            rootGrid.Padding = [10, 10, 10, 8];
            rootGrid.RowSpacing = 8;

            % --- 顶部工具栏 ---
            tbPanel = uipanel(rootGrid);
            tbPanel.Title = '模型管理、单位制与求解控制';
            tbPanel.BackgroundColor = [1, 1, 1];
            tbGrid = uigridlayout(tbPanel, [2, 9]);
            tbGrid.RowHeight = {28, 28};
            tbGrid.ColumnWidth = {62, 168, 76, 138, 164, 134, 138, '1x', 102};
            tbGrid.Padding = [8, 4, 8, 6];
            tbGrid.ColumnSpacing = 6;
            tbGrid.RowSpacing = 6;

            % 第1行：预设算例 + 设定文件读写/模板 + 求解按钮
            lblPreset = uilabel(tbGrid, 'Text', '预设算例:', 'HorizontalAlignment', 'right');
            lblPreset.Layout.Row = 1; lblPreset.Layout.Column = 1;

            app.PresetDropDown = uidropdown(tbGrid);
            app.PresetDropDown.Items = { ...
                '结构1：10杆平面桁架', ...
                '结构2：11杆芬克式屋架', ...
                '结构3：18杆悬臂桁架'};
            app.PresetDropDown.ItemsData = {'case1_10bar', 'case2_11bar', 'case3_18bar'};
            app.PresetDropDown.Value = 'case1_10bar';
            app.PresetDropDown.Layout.Row = 1; app.PresetDropDown.Layout.Column = 2;

            app.LoadPresetButton = uibutton(tbGrid, 'push', 'Text', '加载预设');
            app.LoadPresetButton.ButtonPushedFcn = @(src, evt) app.onLoadPreset();
            app.LoadPresetButton.Layout.Row = 1; app.LoadPresetButton.Layout.Column = 3;

            app.OpenFileButton = uibutton(tbGrid, 'push', 'Text', '打开设定文件(.txt)');
            app.OpenFileButton.ButtonPushedFcn = @(src, evt) app.onOpenFile();
            app.OpenFileButton.Layout.Row = 1; app.OpenFileButton.Layout.Column = 4;

            app.SaveFileButton = uibutton(tbGrid, 'push', 'Text', '保存当前设定文件(.txt)');
            app.SaveFileButton.ButtonPushedFcn = @(src, evt) app.onSaveFile();
            app.SaveFileButton.Layout.Row = 1; app.SaveFileButton.Layout.Column = 5;

            app.ExportTemplateButton = uibutton(tbGrid, 'push', 'Text', '导出设定文件模板');
            app.ExportTemplateButton.ButtonPushedFcn = @(src, evt) app.onExportTemplate();
            app.ExportTemplateButton.Layout.Row = 1; app.ExportTemplateButton.Layout.Column = 6;

            app.ExportAPDLButton = uibutton(tbGrid, 'push', 'Text', '导出 ANSYS (.mac)');
            app.ExportAPDLButton.ButtonPushedFcn = @(src, evt) app.onExportAPDL();
            app.ExportAPDLButton.Layout.Row = 1; app.ExportAPDLButton.Layout.Column = 7;

            app.ExportCSVButton = uibutton(tbGrid, 'push', 'Text', '导出结果 CSV');
            app.ExportCSVButton.ButtonPushedFcn = @(src, evt) app.onExportCSV();
            app.ExportCSVButton.Layout.Row = 1; app.ExportCSVButton.Layout.Column = 8;

            app.SolveButton = uibutton(tbGrid, 'push', 'Text', '▶ 求解分析');
            app.SolveButton.FontWeight = 'bold';
            app.SolveButton.BackgroundColor = [0.10, 0.42, 0.78];
            app.SolveButton.FontColor = [1, 1, 1];
            app.SolveButton.ButtonPushedFcn = @(src, evt) app.onSolve();
            app.SolveButton.Layout.Row = 1; app.SolveButton.Layout.Column = 9;

            % 第2行：单位制切换 + 图片导出
            lblInUnit = uilabel(tbGrid, 'Text', '输入单位:', 'HorizontalAlignment', 'right');
            lblInUnit.Layout.Row = 2; lblInUnit.Layout.Column = 1;

            app.InputUnitDropDown = uidropdown(tbGrid);
            app.InputUnitDropDown.Items = { ...
                '公制 SI (m, N, Pa, m²)', ...
                '英制 US (in, lbf, psi, in²)'};
            app.InputUnitDropDown.ItemsData = {'SI', 'Imperial'};
            app.InputUnitDropDown.Value = 'SI';
            app.InputUnitDropDown.ValueChangedFcn = @(src, evt) app.onInputUnitChanged(evt.PreviousValue);
            app.InputUnitDropDown.Layout.Row = 2; app.InputUnitDropDown.Layout.Column = 2;

            app.AutoConvertCheck = uicheckbox(tbGrid, 'Text', '切换时自动换算表格数据', 'Value', true);
            app.AutoConvertCheck.Layout.Row = 2; app.AutoConvertCheck.Layout.Column = [3, 4];

            lblOutUnit = uilabel(tbGrid, 'Text', '结果单位:', 'HorizontalAlignment', 'right');
            lblOutUnit.Layout.Row = 2; lblOutUnit.Layout.Column = 5;

            app.DisplayUnitDropDown = uidropdown(tbGrid);
            app.DisplayUnitDropDown.Items = { ...
                '工程公制 (m, mm, kN, MPa)', ...
                '标准公制 (m, m, N, Pa)', ...
                '工程英制 (in, in, kip, ksi)', ...
                '标准英制 (in, in, lbf, psi)'};
            app.DisplayUnitDropDown.ItemsData = {'SI_eng', 'SI', 'US_eng', 'US'};
            app.DisplayUnitDropDown.Value = 'SI_eng';
            app.DisplayUnitDropDown.ValueChangedFcn = @(src, evt) app.onDisplayUnitChanged();
            app.DisplayUnitDropDown.Layout.Row = 2; app.DisplayUnitDropDown.Layout.Column = [6, 7];

            btnImportAnsys = uibutton(tbGrid, 'push', 'Text', '导入 ANSYS 对比');
            btnImportAnsys.ButtonPushedFcn = @(src, evt) app.onQuickImportAnsys();
            btnImportAnsys.Layout.Row = 2; btnImportAnsys.Layout.Column = 8;

            app.ExportFigButton = uibutton(tbGrid, 'push', 'Text', '导出图 (300dpi)');
            app.ExportFigButton.ButtonPushedFcn = @(src, evt) app.onExportFigure();
            app.ExportFigButton.Layout.Row = 2; app.ExportFigButton.Layout.Column = 9;

            % --- 主体左右分栏 ---
            mainGrid = uigridlayout(rootGrid, [1, 2]);
            mainGrid.ColumnWidth = {510, '1x'};
            mainGrid.Padding = [0, 0, 0, 0];
            mainGrid.ColumnSpacing = 10;

            % 左侧输入选项卡
            leftPanel = uipanel(mainGrid);
            leftPanel.Title = '模型参数输入（可直接双击单元格编辑）';
            leftPanel.BackgroundColor = [1, 1, 1];
            leftGrid = uigridlayout(leftPanel, [1, 1]);
            leftGrid.Padding = [6, 6, 6, 6];

            app.InputTabGroup = uitabgroup(leftGrid);
            [app.NodesTable] = app.buildEditableTab('结点', {'NodeID', 'X', 'Y'}, [1, 0, 0]);
            [app.MatsTable]  = app.buildEditableTab('材料', {'MatID', 'E'}, [1, 1e9]);
            [app.SecsTable]  = app.buildEditableTab('截面', {'SecID', 'A'}, [1, 1e-3]);
            [app.ElemsTable] = app.buildEditableTab('单元', {'ElemID', 'NodeI', 'NodeJ', 'MatID', 'SecID'}, [1, 1, 2, 1, 1]);
            [app.BCsTable]   = app.buildEditableTab('约束', {'NodeID', 'DOF(1=ux,2=uy)', 'Value'}, [1, 1, 0]);
            [app.LoadsTable] = app.buildEditableTab('载荷', {'NodeID', 'DOF(1=Fx,2=Fy)', 'Value'}, [1, 2, 0]);

            % 右侧结果选项卡
            rightPanel = uipanel(mainGrid);
            rightPanel.Title = '计算结果与可视化';
            rightPanel.BackgroundColor = [1, 1, 1];
            rightGrid = uigridlayout(rightPanel, [1, 1]);
            rightGrid.Padding = [6, 6, 6, 6];

            app.ResultTabGroup = uitabgroup(rightGrid);

            % 选项卡0：结构绘制与载荷（交互式手动建模）
            app.TabModel = uitab(app.ResultTabGroup, 'Title', '结构绘制与载荷');
            mdlGrid = uigridlayout(app.TabModel, [3, 1]);
            mdlGrid.RowHeight = {64, 22, '1x'};
            mdlGrid.Padding = [6, 6, 6, 6];
            mdlGrid.RowSpacing = 4;

            drawBar = uigridlayout(mdlGrid, [2, 8]);
            drawBar.RowHeight = {28, 28};
            drawBar.ColumnWidth = {58, 126, 76, 68, 56, 54, '1x', 86};
            drawBar.Padding = [0, 0, 0, 0];
            drawBar.ColumnSpacing = 6;
            drawBar.RowSpacing = 4;

            lblMode = uilabel(drawBar, 'Text', '操作模式:', 'HorizontalAlignment', 'right');
            lblMode.Layout.Row = 1; lblMode.Layout.Column = 1;

            app.DrawModeDropDown = uidropdown(drawBar);
            app.DrawModeDropDown.Items = { ...
                '查看 / 平移缩放', ...
                '添加结点', ...
                '连接杆件', ...
                '删除结点 / 杆件', ...
                '施加约束', ...
                '施加载荷'};
            app.DrawModeDropDown.ItemsData = {'view', 'add_node', 'add_elem', 'delete', 'set_bc', 'set_load'};
            app.DrawModeDropDown.Value = 'view';
            app.DrawModeDropDown.ValueChangedFcn = @(src, evt) app.onDrawModeChanged();
            app.DrawModeDropDown.Layout.Row = 1; app.DrawModeDropDown.Layout.Column = 2;

            app.SnapCheck = uicheckbox(drawBar, 'Text', '网格吸附', 'Value', true);
            app.SnapCheck.Layout.Row = 1; app.SnapCheck.Layout.Column = 3;

            app.GridStepEdit = uieditfield(drawBar, 'numeric', 'Value', 1.0, 'Limits', [1e-6, 1e9]);
            app.GridStepEdit.Tooltip = '网格吸附步长（当前输入长度单位）';
            app.GridStepEdit.Layout.Row = 1; app.GridStepEdit.Layout.Column = 4;

            lblDefM = uilabel(drawBar, 'Text', '默认Mat:', 'HorizontalAlignment', 'right');
            lblDefM.Layout.Row = 1; lblDefM.Layout.Column = 5;
            app.DefMatEdit = uieditfield(drawBar, 'numeric', 'Value', 1, 'RoundFractionalValues', 'on', 'Limits', [1, 1e9]);
            app.DefMatEdit.Layout.Row = 1; app.DefMatEdit.Layout.Column = 6;

            btnFit = uibutton(drawBar, 'push', 'Text', '自适应视图');
            btnFit.ButtonPushedFcn = @(src, evt) app.autoFitModelAxes();
            btnFit.Layout.Row = 1; btnFit.Layout.Column = 7;

            btnClear = uibutton(drawBar, 'push', 'Text', '清空画布');
            btnClear.ButtonPushedFcn = @(src, evt) app.onClearCanvas();
            btnClear.Layout.Row = 1; btnClear.Layout.Column = 8;

            % 第2行：约束类型 / 载荷分量 / 默认截面
            lblBC = uilabel(drawBar, 'Text', '约束类型:', 'HorizontalAlignment', 'right');
            lblBC.Layout.Row = 2; lblBC.Layout.Column = 1;

            app.BCTypeDropDown = uidropdown(drawBar);
            app.BCTypeDropDown.Items = {'固定铰 (ux=uy=0)', '竖向滚支 (uy=0)', '水平滚支 (ux=0)', '移除约束'};
            app.BCTypeDropDown.ItemsData = {'fixed', 'roller_y', 'roller_x', 'clear'};
            app.BCTypeDropDown.Value = 'fixed';
            app.BCTypeDropDown.Layout.Row = 2; app.BCTypeDropDown.Layout.Column = 2;

            app.LoadFxLabel = uilabel(drawBar, 'Text', 'Fx (N):', 'HorizontalAlignment', 'right');
            app.LoadFxLabel.Layout.Row = 2; app.LoadFxLabel.Layout.Column = 3;
            app.LoadFxEdit = uieditfield(drawBar, 'numeric', 'Value', 0);
            app.LoadFxEdit.Layout.Row = 2; app.LoadFxEdit.Layout.Column = 4;

            lblDefS = uilabel(drawBar, 'Text', '默认Sec:', 'HorizontalAlignment', 'right');
            lblDefS.Layout.Row = 2; lblDefS.Layout.Column = 5;
            app.DefSecEdit = uieditfield(drawBar, 'numeric', 'Value', 1, 'RoundFractionalValues', 'on', 'Limits', [1, 1e9]);
            app.DefSecEdit.Layout.Row = 2; app.DefSecEdit.Layout.Column = 6;

            app.LoadFyLabel = uilabel(drawBar, 'Text', 'Fy (N):', 'HorizontalAlignment', 'right');
            app.LoadFyLabel.Layout.Row = 2; app.LoadFyLabel.Layout.Column = 7;
            app.LoadFyEdit = uieditfield(drawBar, 'numeric', 'Value', -100000);
            app.LoadFyEdit.Layout.Row = 2; app.LoadFyEdit.Layout.Column = 8;

            app.DrawContextHint = uilabel(mdlGrid, ...
                'Text', '提示：当前为“查看 / 平移缩放”模式；切换至其他模式后可在画布内点击手动绘制桁架、施加支座约束与外载荷。', ...
                'FontColor', [0.25, 0.35, 0.50], 'FontSize', 11);

            app.ModelAxes = uiaxes(mdlGrid);
            app.ModelAxes.BackgroundColor = [1, 1, 1];
            app.ModelAxes.FontName = app.UIFont;
            app.ModelAxes.FontSize = 10.5;
            app.ModelAxes.LineWidth = 1.0;
            app.ModelAxes.GridAlpha = 0.25;
            app.ModelAxes.ButtonDownFcn = @(src, evt) app.onModelCanvasClicked(evt);

            % 选项卡1：变形对比图
            app.TabDeform = uitab(app.ResultTabGroup, 'Title', '变形对比图');
            defGrid = uigridlayout(app.TabDeform, [2, 1]);
            defGrid.RowHeight = {30, '1x'};
            defGrid.Padding = [6, 6, 6, 6];

            scaleBar = uigridlayout(defGrid, [1, 5]);
            scaleBar.ColumnWidth = {72, 86, 92, 126, '1x'};
            scaleBar.Padding = [0, 0, 0, 0];
            uilabel(scaleBar, 'Text', '放大系数:', 'HorizontalAlignment', 'right');
            app.ScaleEdit = uieditfield(scaleBar, 'numeric', 'Value', 1, 'Limits', [0.001, 1e9], 'Enable', 'off');
            app.ScaleEdit.ValueChangedFcn = @(src, evt) app.refreshPlots();
            app.AutoScaleCheck = uicheckbox(scaleBar, 'Text', '自动缩放', 'Value', true);
            app.AutoScaleCheck.ValueChangedFcn = @(src, evt) app.onAutoScaleToggled();
            app.ShowDeformLoadsCheck = uicheckbox(scaleBar, 'Text', '显示约束与载荷', 'Value', true);
            app.ShowDeformLoadsCheck.ValueChangedFcn = @(src, evt) app.refreshPlots();
            uilabel(scaleBar, 'Text', '虚线：变形前  实线：变形后', 'FontColor', [0.35, 0.35, 0.35]);

            app.DeformAxes = uiaxes(defGrid);
            app.DeformAxes.BackgroundColor = [1, 1, 1];
            app.DeformAxes.FontName = app.UIFont;
            app.DeformAxes.FontSize = 10.5;
            app.DeformAxes.LineWidth = 1.0;
            app.DeformAxes.GridAlpha = 0.25;

            % 选项卡2：轴向应力分布图
            app.TabStress = uitab(app.ResultTabGroup, 'Title', '轴向应力图');
            strGrid = uigridlayout(app.TabStress, [1, 1]);
            strGrid.Padding = [6, 6, 6, 6];
            app.StressAxes = uiaxes(strGrid);
            app.StressAxes.BackgroundColor = [1, 1, 1];
            app.StressAxes.FontName = app.UIFont;
            app.StressAxes.FontSize = 10.5;
            app.StressAxes.LineWidth = 1.0;
            app.StressAxes.GridAlpha = 0.25;

            % 选项卡3：结点位移与反力表
            tabDisp = uitab(app.ResultTabGroup, 'Title', '位移与支座反力');
            dispGrid = uigridlayout(tabDisp, [1, 1]);
            dispGrid.Padding = [6, 6, 6, 6];
            app.DispTable = uitable(dispGrid, 'ColumnEditable', false, 'FontName', app.UIFont, 'FontSize', 12);

            % 选项卡4：单元轴力与应力表
            tabElem = uitab(app.ResultTabGroup, 'Title', '单元轴力与应力');
            elemGrid = uigridlayout(tabElem, [1, 1]);
            elemGrid.Padding = [6, 6, 6, 6];
            app.ElemResTable = uitable(elemGrid, 'ColumnEditable', false, 'FontName', app.UIFont, 'FontSize', 12);

            % 选项卡5：物理守恒自检与日志
            tabLog = uitab(app.ResultTabGroup, 'Title', '自检与日志');
            logGrid = uigridlayout(tabLog, [1, 1]);
            logGrid.Padding = [6, 6, 6, 6];
            if ispc
                monoFont = 'Consolas';
            else
                monoFont = get(0, 'FixedWidthFontName');
            end
            app.LogArea = uitextarea(logGrid, 'Editable', 'off', 'FontName', monoFont, 'FontSize', 12);

            % 选项卡6：ANSYS 结果导入与误差对比
            app.TabCompare = uitab(app.ResultTabGroup, 'Title', 'ANSYS 对比');
            cmpGrid = uigridlayout(app.TabCompare, [4, 1]);
            cmpGrid.RowHeight = {34, 64, '1x', '1x'};
            cmpGrid.Padding = [6, 6, 6, 6];
            cmpGrid.RowSpacing = 6;

            cmpBar = uigridlayout(cmpGrid, [1, 4]);
            cmpBar.ColumnWidth = {152, 168, 128, '1x'};
            cmpBar.Padding = [0, 0, 0, 0];
            cmpBar.ColumnSpacing = 8;

            btnCmpAuto = uibutton(cmpBar, 'push', 'Text', '自动读取 results/');
            btnCmpAuto.ButtonPushedFcn = @(src, evt) app.onAutoLoadAnsys();
            btnCmpPick = uibutton(cmpBar, 'push', 'Text', '手动选择 ANSYS CSV');
            btnCmpPick.ButtonPushedFcn = @(src, evt) app.onPickAnsysFiles();
            btnCmpExp = uibutton(cmpBar, 'push', 'Text', '导出对比 CSV');
            btnCmpExp.ButtonPushedFcn = @(src, evt) app.onExportCompareCSV();
            uilabel(cmpBar, 'Text', '要求文件含 NodeID/UX_m/UY_m 与 ElemID/StressPa/ForceN (SI)', ...
                'HorizontalAlignment', 'right', 'FontColor', [0.40, 0.45, 0.52], 'FontSize', 10.5);

            app.CompareSummaryLabel = uilabel(cmpGrid, ...
                'Text', '提示：先点击“▶ 求解分析”，再点击上方按钮导入 ANSYS 导出的 CSV 结果即可逐项对比。', ...
                'FontName', app.UIFont, 'FontSize', 11, 'FontColor', [0.20, 0.28, 0.40], ...
                'WordWrap', 'on');

            app.CompareDispTable = uitable(cmpGrid, 'ColumnEditable', false, ...
                'FontName', app.UIFont, 'FontSize', 11.5, 'RowStriping', 'on');
            app.CompareStressTable = uitable(cmpGrid, 'ColumnEditable', false, ...
                'FontName', app.UIFont, 'FontSize', 11.5, 'RowStriping', 'on');

            % --- 底部状态栏 ---
            app.StatusLabel = uilabel(rootGrid, 'Text', '就绪：请选择预设算例或打开输入文件。');
            app.StatusLabel.FontColor = [0.2, 0.25, 0.3];

            % 初始化列标题与默认算例
            app.updateInputHeaders();
            app.updateResultHeaders();
            app.loadPresetByTag('case1_10bar');

            app.UIFigure.Visible = 'on';
        end

        function tbl = buildEditableTab(app, tabTitle, colNames, defaultRow)
            tab = uitab(app.InputTabGroup, 'Title', tabTitle);
            g = uigridlayout(tab, [2, 1]);
            g.RowHeight = {30, '1x'};
            g.Padding = [6, 6, 6, 6];
            g.RowSpacing = 6;

            bar = uigridlayout(g, [1, 3]);
            bar.ColumnWidth = {82, 82, '1x'};
            bar.Padding = [0, 0, 0, 0];

            tbl = uitable(g);
            tbl.ColumnName = colNames;
            tbl.ColumnEditable = true;
            tbl.Data = zeros(0, numel(colNames));
            tbl.RowStriping = 'on';
            tbl.FontName = app.UIFont;
            tbl.FontSize = 11.5;
            tbl.CellEditCallback = @(src, evt) app.onModelTableEdited();

            btnAdd = uibutton(bar, 'push', 'Text', '+ 新增行');
            btnAdd.ButtonPushedFcn = @(src, evt) app.addTableRow(tbl, defaultRow);

            btnDel = uibutton(bar, 'push', 'Text', '- 删除末行');
            btnDel.ButtonPushedFcn = @(src, evt) app.removeLastRow(tbl);

            hint = uilabel(bar, 'Text', sprintf('共 %d 列（双击编辑）', numel(colNames)), ...
                'HorizontalAlignment', 'right', 'FontColor', [0.45, 0.45, 0.45]); %#ok<NASGU>
        end

        function onModelTableEdited(app)
            if app.HasSolution
                app.clearResults();
            end
            app.HasModelLim = false;
            app.refreshModelPlot();
            app.StatusLabel.Text = '表格参数已修改，画布已同步更新（点击“▶ 求解分析”重新计算）。';
        end

        function addTableRow(app, tbl, defaultRow)
            d = tbl.Data;
            newRow = defaultRow;
            if ~isempty(d)
                newRow(1) = max(d(:, 1)) + 1;
            end
            tbl.Data = [d; newRow];
            if app.HasSolution
                app.clearResults();
            end
            app.refreshModelPlot();
            app.StatusLabel.Text = '已新增数据行（画布已同步更新，点击“▶ 求解分析”计算）。';
        end

        function removeLastRow(app, tbl)
            d = tbl.Data;
            if size(d, 1) > 0
                tbl.Data = d(1:end-1, :);
                if app.HasSolution
                    app.clearResults();
                end
                app.refreshModelPlot();
                app.StatusLabel.Text = '已删除末行（画布已同步更新，点击“▶ 求解分析”计算）。';
            end
        end

        function updateInputHeaders(app)
            u = app.CurrentInputUnit;
            app.NodesTable.ColumnName = {'NodeID', sprintf('X (%s)', u.len_name), sprintf('Y (%s)', u.len_name)};
            app.MatsTable.ColumnName  = {'MatID', sprintf('E (%s)', u.str_name)};
            app.SecsTable.ColumnName  = {'SecID', sprintf('A (%s)', u.area_name)};
            app.ElemsTable.ColumnName = {'ElemID', 'NodeI', 'NodeJ', 'MatID', 'SecID'};
            app.BCsTable.ColumnName   = {'NodeID', 'DOF (1=ux,2=uy)', sprintf('Value (%s)', u.disp_name)};
            app.LoadsTable.ColumnName = {'NodeID', 'DOF (1=Fx,2=Fy)', sprintf('Value (%s)', u.frc_name)};
            if ~isempty(app.LoadFxLabel) && isvalid(app.LoadFxLabel)
                app.LoadFxLabel.Text = sprintf('Fx (%s):', u.frc_name);
                app.LoadFyLabel.Text = sprintf('Fy (%s):', u.frc_name);
            end
        end

        function updateResultHeaders(app)
            u = app.CurrentDispUnit;
            app.DispTable.ColumnName = { ...
                'NodeID', ...
                sprintf('ux (%s)', u.disp_name), ...
                sprintf('uy (%s)', u.disp_name), ...
                sprintf('|u| (%s)', u.disp_name), ...
                sprintf('Rx (%s)', u.frc_name), ...
                sprintf('Ry (%s)', u.frc_name)};
            app.ElemResTable.ColumnName = { ...
                'ElemID', 'I', 'J', ...
                sprintf('L (%s)', u.len_name), ...
                sprintf('轴力 (%s)', u.frc_name), ...
                sprintf('应力 (%s)', u.str_name), ...
                '应变'};
            if ~isempty(app.CompareDispTable) && isvalid(app.CompareDispTable)
                app.CompareDispTable.ColumnName = { ...
                    'NodeID', ...
                    sprintf('MATLAB ux (%s)', u.disp_name), ...
                    sprintf('ANSYS ux (%s)', u.disp_name), ...
                    sprintf('|Δux| (%s)', u.disp_name), ...
                    sprintf('MATLAB uy (%s)', u.disp_name), ...
                    sprintf('ANSYS uy (%s)', u.disp_name), ...
                    sprintf('|Δuy| (%s)', u.disp_name)};
                app.CompareStressTable.ColumnName = { ...
                    'ElemID', ...
                    sprintf('MATLAB 应力 (%s)', u.str_name), ...
                    sprintf('ANSYS 应力 (%s)', u.str_name), ...
                    sprintf('|Δσ| (%s)', u.str_name), ...
                    sprintf('MATLAB 轴力 (%s)', u.frc_name), ...
                    sprintf('ANSYS 轴力 (%s)', u.frc_name), ...
                    sprintf('|ΔF| (%s)', u.frc_name)};
            end
        end

        function onInputUnitChanged(app, prevKey)
            oldU = truss_units(prevKey);
            newU = truss_units(app.InputUnitDropDown.Value);

            if app.AutoConvertCheck.Value
                f_len  = oldU.to_si.len  / newU.to_si.len;
                f_disp = oldU.to_si.disp / newU.to_si.disp;
                f_area = oldU.to_si.area / newU.to_si.area;
                f_frc  = oldU.to_si.frc  / newU.to_si.frc;
                f_str  = oldU.to_si.str  / newU.to_si.str;

                if ~isempty(app.NodesTable.Data)
                    app.NodesTable.Data(:, 2:3) = app.NodesTable.Data(:, 2:3) * f_len;
                end
                if ~isempty(app.MatsTable.Data)
                    app.MatsTable.Data(:, 2) = app.MatsTable.Data(:, 2) * f_str;
                end
                if ~isempty(app.SecsTable.Data)
                    app.SecsTable.Data(:, 2) = app.SecsTable.Data(:, 2) * f_area;
                end
                if ~isempty(app.BCsTable.Data)
                    app.BCsTable.Data(:, 3) = app.BCsTable.Data(:, 3) * f_disp;
                end
                if ~isempty(app.LoadsTable.Data)
                    app.LoadsTable.Data(:, 3) = app.LoadsTable.Data(:, 3) * f_frc;
                end
                app.GridStepEdit.Value = max(app.GridStepEdit.Value * f_len, 1e-6);
                app.LoadFxEdit.Value   = app.LoadFxEdit.Value * f_frc;
                app.LoadFyEdit.Value   = app.LoadFyEdit.Value * f_frc;
                app.ModelXLim = app.ModelXLim * f_len;
                app.ModelYLim = app.ModelYLim * f_len;
                msg = sprintf('输入单位已切换为 %s，表格数值已无损换算。', newU.label);
            else
                app.HasModelLim = false;
                msg = sprintf('输入单位已切换为 %s（保留原始数值，未换算）。', newU.label);
            end

            app.CurrentInputUnit = newU;
            app.updateInputHeaders();
            app.refreshModelPlot();
            app.StatusLabel.Text = msg;
        end

        function onDisplayUnitChanged(app)
            app.CurrentDispUnit = truss_units(app.DisplayUnitDropDown.Value);
            app.updateResultHeaders();
            app.refreshModelPlot();
            if app.HasSolution
                app.refreshResultTables();
                app.refreshPlots();
                app.refreshLog();
                if app.HasAnsysCmp
                    app.refreshCompareTables();
                end
            end
            app.StatusLabel.Text = sprintf('结果显示单位已切换为 %s。', app.CurrentDispUnit.label);
        end

        function onAutoScaleToggled(app)
            if app.AutoScaleCheck.Value
                app.ScaleEdit.Enable = 'off';
            else
                app.ScaleEdit.Enable = 'on';
            end
            if app.HasSolution
                app.refreshPlots();
            end
        end

        function onLoadPreset(app)
            app.loadPresetByTag(app.PresetDropDown.Value);
        end

        function loadPresetByTag(app, tag)
            inFile = fullfile(app.AppDir, 'inputs', [tag '.txt']);
            if ~exist(inFile, 'file')
                app.showError(sprintf('未找到预设输入文件: %s', inFile));
                return;
            end
            try
                modelSI = read_truss_input(inFile);
                app.CurrentTag = tag;
                switch tag
                    case 'case1_10bar', app.CurrentTitle = '结构1：10杆平面桁架';
                    case 'case2_11bar', app.CurrentTitle = '结构2：11杆芬克式屋架';
                    case 'case3_18bar', app.CurrentTitle = '结构3：18杆悬臂桁架';
                    otherwise,          app.CurrentTitle = tag;
                end
                app.populateTablesFromSI(modelSI);
                app.PendingNodeI = [];
                app.HasModelLim = false;
                app.clearResults();
                app.refreshModelPlot();
                app.StatusLabel.Text = sprintf('已加载预设 [%s] 的输入参数（未求解，请点击“▶ 求解分析”）。', app.CurrentTitle);
            catch ME
                app.showError(ME.message);
            end
        end

        function clearResults(app)
            app.HasSolution = false;
            app.HasAnsysCmp = false;
            app.LastModelSI = struct();
            app.LastResSI   = struct();
            app.LastAnsysDisp   = table();
            app.LastAnsysStress = table();

            cla(app.DeformAxes);
            legend(app.DeformAxes, 'off');
            title(app.DeformAxes, '暂无计算结果（请点击“▶ 求解分析”）', 'FontSize', 12);
            xlabel(app.DeformAxes, '');
            ylabel(app.DeformAxes, '');

            cla(app.StressAxes);
            legend(app.StressAxes, 'off');
            title(app.StressAxes, '暂无计算结果（请点击“▶ 求解分析”）', 'FontSize', 12);
            xlabel(app.StressAxes, '');
            ylabel(app.StressAxes, '');

            app.DispTable.Data    = zeros(0, 6);
            app.ElemResTable.Data = zeros(0, 7);
            if ~isempty(app.CompareDispTable) && isvalid(app.CompareDispTable)
                app.CompareDispTable.Data   = zeros(0, 7);
                app.CompareStressTable.Data = zeros(0, 7);
                app.CompareSummaryLabel.Text = '提示：先点击“▶ 求解分析”，再导入 ANSYS 导出的 CSV 结果即可逐项对比。';
                app.CompareSummaryLabel.FontColor = [0.20, 0.28, 0.40];
            end
            app.LogArea.Value     = { ...
                sprintf('当前模型: %s', app.CurrentTitle), ...
                '已清空历史计算结果。', ...
                '请确认左侧输入参数后，点击右上角“▶ 求解分析”开始计算。'};
        end

        function onExportTemplate(app)
            [fname, fpath] = uiputfile({'*.txt', '平面桁架设定文件模板 (*.txt)'}, ...
                '导出设定文件模板 (标准 SI)', fullfile(app.getDefaultExportDir('inputs'), 'truss_template.txt'));
            if isequal(fname, 0), return; end
            try
                app.writeTemplateFile(fullfile(fpath, fname));
                app.StatusLabel.Text = sprintf('已导出设定文件模板：%s', fullfile(fpath, fname));
            catch ME
                app.showError(['导出模板失败: ' ME.message]);
            end
        end

        function writeTemplateFile(~, filename)
            fid = fopen(filename, 'w', 'n', 'UTF-8');
            if fid < 0, error('无法写入模板文件: %s', filename); end
            cleaner = onCleanup(@() fclose(fid));

            fprintf(fid, '# 平面桁架有限元设定文件模板（全 SI 单位：m, N, Pa, m^2）\n');
            fprintf(fid, '# 说明：# 号后为注释，可自由添加；各段行数必须与 *COUNTS 严格一致。\n\n');

            fprintf(fid, '*COUNTS\n');
            fprintf(fid, '# 结点数  单元数  材料数  截面数  约束数  载荷数\n');
            fprintf(fid, '3  3  1  1  3  1\n\n');

            fprintf(fid, '*NODES\n');
            fprintf(fid, '# NodeID   X(m)      Y(m)\n');
            fprintf(fid, '1          0.0       0.0\n');
            fprintf(fid, '2          4.0       0.0\n');
            fprintf(fid, '3          2.0       3.0\n\n');

            fprintf(fid, '*MATERIALS\n');
            fprintf(fid, '# MatID    E(Pa)\n');
            fprintf(fid, '1          206.0e9\n\n');

            fprintf(fid, '*SECTIONS\n');
            fprintf(fid, '# SecID    A(m^2)\n');
            fprintf(fid, '1          0.0020\n\n');

            fprintf(fid, '*ELEMENTS\n');
            fprintf(fid, '# ElemID   NodeI   NodeJ   MatID   SecID\n');
            fprintf(fid, '1          1       2       1       1\n');
            fprintf(fid, '2          1       3       1       1\n');
            fprintf(fid, '3          2       3       1       1\n\n');

            fprintf(fid, '*BCS\n');
            fprintf(fid, '# NodeID   DOF(1=ux, 2=uy)   Value(m)\n');
            fprintf(fid, '1          1                 0.0\n');
            fprintf(fid, '1          2                 0.0\n');
            fprintf(fid, '2          2                 0.0\n\n');

            fprintf(fid, '*LOADS\n');
            fprintf(fid, '# NodeID   DOF(1=Fx, 2=Fy)   Value(N)\n');
            fprintf(fid, '3          2                 -50.0e3\n');
        end

        function onOpenFile(app)
            [fname, fpath] = uigetfile({'*.txt', '平面桁架输入文件 (*.txt)'}, '选择输入文件', ...
                fullfile(app.AppDir, 'inputs'));
            if isequal(fname, 0), return; end
            try
                fullPath = fullfile(fpath, fname);
                modelSI = read_truss_input(fullPath);
                [~, baseName] = fileparts(fname);
                app.CurrentTag   = baseName;
                app.CurrentTitle = baseName;
                app.populateTablesFromSI(modelSI);
                app.PendingNodeI = [];
                app.HasModelLim = false;
                app.refreshModelPlot();
                app.onSolve();
                app.StatusLabel.Text = sprintf('已加载文件（按标准 SI 解析并换算至当前输入单位）：%s', fname);
            catch ME
                app.showError(['读取文件失败: ' ME.message]);
            end
        end

        function onSaveFile(app)
            [fname, fpath] = uiputfile({'*.txt', '平面桁架输入文件 (*.txt)'}, '保存输入文件 (标准 SI)', ...
                fullfile(app.AppDir, 'inputs', [app.CurrentTag '.txt']));
            if isequal(fname, 0), return; end
            try
                modelSI = app.readModelAsSI();
                app.writeTrussInputSI(fullfile(fpath, fname), modelSI);
                app.StatusLabel.Text = sprintf('已保存标准 SI 输入文件：%s', fullfile(fpath, fname));
            catch ME
                app.showError(['保存文件失败: ' ME.message]);
            end
        end

        function populateTablesFromSI(app, modelSI)
            u = app.CurrentInputUnit;
            nodesData = modelSI.nodes;
            nodesData(:, 2:3) = nodesData(:, 2:3) / u.to_si.len;

            matsData = modelSI.materials;
            matsData(:, 2) = matsData(:, 2) / u.to_si.str;

            secsData = modelSI.sections;
            secsData(:, 2) = secsData(:, 2) / u.to_si.area;

            bcsData = modelSI.bcs;
            bcsData(:, 3) = bcsData(:, 3) / u.to_si.disp;

            loadsData = modelSI.loads;
            loadsData(:, 3) = loadsData(:, 3) / u.to_si.frc;

            app.NodesTable.Data = nodesData;
            app.MatsTable.Data  = matsData;
            app.SecsTable.Data  = secsData;
            app.ElemsTable.Data = modelSI.elems;
            app.BCsTable.Data   = bcsData;
            app.LoadsTable.Data = loadsData;
        end

        function modelSI = readModelAsSI(app)
            u = app.CurrentInputUnit;

            nodes = app.NodesTable.Data;
            mats  = app.MatsTable.Data;
            secs  = app.SecsTable.Data;
            elems = app.ElemsTable.Data;
            bcs   = app.BCsTable.Data;
            loads = app.LoadsTable.Data;

            if isempty(nodes) || isempty(mats) || isempty(secs) || isempty(elems)
                error('结点、材料、截面和单元表不能为空。');
            end
            if isempty(bcs)
                error('至少需要施加边界约束条件。');
            end
            if any(~isfinite(nodes(:))) || any(~isfinite(mats(:))) || ...
               any(~isfinite(secs(:)))  || any(~isfinite(elems(:))) || ...
               any(~isfinite(bcs(:)))   || (~isempty(loads) && any(~isfinite(loads(:))))
                error('输入表格存在空值、NaN 或 Inf，请检查修正后再求解。');
            end
            if any(mats(:, 2) <= 0) || any(secs(:, 2) <= 0)
                error('弹性模量 E 与截面面积 A 必须为正数。');
            end
            if numel(unique(nodes(:, 1))) ~= size(nodes, 1)
                error('结点编号 NodeID 存在重复，请检查。');
            end
            if numel(unique(elems(:, 1))) ~= size(elems, 1)
                error('单元编号 ElemID 存在重复，请检查。');
            end
            if numel(unique(mats(:, 1))) ~= size(mats, 1)
                error('材料编号 MatID 存在重复，请检查。');
            end
            if numel(unique(secs(:, 1))) ~= size(secs, 1)
                error('截面编号 SecID 存在重复，请检查。');
            end
            if any(~ismember(bcs(:, 2), [1, 2])) || (~isempty(loads) && any(~ismember(loads(:, 2), [1, 2])))
                error('约束/载荷自由度 DOF 仅允许为 1 (X方向) 或 2 (Y方向)。');
            end

            nodes(:, 2:3) = nodes(:, 2:3) * u.to_si.len;
            mats(:, 2)    = mats(:, 2)    * u.to_si.str;
            secs(:, 2)    = secs(:, 2)    * u.to_si.area;
            bcs(:, 3)     = bcs(:, 3)     * u.to_si.disp;
            if ~isempty(loads)
                loads(:, 3) = loads(:, 3) * u.to_si.frc;
            else
                loads = zeros(0, 3);
            end

            modelSI.num_nodes = size(nodes, 1);
            modelSI.num_elems = size(elems, 1);
            modelSI.nodes     = nodes;
            modelSI.materials = mats;
            modelSI.sections  = secs;
            modelSI.elems     = elems;
            modelSI.bcs       = bcs;
            modelSI.loads     = loads;
        end

        function onSolve(app)
            try
                modelSI = app.readModelAsSI();
                resSI   = solve_planar_truss(modelSI);

                app.LastModelSI = modelSI;
                app.LastResSI   = resSI;
                app.HasSolution = true;

                app.refreshResultTables();
                app.refreshModelPlot();
                app.refreshPlots();
                app.refreshLog();

                u = app.CurrentDispUnit;
                u_max = max(hypot(resSI.ux, resSI.uy)) / u.to_si.disp;
                app.StatusLabel.Text = sprintf( ...
                    '求解完成 [%s] | 结点:%d 单元:%d | 最大合位移: %.4f %s | 对称误差: %.2e | 能量差: %.2e', ...
                    app.CurrentTitle, modelSI.num_nodes, modelSI.num_elems, ...
                    u_max, u.disp_name, resSI.sym_err, ...
                    abs(resSI.W_ext - resSI.U_int) / max(abs(resSI.W_ext), eps));
            catch ME
                app.showError(['求解失败: ' ME.message]);
            end
        end

        function refreshResultTables(app)
            m = app.LastModelSI;
            r = app.LastResSI;
            u = app.CurrentDispUnit;

            u_mag = hypot(r.ux, r.uy);
            app.DispTable.Data = [ ...
                m.nodes(:, 1), ...
                r.ux / u.to_si.disp, ...
                r.uy / u.to_si.disp, ...
                u_mag / u.to_si.disp, ...
                r.Rx / u.to_si.frc, ...
                r.Ry / u.to_si.frc];

            app.ElemResTable.Data = [ ...
                m.elems(:, 1), m.elems(:, 2), m.elems(:, 3), ...
                r.L / u.to_si.len, ...
                r.force / u.to_si.frc, ...
                r.stress / u.to_si.str, ...
                r.strain];
        end

        function refreshPlots(app)
            if ~app.HasSolution, return; end
            m = app.LastModelSI;
            r = app.LastResSI;
            u = app.CurrentDispUnit;

            node_ids = m.nodes(:, 1);
            X = m.nodes(:, 2) / u.to_si.len;
            Y = m.nodes(:, 3) / u.to_si.len;
            ux = r.ux / u.to_si.len;
            uy = r.uy / u.to_si.len;

            span  = max([max(X) - min(X), max(Y) - min(Y), 1e-9]);
            u_mag_len = hypot(ux, uy);
            u_max_len = max(u_mag_len);

            if app.AutoScaleCheck.Value
                scale = 0.08 * span / max(u_max_len, eps);
                app.ScaleEdit.Value = round(scale, 2);
            else
                scale = app.ScaleEdit.Value;
            end

            Xd = X + scale * ux;
            Yd = Y + scale * uy;
            x_all = [X; Xd];
            y_all = [Y; Yd];
            span_x = max(max(x_all) - min(x_all), 1e-9);
            span_y = max(max(y_all) - min(y_all), 1e-9);

            % --- 图1：变形对比图 ---
            ax1 = app.DeformAxes;
            cla(ax1);
            hold(ax1, 'on'); axis(ax1, 'equal'); grid(ax1, 'on'); box(ax1, 'on');
            for e = 1:m.num_elems
                i = find(node_ids == m.elems(e, 2), 1);
                j = find(node_ids == m.elems(e, 3), 1);
                h1 = plot(ax1, [X(i), X(j)], [Y(i), Y(j)], '--', 'Color', [0.65, 0.65, 0.65], 'LineWidth', 1.2);
                h2 = plot(ax1, [Xd(i), Xd(j)], [Yd(i), Yd(j)], '-', 'Color', [0.05, 0.35, 0.70], 'LineWidth', 2.0);
            end
            plot(ax1, X, Y, 'o', 'MarkerSize', 5, 'MarkerEdgeColor', [0.4, 0.4, 0.4], 'MarkerFaceColor', 'w');
            plot(ax1, Xd, Yd, 'ko', 'MarkerSize', 5, 'MarkerFaceColor', [0.05, 0.35, 0.70]);

            for n = 1:m.num_nodes
                dx_lbl = 0.015 * span_x;
                dy_lbl = 0.055 * span_y;
                halign = 'left';
                if X(n) <= min(X) + 1e-9 && Y(n) <= min(Y) + 1e-9
                    dx_lbl = -0.022 * span_x;
                    dy_lbl = 0.040 * span_y;
                    halign = 'right';
                end
                text(ax1, X(n) + dx_lbl, Y(n) + dy_lbl, sprintf('(%d)', node_ids(n)), ...
                    'FontName', app.UIFont, 'FontSize', 10, 'FontWeight', 'bold', 'Color', [0.10, 0.12, 0.16], ...
                    'HorizontalAlignment', halign, 'BackgroundColor', 'w', 'Margin', 0.8, 'EdgeColor', 'none');
            end

            hLeg = [h1, h2];
            legNames = {'变形前', '变形后'};
            if app.ShowDeformLoadsCheck.Value
                bcs_disp = m.bcs;
                loads_disp = m.loads;
                if ~isempty(loads_disp)
                    loads_disp(:, 3) = loads_disp(:, 3) / u.to_si.frc;
                end
                [hSup, hLoad] = app.drawSupportsAndLoads(ax1, [X, Y], node_ids, bcs_disp, loads_disp, ...
                    u.frc_name, span, false);
                if ~isempty(hSup)
                    hLeg(end+1) = hSup; legNames{end+1} = '支座约束';
                end
                if ~isempty(hLoad)
                    hLeg(end+1) = hLoad; legNames{end+1} = sprintf('外载荷 (%s)', u.frc_name);
                end
                xlim(ax1, [min(x_all) - max(0.14*span_x, 0.08*span), max(x_all) + max(0.14*span_x, 0.08*span)]);
                ylim(ax1, [min(y_all) - max(0.26*span_y, 0.17*span), max(y_all) + max(0.26*span_y, 0.20*span)]);
            else
                xlim(ax1, [min(x_all) - 0.07*span_x, max(x_all) + 0.07*span_x]);
                ylim(ax1, [min(y_all) - 0.16*span_y, max(y_all) + 0.16*span_y]);
            end
            xlabel(ax1, sprintf('X (%s)', u.len_name), 'FontName', app.UIFont, 'FontSize', 11.5);
            ylabel(ax1, sprintf('Y (%s)', u.len_name), 'FontName', app.UIFont, 'FontSize', 11.5);
            u_max_disp = max(hypot(r.ux, r.uy)) / u.to_si.disp;
            title(ax1, sprintf('%s - 变形对比图 (放大 %.1f 倍，最大合位移 %.3f %s)', ...
                app.CurrentTitle, scale, u_max_disp, u.disp_name), 'FontName', app.UIFont, 'FontSize', 12.5);
            legend(ax1, hLeg, legNames, 'Location', 'northoutside', 'Orientation', 'horizontal', ...
                'FontName', app.UIFont, 'FontSize', 10);
            hold(ax1, 'off');

            % --- 图2：轴向应力分布图 ---
            ax2 = app.StressAxes;
            cla(ax2);
            hold(ax2, 'on'); axis(ax2, 'equal'); grid(ax2, 'on'); box(ax2, 'on');
            s_disp = r.stress / u.to_si.str;
            s_lim  = max(abs(s_disp));
            zero_tol = 1e-4 * max(s_lim, 1);

            % 检测交叉腹杆中点并自动错开标注
            mid_xy = zeros(m.num_elems, 2);
            for e = 1:m.num_elems
                i = find(node_ids == m.elems(e, 2), 1);
                j = find(node_ids == m.elems(e, 3), 1);
                mid_xy(e, :) = [0.5*(X(i) + X(j)), 0.5*(Y(i) + Y(j))];
            end
            label_t = 0.5 * ones(m.num_elems, 1);
            visited = false(m.num_elems, 1);
            for e = 1:m.num_elems
                if visited(e), continue; end
                dists = hypot(mid_xy(:, 1) - mid_xy(e, 1), mid_xy(:, 2) - mid_xy(e, 2));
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

            for e = 1:m.num_elems
                i = find(node_ids == m.elems(e, 2), 1);
                j = find(node_ids == m.elems(e, 3), 1);
                if abs(s_disp(e)) < zero_tol
                    col = [0.55, 0.55, 0.55];
                elseif s_disp(e) > 0
                    col = [0.85, 0.15, 0.15];
                else
                    col = [0.10, 0.35, 0.80];
                end
                lw = 1.5 + 2.5 * abs(s_disp(e)) / max(s_lim, eps);
                plot(ax2, [X(i), X(j)], [Y(i), Y(j)], '-', 'Color', col, 'LineWidth', lw);

                t_pos = label_t(e);
                xm = (1 - t_pos) * X(i) + t_pos * X(j);
                ym = (1 - t_pos) * Y(i) + t_pos * Y(j);
                text(ax2, xm, ym, sprintf('E%d: %.2f', m.elems(e, 1), s_disp(e)), ...
                    'FontName', app.UIFont, 'FontSize', 9.5, 'HorizontalAlignment', 'center', ...
                    'BackgroundColor', 'w', 'Margin', 1.2, 'EdgeColor', 'none');
            end
            plot(ax2, X, Y, 'ko', 'MarkerSize', 5, 'MarkerFaceColor', 'w');

            pad_sx = 0.08 * max(max(X) - min(X), 1e-9);
            pad_sy = 0.12 * max(max(Y) - min(Y), 1e-9);
            xlim(ax2, [min(X) - pad_sx, max(X) + pad_sx]);
            ylim(ax2, [min(Y) - pad_sy, max(Y) + pad_sy]);
            xlabel(ax2, sprintf('X (%s)', u.len_name), 'FontName', app.UIFont, 'FontSize', 11.5);
            ylabel(ax2, sprintf('Y (%s)', u.len_name), 'FontName', app.UIFont, 'FontSize', 11.5);
            title(ax2, sprintf('%s - 单元轴向应力分布 (单位: %s)', app.CurrentTitle, u.str_name), ...
                'FontName', app.UIFont, 'FontSize', 12.5);

            p_t = plot(ax2, nan, nan, '-', 'Color', [0.85, 0.15, 0.15], 'LineWidth', 2.5);
            p_c = plot(ax2, nan, nan, '-', 'Color', [0.10, 0.35, 0.80], 'LineWidth', 2.5);
            p_z = plot(ax2, nan, nan, '-', 'Color', [0.55, 0.55, 0.55], 'LineWidth', 1.8);
            legend(ax2, [p_t, p_c, p_z], ...
                {sprintf('受拉 (+%s)', u.str_name), sprintf('受压 (-%s)', u.str_name), '零杆'}, ...
                'Location', 'northoutside', 'Orientation', 'horizontal', ...
                'FontName', app.UIFont, 'FontSize', 10);
            hold(ax2, 'off');
        end

        function refreshLog(app)
            m = app.LastModelSI;
            r = app.LastResSI;
            u = app.CurrentDispUnit;

            u_mag = hypot(r.ux, r.uy) / u.to_si.disp;
            [u_max, iu] = max(u_mag);
            [s_max, is_max] = max(r.stress / u.to_si.str);
            [s_min, is_min] = min(r.stress / u.to_si.str);
            energy_rel = abs(r.W_ext - r.U_int) / max(abs(r.W_ext), eps);

            lines = {
                sprintf('=== %s 求解自检报告 ===', app.CurrentTitle)
                sprintf('输入单位制: %s', app.CurrentInputUnit.label)
                sprintf('显示单位制: %s', app.CurrentDispUnit.label)
                sprintf('求解器内部: SI 国际单位制 (m, N, Pa, m^2)')
                '------------------------------------------------------------'
                sprintf('结点数: %d | 单元数: %d | 自由度数: %d', m.num_nodes, m.num_elems, 2*m.num_nodes)
                sprintf('刚度矩阵对称性误差: %.3e', r.sym_err)
                sprintf('缩减刚度条件数 condest: %.3e', r.cond_Kff)
                sprintf('整体静力平衡残差 (SI):')
                sprintf('  sumFx = %.3e N', r.eq_res(1))
                sprintf('  sumFy = %.3e N', r.eq_res(2))
                sprintf('  sumMz = %.3e N·m', r.eq_res(3))
                sprintf('能量守恒校验 (SI):')
                sprintf('  外力功 W_ext = %.6f J', r.W_ext)
                sprintf('  应变能 U_int = %.6f J', r.U_int)
                sprintf('  相对误差     = %.3e', energy_rel)
                '------------------------------------------------------------'
                sprintf('关键极值 (%s):', u.label)
                sprintf('  最大合位移: %.6f %s (结点 %d)', u_max, u.disp_name, m.nodes(iu, 1))
                sprintf('  最大拉应力: %.4f %s (单元 E%d)', s_max, u.str_name, m.elems(is_max, 1))
                sprintf('  最大压应力: %.4f %s (单元 E%d)', s_min, u.str_name, m.elems(is_min, 1))
            };
            app.LogArea.Value = lines;
        end

        function onQuickImportAnsys(app)
            app.ResultTabGroup.SelectedTab = app.TabCompare;
            if ~app.HasSolution
                app.onSolve();
                if ~app.HasSolution, return; end
            end
            resDir = app.getDefaultExportDir('results');
            fDisp = fullfile(resDir, [app.CurrentTag '_ansys_disp.csv']);
            fStr  = fullfile(resDir, [app.CurrentTag '_ansys_stress.csv']);
            if exist(fDisp, 'file') && exist(fStr, 'file')
                app.loadAnsysComparisonFiles(fDisp, fStr);
            else
                app.onPickAnsysFiles();
            end
        end

        function onAutoLoadAnsys(app)
            app.ResultTabGroup.SelectedTab = app.TabCompare;
            if ~app.HasSolution
                app.showError('请先点击“▶ 求解分析”后再导入 ANSYS 结果进行对比。');
                return;
            end
            resDir = app.getDefaultExportDir('results');
            fDisp = fullfile(resDir, [app.CurrentTag '_ansys_disp.csv']);
            fStr  = fullfile(resDir, [app.CurrentTag '_ansys_stress.csv']);
            if ~exist(fDisp, 'file') || ~exist(fStr, 'file')
                app.showError(sprintf('未在 %s 中找到 %s_ansys_disp.csv 与 %s_ansys_stress.csv，请点击“手动选择 ANSYS CSV”。', ...
                    resDir, app.CurrentTag, app.CurrentTag));
                return;
            end
            app.loadAnsysComparisonFiles(fDisp, fStr);
        end

        function onPickAnsysFiles(app)
            app.ResultTabGroup.SelectedTab = app.TabCompare;
            if ~app.HasSolution
                app.showError('请先点击“▶ 求解分析”后再导入 ANSYS 结果进行对比。');
                return;
            end
            defDir = app.getDefaultExportDir('results');
            [fnD, fpD] = uigetfile({'*.csv', 'ANSYS 位移 CSV (*.csv)'}, ...
                '第 1/2 步：选择 ANSYS 位移结果 CSV (*_ansys_disp.csv)', defDir);
            if isequal(fnD, 0), return; end
            [fnS, fpS] = uigetfile({'*.csv', 'ANSYS 应力/轴力 CSV (*.csv)'}, ...
                '第 2/2 步：选择 ANSYS 应力/轴力结果 CSV (*_ansys_stress.csv)', fpD);
            if isequal(fnS, 0), return; end
            app.loadAnsysComparisonFiles(fullfile(fpD, fnD), fullfile(fpS, fnS));
        end

        function loadAnsysComparisonFiles(app, fDisp, fStress)
            try
                A_disp   = readtable(fDisp, 'PreserveVariableNames', true);
                A_stress = readtable(fStress, 'PreserveVariableNames', true);
                reqD = {'NodeID', 'UX_m', 'UY_m'};
                reqS = {'ElemID', 'StressPa', 'ForceN'};
                if ~all(ismember(reqD, A_disp.Properties.VariableNames))
                    error('位移 CSV 缺少必要列名：%s', strjoin(reqD, ', '));
                end
                if ~all(ismember(reqS, A_stress.Properties.VariableNames))
                    error('应力 CSV 缺少必要列名：%s', strjoin(reqS, ', '));
                end

                m = app.LastModelSI;
                [~, locN] = ismember(m.nodes(:, 1), A_disp.NodeID);
                if any(locN == 0)
                    error('ANSYS 位移 CSV 缺少当前模型中的部分结点 ID。');
                end
                [~, locE] = ismember(m.elems(:, 1), A_stress.ElemID);
                if any(locE == 0)
                    error('ANSYS 应力 CSV 缺少当前模型中的部分单元 ID。');
                end

                app.LastAnsysDisp   = A_disp(locN, :);
                app.LastAnsysStress = A_stress(locE, :);
                app.HasAnsysCmp     = true;
                app.refreshCompareTables();
                app.ResultTabGroup.SelectedTab = app.TabCompare;
                app.StatusLabel.Text = sprintf('已完成 [%s] 与 ANSYS 结果逐项对比。', app.CurrentTitle);
            catch ME
                app.showError(['导入 ANSYS 对比失败: ' ME.message]);
            end
        end

        function refreshCompareTables(app)
            if ~app.HasSolution || ~app.HasAnsysCmp, return; end
            m  = app.LastModelSI;
            r  = app.LastResSI;
            u  = app.CurrentDispUnit;
            ad = app.LastAnsysDisp;
            as = app.LastAnsysStress;

            err_ux_si = abs(r.ux - ad.UX_m);
            err_uy_si = abs(r.uy - ad.UY_m);
            u_ref_si  = max([abs(ad.UX_m); abs(ad.UY_m); eps]);
            rel_u_pct = max([err_ux_si; err_uy_si]) / u_ref_si * 100;

            err_s_si  = abs(r.stress - as.StressPa);
            err_f_si  = abs(r.force  - as.ForceN);
            s_ref_si  = max([abs(as.StressPa); eps]);
            rel_s_pct = max(err_s_si) / s_ref_si * 100;

            app.CompareDispTable.Data = [ ...
                m.nodes(:, 1), ...
                r.ux / u.to_si.disp, ad.UX_m / u.to_si.disp, err_ux_si / u.to_si.disp, ...
                r.uy / u.to_si.disp, ad.UY_m / u.to_si.disp, err_uy_si / u.to_si.disp];

            app.CompareStressTable.Data = [ ...
                m.elems(:, 1), ...
                r.stress / u.to_si.str, as.StressPa / u.to_si.str, err_s_si / u.to_si.str, ...
                r.force  / u.to_si.frc, as.ForceN   / u.to_si.frc, err_f_si / u.to_si.frc];

            sim_disp_pct   = max(0, min(100, 100 - rel_u_pct));
            sim_stress_pct = max(0, min(100, 100 - rel_s_pct));
            sim_all_pct    = min(sim_disp_pct, sim_stress_pct);

            if rel_u_pct < 1e-6 && rel_s_pct < 1e-4
                conclusion = '结论：高度一致，与 ANSYS 2023 R2/APDL 结果完全吻合，验证通过（应力 ~10^-6% 微差源自 ANSYS ETABLE 单精度 float32 存储）。';
                app.CompareSummaryLabel.FontColor = [0.08, 0.48, 0.22];
            elseif rel_u_pct < 0.1 && rel_s_pct < 0.5
                conclusion = '结论：基本一致，误差在工程允许范围内（建议核对几何坐标、材料或截面小数精度）。';
                app.CompareSummaryLabel.FontColor = [0.76, 0.44, 0.05];
            else
                conclusion = '结论：存在显著差异，请核查单位制、约束条件、载荷方向及结点/单元编号是否对应。';
                app.CompareSummaryLabel.FontColor = [0.78, 0.12, 0.12];
            end

            app.CompareSummaryLabel.Text = sprintf( ...
                '[%s] 位移相似度：%.2f%% | 应力相似度：%.2f%% | 综合相似度：%.2f%%\n%s\n精确误差：ux=%.3e %s，uy=%.3e %s（相对峰值 %.3e%%）；应力=%.3e %s（相对峰值 %.3e%%）', ...
                app.CurrentTitle, sim_disp_pct, sim_stress_pct, sim_all_pct, ...
                conclusion, ...
                max(err_ux_si) / u.to_si.disp, u.disp_name, ...
                max(err_uy_si) / u.to_si.disp, u.disp_name, rel_u_pct, ...
                max(err_s_si)  / u.to_si.str,  u.str_name,  rel_s_pct);
        end

        function onExportCompareCSV(app)
            if ~app.HasSolution || ~app.HasAnsysCmp
                app.showError('请先求解并导入 ANSYS 结果后再导出对比表。');
                return;
            end
            outDir = uigetdir(app.getDefaultExportDir('results'), '选择对比 CSV 导出目录');
            if isequal(outDir, 0), return; end
            try
                m  = app.LastModelSI;
                r  = app.LastResSI;
                u  = app.CurrentDispUnit;
                ad = app.LastAnsysDisp;
                as = app.LastAnsysStress;
                err_ux = abs(r.ux - ad.UX_m);
                err_uy = abs(r.uy - ad.UY_m);
                err_s  = abs(r.stress - as.StressPa);
                err_f  = abs(r.force  - as.ForceN);

                T_cd = table(m.nodes(:, 1), ...
                    r.ux / u.to_si.disp, ad.UX_m / u.to_si.disp, err_ux / u.to_si.disp, ...
                    r.uy / u.to_si.disp, ad.UY_m / u.to_si.disp, err_uy / u.to_si.disp, ...
                    'VariableNames', {'NodeID', ...
                        sprintf('MATLAB_ux_%s', u.disp_name), sprintf('ANSYS_ux_%s', u.disp_name), sprintf('AbsErr_ux_%s', u.disp_name), ...
                        sprintf('MATLAB_uy_%s', u.disp_name), sprintf('ANSYS_uy_%s', u.disp_name), sprintf('AbsErr_uy_%s', u.disp_name)});
                T_cs = table(m.elems(:, 1), ...
                    r.stress / u.to_si.str, as.StressPa / u.to_si.str, err_s / u.to_si.str, ...
                    r.force  / u.to_si.frc, as.ForceN   / u.to_si.frc, err_f / u.to_si.frc, ...
                    'VariableNames', {'ElemID', ...
                        sprintf('MATLAB_Stress_%s', u.str_name), sprintf('ANSYS_Stress_%s', u.str_name), sprintf('AbsErr_Stress_%s', u.str_name), ...
                        sprintf('MATLAB_Force_%s', u.frc_name),  sprintf('ANSYS_Force_%s', u.frc_name),  sprintf('AbsErr_Force_%s', u.frc_name)});

                writetable(T_cd, fullfile(outDir, [app.CurrentTag '_compare_disp.csv']));
                writetable(T_cs, fullfile(outDir, [app.CurrentTag '_compare_stress.csv']));
                app.StatusLabel.Text = sprintf('已导出 ANSYS 对比 CSV 至：%s', outDir);
            catch ME
                app.showError(['导出对比 CSV 失败: ' ME.message]);
            end
        end

        function onExportCSV(app)
            if ~app.HasSolution
                app.showError('请先点击“求解分析”后再导出结果。');
                return;
            end
            outDir = uigetdir(app.getDefaultExportDir('results'), '选择 CSV 导出目录');
            if isequal(outDir, 0), return; end
            try
                m = app.LastModelSI;
                r = app.LastResSI;
                u = app.CurrentDispUnit;
                u_mag = hypot(r.ux, r.uy);

                T_disp = table(m.nodes(:,1), ...
                    r.ux / u.to_si.disp, r.uy / u.to_si.disp, u_mag / u.to_si.disp, ...
                    r.Rx / u.to_si.frc,  r.Ry / u.to_si.frc, ...
                    'VariableNames', {'NodeID', ...
                        sprintf('UX_%s', u.disp_name), sprintf('UY_%s', u.disp_name), sprintf('UMag_%s', u.disp_name), ...
                        sprintf('RX_%s', u.frc_name),  sprintf('RY_%s', u.frc_name)});
                T_elem = table(m.elems(:,1), m.elems(:,2), m.elems(:,3), ...
                    r.L / u.to_si.len, r.force / u.to_si.frc, r.stress / u.to_si.str, r.strain, ...
                    'VariableNames', {'ElemID', 'NodeI', 'NodeJ', ...
                        sprintf('Length_%s', u.len_name), sprintf('Force_%s', u.frc_name), ...
                        sprintf('Stress_%s', u.str_name), 'Strain'});

                f1 = fullfile(outDir, sprintf('%s_disp_%s.csv', app.CurrentTag, u.key));
                f2 = fullfile(outDir, sprintf('%s_stress_%s.csv', app.CurrentTag, u.key));
                writetable(T_disp, f1);
                writetable(T_elem, f2);
                app.StatusLabel.Text = sprintf('已导出 CSV 至：%s', outDir);
            catch ME
                app.showError(['导出 CSV 失败: ' ME.message]);
            end
        end

        function onExportAPDL(app)
            if ~app.HasSolution
                app.showError('请先点击“求解分析”后再导出 APDL 脚本。');
                return;
            end
            [fname, fpath] = uiputfile({'*.mac', 'ANSYS APDL 宏 (*.mac)'}, '导出 ANSYS APDL 脚本 (SI)', ...
                fullfile(app.getDefaultExportDir('results'), [app.CurrentTag '_ansys.mac']));
            if isequal(fname, 0), return; end
            try
                export_ansys_apdl(app.LastModelSI, fullfile(fpath, fname), app.CurrentTag);
                app.StatusLabel.Text = sprintf('已导出 ANSYS APDL 脚本 (SI)：%s', fullfile(fpath, fname));
            catch ME
                app.showError(['导出 APDL 失败: ' ME.message]);
            end
        end

        function onExportFigure(app)
            selTab = app.ResultTabGroup.SelectedTab;
            if selTab == app.TabModel
                targetAx = app.ModelAxes;
                defName  = [app.CurrentTag '_model.png'];
            else
                if ~app.HasSolution
                    app.showError('请先点击“求解分析”后再导出结果图像。');
                    return;
                end
                if selTab == app.TabStress
                    targetAx = app.StressAxes;
                    defName  = [app.CurrentTag '_stress.png'];
                else
                    targetAx = app.DeformAxes;
                    defName  = [app.CurrentTag '_deform.png'];
                end
            end
            [fname, fpath] = uiputfile({'*.png', 'PNG 图片 (*.png)'; '*.pdf', 'PDF 矢量图 (*.pdf)'}, ...
                '导出当前图像 (300 dpi)', fullfile(app.getDefaultExportDir('results'), defName));
            if isequal(fname, 0), return; end
            try
                exportgraphics(targetAx, fullfile(fpath, fname), 'Resolution', 300);
                app.StatusLabel.Text = sprintf('已导出高清图：%s', fullfile(fpath, fname));
            catch ME
                app.showError(['导出图像失败: ' ME.message]);
            end
        end

        function onDrawModeChanged(app)
            app.PendingNodeI = [];
            mode = app.DrawModeDropDown.Value;
            switch mode
                case 'view'
                    enableDefaultInteractivity(app.ModelAxes);
                    app.DrawContextHint.Text = '提示：查看模式支持鼠标滚轮缩放与拖拽平移；切换其他模式可手动绘图。';
                case 'add_node'
                    disableDefaultInteractivity(app.ModelAxes);
                    app.DrawContextHint.Text = '提示：点击画布任意位置添加结点（勾选“网格吸附”时自动对齐步长）。';
                case 'add_elem'
                    disableDefaultInteractivity(app.ModelAxes);
                    app.DrawContextHint.Text = '提示：依次点击两个已有结点连接杆件（使用上方“默认Mat / 默认Sec”编号）。';
                case 'delete'
                    disableDefaultInteractivity(app.ModelAxes);
                    app.DrawContextHint.Text = '提示：点击结点（同时删除关联杆件/约束/载荷）或点击杆件中段删除单元。';
                case 'set_bc'
                    disableDefaultInteractivity(app.ModelAxes);
                    app.DrawContextHint.Text = '提示：点击结点施加或移除上方所选的支座约束类型。';
                case 'set_load'
                    disableDefaultInteractivity(app.ModelAxes);
                    app.DrawContextHint.Text = '提示：点击结点将上方输入的 Fx / Fy 载荷施加到该结点（均填 0 可清除）。';
            end
            app.refreshModelPlot();
        end

        function autoFitModelAxes(app)
            app.HasModelLim = false;
            app.refreshModelPlot();
            app.StatusLabel.Text = '已自适应调整绘图视图范围。';
        end

        function onClearCanvas(app)
            app.NodesTable.Data = zeros(0, 3);
            app.ElemsTable.Data = zeros(0, 5);
            app.BCsTable.Data   = zeros(0, 3);
            app.LoadsTable.Data = zeros(0, 3);
            if isempty(app.MatsTable.Data)
                u = app.CurrentInputUnit;
                app.MatsTable.Data = [1, 206e9 / u.to_si.str];
            end
            if isempty(app.SecsTable.Data)
                u = app.CurrentInputUnit;
                app.SecsTable.Data = [1, 0.002 / u.to_si.area];
            end
            app.PendingNodeI = [];
            app.CurrentTag   = 'custom_truss';
            app.CurrentTitle = '手动绘制平面桁架';
            u = app.CurrentInputUnit;
            app.ModelXLim = [0, 12] / u.to_si.len;
            app.ModelYLim = [0, 8] / u.to_si.len;
            app.HasModelLim = true;
            app.clearResults();
            app.refreshModelPlot();
            app.DrawModeDropDown.Value = 'add_node';
            app.onDrawModeChanged();
            app.StatusLabel.Text = '画布已清空，已切换至“添加结点”模式，点击画布开始绘制。';
        end

        function onModelCanvasClicked(app, evt)
            mode = app.DrawModeDropDown.Value;
            if strcmp(mode, 'view'), return; end

            pt = evt.IntersectionPoint(1:2);
            if any(isnan(pt)), return; end
            x = pt(1);
            y = pt(2);

            nodes = app.NodesTable.Data;
            elems = app.ElemsTable.Data;
            bcs   = app.BCsTable.Data;
            loads = app.LoadsTable.Data;

            span = max([diff(app.ModelXLim), diff(app.ModelYLim), 1e-6]);
            pickTolNode = 0.055 * span;
            pickTolElem = 0.040 * span;

            switch mode
                case 'add_node'
                    if app.SnapCheck.Value
                        gs = max(app.GridStepEdit.Value, 1e-9);
                        x = round(x / gs) * gs;
                        y = round(y / gs) * gs;
                    end
                    if ~isempty(nodes)
                        dup = hypot(nodes(:, 2) - x, nodes(:, 3) - y) < 1e-6 * span;
                        if any(dup)
                            app.StatusLabel.Text = '该位置已存在结点，未重复添加。';
                            return;
                        end
                        nextID = max(nodes(:, 1)) + 1;
                    else
                        nextID = 1;
                    end
                    app.NodesTable.Data = [nodes; nextID, x, y];
                    app.expandModelLimitsIfNeeded(x, y);
                    app.CurrentTag = 'custom_truss';
                    app.CurrentTitle = '手动绘制平面桁架';
                    if app.HasSolution, app.clearResults(); end
                    app.refreshModelPlot();
                    app.StatusLabel.Text = sprintf('已添加结点 (%d): (%.4g, %.4g) %s', ...
                        nextID, x, y, app.CurrentInputUnit.len_name);

                case 'add_elem'
                    if isempty(nodes), return; end
                    [dMin, idx] = min(hypot(nodes(:, 2) - x, nodes(:, 3) - y));
                    if dMin > pickTolNode
                        app.PendingNodeI = [];
                        app.refreshModelPlot();
                        app.StatusLabel.Text = '未选中结点：请靠近结点点击。';
                        return;
                    end
                    pickedID = nodes(idx, 1);
                    if isempty(app.PendingNodeI)
                        app.PendingNodeI = pickedID;
                        app.refreshModelPlot();
                        app.StatusLabel.Text = sprintf('已选起点结点 (%d)，请点击终点结点完成连接。', pickedID);
                    else
                        nI = app.PendingNodeI;
                        nJ = pickedID;
                        app.PendingNodeI = [];
                        if nI == nJ
                            app.refreshModelPlot();
                            app.StatusLabel.Text = '起终点不能为同一结点，已取消。';
                            return;
                        end
                        if ~isempty(elems)
                            exists = any((elems(:,2)==nI & elems(:,3)==nJ) | (elems(:,2)==nJ & elems(:,3)==nI));
                            if exists
                                app.refreshModelPlot();
                                app.StatusLabel.Text = sprintf('结点 (%d)-(%d) 之间已存在杆件。', nI, nJ);
                                return;
                            end
                            nextEID = max(elems(:, 1)) + 1;
                        else
                            nextEID = 1;
                        end
                        matID = app.DefMatEdit.Value;
                        secID = app.DefSecEdit.Value;
                        app.ElemsTable.Data = [elems; nextEID, nI, nJ, matID, secID];
                        if app.HasSolution, app.clearResults(); end
                        app.refreshModelPlot();
                        app.StatusLabel.Text = sprintf('已添加杆件 E%d: (%d)-(%d) [Mat=%d, Sec=%d]', ...
                            nextEID, nI, nJ, matID, secID);
                    end

                case 'delete'
                    deleted = false;
                    if ~isempty(nodes)
                        [dMin, idx] = min(hypot(nodes(:, 2) - x, nodes(:, 3) - y));
                        if dMin <= pickTolNode * 0.85
                            delID = nodes(idx, 1);
                            nodes(idx, :) = [];
                            if ~isempty(elems)
                                elems(elems(:,2)==delID | elems(:,3)==delID, :) = [];
                            end
                            if ~isempty(bcs)
                                bcs(bcs(:,1)==delID, :) = [];
                            end
                            if ~isempty(loads)
                                loads(loads(:,1)==delID, :) = [];
                            end
                            app.NodesTable.Data = nodes;
                            app.ElemsTable.Data = elems;
                            app.BCsTable.Data   = bcs;
                            app.LoadsTable.Data = loads;
                            app.StatusLabel.Text = sprintf('已删除结点 (%d) 及其关联杆件/约束/载荷。', delID);
                            deleted = true;
                        end
                    end
                    if ~deleted && ~isempty(elems) && ~isempty(nodes)
                        bestD = inf; bestE = 0;
                        for e = 1:size(elems, 1)
                            i = find(nodes(:,1) == elems(e,2), 1);
                            j = find(nodes(:,1) == elems(e,3), 1);
                            if isempty(i) || isempty(j), continue; end
                            d = app.pointToSegmentDist(x, y, nodes(i,2), nodes(i,3), nodes(j,2), nodes(j,3));
                            if d < bestD
                                bestD = d; bestE = e;
                            end
                        end
                        if bestE > 0 && bestD <= pickTolElem
                            delEID = elems(bestE, 1);
                            elems(bestE, :) = [];
                            app.ElemsTable.Data = elems;
                            app.StatusLabel.Text = sprintf('已删除杆件 E%d。', delEID);
                            deleted = true;
                        end
                    end
                    if deleted
                        if app.HasSolution, app.clearResults(); end
                        app.refreshModelPlot();
                    end

                case 'set_bc'
                    if isempty(nodes), return; end
                    [dMin, idx] = min(hypot(nodes(:, 2) - x, nodes(:, 3) - y));
                    if dMin > pickTolNode
                        app.StatusLabel.Text = '未选中结点：请靠近结点点击。';
                        return;
                    end
                    nid = nodes(idx, 1);
                    if ~isempty(bcs)
                        bcs(bcs(:,1) == nid, :) = [];
                    end
                    bcType = app.BCTypeDropDown.Value;
                    switch bcType
                        case 'fixed'
                            bcs = [bcs; nid, 1, 0.0; nid, 2, 0.0];
                            desc = '固定铰 (ux=uy=0)';
                        case 'roller_y'
                            bcs = [bcs; nid, 2, 0.0];
                            desc = '竖向滚支 (uy=0)';
                        case 'roller_x'
                            bcs = [bcs; nid, 1, 0.0];
                            desc = '水平滚支 (ux=0)';
                        case 'clear'
                            desc = '移除约束';
                    end
                    app.BCsTable.Data = bcs;
                    if app.HasSolution, app.clearResults(); end
                    app.refreshModelPlot();
                    app.StatusLabel.Text = sprintf('已在结点 (%d) 设置约束：%s。', nid, desc);

                case 'set_load'
                    if isempty(nodes), return; end
                    [dMin, idx] = min(hypot(nodes(:, 2) - x, nodes(:, 3) - y));
                    if dMin > pickTolNode
                        app.StatusLabel.Text = '未选中结点：请靠近结点点击。';
                        return;
                    end
                    nid = nodes(idx, 1);
                    if ~isempty(loads)
                        loads(loads(:,1) == nid, :) = [];
                    end
                    fx = app.LoadFxEdit.Value;
                    fy = app.LoadFyEdit.Value;
                    if abs(fx) > 0
                        loads = [loads; nid, 1, fx];
                    end
                    if abs(fy) > 0
                        loads = [loads; nid, 2, fy];
                    end
                    app.LoadsTable.Data = loads;
                    if app.HasSolution, app.clearResults(); end
                    app.refreshModelPlot();
                    if abs(fx) == 0 && abs(fy) == 0
                        app.StatusLabel.Text = sprintf('已清除结点 (%d) 上的外载荷。', nid);
                    else
                        app.StatusLabel.Text = sprintf('已在结点 (%d) 施加载荷: Fx=%.4g, Fy=%.4g %s。', ...
                            nid, fx, fy, app.CurrentInputUnit.frc_name);
                    end
            end
        end

        function expandModelLimitsIfNeeded(app, x, y)
            if ~app.HasModelLim, return; end
            xl = app.ModelXLim;
            yl = app.ModelYLim;
            dx = max(diff(xl), 1e-6);
            dy = max(diff(yl), 1e-6);
            if x < xl(1) + 0.05*dx, xl(1) = x - 0.15*dx; end
            if x > xl(2) - 0.05*dx, xl(2) = x + 0.15*dx; end
            if y < yl(1) + 0.05*dy, yl(1) = y - 0.15*dy; end
            if y > yl(2) - 0.05*dy, yl(2) = y + 0.15*dy; end
            app.ModelXLim = xl;
            app.ModelYLim = yl;
        end

        function refreshModelPlot(app)
            if isempty(app.ModelAxes) || ~isvalid(app.ModelAxes), return; end
            ax = app.ModelAxes;
            uIn   = app.CurrentInputUnit;
            uDisp = app.CurrentDispUnit;

            nodes = app.NodesTable.Data;
            elems = app.ElemsTable.Data;
            bcs   = app.BCsTable.Data;
            loads = app.LoadsTable.Data;

            cla(ax);
            hold(ax, 'on');
            axis(ax, 'equal');
            grid(ax, 'on');
            box(ax, 'on');

            % 计算显示范围（在当前输入长度单位下，自动为载荷箭头和支座留出充足边距）
            if ~app.HasModelLim
                if ~isempty(nodes)
                    X = nodes(:, 2); Y = nodes(:, 3);
                    span_geom = max([max(X) - min(X), max(Y) - min(Y), 1.0 / uIn.to_si.len]);
                    span_x = max(max(X) - min(X), 1.0 / uIn.to_si.len);
                    span_y = max(max(Y) - min(Y), 1.0 / uIn.to_si.len);
                    pad_l = max(0.16 * span_x, 0.08 * span_geom);
                    pad_r = max(0.16 * span_x, 0.08 * span_geom);
                    pad_b = max(0.24 * span_y, 0.10 * span_geom);
                    pad_t = max(0.22 * span_y, 0.10 * span_geom);
                    if ~isempty(loads)
                        pad_t = max(pad_t, 0.22 * span_geom);
                        pad_b = max(pad_b, 0.20 * span_geom);
                    end
                    app.ModelXLim = [min(X) - pad_l, max(X) + pad_r];
                    app.ModelYLim = [min(Y) - pad_b, max(Y) + pad_t];
                else
                    app.ModelXLim = [0, 12] / uIn.to_si.len;
                    app.ModelYLim = [0, 8]  / uIn.to_si.len;
                end
                app.HasModelLim = true;
            end

            span = max([diff(app.ModelXLim), diff(app.ModelYLim), 1e-6]);
            span_x = max(diff(app.ModelXLim), 1e-6);
            span_y = max(diff(app.ModelYLim), 1e-6);

            % 绘制杆件（自动错开交叉斜腹杆的单元编号标签）
            hBar = [];
            if ~isempty(elems) && ~isempty(nodes)
                nodeIDs = nodes(:, 1);
                nE = size(elems, 1);
                mid_xy = nan(nE, 2);
                for e = 1:nE
                    i = find(nodeIDs == elems(e, 2), 1);
                    j = find(nodeIDs == elems(e, 3), 1);
                    if ~isempty(i) && ~isempty(j)
                        mid_xy(e, :) = [0.5*(nodes(i,2)+nodes(j,2)), 0.5*(nodes(i,3)+nodes(j,3))];
                    end
                end
                lbl_t = 0.5 * ones(nE, 1);
                vis = false(nE, 1);
                for e = 1:nE
                    if vis(e) || any(isnan(mid_xy(e,:))), continue; end
                    d_mid = hypot(mid_xy(:,1) - mid_xy(e,1), mid_xy(:,2) - mid_xy(e,2));
                    grp = find(d_mid < 0.03 * span);
                    if numel(grp) > 1
                        for g = 1:numel(grp)
                            if mod(g, 2) == 1, lbl_t(grp(g)) = 0.30;
                            else,              lbl_t(grp(g)) = 0.70; end
                        end
                        vis(grp) = true;
                    end
                end
                for e = 1:nE
                    i = find(nodeIDs == elems(e, 2), 1);
                    j = find(nodeIDs == elems(e, 3), 1);
                    if isempty(i) || isempty(j), continue; end
                    hBar = plot(ax, [nodes(i,2), nodes(j,2)], [nodes(i,3), nodes(j,3)], '-', ...
                        'Color', [0.22, 0.28, 0.36], 'LineWidth', 2.2, 'PickableParts', 'none');
                    tp = lbl_t(e);
                    xm = (1 - tp) * nodes(i,2) + tp * nodes(j,2);
                    ym = (1 - tp) * nodes(i,3) + tp * nodes(j,3);
                    text(ax, xm, ym, sprintf('E%d', elems(e,1)), ...
                        'FontName', app.UIFont, 'FontSize', 9.5, 'Color', [0.22, 0.28, 0.36], ...
                        'HorizontalAlignment', 'center', 'BackgroundColor', 'w', ...
                        'Margin', 1.0, 'EdgeColor', 'none', 'PickableParts', 'none');
                end
            end

            % 绘制支座约束与外载荷（载荷数值按结果单位制显示，如 kN/kip，更清晰）
            hSup = []; hLoad = [];
            if ~isempty(nodes)
                loadsDisp = loads;
                if ~isempty(loadsDisp)
                    loadsDisp(:, 3) = loadsDisp(:, 3) * (uIn.to_si.frc / uDisp.to_si.frc);
                end
                [hSup, hLoad] = app.drawSupportsAndLoads(ax, nodes(:, 2:3), nodes(:, 1), bcs, loadsDisp, ...
                    uDisp.frc_name, span, true);

                % 绘制结点与编号
                hNode = plot(ax, nodes(:,2), nodes(:,3), 'o', 'MarkerSize', 6, ...
                    'MarkerEdgeColor', [0.05, 0.35, 0.72], 'MarkerFaceColor', 'w', ...
                    'LineWidth', 1.6, 'PickableParts', 'none');

                if ~isempty(app.PendingNodeI)
                    ip = find(nodes(:,1) == app.PendingNodeI, 1);
                    if ~isempty(ip)
                        plot(ax, nodes(ip,2), nodes(ip,3), 'o', 'MarkerSize', 12, ...
                            'MarkerEdgeColor', [0.92, 0.55, 0.05], 'MarkerFaceColor', [1.0, 0.82, 0.35], ...
                            'LineWidth', 2.0, 'PickableParts', 'none');
                    end
                end

                for n = 1:size(nodes, 1)
                    dx_l = 0.015 * span_x;
                    dy_l = 0.045 * span_y;
                    text(ax, nodes(n,2) + dx_l, nodes(n,3) + dy_l, sprintf('(%d)', nodes(n,1)), ...
                        'FontName', app.UIFont, 'FontSize', 10, 'FontWeight', 'bold', 'Color', [0.10, 0.12, 0.18], ...
                        'BackgroundColor', 'w', 'Margin', 0.8, 'EdgeColor', 'none', ...
                        'PickableParts', 'none');
                end
            else
                hNode = [];
                text(ax, mean(app.ModelXLim), mean(app.ModelYLim), ...
                    '画布为空：切换至“添加结点”模式点击绘制，或加载预设算例', ...
                    'HorizontalAlignment', 'center', 'Color', [0.45, 0.50, 0.58], ...
                    'FontSize', 12, 'PickableParts', 'none');
            end

            xlim(ax, app.ModelXLim);
            ylim(ax, app.ModelYLim);
            xlabel(ax, sprintf('X (%s)', uIn.len_name), 'FontName', app.UIFont, 'FontSize', 11.5);
            ylabel(ax, sprintf('Y (%s)', uIn.len_name), 'FontName', app.UIFont, 'FontSize', 11.5);
            title(ax, sprintf('%s - 结构拓扑、约束与载荷 (%d 结点, %d 单元 | 长度:%s, 载荷:%s)', ...
                app.CurrentTitle, size(nodes,1), size(elems,1), uIn.len_name, uDisp.frc_name), ...
                'FontName', app.UIFont, 'FontSize', 12);

            hLeg = []; legTxt = {};
            if ~isempty(hBar),  hLeg(end+1) = hBar;  legTxt{end+1} = '杆件'; end
            if ~isempty(hNode), hLeg(end+1) = hNode; legTxt{end+1} = '结点'; end
            if ~isempty(hSup),  hLeg(end+1) = hSup;  legTxt{end+1} = '支座约束'; end
            if ~isempty(hLoad), hLeg(end+1) = hLoad; legTxt{end+1} = sprintf('外载荷 (%s)', uDisp.frc_name); end
            if ~isempty(hLeg)
                legend(ax, hLeg, legTxt, 'Location', 'northoutside', 'Orientation', 'horizontal', ...
                    'FontName', app.UIFont, 'FontSize', 10);
            else
                legend(ax, 'off');
            end
            ax.ButtonDownFcn = @(src, evt) app.onModelCanvasClicked(evt);
            hold(ax, 'off');
        end

        function [hSup, hLoad] = drawSupportsAndLoads(app, ax, nodesXY, nodeIDs, bcs, loadsDisp, frcUnitName, span, nonPickable)
            hSup = []; hLoad = [];
            pickArg = 'visible';
            if nonPickable, pickArg = 'none'; end

            s = 0.036 * span;
            % 1. 绘制支座符号
            if ~isempty(bcs)
                for n = 1:numel(nodeIDs)
                    nid = nodeIDs(n);
                    rows = bcs(bcs(:,1) == nid, :);
                    if isempty(rows), continue; end
                    hasUx = any(rows(:,2) == 1);
                    hasUy = any(rows(:,2) == 2);
                    xn = nodesXY(n, 1); yn = nodesXY(n, 2);
                    if hasUx && hasUy
                        % 固定铰：三角形 + 底座线
                        hSup = plot(ax, [xn, xn-0.75*s, xn+0.75*s, xn], [yn, yn-s, yn-s, yn], '-', ...
                            'Color', [0.10, 0.55, 0.30], 'LineWidth', 1.6, 'PickableParts', pickArg);
                        plot(ax, [xn-s, xn+s], [yn-s, yn-s], '-', ...
                            'Color', [0.10, 0.55, 0.30], 'LineWidth', 2.0, 'PickableParts', pickArg);
                    elseif hasUy
                        % 竖向滚支：三角形 + 底部滚轮线
                        hSup = plot(ax, [xn, xn-0.75*s, xn+0.75*s, xn], [yn, yn-0.85*s, yn-0.85*s, yn], '-', ...
                            'Color', [0.10, 0.55, 0.30], 'LineWidth', 1.6, 'PickableParts', pickArg);
                        plot(ax, [xn-0.4*s, xn+0.4*s], [yn-1.15*s, yn-1.15*s], 'o', 'MarkerSize', 4, ...
                            'Color', [0.10, 0.55, 0.30], 'PickableParts', pickArg);
                        plot(ax, [xn-s, xn+s], [yn-1.4*s, yn-1.4*s], '-', ...
                            'Color', [0.10, 0.55, 0.30], 'LineWidth', 1.8, 'PickableParts', pickArg);
                    elseif hasUx
                        % 水平滚支：左侧三角形 + 竖线
                        hSup = plot(ax, [xn, xn-0.85*s, xn-0.85*s, xn], [yn, yn+0.75*s, yn-0.75*s, yn], '-', ...
                            'Color', [0.10, 0.55, 0.30], 'LineWidth', 1.6, 'PickableParts', pickArg);
                        plot(ax, [xn-1.2*s, xn-1.2*s], [yn-s, yn+s], '-', ...
                            'Color', [0.10, 0.55, 0.30], 'LineWidth', 1.8, 'PickableParts', pickArg);
                    end
                end
            end

            % 2. 绘制外载荷合力箭头（清晰向量箭头 + 数值标注）
            if ~isempty(loadsDisp)
                nN = numel(nodeIDs);
                Fx = zeros(nN, 1); Fy = zeros(nN, 1);
                for k = 1:size(loadsDisp, 1)
                    idx = find(nodeIDs == loadsDisp(k, 1), 1);
                    if isempty(idx), continue; end
                    if loadsDisp(k, 2) == 1
                        Fx(idx) = Fx(idx) + loadsDisp(k, 3);
                    elseif loadsDisp(k, 2) == 2
                        Fy(idx) = Fy(idx) + loadsDisp(k, 3);
                    end
                end
                Fmag = hypot(Fx, Fy);
                Fmax = max(Fmag);
                if Fmax > 0
                    for n = 1:nN
                        if Fmag(n) <= 1e-12 * Fmax, continue; end
                        dirX = Fx(n) / Fmag(n);
                        dirY = Fy(n) / Fmag(n);
                        len  = (0.068 + 0.052 * Fmag(n) / Fmax) * span;
                        % 箭头指向受力结点 (xn, yn)
                        xTip = nodesXY(n, 1);
                        yTip = nodesXY(n, 2);
                        xTail = xTip - dirX * len;
                        yTail = yTip - dirY * len;

                        hLoad = plot(ax, [xTail, xTip], [yTail, yTip], '-', ...
                            'Color', [0.85, 0.14, 0.14], 'LineWidth', 2.2, 'PickableParts', pickArg);

                        % 箭头尖端翼片
                        ah = 0.025 * span;
                        aw = 0.013 * span;
                        px = -dirY; py = dirX;
                        xA1 = xTip - dirX * ah + px * aw;
                        yA1 = yTip - dirY * ah + py * aw;
                        xA2 = xTip - dirX * ah - px * aw;
                        yA2 = yTip - dirY * ah - py * aw;
                        plot(ax, [xA1, xTip, xA2], [yA1, yTip, yA2], '-', ...
                            'Color', [0.85, 0.14, 0.14], 'LineWidth', 2.2, 'PickableParts', pickArg);

                        % 载荷数值标注（只标正值大小，方向由箭头表示）
                        if abs(Fx(n)) > 1e-6*Fmax && abs(Fy(n)) > 1e-6*Fmax
                            lbl = sprintf('%.4g %s\n(%.4g, %.4g)', Fmag(n), frcUnitName, abs(Fx(n)), abs(Fy(n)));
                        elseif abs(Fx(n)) > 1e-6*Fmax
                            lbl = sprintf('%.4g %s', abs(Fx(n)), frcUnitName);
                        else
                            lbl = sprintf('%.4g %s', abs(Fy(n)), frcUnitName);
                        end
                        xLbl = xTail - dirX * 0.018 * span;
                        yLbl = yTail - dirY * 0.018 * span;
                        text(ax, xLbl, yLbl, lbl, 'FontName', app.UIFont, 'FontSize', 9.5, 'FontWeight', 'bold', ...
                            'Color', [0.78, 0.08, 0.08], 'HorizontalAlignment', 'center', ...
                            'BackgroundColor', [1, 0.96, 0.96], 'Margin', 1.2, 'EdgeColor', 'none', ...
                            'PickableParts', pickArg);
                    end
                end
            end
        end

        function d = pointToSegmentDist(~, px, py, x1, y1, x2, y2)
            dx = x2 - x1; dy = y2 - y1;
            L2 = dx*dx + dy*dy;
            if L2 < 1e-18
                d = hypot(px - x1, py - y1);
                return;
            end
            t = max(0, min(1, ((px - x1)*dx + (py - y1)*dy) / L2));
            d = hypot(px - (x1 + t*dx), py - (y1 + t*dy));
        end

        function d = getDefaultExportDir(app, preferSub)
            if nargin < 2, preferSub = 'results'; end
            cand = fullfile(app.AppDir, preferSub);
            if exist(cand, 'dir')
                d = cand;
            else
                d = pwd;
            end
        end

        function writeTrussInputSI(app, filename, model)
            fid = fopen(filename, 'w', 'n', 'UTF-8');
            if fid < 0, error('无法写入文件: %s', filename); end
            cleaner = onCleanup(@() fclose(fid));
            fprintf(fid, '# %s (全SI单位：m, N, Pa, m^2)\n', app.CurrentTitle);
            fprintf(fid, '*COUNTS\n%d  %d  %d  %d  %d  %d\n\n', ...
                model.num_nodes, model.num_elems, size(model.materials,1), ...
                size(model.sections,1), size(model.bcs,1), size(model.loads,1));
            fprintf(fid, '*NODES\n# NodeID   X(m)      Y(m)\n');
            for i = 1:model.num_nodes
                fprintf(fid, '%d  %.15g  %.15g\n', model.nodes(i,1), model.nodes(i,2), model.nodes(i,3));
            end
            fprintf(fid, '\n*MATERIALS\n# MatID    E(Pa)\n');
            for i = 1:size(model.materials,1)
                fprintf(fid, '%d  %.15g\n', model.materials(i,1), model.materials(i,2));
            end
            fprintf(fid, '\n*SECTIONS\n# SecID    A(m^2)\n');
            for i = 1:size(model.sections,1)
                fprintf(fid, '%d  %.15g\n', model.sections(i,1), model.sections(i,2));
            end
            fprintf(fid, '\n*ELEMENTS\n# ElemID   NodeI   NodeJ   MatID   SecID\n');
            for i = 1:model.num_elems
                fprintf(fid, '%d  %d  %d  %d  %d\n', model.elems(i,1), model.elems(i,2), ...
                    model.elems(i,3), model.elems(i,4), model.elems(i,5));
            end
            fprintf(fid, '\n*BCS\n# NodeID   DOF(1=ux, 2=uy)   Value(m)\n');
            for i = 1:size(model.bcs,1)
                fprintf(fid, '%d  %d  %.15g\n', model.bcs(i,1), model.bcs(i,2), model.bcs(i,3));
            end
            fprintf(fid, '\n*LOADS\n# NodeID   DOF(1=Fx, 2=Fy)   Value(N)\n');
            for i = 1:size(model.loads,1)
                fprintf(fid, '%d  %d  %.15g\n', model.loads(i,1), model.loads(i,2), model.loads(i,3));
            end
        end

        function showError(app, msg)
            app.StatusLabel.Text = ['错误: ' msg];
            try
                uialert(app.UIFigure, msg, 'PlanarTruss FEA 提示');
            catch
                warning('%s', msg);
            end
        end
    end

    methods (Access = public)
        function app = PlanarTrussApp()
            createComponents(app);
            registerApp(app, app.UIFigure);
            if nargout == 0
                clear app
            end
        end

        function delete(app)
            if isvalid(app.UIFigure)
                delete(app.UIFigure);
            end
        end
    end
end

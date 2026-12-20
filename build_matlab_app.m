%% 一键打包 PlanarTruss FEA 为 MATLAB App 安装包 (.mlappinstall)
clear; clc;

proj_dir = fileparts(mfilename('fullpath'));
if isempty(proj_dir), proj_dir = pwd; end

dist_dir = fullfile(proj_dir, 'dist');
if ~exist(dist_dir, 'dir'), mkdir(dist_dir); end

prj_file = fullfile(proj_dir, 'PlanarTruss_FEA.prj');
fprintf('正在打包 MATLAB App: %s ...\n', prj_file);
matlab.apputil.package(prj_file);

out_files = dir(fullfile(dist_dir, '*.mlappinstall'));
if isempty(out_files)
    error('打包完成但未在 dist/ 中找到 .mlappinstall 文件，请检查输出日志。');
end
for k = 1:numel(out_files)
    fprintf('已生成安装包: %s (%.1f KB)\n', ...
        fullfile(dist_dir, out_files(k).name), out_files(k).bytes / 1024);
end

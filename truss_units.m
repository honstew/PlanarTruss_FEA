function u = truss_units(system_name)
% TRUSS_UNITS 定义平面桁架 GUI 的输入/输出单位制及与标准 SI (m, N, Pa, m^2) 的精确换算因子
%
% 支持的输入单位制 (input):
%   'SI'       - 公制 SI:   m, Pa, m^2, N
%   'Imperial' - 英制 US:   in, psi, in^2, lbf
%
% 支持的结果显示单位制 (display):
%   'SI_eng'   - 工程公制:  m, mm, kN, MPa
%   'SI'       - 标准公制:  m, m,  N,  Pa
%   'US_eng'   - 工程英制:  in, in, kip, ksi
%   'US'       - 标准英制:  in, in, lbf, psi

    % 精确物理换算常数 (NIST)
    IN_TO_M   = 0.0254;
    LBF_TO_N  = 4.4482216152605;
    IN2_TO_M2 = IN_TO_M^2;                % 6.4516e-4 m^2
    PSI_TO_PA = LBF_TO_N / IN2_TO_M2;     % 6894.757293168361 Pa
    KIP_TO_N  = 1000.0 * LBF_TO_N;
    KSI_TO_PA = 1000.0 * PSI_TO_PA;

    switch system_name
        case 'SI'
            u.key       = 'SI';
            u.label     = '公制 SI (m, N, Pa, m²)';
            u.len_name  = 'm';
            u.disp_name = 'm';
            u.area_name = 'm²';
            u.frc_name  = 'N';
            u.str_name  = 'Pa';
            u.to_si.len  = 1.0;
            u.to_si.disp = 1.0;
            u.to_si.area = 1.0;
            u.to_si.frc  = 1.0;
            u.to_si.str  = 1.0;

        case 'Imperial'
            u.key       = 'Imperial';
            u.label     = '英制 US (in, lbf, psi, in²)';
            u.len_name  = 'in';
            u.disp_name = 'in';
            u.area_name = 'in²';
            u.frc_name  = 'lbf';
            u.str_name  = 'psi';
            u.to_si.len  = IN_TO_M;
            u.to_si.disp = IN_TO_M;
            u.to_si.area = IN2_TO_M2;
            u.to_si.frc  = LBF_TO_N;
            u.to_si.str  = PSI_TO_PA;

        case 'SI_eng'
            u.key       = 'SI_eng';
            u.label     = '工程公制 (m, mm, kN, MPa)';
            u.len_name  = 'm';
            u.disp_name = 'mm';
            u.area_name = 'm²';
            u.frc_name  = 'kN';
            u.str_name  = 'MPa';
            u.to_si.len  = 1.0;
            u.to_si.disp = 1e-3;
            u.to_si.area = 1.0;
            u.to_si.frc  = 1e3;
            u.to_si.str  = 1e6;

        case 'US_eng'
            u.key       = 'US_eng';
            u.label     = '工程英制 (in, in, kip, ksi)';
            u.len_name  = 'in';
            u.disp_name = 'in';
            u.area_name = 'in²';
            u.frc_name  = 'kip';
            u.str_name  = 'ksi';
            u.to_si.len  = IN_TO_M;
            u.to_si.disp = IN_TO_M;
            u.to_si.area = IN2_TO_M2;
            u.to_si.frc  = KIP_TO_N;
            u.to_si.str  = KSI_TO_PA;

        case 'US'
            u = truss_units('Imperial');
            u.key = 'US';

        otherwise
            error('未知单位制标识: %s', system_name);
    end
end

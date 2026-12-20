function export_ansys_apdl(model, apdl_file, tag)
% EXPORT_ANSYS_APDL 由同一模型结构体自动生成 ANSYS APDL 对标宏（LINK180）

    fid = fopen(apdl_file, 'w', 'n', 'UTF-8');
    if fid < 0, error('无法写入 APDL 文件: %s', apdl_file); end
    cleaner = onCleanup(@() fclose(fid));

    fprintf(fid, '! Auto-generated ANSYS Mechanical APDL script (%s)\n', tag);
    fprintf(fid, '! Units: SI (m, N, Pa, m^2)\n');
    fprintf(fid, 'FINISH\n/CLEAR, NOSTART\n/PREP7\n\n');

    fprintf(fid, 'ET, 1, LINK180\n');
    fprintf(fid, 'KEYOPT, 1, 2, 1\n\n');

    for k = 1:size(model.materials, 1)
        fprintf(fid, 'MP, EX,   %d, %.15g\n', model.materials(k,1), model.materials(k,2));
        fprintf(fid, 'MP, PRXY, %d, 0.3\n',   model.materials(k,1));
    end
    fprintf(fid, '\n');

    for k = 1:size(model.sections, 1)
        fprintf(fid, 'SECTYPE, %d, LINK\n', model.sections(k,1));
        fprintf(fid, 'SECDATA, %.15g\n',    model.sections(k,2));
    end
    fprintf(fid, '\n');

    for k = 1:model.num_nodes
        fprintf(fid, 'N, %d, %.15g, %.15g, 0.0\n', ...
            model.nodes(k,1), model.nodes(k,2), model.nodes(k,3));
    end
    fprintf(fid, '\n');

    fprintf(fid, 'TYPE, 1\n');
    for k = 1:model.num_elems
        fprintf(fid, 'MAT, %d\nSECNUM, %d\nEN, %d, %d, %d\n', ...
            model.elems(k,4), model.elems(k,5), model.elems(k,1), ...
            model.elems(k,2), model.elems(k,3));
    end
    fprintf(fid, '\n');

    fprintf(fid, 'FINISH\n/SOLU\n');
    fprintf(fid, 'ANTYPE, STATIC\n');
    fprintf(fid, 'NLGEOM, OFF\n');
    fprintf(fid, 'D, ALL, UZ, 0.0\n');
    dof_names = {'UX', 'UY'};
    for k = 1:size(model.bcs, 1)
        fprintf(fid, 'D, %d, %s, %.15g\n', ...
            model.bcs(k,1), dof_names{model.bcs(k,2)}, model.bcs(k,3));
    end

    f_names = {'FX', 'FY'};
    for k = 1:size(model.loads, 1)
        fprintf(fid, 'F, %d, %s, %.15g\n', ...
            model.loads(k,1), f_names{model.loads(k,2)}, model.loads(k,3));
    end
    fprintf(fid, 'ALLSEL, ALL\nSOLVE\nFINISH\n\n');

    fprintf(fid, '/POST1\nSET, LAST\n');
    fprintf(fid, 'ETABLE, S_AX, LS, 1\n');
    fprintf(fid, 'ETABLE, F_AX, SMISC, 1\n\n');

    fprintf(fid, '*DIM, NID_ARR, ARRAY, %d\n', model.num_nodes);
    for k = 1:model.num_nodes
        fprintf(fid, 'NID_ARR(%d) = %d\n', k, model.nodes(k,1));
    end
    fprintf(fid, '*DIM, EID_ARR, ARRAY, %d\n', model.num_elems);
    for k = 1:model.num_elems
        fprintf(fid, 'EID_ARR(%d) = %d\n', k, model.elems(k,1));
    end

    fprintf(fid, '\n*CFOPEN, %s_ansys_disp, csv\n', tag);
    fprintf(fid, '*VWRITE\n');
    fprintf(fid, '(''NodeID,UX_m,UY_m'')\n');
    fprintf(fid, '*DO, idx, 1, %d\n', model.num_nodes);
    fprintf(fid, '  cur_n = NID_ARR(idx)\n');
    fprintf(fid, '  *GET, v_ux, NODE, cur_n, U, X\n');
    fprintf(fid, '  *GET, v_uy, NODE, cur_n, U, Y\n');
    fprintf(fid, '*VWRITE, cur_n, v_ux, v_uy\n');
    fprintf(fid, '(F8.0,'','',E22.14,'','',E22.14)\n');
    fprintf(fid, '*ENDDO\n*CFCLOS\n');

    fprintf(fid, '\n*CFOPEN, %s_ansys_stress, csv\n', tag);
    fprintf(fid, '*VWRITE\n');
    fprintf(fid, '(''ElemID,StressPa,ForceN'')\n');
    fprintf(fid, '*DO, idx, 1, %d\n', model.num_elems);
    fprintf(fid, '  cur_e = EID_ARR(idx)\n');
    fprintf(fid, '  *GET, v_sx, ELEM, cur_e, ETAB, S_AX\n');
    fprintf(fid, '  *GET, v_fx, ELEM, cur_e, ETAB, F_AX\n');
    fprintf(fid, '*VWRITE, cur_e, v_sx, v_fx\n');
    fprintf(fid, '(F8.0,'','',E22.14,'','',E22.14)\n');
    fprintf(fid, '*ENDDO\n*CFCLOS\n');

    fprintf(fid, '\n/DSCALE, 1, AUTO\nPLNSOL, U, SUM, 2, 1.0\n');
end

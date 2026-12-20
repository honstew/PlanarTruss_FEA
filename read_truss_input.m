function model = read_truss_input(filename)
% READ_TRUSS_INPUT 解析通用平面桁架文本输入文件（支持 # 注释与任意整数ID）

    fid = fopen(filename, 'r', 'n', 'UTF-8');
    if fid < 0
        error('无法打开输入文件: %s', filename);
    end
    cleaner = onCleanup(@() fclose(fid));

    section = '';
    counts  = [];
    nodes   = [];
    mats    = [];
    secs    = [];
    elems   = [];
    bcs     = [];
    loads   = [];
    first_line = true;

    while ~feof(fid)
        raw_line = fgetl(fid);
        if ~ischar(raw_line), break; end
        if first_line
            raw_line = regexprep(raw_line, '^\xFEFF', '');
            first_line = false;
        end

        parts = strsplit(raw_line, '#');
        line  = strtrim(parts{1});
        if isempty(line), continue; end

        if startsWith(line, '*')
            section = upper(strtrim(line));
            continue;
        end

        vals = sscanf(line, '%f')';
        switch section
            case '*COUNTS'
                counts = vals;
            case '*NODES'
                nodes(end+1, :) = vals(1:3); %#ok<AGROW>
            case '*MATERIALS'
                mats(end+1, :)  = vals(1:2); %#ok<AGROW>
            case '*SECTIONS'
                secs(end+1, :)  = vals(1:2); %#ok<AGROW>
            case '*ELEMENTS'
                elems(end+1, :) = vals(1:5); %#ok<AGROW>
            case '*BCS'
                bcs(end+1, :)   = vals(1:3); %#ok<AGROW>
            case '*LOADS'
                loads(end+1, :) = vals(1:3); %#ok<AGROW>
            otherwise
                error('未识别的段落关键字: %s', section);
        end
    end

    if numel(counts) < 6
        error('*COUNTS 段落必须包含 6 个计数项。');
    end
    assert(size(nodes,1) == counts(1), '结点数量与 *COUNTS 不一致');
    assert(size(elems,1) == counts(2), '单元数量与 *COUNTS 不一致');
    assert(size(mats,1)  == counts(3), '材料数量与 *COUNTS 不一致');
    assert(size(secs,1)  == counts(4), '截面数量与 *COUNTS 不一致');
    assert(size(bcs,1)   == counts(5), '边界约束数量与 *COUNTS 不一致');
    assert(size(loads,1) == counts(6), '外载荷数量与 *COUNTS 不一致');

    model.num_nodes = counts(1);
    model.num_elems = counts(2);
    model.nodes     = nodes;
    model.materials = mats;
    model.sections  = secs;
    model.elems     = elems;
    model.bcs       = bcs;
    model.loads     = loads;
end

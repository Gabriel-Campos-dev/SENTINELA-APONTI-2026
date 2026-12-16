-- =============================================================================
-- E3 - Consultas e Integração em SQL | Módulo 3 | Base GastroCore
-- Motor: DuckDB. Executar a partir da pasta deste arquivo (os caminhos são relativos):
--     python E3_executar.py        ou        duckdb < E3_consultas_integracao.sql
-- Entrada : ../dados_brutos/*.csv   |   Saída: resultados/*.csv (separador ";", UTF-8)
-- =============================================================================
-- Fontes disponíveis e como entram na integração
--   desperdicio  = pesagens da balança (RDC 216), por dia x filial x turno x tipo de descarte (março)
--   cmv          = insumos: consumo previsto (teórico) x real, por dia x filial (março)
--   filiais      = dimensão (tipo de operação, capacidade, meta de CMV)
--   proteinas    = beneficiamento de proteínas, por dia x unidade (novembro)
--   requisicoes  = requisições, transferências e compras, por unidade (novembro)
-- Limites desta base (vistos na E2): não há cardápio nem fichas técnicas nos CSVs, então
-- "pax previsto" e "preparação" não existem como colunas. Aqui o pax é o realizado
-- (refeicoes_produzidas_pax) e a preparação é lida do texto motivo_declarado.
-- Março (desperdicio, cmv) e novembro (proteinas, requisicoes) não têm dias em comum:
-- são dois blocos integrados separadamente. Chaves: id_filial (março) e unidade_codigo (novembro).
-- =============================================================================


-- =============================================================================
-- 0. CARGA
-- =============================================================================
CREATE OR REPLACE TABLE filiais     AS SELECT * FROM read_csv_auto('../dados_brutos/gastrocore_filiais_pe.csv');
CREATE OR REPLACE TABLE desperdicio AS SELECT * FROM read_csv_auto('../dados_brutos/gastrocore_desperdicio_rdc216.csv');
CREATE OR REPLACE TABLE cmv         AS SELECT * FROM read_csv_auto('../dados_brutos/gastrocore_consumo_cmv.csv');
CREATE OR REPLACE TABLE proteinas   AS SELECT * FROM read_csv_auto('../dados_brutos/gastrocore_processamento_proteinas.csv');
CREATE OR REPLACE TABLE requisicoes AS SELECT * FROM read_csv_auto('../dados_brutos/gastrocore_requisicoes_compras.csv');


-- =============================================================================
-- 1. VIEWS DE INTEGRAÇÃO
-- =============================================================================

-- 1.1 Balança no grão dia x filial x turno.
-- Problema da E2: refeicoes_produzidas_pax se repete em cada tipo de descarte do mesmo
-- dia/filial/turno. Somar a coluna direto dobraria o público (37.900 contra 18.610).
-- Solução: agrupar no grão dia x filial x turno e usar MAX(pax) (o valor é único no grão).
-- Também padroniza o turno (Almoco -> almoco) e trata temperatura 0,0 como "não aferido".
CREATE OR REPLACE VIEW vw_desp_grao AS
SELECT
    data_registro                                                        AS data,
    id_filial,
    LOWER(turno)                                                         AS turno,
    MAX(refeicoes_produzidas_pax)                                        AS pax_real,
    COUNT(DISTINCT refeicoes_produzidas_pax)                             AS qtd_pax_distintos,   -- deve ser 1
    ROUND(SUM(peso_kg), 2)                                               AS kg_descartado,
    ROUND(SUM(peso_kg) FILTER (WHERE tipo_descarte LIKE 'Sobra Limpa%'), 2)    AS kg_sobra_limpa,
    ROUND(SUM(peso_kg) FILTER (WHERE tipo_descarte LIKE 'Resto Ingesta%'), 2) AS kg_resto_ingesta,
    ROUND(SUM(peso_kg) FILTER (WHERE tipo_descarte LIKE 'Perda em Pre%'), 2)  AS kg_pre_preparo,
    ROUND(SUM(custo_estimado_reais), 2)                                  AS custo_desperdicio_reais,
    COUNT(*) FILTER (WHERE tipo_descarte LIKE 'Resto Ingesta%')          AS linhas_resto,
    MIN(temp_afericao_celsius) FILTER (WHERE temp_afericao_celsius > 0)  AS temp_min_aferida_c,
    MAX(CASE WHEN status_sanitario LIKE 'Risco Termico%' THEN 1 ELSE 0 END) AS flag_risco_termico
FROM desperdicio
GROUP BY data_registro, id_filial, LOWER(turno);

-- 1.2 Indicadores por pax no mesmo grão.
-- resto-ingesta (g/pax) = kg de resto x 1000 / pax. Fica NULL quando o turno não tem
-- pesagem de resto (3 dos 16 turnos), para não virar zero artificial.
-- Atenção: custo do resto-ingesta vem 0,00 no arquivo; o R$/pax subestima o desperdício.
CREATE OR REPLACE VIEW vw_indicadores AS
SELECT
    g.*,
    ROUND(g.kg_descartado * 1000.0 / g.pax_real, 2)                        AS desperdicio_g_por_pax,
    ROUND(g.custo_desperdicio_reais / g.pax_real, 4)                       AS desperdicio_reais_por_pax,
    CASE WHEN g.linhas_resto > 0
         THEN ROUND(g.kg_resto_ingesta * 1000.0 / g.pax_real, 2) END       AS resto_ingesta_g_por_pax
FROM vw_desp_grao g;

-- 1.3 ALVO: dia_nao_conforme no grão dia x filial x turno.
-- Regra (KPIs do schema.json): o turno é não conforme se tiver
--   (a) aferição térmica da sobra abaixo de 60 C (status "Risco Termico"), ou
--   (b) resto-ingesta acima de 35 g/pax.
-- Turno sem pesagem de resto não é avaliado em (b): conta como conforme se (a) não ocorrer.
CREATE OR REPLACE VIEW vw_alvo AS
SELECT
    i.*,
    f.codigo_unidade,
    f.nome_unidade,
    f.tipo_operacao,
    f.capacidade_refeicoes_dia,
    dayname(i.data)                                                        AS dia_semana,
    isodow(i.data)                                                         AS dia_semana_iso,
    CASE WHEN i.resto_ingesta_g_por_pax > 35 THEN 1 ELSE 0 END             AS flag_resto_acima_35,
    CASE WHEN i.flag_risco_termico = 1
           OR i.resto_ingesta_g_por_pax > 35 THEN 1 ELSE 0 END             AS dia_nao_conforme,
    CASE WHEN i.flag_risco_termico = 1 AND i.resto_ingesta_g_por_pax > 35 THEN 'termico e resto-ingesta'
         WHEN i.flag_risco_termico = 1                                     THEN 'termico'
         WHEN i.resto_ingesta_g_por_pax > 35                               THEN 'resto-ingesta'
         ELSE 'conforme' END                                               AS motivo_nao_conformidade
FROM vw_indicadores i
JOIN filiais f ON f.id_filial = i.id_filial;

-- 1.4 CMV recalculado (teórico x real) no grão dia x filial x insumo.
-- Teórico = quantidade prevista x custo unitário (equivale ao cmv_orcado_reais).
-- Real = quantidade real x custo unitário. Recalcular evita depender das colunas prontas.
CREATE OR REPLACE VIEW vw_cmv_calc AS
SELECT
    c.*,
    ROUND(c.qtd_prevista_kg * c.custo_unitario_kg, 2)                      AS cmv_teorico,
    ROUND(c.qtd_real_kg * c.custo_unitario_kg, 2)                          AS cmv_real,
    ROUND((c.qtd_real_kg - c.qtd_prevista_kg) * c.custo_unitario_kg, 2)    AS desvio_reais,
    ROUND(c.qtd_real_kg - c.qtd_prevista_kg, 2)                            AS kg_excedente,
    ROUND(c.fator_correcao_real - c.fator_correcao_teorico, 2)             AS fc_excedente
FROM cmv c;

-- 1.5 Alvo de novembro no grão dia x unidade (proteínas), com tipologia.
-- Tipologia vem do schema.json: IND-01 industrial, HOSP-02 hospitalar, ESC-03 escolar.
-- Dia não conforme = ao menos uma pesagem com status diferente de DENTRO_DA_META.
CREATE OR REPLACE VIEW vw_alvo_proteinas AS
SELECT
    data_processamento                                                     AS data,
    unidade_codigo,
    CASE WHEN unidade_codigo LIKE 'IND%'  THEN 'industrial'
         WHEN unidade_codigo LIKE 'HOSP%' THEN 'hospitalar'
         WHEN unidade_codigo LIKE 'ESC%'  THEN 'escolar'
         ELSE 'sem tipologia' END                                          AS tipologia,
    COUNT(*)                                                               AS pesagens,
    SUM(peso_bruto_kg)                                                     AS peso_bruto_kg,
    SUM(perda_total_kg)                                                    AS perda_total_kg,
    ROUND(100.0 * SUM(perda_total_kg) / SUM(peso_bruto_kg), 2)             AS perda_pct,
    MAX(CASE WHEN status_perda <> 'DENTRO_DA_META' THEN 1 ELSE 0 END)      AS dia_nao_conforme
FROM proteinas
GROUP BY data_processamento, unidade_codigo;


-- =============================================================================
-- 2. VALIDAÇÃO DA INTEGRAÇÃO
-- Pergunta: as junções preservam as linhas e os cálculos batem com os arquivos?
-- Leitura: todas as diferenças devem ser 0; "linhas_grao" deve ser 16.
-- =============================================================================
COPY (
    SELECT 'linhas desperdicio'                          AS verificacao, COUNT(*)::DOUBLE AS valor FROM desperdicio
    UNION ALL SELECT 'linhas cmv',                        COUNT(*) FROM cmv
    UNION ALL SELECT 'linhas proteinas',                  COUNT(*) FROM proteinas
    UNION ALL SELECT 'linhas requisicoes',                COUNT(*) FROM requisicoes
    UNION ALL SELECT 'linhas_grao dia x filial x turno',  COUNT(*) FROM vw_alvo
    UNION ALL SELECT 'grãos com pax distinto (esperado 0)', COUNT(*) FROM vw_desp_grao WHERE qtd_pax_distintos > 1
    UNION ALL SELECT 'desperdicio sem filial (esperado 0)', COUNT(*) FROM desperdicio d WHERE d.id_filial NOT IN (SELECT id_filial FROM filiais)
    UNION ALL SELECT 'cmv sem filial (esperado 0)',         COUNT(*) FROM cmv c WHERE c.id_filial NOT IN (SELECT id_filial FROM filiais)
    UNION ALL SELECT 'soma pax bruta (com repetição)',    SUM(refeicoes_produzidas_pax) FROM desperdicio
    UNION ALL SELECT 'soma pax no grão (correta)',        SUM(pax_real) FROM vw_desp_grao
    UNION ALL SELECT 'cmv teórico recalculado - arquivo (esperado 0)', ROUND(SUM(ABS(cmv_teorico - cmv_orcado_reais)), 2) FROM vw_cmv_calc
    UNION ALL SELECT 'cmv real recalculado - arquivo (esperado 0)',    ROUND(SUM(ABS(cmv_real - cmv_realizado_reais)), 2) FROM vw_cmv_calc
    UNION ALL SELECT 'desvio recalculado - arquivo (esperado 0)',      ROUND(SUM(ABS(desvio_reais - desvio_cmv_reais)), 2) FROM vw_cmv_calc
) TO 'resultados/q00_validacao_integracao.csv' (HEADER, DELIMITER ';');


-- =============================================================================
-- 3. CALCULAR EM SQL
-- =============================================================================

-- 3.1 CMV real x teórico e desvio (%) por filial.
-- Pergunta: quanto o CMV real passou do teórico em cada filial?
-- Lógica: soma de real e de teórico por filial; desvio % = (real - teórico) / teórico.
-- Observação: o schema define CMV % sobre faturamento, que não existe nos arquivos; aqui o
-- desvio é contra o teórico (custo previsto).
COPY (
    SELECT
        f.id_filial,
        f.nome_unidade,
        f.tipo_operacao,
        COUNT(*)                                                    AS itens,
        ROUND(SUM(c.cmv_teorico), 2)                                AS cmv_teorico,
        ROUND(SUM(c.cmv_real), 2)                                   AS cmv_real,
        ROUND(SUM(c.desvio_reais), 2)                               AS desvio_reais,
        ROUND(100.0 * SUM(c.desvio_reais) / SUM(c.cmv_teorico), 2)  AS desvio_pct
    FROM vw_cmv_calc c
    JOIN filiais f ON f.id_filial = c.id_filial
    GROUP BY f.id_filial, f.nome_unidade, f.tipo_operacao
    ORDER BY desvio_reais DESC
) TO 'resultados/q01_cmv_real_x_teorico_filial.csv' (HEADER, DELIMITER ';');

-- 3.2 CMV real x teórico por dia x filial (mesmo cálculo, grão do cruzamento com a balança).
COPY (
    SELECT
        c.data_competencia                                          AS data,
        c.id_filial,
        ROUND(SUM(c.cmv_teorico), 2)                                AS cmv_teorico,
        ROUND(SUM(c.cmv_real), 2)                                   AS cmv_real,
        ROUND(SUM(c.desvio_reais), 2)                               AS desvio_reais,
        ROUND(100.0 * SUM(c.desvio_reais) / SUM(c.cmv_teorico), 2)  AS desvio_pct
    FROM vw_cmv_calc c
    GROUP BY c.data_competencia, c.id_filial
    ORDER BY data, id_filial
) TO 'resultados/q02_cmv_real_x_teorico_dia_filial.csv' (HEADER, DELIMITER ';');

-- 3.3 Desperdício em kg e R$ por pax, por filial.
-- Pergunta: qual filial desperdiça mais por refeição servida?
-- Lógica: razão das somas (soma de kg / soma de pax), não média das razões, para pesar cada turno
-- pelo seu público. Pax vem do grão (sem repetição).
COPY (
    SELECT
        a.id_filial,
        a.nome_unidade,
        COUNT(*)                                                    AS turnos,
        SUM(a.pax_real)                                             AS pax,
        ROUND(SUM(a.kg_descartado), 1)                              AS kg_descartado,
        ROUND(SUM(a.custo_desperdicio_reais), 2)                    AS custo_reais,
        ROUND(SUM(a.kg_descartado) * 1000.0 / SUM(a.pax_real), 2)   AS desperdicio_g_por_pax,
        ROUND(SUM(a.custo_desperdicio_reais) / SUM(a.pax_real), 4)  AS desperdicio_reais_por_pax
    FROM vw_alvo a
    GROUP BY a.id_filial, a.nome_unidade
    ORDER BY desperdicio_g_por_pax DESC
) TO 'resultados/q03_desperdicio_por_pax_filial.csv' (HEADER, DELIMITER ';');

-- 3.4 Resto-ingesta em g/pax por filial e turno, contra a meta de 35 g/pax.
-- Lógica: só entram turnos com pesagem de resto (linhas_resto > 0).
COPY (
    SELECT
        a.id_filial,
        a.nome_unidade,
        a.turno,
        COUNT(*)                                                         AS turnos_com_resto,
        SUM(a.pax_real)                                                  AS pax,
        ROUND(SUM(a.kg_resto_ingesta), 1)                                AS kg_resto_ingesta,
        ROUND(SUM(a.kg_resto_ingesta) * 1000.0 / SUM(a.pax_real), 2)     AS resto_ingesta_g_por_pax,
        CASE WHEN SUM(a.kg_resto_ingesta) * 1000.0 / SUM(a.pax_real) > 35
             THEN 'acima da meta' ELSE 'dentro da meta' END              AS situacao_meta_35g
    FROM vw_alvo a
    WHERE a.linhas_resto > 0
    GROUP BY a.id_filial, a.nome_unidade, a.turno
    ORDER BY resto_ingesta_g_por_pax DESC
) TO 'resultados/q04_resto_ingesta_g_por_pax.csv' (HEADER, DELIMITER ';');


-- =============================================================================
-- 4. ALVO E BIVARIADAS
-- =============================================================================

-- 4.1 Visão dia x filial x turno com o alvo dia_nao_conforme (CASE WHEN em vw_alvo).
-- Esta é a base exportada para Python e Power BI (ver seção 6).
COPY (
    SELECT data, dia_semana, id_filial, nome_unidade, tipo_operacao, turno, pax_real,
           kg_descartado, kg_sobra_limpa, kg_resto_ingesta, kg_pre_preparo,
           desperdicio_g_por_pax, resto_ingesta_g_por_pax,
           flag_risco_termico, flag_resto_acima_35, dia_nao_conforme, motivo_nao_conformidade
    FROM vw_alvo
    ORDER BY data, id_filial, turno
) TO 'resultados/q05_alvo_dia_filial_turno.csv' (HEADER, DELIMITER ';');

-- 4.2 Bivariadas: tipologia, turno e dia da semana x alvo (março).
-- Pergunta: onde a taxa de não conformidade é maior?
-- Tipologia aqui = tipo_operacao da dimensão de filiais (o arquivo de balança não tem
-- industrial/hospitalar/escolar). Amostra de 16 turnos: leitura exploratória.
COPY (
    SELECT 'tipologia (tipo_operacao)' AS dimensao, tipo_operacao AS categoria,
           COUNT(*) AS turnos, SUM(dia_nao_conforme) AS nao_conformes,
           ROUND(100.0 * SUM(dia_nao_conforme) / COUNT(*), 1) AS taxa_nao_conforme_pct
    FROM vw_alvo GROUP BY tipo_operacao
    UNION ALL
    SELECT 'turno', turno, COUNT(*), SUM(dia_nao_conforme),
           ROUND(100.0 * SUM(dia_nao_conforme) / COUNT(*), 1)
    FROM vw_alvo GROUP BY turno
    UNION ALL
    SELECT 'dia da semana', dia_semana, COUNT(*), SUM(dia_nao_conforme),
           ROUND(100.0 * SUM(dia_nao_conforme) / COUNT(*), 1)
    FROM vw_alvo GROUP BY dia_semana
    ORDER BY dimensao, taxa_nao_conforme_pct DESC
) TO 'resultados/q06_bivariadas_alvo.csv' (HEADER, DELIMITER ';');

-- 4.3 Tipologia (industrial, hospitalar, escolar) x alvo de proteínas (novembro).
-- Mesma pergunta da E2, agora em SQL. Resultado esperado: industrial 5/7, hospitalar 2/5, escolar 1/4.
COPY (
    SELECT tipologia,
           COUNT(*)                                             AS dias_unidade,
           SUM(dia_nao_conforme)                                AS dias_nao_conformes,
           ROUND(100.0 * SUM(dia_nao_conforme) / COUNT(*), 1)   AS taxa_nao_conforme_pct,
           ROUND(100.0 * SUM(perda_total_kg) / SUM(peso_bruto_kg), 1) AS perda_pct_do_bruto
    FROM vw_alvo_proteinas
    GROUP BY tipologia
    ORDER BY taxa_nao_conforme_pct DESC
) TO 'resultados/q07_tipologia_x_alvo_proteinas.csv' (HEADER, DELIMITER ';');

-- 4.4 Categoria de insumo x perda em R$ (março).
-- Perda em R$ = (qtd real - qtd prevista) x custo unitário, isto é, o desvio do CMV.
-- fc_medio_excedente = quanto o fator de correção real passou do teórico.
COPY (
    SELECT
        categoria_insumo,
        COUNT(*)                                                    AS itens,
        ROUND(SUM(cmv_teorico), 2)                                  AS cmv_teorico,
        ROUND(SUM(cmv_real), 2)                                     AS cmv_real,
        ROUND(SUM(desvio_reais), 2)                                 AS perda_reais,
        ROUND(100.0 * SUM(desvio_reais) / SUM(cmv_teorico), 2)      AS desvio_pct,
        ROUND(SUM(kg_excedente), 1)                                 AS kg_excedente,
        ROUND(AVG(fc_excedente), 3)                                 AS fc_medio_excedente,
        ROUND(100.0 * SUM(desvio_reais) / SUM(SUM(desvio_reais)) OVER (), 1) AS pct_da_perda_total
    FROM vw_cmv_calc
    GROUP BY categoria_insumo
    ORDER BY perda_reais DESC
) TO 'resultados/q08_categoria_insumo_x_perda_reais.csv' (HEADER, DELIMITER ';');


-- =============================================================================
-- 5. RANKINGS
-- =============================================================================

-- 5.1 Insumos críticos (CMV): ranking por desvio em R$ com acumulado (Pareto).
-- Pergunta: quais insumos concentram a perda? Insumo repetido em filiais é somado.
COPY (
    WITH por_insumo AS (
        SELECT nome_insumo,
               MAX(classificacao_abc)                       AS curva_abc,
               ROUND(SUM(cmv_teorico), 2)                   AS cmv_teorico,
               ROUND(SUM(cmv_real), 2)                      AS cmv_real,
               ROUND(SUM(desvio_reais), 2)                  AS desvio_reais,
               ROUND(100.0 * SUM(desvio_reais) / SUM(cmv_teorico), 2) AS desvio_pct
        FROM vw_cmv_calc
        GROUP BY nome_insumo
    )
    SELECT RANK() OVER (ORDER BY desvio_reais DESC)             AS posicao,
           nome_insumo, curva_abc, cmv_teorico, cmv_real, desvio_reais, desvio_pct,
           ROUND(100.0 * SUM(desvio_reais) OVER (ORDER BY desvio_reais DESC)
                 / SUM(desvio_reais) OVER (), 1)                AS acumulado_pct
    FROM por_insumo
    ORDER BY posicao
) TO 'resultados/q09_ranking_insumos_criticos_cmv.csv' (HEADER, DELIMITER ';');

-- 5.2 Insumos críticos (proteínas, novembro): ranking por kg perdido acima do limite.
-- kg_acima_limite = (perda % - limite %) x peso bruto, só quando positivo.
COPY (
    SELECT
        RANK() OVER (ORDER BY GREATEST(0, (perda_pct - limite_perda_pct) / 100.0 * peso_bruto_kg) DESC) AS posicao,
        data_processamento AS data, unidade_codigo, nome_proteina, status_perda,
        peso_bruto_kg, perda_total_kg, perda_pct, limite_perda_pct, fator_correcao_real,
        ROUND(GREATEST(0, (perda_pct - limite_perda_pct) / 100.0 * peso_bruto_kg), 2) AS kg_acima_limite
    FROM proteinas
    ORDER BY posicao, data
) TO 'resultados/q10_ranking_proteinas_criticas.csv' (HEADER, DELIMITER ';');

-- 5.3 Preparações com maior sobra limpa (kg e R$).
-- Não há tabela de preparações; a preparação é o texto de motivo_declarado.
-- Lógica: pesagens de "Sobra Limpa", ranking por kg, com g/pax do turno.
COPY (
    SELECT
        RANK() OVER (ORDER BY d.peso_kg DESC)                       AS posicao,
        d.data_registro                                             AS data,
        f.nome_unidade,
        LOWER(d.turno)                                              AS turno,
        d.motivo_declarado                                          AS preparacao_motivo,
        d.peso_kg                                                   AS kg_sobra_limpa,
        d.custo_estimado_reais                                      AS custo_reais,
        ROUND(d.peso_kg * 1000.0 / d.refeicoes_produzidas_pax, 2)   AS sobra_g_por_pax
    FROM desperdicio d
    JOIN filiais f ON f.id_filial = d.id_filial
    WHERE d.tipo_descarte LIKE 'Sobra Limpa%'
    ORDER BY posicao, data
) TO 'resultados/q11_ranking_sobra_limpa.csv' (HEADER, DELIMITER ';');


-- =============================================================================
-- 6. INTEGRAÇÃO ENTRE FONTES
-- =============================================================================

-- 6.1 Proteínas x requisições (novembro): o que foi processado, o que foi pedido e o que está pendente.
-- Chave: unidade_codigo + nome do item (texto igual nos dois arquivos).
-- Cada lado é agregado antes do FULL JOIN para não multiplicar linhas.
COPY (
    WITH proc AS (
        SELECT unidade_codigo, nome_proteina AS item,
               SUM(peso_bruto_kg) AS bruto_processado_kg, SUM(perda_total_kg) AS perda_kg,
               ROUND(100.0 * SUM(perda_total_kg) / SUM(peso_bruto_kg), 1) AS perda_pct
        FROM proteinas GROUP BY 1, 2
    ),
    req AS (
        SELECT unidade_codigo, nome_item AS item,
               SUM(qtd_solicitada) AS solicitado_kg, SUM(qtd_entregue) AS entregue_kg,
               SUM(qtd_pendente) AS pendente_kg,
               ROUND(SUM(qtd_pendente * valor_unit_estimado), 2) AS pendente_reais
        FROM requisicoes
        WHERE categoria_item = 'PROTEINAS' AND unidade_medida = 'KG'
        GROUP BY 1, 2
    )
    SELECT COALESCE(p.unidade_codigo, r.unidade_codigo) AS unidade_codigo,
           COALESCE(p.item, r.item)                     AS item,
           p.bruto_processado_kg, p.perda_kg, p.perda_pct,
           r.solicitado_kg, r.entregue_kg, r.pendente_kg, r.pendente_reais,
           CASE WHEN p.item IS NULL THEN 'só em requisições'
                WHEN r.item IS NULL THEN 'só em processamento'
                ELSE 'nos dois' END                     AS presenca
    FROM proc p
    FULL OUTER JOIN req r ON r.unidade_codigo = p.unidade_codigo AND r.item = p.item
    ORDER BY r.pendente_reais DESC NULLS LAST, unidade_codigo, item
) TO 'resultados/q12_integracao_proteinas_requisicoes.csv' (HEADER, DELIMITER ';');


-- =============================================================================
-- 7. EXPORTAÇÃO PARA PYTHON E POWER BI
-- =============================================================================

-- 7.1 Visão dia x filial x turno (balança + alvo + dimensão + CMV do dia).
-- As colunas cmv_* estão no grão dia x filial (o CMV não tem turno); repetem nos turnos do
-- mesmo dia e não devem ser somadas entre turnos. pct_capacidade_dia usa o pax do dia todo.
-- Python: pd.read_csv('resultados/export_dia_filial_turno.csv', sep=';')
-- Power BI: Obter dados > Texto/CSV, delimitador ponto e vírgula, origem UTF-8.
COPY (
    SELECT
        a.data, a.dia_semana, a.dia_semana_iso,
        a.id_filial, a.codigo_unidade, a.nome_unidade, a.tipo_operacao, a.turno,
        a.pax_real,
        a.capacidade_refeicoes_dia,
        ROUND(100.0 * SUM(a.pax_real) OVER (PARTITION BY a.data, a.id_filial)
              / a.capacidade_refeicoes_dia, 1)                       AS pct_capacidade_dia,
        a.kg_descartado, a.kg_sobra_limpa, a.kg_resto_ingesta, a.kg_pre_preparo,
        a.custo_desperdicio_reais,
        a.desperdicio_g_por_pax, a.desperdicio_reais_por_pax, a.resto_ingesta_g_por_pax,
        a.temp_min_aferida_c,
        a.flag_risco_termico, a.flag_resto_acima_35, a.dia_nao_conforme, a.motivo_nao_conformidade,
        m.cmv_teorico                                                AS cmv_teorico_dia_filial,
        m.cmv_real                                                   AS cmv_real_dia_filial,
        m.desvio_pct                                                 AS cmv_desvio_pct_dia_filial
    FROM vw_alvo a
    LEFT JOIN (
        SELECT data_competencia AS data, id_filial,
               ROUND(SUM(cmv_teorico), 2) AS cmv_teorico,
               ROUND(SUM(cmv_real), 2)    AS cmv_real,
               ROUND(100.0 * SUM(desvio_reais) / SUM(cmv_teorico), 2) AS desvio_pct
        FROM vw_cmv_calc GROUP BY 1, 2
    ) m ON m.data = a.data AND m.id_filial = a.id_filial
    ORDER BY a.data, a.id_filial, a.turno
) TO 'resultados/export_dia_filial_turno.csv' (HEADER, DELIMITER ';');

-- 7.2 Visão dia x unidade de novembro (proteínas e tipologia), para o mesmo uso.
COPY (
    SELECT * FROM vw_alvo_proteinas ORDER BY data, unidade_codigo
) TO 'resultados/export_dia_unidade_proteinas.csv' (HEADER, DELIMITER ';');

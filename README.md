# SENTINELA-APONTI-2026 - Prato Certo

Projeto Integrador de Análise de Dados baseado no desafio do CESIC (GastroCore ERP), período de 01/12 a 14/12/2026.

## Problema

Onde nasce o desperdício? Quais padrões de consumo, cardápios e tipologias de cozinha mais geram distorção no CMV e descarte excessivo.

Variável-alvo: `dia_nao_conforme`, no grão dia x filial x turno. Vale 1 quando o resto-ingesta passa de 35 g por pax ou o desvio de CMV passa de 10%; caso contrário, 0.

Metas da empresa: margem bruta operacional acima de 25%, resto-ingesta abaixo de 35 g por comensal, desvio de CMV de até 10% sobre o teto orçado.

## Estrutura

| Pasta | Conteúdo | Entrega |
|---|---|---|
| dados_brutos/ | CSVs originais do CESIC, nunca editados | fonte |
| sql/ | E3_consultas_prato_certo.sql | E3 |
| dados_tratados/ | base_analitica.csv, base_modelavel.csv | E4 |
| notebooks/ | E4_preparacao.ipynb, E5_eda.ipynb | E4, E5 |
| dashboards/ | E6_prato_certo.pbix | E6 |
| relatorios/ | E1_compreensao_negocio.pdf, E2_exploracao.xlsx | E1, E2 |

Os arquivos levam o código da entrega no início do nome.

## Entregas

| Entrega | Prazo | Produto | Peso |
|---|---|---|---|
| E1 Negócio | 01/12 | Documento de compreensão do negócio | 10% |
| E2 Excel | 02/12 | Planilha exploratória e aba de problemas de qualidade | 10% |
| E3 SQL | 04/12 | Consultas .sql comentadas e CSVs exportados | 15% |
| E4 Python | 09/12 | Bases analítica e modelável, dicionário e README | 25% |
| E5 EDA | 11/12 | Relatório de EDA com gráficos comentados | 20% |
| E6 Power BI | 14/12 | .pbix, medidas DAX e apresentação de 5 minutos | 20% |

## Dados

Cinco CSVs sintéticos do portal do CESIC: gastrocore_desperdicio_rdc, gastrocore_consumo_cmv, gastrocore_filiais_pe, gastrocore_processamento_p e gastrocore_requisicoes_com. Também há schema.sql (v0.4.0) e gastrocore_schema.json (v2.1.0).

## Decisões de tratamento

Registradas na E4, uma por linha, com a regra aplicada e o motivo.

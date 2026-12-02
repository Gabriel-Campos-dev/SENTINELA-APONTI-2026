# Prato Certo

Projeto Integrador de Análise de Dados baseado no desafio do CESIC para o GastroCore ERP.

O projeto diagnostica onde nasce o desperdício de alimentos e a distorção de CMV em cozinhas de alimentação coletiva, usando SQL, Python, Excel e Power BI, seguindo as etapas do CRISP-DM.

## 1. Contexto

Em cozinhas corporativas, hospitalares e escolares, o controle do CMV e do desperdício costuma ser feito com registros fragmentados. A balança registra o descarte e o sistema controla o estoque, mas não existe um diagnóstico que cruze o volume de comensais atendidos, a tipologia da operação e o comportamento dos ingredientes, como fatores de correção e validades.

Hoje o acompanhamento depende de relatórios pontuais do ERP e de conferências das nutricionistas, sem cruzamento multivariado nem dashboards integrados. A situação foi percebida há cerca de seis meses, durante a expansão das operações piloto do GastroCore em cozinhas parceiras.

Objetivo geral: estruturar um pipeline analítico e um dashboard executivo capazes de diagnosticar gargalos de CMV, identificar anomalias de desperdício conforme a RDC 216 e orientar decisões operacionais de compras e cardápios.

## 2. Problema e perguntas de análise

Pergunta principal: quais padrões de consumo, cardápios e tipologias de cozinha mais geram distorções no CMV e descarte excessivo de alimentos, separando sobra limpa de resto-ingesta.

Perguntas secundárias:

- Qual a correlação entre a variação imprevista de comensais e o aumento da sobra limpa em cubas térmicas.
- Quais categorias de insumos, como carnes, hortifrúti e laticínios, acumulam as maiores perdas financeiras no pré-preparo.
- Existe padrão de sazonalidade ou de dia da semana com picos de não conformidade de resto-ingesta nos pratos.

Decisões que os resultados devem apoiar: revisão de fatores de correção em fichas técnicas com alta perda, renegociação de preços de insumos críticos, ajuste do volume diário de preparo para evitar sobra em cubas e padronização das metas contratuais de CMV por filial.

Públicos dos resultados: diretoria do CESIC, gerentes de filiais, nutricionistas responsáveis técnicas, equipe de compras e equipe técnica.

## 3. Variável-alvo e metas

A variável-alvo é `dia_nao_conforme`, no grão dia, filial e turno.

```
dia_nao_conforme = 1  se resto_ingesta > 35 g por pax  ou  desvio_cmv > 10%
dia_nao_conforme = 0  caso contrário
```

| Indicador | Meta | Papel |
|---|---|---|
| Margem bruta operacional | acima de 25% | indicador de resultado |
| Resto-ingesta por comensal | abaixo de 35 g | entra na regra do alvo |
| Desvio de CMV sobre o teto orçado | até 10% | entra na regra do alvo |

Indicadores prioritários: CMV por comensal, taxa de desperdício em kg e R$, custo de insumos críticos, margem bruta operacional e filtro por filial, separando industrial, hospitalar e escolar.

A meta do CESIC de 35 g por comensal é a regra do alvo. Percentuais de resto-ingesta citados em materiais antigos servem apenas como indicador complementar.

## 4. Dados

Os dados vêm do portal do CESIC e são sintéticos, referentes aos últimos seis meses de operação, com atualização diária no cenário real. Não contêm informações pessoais e não há restrição de LGPD.

| Arquivo | Conteúdo |
|---|---|
| gastrocore_desperdicio_rdc.csv | 30 pesagens sintéticas de sobra limpa, resto-ingesta e temperatura |
| gastrocore_consumo_cmv.csv | 20 registros de consumo previsto e real, curva ABC e fator de correção |
| gastrocore_filiais_pe.csv | 5 unidades de referência em Pernambuco com metas de CMV e comensais |
| gastrocore_processamento_p...csv | 18 lotes sintéticos de açougue com peso bruto, degelo, aparas, rejeito, perda percentual e fator de correção real |
| gastrocore_requisicoes_com...csv | 18 movimentações sintéticas de requisição de estoque, transferência e compra estimada |
| schema.sql | Esquema PostgreSQL v0.4.0 com 15 tabelas |
| gastrocore_schema.json | Esquema JSON v2.1.0 que unifica as tabelas e os CSVs |

Os arquivos originais ficam em `dados_brutos/` e nunca são editados. Todo tratamento acontece em cópias, nos notebooks e consultas.

Manifestos de transporte térmico só entram se ajudarem a explicar sobra ou perda e não são obrigatórios.

## 5. Fluxo de trabalho e entregas

```
E1 Negócio -> E2 Excel -> E3 SQL -> E4 Python -> E5 EDA -> E6 Power BI
```

As saídas se encadeiam: a visão agregada do SQL entra na preparação em Python, a base analítica da E4 sustenta a EDA e o dashboard, e a base modelável fica pronta para o Módulo 7.

| Entrega | Produto | Peso |
|---|---|---|
| E1 Compreensão do negócio | Documento de 1 a 2 páginas com problema, perguntas, metas, indicadores, alvo, público e hipóteses | 10% |
| E2 Exploração em Excel | Planilha com tabelas dinâmicas, gráficos simples e aba Problemas de qualidade | 10% |
| E3 Consultas em SQL | Arquivo .sql comentado e resultados exportados em CSV | 15% |
| E4 Preparação em Python | Notebook, base analítica, base modelável, dicionário de dados e README das decisões | 25% |
| E5 Análise exploratória | Relatório de EDA com gráficos comentados, hipóteses confirmadas ou descartadas e limitações | 20% |
| E6 Dashboard em Power BI | Arquivo .pbix, medidas DAX documentadas e apresentação de até 5 minutos | 20% |

### E1 a E3

Na E1 o problema é formalizado antes de abrir os dados. Na E2 os cinco arquivos são abertos em Excel sem tratamento, para mapear colunas, tipos e chaves, montar tabelas dinâmicas, fazer a primeira leitura do alvo por tipologia e registrar problemas de qualidade. Na E3 os CSVs são carregados em DuckDB ou SQLite e cruzados para calcular CMV real e teórico, desvio percentual, desperdício em kg e R$ por comensal e resto-ingesta em g por comensal. O alvo é criado com `CASE WHEN`.

### E4

Inspecionar dimensões, tipos, nulos e duplicados. Padronizar categorias de insumo, filiais e unidades de medida. Tratar pesagens com valores negativos, zero com muitos comensais ou acima do produzido. Derivar variáveis de calendário, turno, tipologia, sobra limpa, resto-ingesta, CMV por comensal, desvios, margem, erro de previsão de comensais e o alvo. Gerar duas bases:

- Base analítica, completa, usada na EDA e no dashboard.
- Base modelável, sem resto-ingesta, desvio de CMV e custo do desperdício, para evitar vazamento do alvo no Módulo 7.

### E5

Indicadores gerais contra as metas, comparações por tipologia, turno e semana, percentual de dias não conformes por tipologia, turno, dia da semana, preparação e faixa de erro de comensais, correlação entre variação de comensais e sobra limpa, perdas no pré-preparo e anomalias, com cuidado em subgrupos pequenos.

### E6

Modelo estrela com dimensões data, filial, turno e preparação, e fatos de produção, consumo e desperdício. Segmentadores obrigatórios por filial, tipologia e período.

| Página | Tema | Conteúdo |
|---|---|---|
| 1 | Visão geral | Cartões de KPI e metas |
| 2 | CMV e margem | Análise por filial |
| 3 | Desperdício | Sobra limpa e resto-ingesta |
| 4 | Comensais | Previsto e real |
| 5 | Insumos críticos | Custo e perdas |
| 6 | Não conformes | Dias e anomalias |

Três a cinco números do dashboard são conferidos contra o SQL ou o notebook.

## 6. Estrutura do repositório

```
dados_brutos/      CSVs originais do CESIC, nunca editados
sql/               E3_consultas_prato_certo.sql
dados_tratados/    base_analitica.csv, base_modelavel.csv
notebooks/         E4_preparacao.ipynb, E5_eda.ipynb
dashboards/        E6_prato_certo.pbix
relatorios/        E1_compreensao_negocio.pdf, E2_exploracao.xlsx
README.md
```

Cada arquivo leva o código da entrega no início do nome.

## 7. Como reproduzir

Requisitos: Python 3.10 ou superior, Jupyter, DuckDB ou SQLite, Power BI Desktop e Excel.

```
git clone https://github.com/Gabriel-Campos-dev/SENTINELA-APONTI-2026.git
cd SENTINELA-APONTI-2026
python -m venv .venv
.venv\Scripts\activate
pip install pandas polars seaborn matplotlib duckdb jupyter
```

Ordem de execução:

1. Colocar os CSVs do portal em `dados_brutos/`.
2. Executar `sql/E3_consultas_prato_certo.sql` em DuckDB ou SQLite. Os resultados são exportados para `dados_tratados/`.
3. Rodar `notebooks/E4_preparacao.ipynb` para gerar `base_analitica.csv` e `base_modelavel.csv`.
4. Rodar `notebooks/E5_eda.ipynb`.
5. Abrir `dashboards/E6_prato_certo.pbix` no Power BI Desktop e apontar a fonte para `dados_tratados/base_analitica.csv`.

## 8. Convenções do repositório

- Nomes de arquivo com o código da entrega no início, sem espaços e sem acentos.
- Commits curtos no imperativo, por exemplo `Adiciona consultas de CMV da E3`.
- Uma branch por entrega, como `e3-sql`, integrada na principal por pull request.
- Dados brutos não são alterados. Qualquer correção é feita em código e registrada na seção 9.
- Notebooks são salvos com as saídas e executados do início ao fim antes do commit.

## 9. Qualidade dos dados e decisões de tratamento

Problemas conhecidos de origem: categorias não padronizadas e inconsistências entre fontes. A E2 deve listar, na aba Problemas de qualidade, categorias com nomes diferentes, unidades misturadas e datas ou filiais com grafias distintas.

Cada decisão tomada na E4 é registrada abaixo, com a regra aplicada e o motivo.

| Fonte | Problema | Decisão | Motivo |
|---|---|---|---|
| a preencher na E4 | | | |

## 10. Glossário

| Termo | Significado |
|---|---|
| CMV | Custo da mercadoria vendida |
| Pax | Comensais atendidos |
| Fator de correção | Relação entre o peso bruto do insumo e o peso utilizável depois do pré-preparo |
| Sobra limpa | Alimento preparado que não foi distribuído |
| Resto-ingesta | Alimento servido e devolvido no prato |
| Tipologia | Tipo de operação: industrial, hospitalar ou escolar |
| RDC 216 | Resolução da Anvisa sobre boas práticas em serviços de alimentação |
| Grão | Nível de detalhe de uma linha da tabela, aqui dia, filial e turno |
| Hot box | Caixa térmica de transporte das refeições |

## 11. Riscos e cuidados

- A RDC 216 trata de boas práticas sanitárias e não traz fórmulas de sobra limpa ou resto-ingesta. Devem ser usadas as fórmulas da literatura de nutrição, com a fonte citada.
- E3 e E4 dependem de uma chave comum entre cardápio, ficha técnica, insumos e balança. Dúvidas de regra de negócio vão ao CESIC.
- Padrões encontrados indicam associação, não causa.
- Subgrupos pequenos podem gerar anomalias sem significado estatístico.

## 12. Próximos passos

A base modelável da E4 alimenta o Módulo 7, com árvore de decisão e regras de associação avaliadas por lift e cobertura.

## 13. Equipe e organização

Tarefas acompanhadas em quadro no Trello, com uma lista por estágio e um cartão por entrega.

Integrantes: a preencher.

## Fonte dos dados

Dados sintéticos fornecidos pelo CESIC para fins didáticos. A documentação completa de requisitos do GastroCore ERP é usada apenas como anexo.

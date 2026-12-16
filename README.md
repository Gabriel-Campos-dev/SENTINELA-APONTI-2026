# Prato Certo: diagnóstico de desperdício e CMV no GastroCore ERP

Projeto Integrador APONTI, Trilha 3 (Engenharia de Dados e BI), Grupo Sentinela. Baseado no desafio de análise de dados do CESIC para o GastroCore ERP.

O projeto investiga onde nasce o desperdício de alimentos e a distorção de CMV em cozinhas de alimentação coletiva, com Excel, SQL, Python e Power BI, seguindo as etapas do CRISP-DM.

## 1. Contexto e problema

Em cozinhas industriais, hospitalares e escolares, o controle do CMV e do desperdício é fragmentado. A balança registra o descarte e o ERP controla o estoque, mas nenhuma análise cruza comensais atendidos, tipologia da operação e comportamento dos insumos, como fatores de correção.

Pergunta principal: quais padrões de consumo, cardápios e tipologias de cozinha mais geram distorção no CMV e descarte excessivo, separando sobra limpa de resto-ingesta.

Perguntas secundárias:

- Qual a relação entre a variação de comensais e o excesso de sobra limpa.
- Quais categorias de insumo acumulam as maiores perdas no pré-preparo.
- Existe padrão de dia da semana, turno ou tipologia nos picos de não conformidade.

Decisões que o resultado apoia: revisão de fatores de correção, renegociação de insumos críticos, ajuste do volume de preparo e padronização das metas de CMV por filial.

## 2. Dados

Cinco CSVs sintéticos do portal do CESIC, em `dados_brutos/`. Eles formam dois blocos que não têm nenhuma data em comum e não se ligam entre si.

| Bloco | Arquivo | Linhas | Conteúdo |
|---|---|---|---|
| Março | gastrocore_desperdicio_rdc216.csv | 30 | Pesagens de sobra limpa, resto-ingesta e perda no pré-preparo, com pax e temperatura |
| Março | gastrocore_consumo_cmv.csv | 20 | Consumo previsto e real por insumo, CMV orçado e realizado, curva ABC, fator de correção |
| Março | gastrocore_filiais_pe.csv | 5 | Cadastro de filiais com tipo de operação, capacidade e meta de CMV |
| Novembro | gastrocore_processamento_proteinas.csv | 18 | Lotes de proteína com peso bruto, aparas, rejeito, perda e fator de correção |
| Novembro | gastrocore_requisicoes_compras.csv | 18 | Requisições, transferências e compras por unidade |

O bloco de março cobre 4 dias e usa `id_filial` (1 a 5). O de novembro cobre 11 dias com pesagem e usa `unidade_codigo` (IND-01, HOSP-02, ESC-03). Não existe tabela de equivalência entre os dois códigos. A filial 5 não tem registros.

O formulário do desafio prevê de 1.001 a 10.000 registros. Os arquivos recebidos têm de 5 a 30 linhas cada, então os resultados são leituras de amostra, não taxas estáveis.

Os originais em `dados_brutos/` nunca são editados.

## 3. Variável-alvo

`dia_nao_conforme`, binária, no grão dia x filial x turno em março e dia x unidade em novembro.

| Base | Grão | Vale 1 quando |
|---|---|---|
| Março | dia x filial x turno | A sobra limpa está abaixo de 60 °C ou o resto-ingesta passa de 35 g por pax |
| Novembro | dia x unidade | Há ao menos uma pesagem de proteína acima do limite de perda da própria proteína |

Divergência em relação à E1: a E1 propôs a regra do roteiro, resto-ingesta acima de 35 g por pax ou desvio de CMV acima de 10%. A partir da E3 foi adotada a regra do schema do GastroCore, que troca o desvio de CMV pela temperatura da sobra limpa. O desvio de CMV segue como indicador na E5 e no dashboard. O CMV só existe por dia, filial e insumo, sem turno, e cobre parte dos insumos de cada dia.

Metas usadas: 35 g por pax de resto-ingesta (vem do schema), 25% e 10%. Na E1, 25% é a margem bruta e 10% o desvio de CMV. Como não há faturamento nos arquivos, a margem bruta não é calculável, e a E5 leu o 25% como meta de perda de proteína, registrando isso como premissa a confirmar.

## 4. Estrutura do repositório

```
dados_brutos/      CSVs originais do CESIC
sql/               E3_consultas_integracao.sql, E3_executar.py e resultados/
dados_tratados/    bases analíticas e modelináveis, tabelas limpas e dicionário (E4)
notebooks/         E4_preparacao_dados_gastrocore.ipynb, E5_Analise_Exploratoria_GastroCore.ipynb
dashboards/        README do dashboard Power BI e o arquivo .pbix
relatorios/        documentos de cada entrega
logs/              decisoes_tratamento_modulo4.md
.vscode/           configuração para executar os notebooks a partir da raiz
```

Conteúdo de `relatorios/`:

| Arquivo | Entrega |
|---|---|
| E1_compreensao_negocio.pdf | E1, documento de 2 páginas |
| E1_documentacao_detalhada.pdf e .md | E1, versão detalhada com hipóteses e viabilidade de teste |
| E2_Exploracao_Inicial_GastroCore.xlsx | E2, planilha exploratória |
| E4_README_preparacao.md | E4, resumo, arquivos gerados e decisões |
| E5_Relatorio_Analitico_EDA_GastroCore.docx | E5, relatório de EDA |

## 5. Entregas

### E1 Compreensão do negócio

Problema, perguntas, decisores, metas, indicadores, alvo e cinco hipóteses. A versão detalhada indica quais hipóteses os arquivos permitem testar.

### E2 Exploração em Excel

`relatorios/E2_Exploracao_Inicial_GastroCore.xlsx` tem Leia-me, mapa dos dados, tabelas dinâmicas, gráficos, leitura do alvo e a aba Problemas de qualidade, com os problemas numerados de Q01 a Q29. Os cinco CSVs entram em abas de dados.

### E3 Consultas em SQL

`sql/E3_consultas_integracao.sql`, em DuckDB, integra as fontes em dois blocos e cria o alvo. Os resultados ficam em `sql/resultados/`.

| Consulta | Conteúdo |
|---|---|
| q00 | Validação da integração |
| q01, q02 | CMV real contra teórico por filial e por dia |
| q03, q04 | Desperdício por pax e resto-ingesta em g por pax |
| q05 | Alvo por dia, filial e turno |
| q06, q07 | Bivariadas do alvo e tipologia contra alvo em proteínas |
| q08 | Perda em reais por categoria de insumo |
| q09, q10, q11 | Rankings de insumos críticos, proteínas críticas e sobra limpa |
| q12 | Integração de proteínas com requisições |
| export_dia_filial_turno, export_dia_unidade_proteinas | Visões consumidas pelo Python |

### E4 Preparação em Python

`notebooks/E4_preparacao_dados_gastrocore.ipynb` inspeciona, padroniza, trata pesagens, deriva variáveis e gera as bases em `dados_tratados/`, em CSV com separador `;`, decimal `.` e UTF-8.

| Arquivo | Conteúdo |
|---|---|
| base_analitica_gastrocore_mar2026.csv | Março, dia x filial x turno, 16 linhas e 60 colunas, para EDA e dashboard |
| base_modelavel_gastrocore_mar2026.csv | Março sem vazamento do alvo, 16 linhas e 13 colunas, para o Módulo 7 |
| base_analitica_proteinas_nov2026.csv | Novembro, dia x unidade, 16 linhas e 37 colunas |
| base_modelavel_proteinas_nov2026.csv | Novembro sem vazamento do alvo, 16 linhas e 19 colunas |
| limpo_*.csv | Cinco tabelas limpas, uma por fonte, no grão original |
| dicionario_variaveis_modulo4.csv | 89 variáveis com descrição, fórmula, papel e presença em cada base |

Cada decisão de tratamento está em `logs/decisoes_tratamento_modulo4.md`, de D01 a D35. As bases modeláveis não têm resto-ingesta, temperatura, desvio e custo de CMV, custo do desperdício, margens, `erro_pax` e, em novembro, perda, fator de correção, apara, rejeito e status. O notebook falha se uma dessas colunas aparecer.

### E5 Análise exploratória

`notebooks/E5_Analise_Exploratoria_GastroCore.ipynb` e `relatorios/E5_Relatorio_Analitico_EDA_GastroCore.docx` respondem às perguntas do desafio. Resultados principais:

- Das 32 unidades de análise, 13 (40,6%) são não conformes: 5 de 16 turnos em março e 8 de 16 dias x unidade em novembro.
- As médias estão dentro das metas, mas as proporções não: 44,4% das pesagens de proteína passam do limite da própria proteína, 38,5% dos turnos com resto-ingesta passam de 35 g por pax e 35% dos insumos desviam mais de 10% no CMV.
- A Cozinha Satélite Suape concentra 4 dos 5 turnos não conformes de março, a tipologia industrial tem 5 dos 8 dias não conformes de novembro e a proteína congelada responde por 6 das 8 pesagens acima do limite.
- Com 16 linhas por base, esses resultados são pistas a validar.

### E6 Dashboard em Power BI

Documentação em `dashboards/README.md`: três páginas (Executivo CMV, Qualidade RDC 216, Proteínas e Compras), modelo estrela com dimensão unificada de unidades, scripts Power Query e medidas DAX. O arquivo `.pbix` e o tema JSON ficam nesta pasta.

## 6. Como executar

Requisitos: Python 3.10 ou superior, Power BI Desktop e Excel.

```
git clone https://github.com/Gabriel-Campos-dev/SENTINELA-APONTI-2026.git
cd SENTINELA-APONTI-2026
python -m venv .venv
.venv\Scripts\activate
pip install pandas numpy matplotlib duckdb jupyter
```

E3: executar a partir da pasta `sql/`, porque os caminhos são relativos.

```
cd sql
python E3_executar.py
cd ..
```

E4 e E5: os notebooks esperam a raiz do repositório como diretório de trabalho. No VS Code, abra a pasta do repositório e use o ajuste já incluído em `.vscode/settings.json` (`jupyter.notebookFileRoot`). Em outro ambiente, acrescente `%cd ..` na primeira célula.

Atenção: o notebook E4 grava um `README.md` na raiz ao final. Para não sobrescrever este arquivo, altere `ARQUIVO_README` na célula de geração para `relatorios/E4_README_preparacao.md` antes de reexecutá-lo.

Para importar os CSVs de `dados_tratados/` no Power BI, escolha UTF-8 e, em Transformar dados, use configuração regional Inglês (Estados Unidos) nas colunas decimais.

## 7. Convenções

- Arquivos de entrega com o código da entrega no início do nome, exceto os gerados pelos notebooks.
- Commits curtos no imperativo, por exemplo `Adiciona consultas de CMV da E3`.
- Uma branch por entrega, integrada por pull request revisado por outra pessoa.
- Dados brutos não são alterados. Toda correção é feita em código e registrada em `logs/`.
- Notebooks salvos com as saídas e executados do início ao fim antes do commit.

## 8. Limitações

- Amostra de 5 a 30 linhas por arquivo e janela de 4 dias em março e 11 em novembro. Não há base para conclusões de sazonalidade.
- Sem de-para entre `id_filial` e os códigos IND, HOSP e ESC, os blocos de março e novembro não se integram. A tipologia industrial, hospitalar e escolar só existe em novembro.
- Não há pax previsto. O `erro_pax` é um proxy, a distância do pax real à mediana da filial e do turno.
- Não há faturamento, logo a margem bruta e o CMV percentual sobre receita não são calculáveis.
- Não há cardápio, ficha técnica nem manifesto hot box nos arquivos.
- O CMV cobre de 1 a 6 insumos por dia, então CMV por pax serve para comparar real e teórico, não para comparar filiais.
- A RDC 216 trata de boas práticas sanitárias e não traz fórmulas de sobra limpa ou resto-ingesta. Valem as fórmulas da literatura de nutrição, com a fonte citada.
- Padrões encontrados indicam associação, não causa.

Pendências de esclarecimento com o CESIC estão na seção 9 de `relatorios/E1_documentacao_detalhada.md` e no fim de `relatorios/E4_README_preparacao.md`.

## 9. Glossário

| Termo | Significado |
|---|---|
| CMV | Custo da mercadoria vendida |
| Pax | Comensais atendidos |
| Fator de correção | Peso bruto dividido pelo peso utilizável após o pré-preparo |
| Sobra limpa | Alimento preparado e não distribuído |
| Resto-ingesta | Alimento servido e devolvido no prato |
| Tipologia | Industrial, hospitalar ou escolar |
| RDC 216 | Resolução da Anvisa sobre boas práticas em serviços de alimentação |
| Hot box | Caixa térmica de transporte das refeições |

## 10. Equipe

Grupo Sentinela. Integrantes: José Cristovam, Gabriel Campos, Ricardo Rafael e Ruan Gualberto. Tarefas acompanhadas em quadro no Trello, com um cartão por entrega.

## Fonte dos dados

Dados sintéticos fornecidos pelo CESIC para fins didáticos.

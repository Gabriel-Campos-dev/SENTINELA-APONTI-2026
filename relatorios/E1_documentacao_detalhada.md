# E1 Compreensão do negócio

Documentação da primeira entrega do projeto Prato Certo, baseada no desafio do CESIC para o GastroCore ERP. Esta etapa transforma o desafio em um problema analítico com alvo binário, antes de abrir os dados.

O documento de 1 a 2 páginas exigido pelo roteiro está em `relatorios/E1_compreensao_negocio.pdf`. Este arquivo detalha o raciocínio por trás dele e registra o que os arquivos recebidos permitem ou não testar.

## 1. Contexto

Em cozinhas de alimentação coletiva industrial, hospitalar e escolar, o controle do CMV e do desperdício de insumos é fragmentado. A balança registra o descarte, o ERP controla o estoque e a nutricionista monta o cardápio, mas nenhuma análise cruza os comensais atendidos, a tipologia da operação e o comportamento dos insumos, como fatores de correção e validade.

O acompanhamento hoje depende de relatórios pontuais do ERP e de conferências das nutricionistas, sem cruzamento multivariado nem dashboards integrados. A situação foi percebida há cerca de seis meses, durante a expansão das operações piloto do GastroCore em cozinhas parceiras.

Sistemas envolvidos: GastroCore ERP web, banco PostgreSQL, planilhas de conferência e extratos CSV da balança digital.

## 2. Problema e pergunta principal

Onde nasce o desperdício? Quais padrões de consumo, cardápios e tipologias de cozinha mais distorcem o CMV e elevam o descarte?

A análise separa dois tipos de desperdício, que têm causas e responsáveis diferentes:

| Tipo | Definição | O que costuma indicar |
|---|---|---|
| Sobra limpa | Alimento preparado e não distribuído | Erro de planejamento da produção |
| Resto-ingesta | Alimento servido e devolvido no prato | Aceitabilidade do cardápio e porcionamento |

Há ainda a perda em pré-preparo, formada por aparas e rejeitos na limpeza e no descongelamento, que se mede pelo fator de correção.

## 3. Perguntas secundárias

1. **Pax e sobra limpa.** Qual a relação entre o erro de previsão de comensais, pax previsto contra real, e o excesso de sobra limpa por turno.
2. **Perdas no pré-preparo.** Quais categorias de insumo, em especial proteínas e hortifrúti, têm fator de correção real acima do da ficha técnica e acumulam as maiores perdas financeiras.
3. **Sazonalidade e turno.** Em quais dias da semana, turnos e tipologias se concentram os picos de não conformidade.

## 4. Decisores e público

| Perfil | Foco de decisão | Gatilho | Ação apoiada |
|---|---|---|---|
| Nutricionistas RT | Segurança alimentar conforme a RDC 216, aceitabilidade do cardápio e controle nutricional | Resto-ingesta acima de 35 g por pax ou temperatura de distribuição abaixo de 60 °C | Ajustar per capita, substituir preparações rejeitadas, auditar temperatura e rever fichas técnicas |
| Gerentes de filial | Eficiência diária da cozinha, equipe e logística hot box | Dias não conformes recorrentes por turno e tipologia, perdas de pré-preparo e atrasos de expedição | Controlar porcionamento na rampa, treinar equipe de açougue e pré-preparo, antecipar janelas de despacho |
| Equipe de compras | Planejamento de pedidos, giro de estoque e prevenção de rupturas | Saldo menor ou igual ao estoque mínimo, divergência entre consumo previsto e real | Calibrar lotes pelo fator de correção real, homologar fornecedores, controlar PVPS |
| Diretoria do CESIC | Sustentabilidade financeira do contrato e margem bruta | Desvio de CMV acima de 10% ou margem bruta no limite de 25% | Renegociar contratos deficitários, realocar recursos, auditar filiais críticas |

## 5. Metas e indicadores

Metas oficiais do CESIC:

| Indicador | Meta | Papel no projeto |
|---|---|---|
| Margem bruta operacional | Acima de 25% | Indicador de resultado, fora da regra do alvo |
| Resto-ingesta por comensal | Abaixo de 35 g | Entra na regra do alvo |
| Desvio de CMV sobre o teto orçado | Até 10% | Entra na regra do alvo |

Indicadores complementares, que serão calculados nas etapas E3, E5 e E6:

| Indicador | Fórmula | Observação |
|---|---|---|
| CMV por pax | CMV realizado dividido pelo número de refeições servidas | Em reais por comensal |
| Desvio de CMV percentual | CMV realizado menos CMV orçado, dividido pelo orçado | Já existe por insumo no arquivo de consumo |
| Resto-ingesta por pax | Peso do resto-ingesta em gramas dividido pelo pax do turno | Já existe no arquivo de desperdício |
| Desperdício total | Sobra limpa mais resto-ingesta mais perda de pré-preparo | Em kg e em reais |
| Fator de correção | Peso bruto dividido pelo peso utilizável | Comparar o real com o teórico da ficha técnica |
| Perda de pré-preparo | Perda total dividida pelo peso bruto | Comparar com o limite de cada proteína |
| Insumos críticos | Itens com estoque no mínimo ou fator de correção acima do teórico | Em conjunto com a curva ABC |
| Temperatura de distribuição | Quente a partir de 60 °C | Referência sanitária da RDC 216 |

A RDC 216 trata de boas práticas sanitárias e não traz fórmulas de sobra limpa nem de resto-ingesta. Para esses indicadores devem ser usadas as fórmulas da literatura de nutrição, com a fonte citada no relatório.

## 6. Alvo e grão

**Grão.** Cada linha da base consolidada representa dia, filial e turno, ou seja, uma operação única de serviço de almoço, jantar ou ceia em uma filial e data. Esse grão evita que um turno bom esconda um turno crítico no mesmo dia e permite isolar desvios pontuais sem diluí-los na média mensal.

**Alvo.** `dia_nao_conforme`, uma variável binária.

```sql
CASE
  WHEN resto_ingesta_g_por_pax > 35 OR desvio_cmv_percentual > 10 THEN 1
  ELSE 0
END AS dia_nao_conforme
```

Basta uma das duas condições para marcar o turno como não conforme. O valor 0 ocorre somente quando o resto-ingesta é de até 35 g por pax e o desvio de CMV é de até 10% ao mesmo tempo.

**Cuidado de modelagem.** As colunas que formam o alvo, resto-ingesta, desvio de CMV e custo do desperdício, saem da `base_modelavel.csv` na E4. Se ficassem, a árvore de decisão do Módulo 7 veria a resposta e não aprenderia padrões reais. Elas permanecem na `base_analitica.csv`, usada na EDA e no dashboard.

## 7. Hipóteses

Todas medem associação estatística nos dados históricos e não afirmam causalidade.

### H1. Erro de previsão de pax e sobra limpa

Turnos com pax previsto mais de 10% acima do real apresentam mais sobra limpa, mais CMV por pax e maior chance de `dia_nao_conforme = 1`. O risco é produzir em excesso sem demanda real, o que gera descarte direto de comida pronta.

### H2. Tipologia de cozinha e resto-ingesta

Unidades escolares e satélites com transporte hot box tendem a ter mais resto-ingesta acima de 35 g por pax do que cozinhas centrais. Fatores associados: queda térmica no transporte e menor adesão a cardápios padronizados.

### H3. Logística hot box e temperatura

Rotas com maior tempo de trânsito aumentam o risco de temperatura abaixo de 60 °C e de descarte operacional.

### H4. Proteínas e fator de correção

Cardápios com proteínas congeladas ou cortes com osso têm mais estouros de fator de correção real e desvio de CMV acima de 10%. Fatores associados: falhas de descongelamento e perda no pré-preparo.

### H5. Dia da semana e turno

Segundas-feiras, por causa do ajuste de estoque após o fim de semana, e os turnos de jantar e ceia concentram maior proporção de dias não conformes.

### Viabilidade de teste com os arquivos recebidos

| Hipótese | Dados necessários | O que existe nos arquivos | Situação |
|---|---|---|---|
| H1 | Pax previsto e pax real por turno | Apenas `refeicoes_produzidas_pax` no desperdício e `capacidade_refeicoes_dia` no cadastro | Não testável como escrita. Depende de cardápio com pax previsto ou de adotar a capacidade como referência |
| H2 | Tipologia de cada filial e indicação de hot box | `tipo_operacao` no cadastro, como cozinha central e satélite. Códigos IND-01, HOSP-02 e ESC-03 em outros arquivos sem ligação com as filiais | Parcial. Exige tabela de equivalência |
| H3 | Tempo de trânsito por rota | Apenas `temp_afericao_celsius` e o status de risco térmico no desperdício | Não testável como escrita. Só dá para olhar temperatura e risco térmico |
| H4 | Fator de correção real e teórico, desvio de CMV, perda por proteína | `fator_correcao_real`, `fator_correcao_teorico` e `desvio_cmv_percentual` no consumo. `perda_pct`, `limite_perda_pct` e `status_perda` no processamento de proteínas | Testável |
| H5 | Série com vários dias da semana e turnos | Poucos dias no desperdício e poucos registros de jantar e ceia | Limitada. Conclusões sobre sazonalidade devem ser evitadas |

## 8. Dados disponíveis

Cinco arquivos CSV do portal do CESIC, mais `schema.sql` e `gastrocore_schema.json`.

| Arquivo | Grão | Linhas | Colunas principais |
|---|---|---|---|
| gastrocore_consumo_cmv.csv | data, filial e insumo | 20 | qtd_prevista_kg, qtd_real_kg, cmv_orcado_reais, cmv_realizado_reais, desvio_cmv_percentual, classificacao_abc, fator_correcao_teorico, fator_correcao_real |
| gastrocore_desperdicio_rdc216.csv | data, filial, turno e tipo de descarte | 30 | peso_kg, custo_estimado_reais, refeicoes_produzidas_pax, resto_ingesta_por_pax_gramas, temp_afericao_celsius, status_sanitario |
| gastrocore_filiais_pe.csv | filial | 5 | codigo_unidade, tipo_operacao, capacidade_refeicoes_dia, meta_cmv_percentual |
| gastrocore_processamento_proteinas.csv | data, unidade, turno e proteína | 18 | peso_bruto_kg, apara_kg, rejeito_kg, perda_pct, fator_correcao_real, limite_perda_pct, status_perda |
| gastrocore_requisicoes_compras.csv | movimento, data, unidade, turno e item | 18 | saldo_estoque, qtd_solicitada, qtd_entregue, qtd_pendente, valor_total_estimado |

O consumo e o desperdício cobrem 4 dias de março. O processamento de proteínas e as requisições cobrem cerca de duas semanas de novembro. Os dois blocos não têm nenhuma data em comum.

## 9. Pontos em aberto para o CESIC

1. Existe uma base completa? O formulário do desafio fala em 1.001 a 10.000 registros e os arquivos têm de 5 a 30 linhas cada.
2. Qual a equivalência entre `id_filial`, `codigo_unidade` e os códigos IND-01, HOSP-02 e ESC-03.
3. Existem cardápio com pax previsto e manifestos de hot box com tempo de trânsito, citados no formulário e ausentes nos arquivos.
4. Como obter a receita para calcular a margem bruta operacional, que não aparece nos arquivos.
5. O desvio de CMV está por dia, filial e insumo e o resto-ingesta está por turno. Qual a regra preferida para montar o alvo no grão dia, filial e turno.

Enquanto não houver resposta, o grupo adota a decisão mais simples, repete o desvio de CMV do dia em todos os turnos da filial, e registra a escolha na E4.

## 10. Premissas e limitações

- As regras e correlações encontradas indicam associação, não causa.
- Subgrupos pequenos podem gerar anomalias sem significado estatístico.
- Os dados são sintéticos e de escopo reduzido, o que limita a generalização dos resultados.
- A margem bruta só entra no projeto se a receita for obtida.

## 11. Ligação com as próximas entregas

| Entrega | Uso do que foi definido aqui |
|---|---|
| E2 Excel | Mapear os arquivos e registrar problemas de qualidade, incluindo os pontos da seção 9 |
| E3 SQL | Calcular os indicadores da seção 5 e criar o alvo da seção 6 |
| E4 Python | Gerar a base analítica e a base modelável, sem vazamento do alvo |
| E5 EDA | Avaliar cada hipótese como confirmada, descartada ou não testável |
| E6 Power BI | Apresentar as metas, os indicadores e as páginas de não conformidade |
| Módulo 7 | Usar a base modelável para treinar a árvore de decisão e extrair regras de associação |

## 12. Fontes

- Formulário do desafio do CESIC, GastroCore ERP.
- Roteiro de entregas parciais do Prato Certo.
- Arquivos CSV e esquemas do portal do CESIC.
- Resolução RDC 216 da Anvisa, como referência sanitária.

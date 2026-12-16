# Projeto GastroCore — E4: Preparação dos Dados em Python

**Grupo Sentinela · Projeto Integrador APONTI 2026 · Trilha 3 (Engenharia de Dados & BI)**

Gerado em 2026-12-09 13:28 pelo notebook `E4_preparacao_dados_gastrocore.ipynb`.

## Objetivo

Preparar os cinco arquivos do GastroCore ERP para a análise exploratória (E5), o dashboard (E6) e um modelo explicável (Módulo 7).
A pergunta de negócio é **onde e quando o desperdício vira não conformidade** (RDC 216 e metas de resto-ingesta).

## Variável-alvo

`dia_nao_conforme` (mesma regra da E3):

- **Março (dia x filial x turno):** 1 se a sobra limpa ficou abaixo de 60 °C **ou** o resto-ingesta passou de 35 g/pax.
- **Novembro (dia x unidade):** 1 se houve ao menos uma pesagem de proteína acima do limite de perda (inclui CRITICO_DESCONGELAMENTO).

| Base | Turnos/dias | Não conformes | Taxa |
|---|---|---|---|
| Março | 16 | 5 | 31,2% |
| Novembro | 16 | 8 | 50,0% |

## Arquivos gerados

| arquivo | linhas | colunas | conteudo |
|---|---|---|---|
| `dados_tratados/base_analitica_gastrocore_mar2026.csv` | 16 | 60 | Base analítica de março: dia x filial x turno (balança + CMV + alvo). Para a EDA (E5) e o dashboard (E6). |
| `dados_tratados/base_modelavel_gastrocore_mar2026.csv` | 16 | 13 | Base modelável de março, sem vazamento. Alvo: `dia_nao_conforme`. Para o Módulo 7. |
| `dados_tratados/base_analitica_proteinas_nov2026.csv` | 16 | 37 | Base analítica de novembro: dia x unidade (proteínas + requisições + tipologia). |
| `dados_tratados/base_modelavel_proteinas_nov2026.csv` | 16 | 19 | Base modelável de novembro, sem vazamento. Alvo: `dia_nao_conforme`. |
| `dados_tratados/dicionario_variaveis_modulo4.csv` | 89 | 11 | Dicionário: descrição, unidade, fórmula, papel e presença em cada base. |
| `dados_tratados/limpo_*.csv` |  |  | Cinco tabelas limpas por fonte (filiais, desperdício, CMV, proteínas, requisições), no grão original, para análise por insumo e Pareto. |
| `logs/decisoes_tratamento_modulo4.md` | 35 |  | Log das decisões de tratamento. |

## Como executar

1. Coloque os 5 CSVs do GastroCore em `dados_brutos/` (o notebook também procura em `e3/dados/`).
2. Opcional: coloque `export_dia_filial_turno.csv` e `export_dia_unidade_proteinas.csv` (E3) em `sql/resultados/` para a conferência automática E4 x E3.
3. Abra `E4_preparacao_dados_gastrocore.ipynb` na raiz do projeto e execute todas as células. Só precisa de `pandas`, `numpy` e `matplotlib`.

## Base modelável: o que ficou de fora e por quê

Para evitar vazamento de dados, a base modelável **não tem**: resto-ingesta (kg e g/pax), temperatura e risco térmico (compõem o alvo), desvio e CMV real, custo do desperdício,
margens, `erro_pax`, `motivo_nao_conformidade` e, em novembro, perda, fator de correção, apara, rejeito e status. O notebook falha se qualquer coluna com esses nomes aparecer
(`verificar_data_leakage`). O motivo de cada variável estar fora está na coluna `motivo_fora_da_modelavel` do dicionário.

## Importar no Power BI

Os CSVs usam `;` como separador, `.` como decimal e UTF-8. Em *Obter dados > Texto/CSV*, escolha UTF-8 e, em *Transformar dados*, use *Usando configuração regional* com **Inglês (Estados Unidos)**
nas colunas decimais, para o ponto não virar separador de milhar.

## Decisões de tratamento

Cada linha vem de uma chamada `registrar()` no notebook; a coluna `linhas_afetadas` é calculada nos dados. Q01 a Q29 referem-se aos problemas de qualidade da E2.

| id | etapa | fonte | problema | decisao | linhas_afetadas |
|---|---|---|---|---|---|
| D01 | 2-Padronizar | desperdicio, cmv, proteinas, requisicoes | Q13/Q14: quatro nomes para a data e competência diária com nome de mensal | Coluna única `data` (datetime). Datas inválidas viram erro (0 encontradas). | 86 |
| D02 | 2-Padronizar | filiais | Q20: nome e CRN no mesmo campo; tipo de operação com texto entre parênteses | Separado em `responsavel_nome` e `responsavel_crn`; `tipologia_operacao` = tipo sem o parêntese, em MAIÚSCULAS. | 5 |
| D03 | 2-Padronizar | desperdicio, cmv, filiais | Q17: a mesma filial com grafias diferentes (Satelite x Satélite) | Junção só por `id_filial`; `nome_filial` do fato descartado e `nome_unidade` vem da dimensão. | 13 |
| D04 | 2-Padronizar | filiais | Q19: filial sem nenhum registro nos fatos | Mantida na dimensão (`limpo_filiais.csv`); fora das bases analíticas por não ter movimento. Filiais: [5]. | 1 |
| D05 | 2-Padronizar | desperdicio, proteinas, requisicoes | Q01: turno com caixa diferente entre arquivos (Almoco x almoco) | Turno em MAIÚSCULAS sem acento (ALMOCO, JANTAR, CEIA) em todas as fontes. | 30 |
| D06 | 2-Padronizar | desperdicio | Tipo de descarte com rótulos longos | De-para para SOBRA_LIMPA, RESTO_INGESTA e PRE_PREPARO. | 30 |
| D07 | 2-Padronizar | cmv, proteinas, requisicoes | Q03: três vocabulários para a mesma família de produto | Dimensão única `categoria_padrao` por de-para (BOVINA, AVES, SUINA, PESCADOS, EMBUTIDOS, MIUDOS, HORTIFRUTI, GRAOS_CEREAIS, LATICINIOS, SECOS) e `grupo_insumo` (PROTEINA ou o próprio grupo). O texto original fica em `categoria_origem` (CMV). | 20 |
| D08 | 2-Padronizar | cmv | Q04: 'Proteina Caprina/Bovina' mistura dois tipos (Carne de Sol de Primeira) | Classificada como BOVINA (carne de sol é bovina). PREMISSA: confirmar com o cliente. | 1 |
| D09 | 2-Padronizar | cmv | Colunas de CMV prontas no arquivo (orçado, realizado, desvio) | Recalculadas a partir de quantidade x custo unitário e conferidas (diferença máxima < R$ 0,01). Ficam as versões recalculadas: `cmv_teorico`, `cmv_real`, `desvio_reais`, `desvio_pct`. | 20 |
| D10 | 2-Padronizar | proteinas | Q06: três status de perda; o schema documenta dois | CRITICO_DESCONGELAMENTO entra em ACIMA_DO_LIMITE (perda_pct acima do limite em todos os casos) e é preservado em `flag_critico_descongelamento`. Conferido: `perda_pct > limite` coincide com o status em todas as linhas. | 1 |
| D11 | 2-Padronizar | proteinas, requisicoes | Q18: dois sistemas de código de unidade, sem de-para; tipologia só no schema.json | `tipologia` derivada do prefixo de `unidade_codigo` (IND = INDUSTRIAL, HOSP = HOSPITALAR, ESC = ESCOLAR), conforme schema.json. SEM de-para para FIL-xxx-nn: os blocos de março e novembro não são ligados. | 36 |
| D12 | 2-Padronizar | proteinas | Q05: produtos sem id e nomes livres | `produto_chave` (nome normalizado) e `estado_inferido` (CONGELADO, RESFRIADO ou NAO_INFORMADO) lidos do nome. É heurística: 'Coxa com Sobrecoxa' e cortes curados ficam NAO_INFORMADO. O CMV não tem nome em comum com proteínas/requisições, então não é ligado por produto. | 18 |
| D13 | 2-Padronizar | proteinas | Q26: sem chave primária | Criado `id_pesagem`. Duplicidade pela combinação data+unidade+turno+proteína: 0. | 18 |
| D14 | 2-Padronizar | requisicoes | Q02: turno 'geral' (não é turno) | Vira vazio e é preservado em `solicitacao_geral` = 1. | 7 |
| D15 | 2-Padronizar | requisicoes | 'PROTEINAS' genérico em `categoria_item` | Refinada pelo nome do item (frango, bovino, suíno...) para a mesma dimensão de categoria. Itens sem classificação: 0. | 7 |
| D16 | 2-Padronizar | requisicoes | Q07/Q26/Q27: tipo de movimento fora do schema, sem id, transferência com uma só unidade | Mantidos os valores do CSV (fonte de verdade, Q29) em MAIÚSCULAS; criado `id_movimento`. Origem e destino da transferência NÃO existem: fica registrado como limitação. | 3 |
| D17 | 2-Padronizar | requisicoes | Q09/Q10: KG, UNI, UND e GL misturados; peso da embalagem escrito no nome | UNI e UND viram UN. Quantidades em KG ficam como estão; em UN, multiplicadas pelo peso da embalagem lido do nome (ex.: 250 g = 0,25 kg) em `qtd_*_kg`. Itens em GL (galão) NÃO são convertidos: o volume em litros não está em nenhum campo, então `qtd_*_kg` fica vazio (não inventei litros). As quantidades originais seguem em `qtd_*`. | 4 |
| D18 | 3-Pesagens | desperdicio, cmv, proteinas, requisicoes | Pesagens negativas, zero ou acima do produzido; balanço de massa das proteínas; coerência das requisições | 16 testes executados (tabela acima). Regra: valor inválido vira vazio com `flag_pesagem_invalida`, nunca é corrigido sem registro. Ocorrências encontradas: 0. Limite de 600 g/pax é PREMISSA desta etapa. | 0 |
| D19 | 3-Pesagens | desperdicio | Q21: temperatura 0,0 °C usada quando não há aferição; temperatura de apara misturada à da sobra | Zero vira vazio (13 linhas) e a temperatura só é mantida na SOBRA_LIMPA. 2 linhas de apara (~18 °C) saem do cálculo da temperatura mínima: não são risco térmico. | 15 |
| D20 | 3-Pesagens | desperdicio | Q22/Q11: 0,00 g/pax em linhas que não são resto-ingesta; gramas ao lado de kg | Zero vira vazio (17 linhas). Conferido: g/pax = kg x 1000 / pax em todas as linhas de resto-ingesta. Unidade escrita no nome de cada coluna (`_kg`, `_g_por_pax`). | 17 |
| D21 | 3-Pesagens | desperdicio | Q23/Q25: resto-ingesta com peso mas custo R$ 0,00 | O custo registrado é mantido em `custo_desperdicio_reais`. Em paralelo, `custo_desperdicio_ajustado_reais` valora o resto-ingesta pela MEDIANA do custo/kg da sobra limpa (R$ 14,00/kg). PREMISSA: confirmar a tabela de custo por kg com o cliente. | 13 |
| D22 | 4-Derivar | desperdicio | Q24: o público se repete em cada tipo de descarte do mesmo dia, filial e turno | Grão dia x filial x turno com `pax_real` lido uma vez. Soma bruta da coluna = 37.900; no grão = 18.610 (a soma direta superestimaria o público em 104%). | 30 |
| D23 | 4-Derivar | desperdicio | Pedido da entrega: `erro de pax` (previsto x realizado). Não existe pax previsto em nenhum arquivo | `erro_pax` = pax_real menos a MEDIANA da mesma filial e turno na base (`pax_referencia`). É um PROXY, não o erro de planejamento. Fica só na base analítica (usa a base inteira para calcular a referência). Quando houver pax previsto, trocar `pax_referencia` por ele. | 16 |
| D24 | 3-Pesagens | desperdicio | Q16: turnos sem pesagem de resto-ingesta apesar de público alto | Sem pesagem = VAZIO, nunca zero (zero puxaria a média de g/pax para baixo). Marcados em `flag_resto_ausente_pax_alto` (público >= 500). O alvo desses turnos só é avaliado pelo critério térmico e entram em `avaliacao_incompleta`. Confirmar com a origem se faltou registro. | 3 |
| D25 | 4-Derivar | desperdicio | Definição do alvo (regra do schema.json, usada na E3) | `dia_nao_conforme` = 1 se temperatura da sobra limpa < 60 °C OU resto-ingesta > 35 g/pax, por dia x filial x turno. `avaliacao_incompleta` = 1 quando faltou pesagem de resto ou temperatura (o 0 desses turnos é 'não deu para avaliar tudo'). | 16 |
| D26 | 4-Derivar | desperdicio | Temperatura mínima da E3 incluía a temperatura da apara | `temp_sobra_min_c` usa só SOBRA_LIMPA. O alvo não muda (vem do status sanitário e bate com temperatura < 60 °C em todos os turnos); muda só a coluna de temperatura mínima em turnos com apara (ex.: Cozinha Central em 01/03 e 02/03). | 2 |
| D27 | 4-Derivar | cmv | Pedido da entrega: `margem`. O CMV é em R$ e não há faturamento (Q28) | Margem de CMV sobre faturamento NÃO é calculável. Foram criadas margens contra os limites do schema: `margem_termica_c` (°C acima de 60) e `margem_meta_resto_g_pax` (g/pax abaixo de 35), além de `margem_perda_pp` nas proteínas. Negativo = fora do limite. | 16 |
| D28 | 4-Derivar | cmv, desperdicio | CMV sem turno e com cobertura parcial dos insumos | CMV agregado por dia x filial e unido ao turno; CMV/pax = CMV do dia / pax do DIA (todos os turnos). 3 de 13 dias x filial da balança não têm CMV. Cada dia traz só alguns insumos (`n_insumos_cmv` de 1 a 6), então CMV/pax não é custo total da refeição: serve para comparar real x teórico, não para comparar filiais. | 3 |
| D29 | 4-Derivar | proteinas, requisicoes | Q12/Q18: novembro não cruza com março; proteínas e requisições ligam por unidade_codigo e data | Segunda base no grão dia x unidade (`base_analitica_proteinas_nov2026`), com tipologia, perda, margem contra o limite, mix de proteína e requisições do dia. Dia sem requisição recebe 0 com `tem_requisicao` = 0 (pode ser ausência de registro). 7 movimentos de requisição caem em dias sem pesagem e ficam só em `limpo_requisicoes.csv`. | 16 |
| D30 | 4-Derivar | proteinas | Alvo de novembro | `dia_nao_conforme` = 1 se houve ao menos uma pesagem acima do limite de perda (inclui CRITICO_DESCONGELAMENTO), por dia x unidade. | 16 |
| D31 | 5-Bases | base modelável | Vazamento de dados (data leakage) | Ficam FORA da base modelável: resto-ingesta (kg e g/pax), temperatura e risco térmico (compõem o alvo), desvio e CMV real, custo do desperdício, margens, `erro_pax`, `motivo_nao_conformidade` e, em novembro, perda, fator de correção, apara, rejeito e status. Verificação automática por nome de coluna (`verificar_data_leakage`) e lista explícita. | 47 |
| D32 | 5-Bases | base modelável | `sobra_limpa_g_por_pax` é medida ao FIM do serviço | Mantida porque a entrega só exclui resto-ingesta, desvio de CMV e custo. Se o modelo for PREDITIVO (decidir antes do serviço), REMOVER essa coluna e `tem_sobra_limpa`. | 16 |
| D33 | 5-Bases | base modelável | Nulos na base modelável | Categóricas vazias = IGNORADO; numéricas vazias = -1 (mesma convenção da atividade da PRF), sempre acompanhadas de uma flag `tem_*` quando o vazio tem significado (sobra limpa, CMV). Células com -1 em março: 4. | 4 |
| D34 | 5-Bases | base modelável | Identificadores e redundâncias | `id_filial` fica fora porque na amostra cada filial tem uma só tipologia (redundante com `tipologia_operacao`); `unidade_codigo` pelo mesmo motivo em novembro. Data, ano, mês e dia do mês saem (identificador ou constante); fica `dia_semana_iso`. | 16 |
| D35 | 5-Bases | ambas | Tamanho da amostra | Março: 16 turnos (5 não conformes). Novembro: 16 dias x unidade (8 não conformes). Suficiente para uma árvore explicável de demonstração, insuficiente para métricas confiáveis. |  |


## Pendências e limitações

- **Faturamento ausente (Q28):** CMV % e margem sobre faturamento não podem ser calculados. Há desvio contra o teórico (R$ e %) e margens contra os limites do schema.
- **Pax previsto ausente:** `erro_pax` é um proxy (distância da mediana da filial e turno). Trocar quando houver planejamento de público.
- **Sem de-para entre `unidade_codigo` (IND/HOSP/ESC) e `codigo_unidade` (FIL-xxx-nn):** março e novembro ficam em bases separadas; a tipologia industrial/hospitalar/escolar existe só em novembro.
- **CMV com cobertura parcial:** cada dia traz de 1 a 6 insumos; `cmv_*_por_pax` não é o custo total da refeição.
- **Galão (GL):** volume em litros não consta em nenhum campo; os itens em GL não foram convertidos.
- **01/03/2026 é domingo (Q15)** com 1.850 refeições na Cozinha Central: confirmar com a origem se a data está certa ou se há operação aos domingos.
- **Turnos sem pesagem de resto-ingesta com público alto:** confirmar se faltou registro ou se não houve descarte.
- **Premissas parametrizadas no notebook:** `PAX_ALTO`, `LIMITE_G_PAX_PLAUSIVEL`, custo/kg do resto-ingesta e carne de sol = BOVINA. Confirmar com o cliente.
- **`sobra_limpa_g_por_pax` é medida ao fim do serviço:** remover da base modelável se o modelo for decidir antes do serviço.
- **Amostra pequena** (16 turnos em março, 16 dias x unidade em novembro): usar a árvore como leitura explicável, não como métrica de desempenho.

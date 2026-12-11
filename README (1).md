# 📊 GastroCore ERP — Dashboard Analítico (Power BI)

Solução de Business Intelligence desenvolvida para o ecossistema **GastroCore ERP** (CESIC Tecnologias), voltada à gestão estratégica de **Alimentação Coletiva** em quatro pilares críticos: **Controladoria de CMV**, **Auditoria Sanitária (ANVISA RDC 216)**, **Beneficiamento de Proteínas (Açougue)** e **Suprimentos**.

---

## 🎯 Visão Geral das Páginas do Relatório

### 1. Aba `1. Executivo CMV` — Controladoria Financeira & Curva ABC
* **KPIs Principais:** CMV Orçado, CMV Realizado, Desvio CMV (`+7,39%`) e Impacto Financeiro.
* **Análises:** Comparativo Orçado vs. Realizado por filial regional (Pernambuco), análise de desvio por categoria com **linha vermelha de limite de risco (`0,1 Mi`)** destacando a **Proteína Bovina (Curva A)** e detalhamento tabular de fatores de correção.

### 2. Aba `2. Qualidade RDC 216` — Desperdício & Auditoria Térmica
* **KPIs Principais:** Resto-Ingesta Médio (`32,70 g/PAX`), Conformidade Térmica (`86,67%`) e Total de Sobra Limpa.
* **Análises:** Monitoramento de Resto-Ingesta por filial e turno comparado à **meta crítica de `35 g/PAX`** (evidenciando picos na Ceia de Suape e Jantar de Recife), distribuição percentual por tipo de descarte e tabela de auditoria Hot Box com semáforo sanitário (`Conforme RDC 216`, `Descarte Obrigatório` e `Risco Térmico < 60 °C`).

### 3. Aba `3. Proteinas e Compras` — Açougue & Suprimentos (D-1)
* **KPIs Principais:** Perda Média no Beneficiamento (`21,26%`), Fator de Correção Real Médio, Lotes Acima do Limite (`8 lotes críticos`) e Compras Pendentes.
* **Análises:** Composição de rendimento (`Peso Limpo`, `Apara` e `Rejeito`) por corte proteico e volume financeiro por tipo de movimentação (`solicitacao_compra`, `requisicao_estoque`, `transferencia_unidade`) nas unidades piloto (`IND-01`, `HOSP-02`, `ESC-03`).

---

## 🏗️ Arquitetura de Dados (Star Schema)

O modelo semântico unifica duas bases operacionais heterogêneas (filiais regionais numeradas `1–5` e unidades piloto codificadas `IND-01`, `HOSP-02`, `ESC-03`) por meio de uma dimensão mestre (`dUnidades`) e uma dimensão temporal (`dCalendario`):

| Tabela | Tipo | Chave de Relacionamento | Descrição |
| :--- | :--- | :--- | :--- |
| **`dUnidades`** | Dimensão | `chave_unidade` (Texto) | Cadastro mestre unificado das 8 unidades operacionais. |
| **`dCalendario`** | Dimensão | `Data` (Date) | Calendário contínuo do exercício de 2026. |
| **`fato_consumo_cmv`** | Fato | `chave_unidade` / `data_competencia` | Consumo orçado vs. realizado por insumo e filial. |
| **`fato_desperdicio_rdc216`** | Fato | `chave_unidade` / `data_registro` | Pesagem de sobras, resto-ingesta e aferição térmica. |
| **`fato_processamento_proteinas`** | Fato | `chave_unidade` / `data_processamento` | Rendimento, aparas, rejeitos e perdas de descongelamento. |
| **`fato_requisicoes_compras`** | Fato | `chave_unidade` / `data_solicitacao` | Solicitações de compra, requisições e transferências. |
| **`_Medidas`** | Medidas | — | Repositório centralizado de indicadores DAX e regras de cor. |

---

## ⚙️ Scripts Técnicos (Power Query M & DAX)

### Power Query (M) — Dimensão Unificada `dUnidades`
```powerquery
let
    TabelaFiliaisPE = #table(
        type table [chave_unidade = text, id_filial = Int64.Type, codigo_unidade = text, nome_unidade = text, tipo_operacao = text, grupo_base = text],
        {
            {"1", 1, "FIL-REC-01", "Cozinha Central Recife Antigo", "Cozinha Central", "Base Março (PE)"},
            {"2", 2, "FIL-SUA-02", "Cozinha Satélite Complexo Suape", "Cozinha Satélite", "Base Março (PE)"},
            {"3", 3, "FIL-CAR-03", "Unidade Polo Caruaru", "Produção Local Mista", "Base Março (PE)"},
            {"4", 4, "FIL-PET-04", "Unidade Vale Petrolina", "Produção Local Hospitalar", "Base Março (PE)"},
            {"5", 5, "FIL-VIT-05", "Refeitório Industrial Vitória", "Refeitório Satélite", "Base Março (PE)"}
        }
    ),
    TabelaUnidadesPiloto = #table(
        type table [chave_unidade = text, id_filial = Int64.Type, codigo_unidade = text, nome_unidade = text, tipo_operacao = text, grupo_base = text],
        {
            {"IND-01", null, "IND-01", "Fábrica Alpha (Industrial)", "Industrial", "Base Novembro (Piloto)"},
            {"HOSP-02", null, "HOSP-02", "Hospital São Lucas", "Hospitalar", "Base Novembro (Piloto)"},
            {"ESC-03", null, "ESC-03", "Colégio Monteiro Lobato", "Escolar", "Base Novembro (Piloto)"}
        }
    ),
    UniaoUnidades = Table.Combine({TabelaFiliaisPE, TabelaUnidadesPiloto})
in
    UniaoUnidades
```

### Principais Medidas DAX (`_Medidas`)
```dax
// --- ABA 1: EXECUTIVO & CMV ---
CMV Orcado (R$) = SUM(fato_consumo_cmv[cmv_orcado_reais])
CMV Realizado (R$) = SUM(fato_consumo_cmv[cmv_realizado_reais])
Desvio CMV (R$) = [CMV Realizado (R$)] - [CMV Orcado (R$)]
Desvio CMV (%) = DIVIDE([Desvio CMV (R$)], [CMV Orcado (R$)], 0)

// --- ABA 2: QUALIDADE & ANVISA RDC 216 ---
Resto Ingesta Medio (g/PAX) =
VAR PesoRestoGramas = CALCULATE(SUM(fato_desperdicio_rdc216[peso_kg]), fato_desperdicio_rdc216[tipo_descarte] = "Resto Ingesta (Descarte Prato)") * 100
VAR TotalPax = CALCULATE(SUM(fato_desperdicio_rdc216[refeicoes_produzidas_pax]), fato_desperdicio_rdc216[tipo_descarte] = "Resto Ingesta (Descarte Prato)")
RETURN DIVIDE(PesoRestoGramas, TotalPax, 0)

Conformidade Termica (%) =
VAR TotalAfericoes = CALCULATE(COUNTROWS(fato_desperdicio_rdc216), fato_desperdicio_rdc216[tipo_descarte] = "Sobra Limpa (Nao Distribuida)")
VAR Conformes = CALCULATE(COUNTROWS(fato_desperdicio_rdc216), fato_desperdicio_rdc216[status_sanitario] = "Conforme RDC 216")
RETURN DIVIDE(Conformes, TotalAfericoes, 0)

// --- ABA 3: AÇOUGUE & SUPRIMENTOS ---
Perda Media Proteina (%) = AVERAGE(fato_processamento_proteinas[perda_pct]) / 100
FC Real Medio = AVERAGE(fato_processamento_proteinas[fator_correcao_real])
Lotes Acima do Limite = CALCULATE(COUNTROWS(fato_processamento_proteinas), fato_processamento_proteinas[status_perda] IN {"ACIMA_DO_LIMITE", "CRITICO_DESCONGELAMENTO"})
```

---

## 📁 Estrutura Sugerida do Repositório
```text
gastrocore-powerbi-analytics/
├── README.md
├── dados/
│   ├── gastrocore_consumo_cmv.csv
│   ├── gastrocore_desperdicio_rdc216.csv
│   ├── gastrocore_filiais_pe.csv
│   ├── gastrocore_processamento_proteinas.csv
│   └── gastrocore_requisicoes_compras.csv
├── relatorio/
│   ├── GastroCore_Analytics.pbix
│   └── Tema_GastroCore_ERP.json
└── docs/
    ├── Relatorio_Executivo_Dashboard_GastroCore_BI.pdf
    └── Relatorio_Executivo_Dashboard_GastroCore_BI.docx
```

---

## 🚀 Como Reproduzir
1. Clone este repositório e salve os arquivos da pasta `dados/` em um diretório local.
2. Abra o **Power BI Desktop** e importe o tema `Tema_GastroCore_ERP.json` em **Exibição > Temas > Procurar temas**.
3. Conecte os 5 arquivos `.csv` via conector de Pasta, crie a chave `chave_unidade` nas tabelas fato e carregue as dimensões `dUnidades` e `dCalendario`.
4. Valide os relacionamentos `1:N` na Exibição de Modelo e atualize os visuais.

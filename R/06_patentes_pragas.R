#### filtra patentes pragas

# =============================================================================
# FILTRO DE PATENTES: CONTROLE DE PRAGAS — CLASSIFICAÇÃO IPC
# =============================================================================
# Objetivo: Selecionar pedidos de patente relacionados ao controle de pragas
# com base nos seguintes grupos IPC:
#   - A01N        : Biocidas, repelentes, atrativos e reguladores de crescimento
#   - A01N 53/    : Atrativos, repelentes e feromônios
#   - A01N 63/    : Biocidas de origem biológica
#   - A01N 65/    : Compostos naturais e extratos vegetais com atividade biocida
#   - A01M        : Métodos, dispositivos e armadilhas para controle de animais
#   - C12N        : Micro-organismos e processos biotecnológicos (quando aplicável)
# =============================================================================

# --- 1. PACOTES ---------------------------------------------------------------
if (!requireNamespace("dplyr",   quietly = TRUE)) install.packages("dplyr")
if (!requireNamespace("readr",   quietly = TRUE)) install.packages("readr")
if (!requireNamespace("stringr", quietly = TRUE)) install.packages("stringr")
if (!requireNamespace("writexl", quietly = TRUE)) install.packages("writexl")

library(dplyr)
library(readr)
library(stringr)
library(writexl)

# --- 2. LEITURA DOS ARQUIVOS --------------------------------------------------
# Ajuste os caminhos abaixo conforme necessário


# -----------------------------------------------------------------------------
# 1. Leitura dos arquivos (ajuste os caminhos se necessário)
# -----------------------------------------------------------------------------


caminho_ipc         <- "data_tidy/ipc_univ.csv"
caminho_deposito    <- "data_tidy/deposito_univ.csv"
caminho_depositante <- "data_tidy/depositante_univ.csv"
caminho_inventor    <- "data_tidy/inventor_univ.csv"
caminho_despacho    <- "data_tidy/despacho_univ.csv"
caminho_pct         <- "data_tidy/prioridade_univ.csv"
caminho_prioridade  <- "data_tidy/pct_univ.csv"
caminho_classificado<- "data_tidy/patentes_classificadas.csv"

ler_csv_br <- function(path) {
  read_delim(path, delim = ";", locale = locale(encoding = "UTF-8"),
             show_col_types = FALSE, trim_ws = TRUE)
}

ipc         <- ler_csv_br(caminho_ipc)
deposito    <- ler_csv_br(caminho_deposito)
depositante <- ler_csv_br(caminho_depositante)
inventor    <- ler_csv_br(caminho_inventor)
despacho    <- ler_csv_br(caminho_despacho)
pct         <- ler_csv_br(caminho_pct)
prioridade  <- ler_csv_br(caminho_prioridade)
classificado<- ler_csv_br(caminho_classificado)

cat("Arquivos carregados com sucesso.\n")
cat("Total de registros IPC:", nrow(ipc), "\n")

# --- 3. DEFINIÇÃO DOS PADRÕES IPC DE INTERESSE --------------------------------
# Lógica:
#   A01N      → qualquer subgrupo de A01N (amplo)
#   A01N 53/  → subgrupo específico
#   A01N 63/  → subgrupo específico
#   A01N 65/  → subgrupo específico
#   A01M      → qualquer subgrupo de A01M
#   C12N      → qualquer subgrupo de C12N (aplicado com cautela)
#
# O campo CD_CLASSIF costuma ter formato como "A01N0053000000" ou "A01N 53/00".
# O regex abaixo cobre ambas as notações.

padroes_ipc <- c(
  "^A01N",          # Toda a seção A01N (inclui 53/, 63/, 65/ e demais)
  "^A01N\\s*53",    # A01N 53/ — atrativos, repelentes, feromônios
  "^A01N\\s*63",    # A01N 63/ — biocidas biológicos
  "^A01N\\s*65",    # A01N 65/ — extratos vegetais biocidas
  "^A01M",          # Toda a seção A01M — armadilhas e dispositivos
  "^C12N"           # C12N — biotecnologia / micro-organismos
)

# Combina todos os padrões em uma única expressão regular
regex_ipc <- paste(padroes_ipc, collapse = "|")

# --- 4. FILTRO NA TABELA IPC --------------------------------------------------
ipc_pragas <- ipc %>%
  filter(str_detect(CD_CLASSIF, regex(regex_ipc, ignore_case = FALSE))) %>%
  mutate(
    GRUPO_IPC = case_when(
      str_detect(CD_CLASSIF, regex("^A01N\\s*53", ignore_case = FALSE)) ~ "A01N 53/ — Atrativos/Repelentes/Feromônios",
      str_detect(CD_CLASSIF, regex("^A01N\\s*63", ignore_case = FALSE)) ~ "A01N 63/ — Biocidas Biológicos",
      str_detect(CD_CLASSIF, regex("^A01N\\s*65", ignore_case = FALSE)) ~ "A01N 65/ — Extratos Vegetais Biocidas",
      str_detect(CD_CLASSIF, regex("^A01N",       ignore_case = FALSE)) ~ "A01N — Biocidas/Repelentes (Geral)",
      str_detect(CD_CLASSIF, regex("^A01M",       ignore_case = FALSE)) ~ "A01M — Dispositivos/Armadilhas",
      str_detect(CD_CLASSIF, regex("^C12N",       ignore_case = FALSE)) ~ "C12N — Biotecnologia/Micro-organismos",
      TRUE ~ "Outro"
    )
  )

cat("\nRegistros IPC filtrados (controle de pragas):", nrow(ipc_pragas), "\n")

# Pedidos únicos identificados
pedidos_pragas <- unique(ipc_pragas$NO_PEDIDO)
cat("Pedidos únicos:", length(pedidos_pragas), "\n")

# --- 5. INTEGRAÇÃO COM DEMAIS TABELAS -----------------------------------------

# 5.1 Dados de depósito (título, datas, ano)
deposito_pragas <- deposito %>%
  filter(NO_PEDIDO %in% pedidos_pragas)

# 5.2 Depositantes
depositante_pragas <- depositante %>%
  filter(NO_PEDIDO %in% pedidos_pragas)

# 5.3 Inventores
inventor_pragas <- inventor %>%
  filter(NO_PEDIDO %in% pedidos_pragas)

# 5.4 Despachos (situação processual)
despacho_pragas <- despacho %>%
  filter(NO_PEDIDO %in% pedidos_pragas)

# 5.5 PCT
pct_pragas <- pct %>%
  filter(NO_PEDIDO %in% pedidos_pragas)

# 5.6 Prioridade
prioridade_pragas <- prioridade %>%
  filter(NO_PEDIDO %in% pedidos_pragas)

# 5.7 Classificação de andamento
classificado_pragas <- classificado %>%
  filter(NO_PEDIDO %in% pedidos_pragas)

# --- 6. TABELA CONSOLIDADA PRINCIPAL ------------------------------------------
# Une IPC filtrado com dados de depósito e classificação de andamento

# Resumo dos códigos IPC por pedido (concatena múltiplos códigos)
ipc_resumo <- ipc_pragas %>%
  group_by(NO_PEDIDO) %>%
  summarise(
    CODIGOS_IPC   = paste(unique(CD_CLASSIF), collapse = " | "),
    GRUPOS_IPC    = paste(unique(GRUPO_IPC),  collapse = " | "),
    N_CODIGOS_IPC = n_distinct(CD_CLASSIF),
    .groups = "drop"
  )

# Depositante principal (primeiro na ordem)
depositante_principal <- depositante_pragas %>%
  arrange(NO_PEDIDO, NO_ORDEM) %>%
  group_by(NO_PEDIDO) %>%
  slice(1) %>%
  ungroup() %>%
  select(NO_PEDIDO,
         NM_DEPOSITANTE     = NM_COMPLET_PFPJ,
         CD_TIPO_DEPOSITANTE= CD_TIPO_PFPJ,
         CD_PAIS_DEPOSITANTE= CD_PAIS_PFPJ,
         CD_UF_DEPOSITANTE  = CD_UF_PFPJ,
         NM_CIDADE_DEPOSITANTE = NM_CIDADE_PFPJ,
         UNIVERSIDADE       = Universidade_Identificada,
         SIGLA_UNIV         = Sigla_Identificada)

# Último despacho (mais recente por data de publicação)
ultimo_despacho <- despacho_pragas %>%
  arrange(NO_PEDIDO, desc(DT_PUBLICACAO)) %>%
  group_by(NO_PEDIDO) %>%
  slice(1) %>%
  ungroup() %>%
  select(NO_PEDIDO,
         CD_ULTIMO_DESPACHO = CD_DESPACH_RPI,
         DS_ULTIMO_DESPACHO = DS_TIPO_DESPACH,
         DT_ULTIMO_DESPACHO = DT_PUBLICACAO)

# Consolidação
df_consolidado <- deposito_pragas %>%
  left_join(ipc_resumo,          by = "NO_PEDIDO") %>%
  left_join(depositante_principal,by = "NO_PEDIDO") %>%
  left_join(ultimo_despacho,      by = "NO_PEDIDO") %>%
  left_join(classificado_pragas %>%
              select(NO_PEDIDO, CATEGORIA_PRELIMINAR, CATEGORIA_FINAL),
            by = "NO_PEDIDO") %>%
  arrange(ANO, NO_PEDIDO)

cat("\nLinhas na tabela consolidada:", nrow(df_consolidado), "\n")

# --- 7. RESUMO ESTATÍSTICO ----------------------------------------------------

cat("\n--- Distribuição por Grupo IPC ---\n")
ipc_pragas %>%
  count(GRUPO_IPC, sort = TRUE) %>%
  print()

if (nrow(df_consolidado) > 0) {
  cat("\n--- Distribuição por Ano de Depósito ---\n")
  df_consolidado %>%
    count(ANO, sort = FALSE) %>%
    print()
  
  cat("\n--- Top 10 Depositantes ---\n")
  depositante_pragas %>%
    count(NM_COMPLET_PFPJ, sort = TRUE) %>%
    slice_head(n = 10) %>%
    print()
}

# --- 8. EXPORTAÇÃO DOS RESULTADOS ---------------------------------------------
# Cria pasta de saída (se não existir)
dir.create("resultados_controle_pragas", showWarnings = FALSE)

# 8.1 Excel com múltiplas abas
write_xlsx(
  list(
    "Consolidado"   = df_consolidado,
    "IPC_Filtrado"  = ipc_pragas,
    "Depositantes"  = depositante_pragas,
    "Inventores"    = inventor_pragas,
    "Despachos"     = despacho_pragas,
    "PCT"           = pct_pragas,
    "Prioridade"    = prioridade_pragas,
    "Classificacao" = classificado_pragas
  ),
  path = "resultados_controle_pragas/patentes_controle_pragas.xlsx"
)

# 8.2 CSVs individuais
write_csv2(df_consolidado,   "resultados_controle_pragas/consolidado.csv")
write_csv2(ipc_pragas,       "resultados_controle_pragas/ipc_filtrado.csv")
write_csv2(depositante_pragas,"resultados_controle_pragas/depositantes.csv")

cat("\n✓ Arquivos exportados em: resultados_controle_pragas/\n")
cat("  - patentes_controle_pragas.xlsx  (todas as abas)\n")
cat("  - consolidado.csv\n")
cat("  - ipc_filtrado.csv\n")
cat("  - depositantes.csv\n")
cat("\nScript concluído com sucesso!\n")

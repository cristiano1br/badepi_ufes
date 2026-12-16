##### Configuração única do projeto
##### Todos os scripts assumem o diretório de trabalho na raiz do repositório.

if (!file.exists("ref/universidades.csv")) {
  stop("Execute a partir da raiz do repositório (onde está run_all.R).")
}

suppressPackageStartupMessages({
  library(tidyverse)
  library(arrow)
})

# --- Caminhos -----------------------------------------------------------------
DIR_RAW    <- "data/data_raw"
DIR_TIDY   <- "data/data_tidy"
DIR_REF    <- "ref"
DIR_OUTPUT <- "output"
# Amostra conferida à mão no portal do INPI (sorteada por R/07, lida por R/06)
ARQUIVO_VALIDACAO <- "validacao/amostra_validacao_inpi.csv"
dir.create(DIR_TIDY,   showWarnings = FALSE, recursive = TRUE)
dir.create(DIR_OUTPUT, showWarnings = FALSE, recursive = TRUE)

# --- Fonte de dados -----------------------------------------------------------
BADEPI_VERSAO <- "BADEPI v11 (INPI)"
BADEPI_URL    <- "https://www.gov.br/inpi/pt-br/inpi-data/dados-e-series-temporais/badepi"
# Data em que os CSVs de data/data_raw foram baixados (citada nas Referências).
# PREENCHER: o artigo anterior citava "15 fev. 2024", incompatível com a v11 (despachos até 2025).
BADEPI_ACESSO <- "17 fev. 2026"

# Arquivo bruto -> encoding (verificado com `file`: deposito é UTF-8, os de
# pessoas/despachos são ISO-8859-1, os demais são ASCII).
ARQUIVOS_RAW <- tribble(
  ~tabela,       ~arquivo,                              ~encoding,
  "deposito",    "badepiv11_ptn_deposito.csv",          "UTF-8",
  "depositante", "badepiv11_ptn_depositante.csv",       "ISO-8859-1",
  "despacho",    "badepiv11_ptn_despacho.csv",          "ISO-8859-1",
  "inventor",    "badepiv11_ptn_inventor.csv",          "ISO-8859-1",
  "ipc",         "badepiv11_ptn_ipc_campo_tec.csv",     "UTF-8",
  "pct",         "badepiv11_ptn_pct.csv",               "UTF-8",
  "prioridade",  "badepiv11_ptn_prioridade.csv",        "UTF-8"
)

# --- Recorte da amostra -------------------------------------------------------
ANO_INICIO <- 2000L   # ANO = ano de DT_ENTRADA_INPI (data de depósito no Brasil)
ANO_FIM    <- 2024L

# Natureza pelo prefixo de NO_PEDIDO.
# Numeração antiga: PI (invenção), MU (modelo de utilidade), C1/C2... (certificado de adição).
# Numeração BR desde 2012: 10/11/12 = PI (direto/PCT/dividido), 20/21/22 = MU, 13 = certificado de adição.
natureza_pedido <- function(no_pedido) {
  p <- str_sub(no_pedido, 1, 2)
  case_when(
    p %in% c("PI", "10", "11", "12") ~ "PI",
    p %in% c("MU", "20", "21", "22") ~ "MU",
    str_detect(p, "^C[0-9]") | p == "13" ~ "Certificado de adição",
    TRUE ~ "Inválido"
  )
}
NATUREZAS_INCLUIDAS <- c("PI", "MU")

# --- Classificação do status --------------------------------------------------
# Data de corte = último despacho publicado na BADEPI v11 (verificado: 31/12/2025).
DATA_REFERENCIA <- as.Date("2025-12-31")
# Regra antiga dos scripts: pedido "em tramitação" sem nenhum despacho há mais de N meses
# seria tratado como arquivado. DESLIGADA: ~90% dos casos atingidos têm como último
# despacho 3.1 (publicação do pedido) e aguardam exame — é o backlog do INPI, não
# abandono. Mantida apenas como análise de sensibilidade (output/sensibilidade_inatividade.csv).
APLICAR_REGRA_INATIVIDADE <- FALSE
MESES_INATIVIDADE         <- 40

ORDEM_STATUS <- c("Tramitação", "Concedido", "Indeferido", "Arquivado", "Encerrado", "Extinto")
ORDEM_REGIAO <- c("Sudeste", "Nordeste", "Sul", "Centro-Oeste", "Norte")

# Categorias de referência da regressão logística
REF_REGIAO <- "Centro-Oeste"
REF_CAMPO  <- "Química de alimentos"

# --- Utilitários --------------------------------------------------------------
ler_parquet  <- function(nome) read_parquet(file.path(DIR_TIDY, paste0(nome, ".parquet")))
gravar_parquet <- function(df, nome) write_parquet(df, file.path(DIR_TIDY, paste0(nome, ".parquet")))

# Padronização de texto: maiúsculas, sem acentos, espaços normalizados
limpar_texto <- function(texto) {
  texto %>% str_to_upper() %>% stringi::stri_trans_general("Latin-ASCII") %>% str_squish()
}

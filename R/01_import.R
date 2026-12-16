##### 01 - Importação dos microdados brutos da BADEPI
##### Lê cada CSV com o encoding correto, remove espaços (inclusive dentro de
##### aspas) e grava em parquet. Todas as colunas são lidas como texto.

source("R/config.R")

ler_badepi <- function(arquivo, encoding) {
  read_delim(file.path(DIR_RAW, arquivo), delim = ";",
             locale = locale(encoding = encoding),
             col_types = cols(.default = col_character()),
             escape_double = FALSE, trim_ws = TRUE, na = c("", "NA"),
             show_col_types = FALSE, progress = FALSE) %>%
    mutate(across(everything(), ~ na_if(str_squish(.x), "")))
}

for (i in seq_len(nrow(ARQUIVOS_RAW))) {
  tab <- ARQUIVOS_RAW$tabela[i]
  df  <- ler_badepi(ARQUIVOS_RAW$arquivo[i], ARQUIVOS_RAW$encoding[i])
  # Nomes padronizados (o arquivo IPC traz sufixo _CASE)
  names(df) <- str_remove(names(df), "_CASE$")
  stopifnot("NO_PEDIDO" %in% names(df))
  gravar_parquet(df, paste0("raw_", tab))
  message(sprintf("%-12s %9d linhas", tab, nrow(df)))
}

# Checagem de encoding: títulos não devem conter sequências típicas de UTF-8 lido como Latin-1
titulos <- ler_parquet("raw_deposito")$NM_TITULO_PATENTE
n_mojibake <- sum(str_detect(titulos, "Ã[\u0080-¿]|Ã[‡‰“•š]"), na.rm = TRUE)
message("Títulos com possível erro de encoding: ", n_mojibake)

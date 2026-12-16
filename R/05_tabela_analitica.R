##### 05 - Tabela analítica: 1 linha por pedido
#####
##### Campo tecnológico principal = campo WIPO (35 campos, tabela de
##### correspondência IPC do INPI) da primeira classificação IPC do pedido
##### (menor NO_ORDEM_CLASSE com campo informado). Pedidos sem IPC ficam como
##### "Sem classificação" e saem das análises por campo.
##### Região = região da sede da universidade identificada (ref/universidades.csv).

source("R/config.R")

campos <- read_csv(file.path(DIR_REF, "campos_tecnologicos.csv"), show_col_types = FALSE,
                   col_types = cols(CAMPO_TEC = "i", .default = "c"))

campo_principal <- ler_parquet("amostra_ipc") %>%
  mutate(NO_ORDEM_CLASSE = as.integer(NO_ORDEM_CLASSE),
         CAMPO_TEC = as.integer(CAMPO_TEC)) %>%
  filter(!is.na(CAMPO_TEC)) %>%
  group_by(NO_PEDIDO) %>%
  summarise(n_campos = n_distinct(CAMPO_TEC),
            CAMPO_TEC = CAMPO_TEC[which.min(NO_ORDEM_CLASSE)],
            .groups = "drop") %>%
  left_join(campos, by = "CAMPO_TEC")
stopifnot(!anyNA(campo_principal$Campo))

analitica <- ler_parquet("amostra_base") %>%
  select(NO_PEDIDO, ANO, Natureza, DT_ENTRADA_INPI, DT_DEPOSITO, NM_TITULO_PATENTE,
         Universidade, Sigla, UF = UF_Univ, Regiao) %>%
  left_join(ler_parquet("status"), by = "NO_PEDIDO") %>%
  left_join(campo_principal, by = "NO_PEDIDO") %>%
  mutate(
    Regiao   = factor(Regiao, levels = ORDEM_REGIAO),
    Campo    = coalesce(Campo, "Sem classificação"),
    Setor    = coalesce(Setor, "Sem classificação"),
    CONCEDIDO = as.integer(STATUS == "Concedido"),
    DECIDIDO  = STATUS != "Tramitação",
    # Tempo entre a entrada no INPI e o despacho que definiu o status (pedidos decididos)
    MESES_ATE_DECISAO = if_else(DECIDIDO & !is.na(DT_STATUS),
                                time_length(interval(as_date(DT_ENTRADA_INPI), DT_STATUS), "months"),
                                NA_real_)
  )

stopifnot(!anyDuplicated(analitica$NO_PEDIDO),
          !anyNA(analitica$Regiao), !anyNA(analitica$STATUS),
          nrow(analitica) == nrow(ler_parquet("amostra_base")))

gravar_parquet(analitica, "analitica")
write_delim(select(analitica, -NM_TITULO_PATENTE), file.path(DIR_OUTPUT, "tabela_analitica.csv"), delim = ";")

message("Pedidos: ", nrow(analitica),
        " | com campo tecnológico: ", sum(analitica$Campo != "Sem classificação"),
        " | decididos: ", sum(analitica$DECIDIDO))

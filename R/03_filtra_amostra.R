##### 03 - Recorte da amostra
##### Pedidos com universidade federal como 1º depositante, de natureza PI ou MU,
##### com ANO (ano de entrada no INPI) entre ANO_INICIO e ANO_FIM.
##### Grava a tabela-base (1 linha por pedido), as tabelas filhas filtradas e o
##### fluxo de seleção usado na Metodologia.

source("R/config.R")

pedido_universidade <- ler_parquet("pedido_universidade")

deposito <- ler_parquet("raw_deposito") %>%
  distinct(NO_PEDIDO, .keep_all = TRUE) %>%          # há 1 pedido duplicado no bruto
  mutate(ANO = as.integer(ANO),
         DT_ENTRADA_INPI = dmy_hm(DT_ENTRADA_INPI, quiet = TRUE),
         DT_DEPOSITO     = dmy_hm(DT_DEPOSITO, quiet = TRUE),
         Natureza        = natureza_pedido(NO_PEDIDO))

etapa1 <- deposito %>% inner_join(pedido_universidade, by = "NO_PEDIDO")
etapa2 <- etapa1  %>% filter(between(ANO, ANO_INICIO, ANO_FIM))
amostra <- etapa2 %>% filter(Natureza %in% NATUREZAS_INCLUIDAS)

fluxo <- tibble(
  etapa = c("Pedidos com universidade federal como 1º depositante (BADEPI completa)",
            "Com registro na tabela de depósitos",
            paste0("Depositados entre ", ANO_INICIO, " e ", ANO_FIM),
            "Natureza PI ou MU (exclui certificados de adição e numeração inválida)"),
  n = c(nrow(pedido_universidade), nrow(etapa1), nrow(etapa2), nrow(amostra))
)
write_csv(fluxo, file.path(DIR_OUTPUT, "fluxo_amostra.csv"))
print(fluxo)
print(count(etapa2, Natureza))

stopifnot(!anyDuplicated(amostra$NO_PEDIDO), !anyNA(amostra$ANO))
gravar_parquet(amostra, "amostra_base")

# Tabelas filhas restritas à amostra
for (tab in c("despacho", "ipc", "inventor", "pct", "prioridade")) {
  ler_parquet(paste0("raw_", tab)) %>%
    semi_join(amostra, by = "NO_PEDIDO") %>%
    gravar_parquet(paste0("amostra_", tab))
}

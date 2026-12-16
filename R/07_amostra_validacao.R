##### 07 - Amostra para validação manual no portal do INPI (pePI)
##### Sorteia 30 pedidos, estratificados por status, mais casos em que a máquina
##### de estados diverge da regra antiga (último despacho). A planilha é
##### preenchida à mão e fica versionada em validacao/. Não faz parte de
##### run_all.R e não sobrescreve uma planilha já existente.

source("R/config.R")

SEMENTE <- 20260217
N_POR_STATUS <- 4
N_DIVERGENTES <- 6
arquivo <- "validacao/amostra_validacao_inpi.csv"

if (file.exists(arquivo)) {
  stop("Já existe ", arquivo, ". Apague-o manualmente para sortear de novo.")
}
dir.create("validacao", showWarnings = FALSE)

analitica <- ler_parquet("analitica")
depositante <- ler_parquet("pedido_universidade") |>
  select(NO_PEDIDO, NM_COMPLET_PFPJ)

set.seed(SEMENTE)

divergentes <- analitica |>
  filter(STATUS != STATUS_REGRA_ANTIGA) |>
  slice_sample(n = N_DIVERGENTES) |>
  mutate(estrato = "Diverge da regra antiga")

por_status <- analitica |>
  filter(!NO_PEDIDO %in% divergentes$NO_PEDIDO) |>
  group_by(STATUS) |>
  slice_sample(n = N_POR_STATUS) |>
  ungroup() |>
  mutate(estrato = paste("Status:", STATUS))

amostra <- bind_rows(por_status, divergentes) |>
  left_join(depositante, by = "NO_PEDIDO") |>
  transmute(
    estrato, NO_PEDIDO, ANO, Natureza,
    depositante_badepi = NM_COMPLET_PFPJ,
    Sigla, Universidade,
    status_calculado = STATUS,
    despacho_status = CD_DESPACHO_STATUS,
    data_status = as.Date(DT_STATUS),
    status_regra_antiga = STATUS_REGRA_ANTIGA,
    ultimo_despacho = CD_ULTIMO_DESPACHO,
    campo_principal = Campo,
    # a preencher no portal do INPI
    universidade_ok = NA_character_,   # S/N
    status_inpi = NA_character_,       # situação mostrada no pePI
    status_ok = NA_character_,         # S/N
    observacao = NA_character_
  )

stopifnot(nrow(amostra) == N_POR_STATUS * length(unique(analitica$STATUS)) + N_DIVERGENTES,
          !anyDuplicated(amostra$NO_PEDIDO))

write_excel_csv2(amostra, arquivo, na = "")
message("Amostra gravada em ", arquivo, " (", nrow(amostra), " pedidos)")
print(count(amostra, estrato))

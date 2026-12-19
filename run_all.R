##### Executa o pipeline completo, do CSV bruto às saídas usadas no artigo.
##### Uso (na raiz do repositório):
#####   Rscript run_all.R
#####   quarto render paper/artigo.qmd
##### Cada etapa roda em ambiente próprio e só se comunica pelos arquivos em
##### data/data_tidy/ e output/.

etapas <- c(
  "R/01_import.R",
  "R/02_identifica_universidades.R",
  "R/03_filtra_amostra.R",
  "R/04_status.R",
  "R/05_tabela_analitica.R",
  "R/06_analises.R",
  "R/08_arquivos_editaveis.R"   # gráficos e tabelas editáveis para a diagramação
)

# Permite recomeçar de uma etapa: Rscript run_all.R 3
inicio <- as.integer(commandArgs(trailingOnly = TRUE)[1])
if (is.na(inicio)) inicio <- 1L

for (etapa in etapas[inicio:length(etapas)]) {
  message("\n==== ", etapa, " ====")
  t0 <- Sys.time()
  source(etapa, local = new.env(), encoding = "UTF-8")
  message(sprintf("(%.0f s)", as.numeric(difftime(Sys.time(), t0, units = "secs"))))
}

writeLines(capture.output(sessionInfo()), "output/sessionInfo.txt")

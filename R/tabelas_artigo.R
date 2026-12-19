##### Conteúdo das tabelas, quadros e gráficos do artigo, com títulos e fontes.
##### Fonte única para paper/artigo.qmd (versão Word) e R/08_arquivos_editaveis.R
##### (Excel e PowerPoint editáveis), para que as duas versões não divirjam.
##### Uso: source("R/tabelas_artigo.R"); el <- elementos_artigo(res)

suppressPackageStartupMessages({ library(dplyr); library(tidyr) })

.fn <- function(x) format(round(x), big.mark = ".", decimal.mark = ",", scientific = FALSE, trim = TRUE)
.fp <- function(x, d = 1) formatC(x, format = "f", digits = d, big.mark = ".", decimal.mark = ",")
.fa <- function(x, d = 1) formatC(x, format = "f", digits = d, decimal.mark = ",")

FONTE_BADEPI <- "Fonte: Autores (2026), com base nos dados da BADEPI/INPI."

elementos_artigo <- function(res) {
  N <- res$n_total
  periodo <- paste0(res$meta$ano_inicio, "-", res$meta$ano_fim)

  # Quadro 1 ------------------------------------------------------------------
  desc_status <- c(
    Concedido  = "Pedidos que obtiveram êxito no exame técnico, incluindo patentes expedidas e pedidos deferidos.",
    Indeferido = "Pedidos rejeitados após exame de mérito (novidade, atividade inventiva, aplicação industrial).",
    Arquivado  = "Processos arquivados sem decisão de mérito: desistências, falta de pagamento, abandono processual.",
    Encerrado  = "Pedidos não aceitos formalmente (numeração anulada).",
    Extinto    = "Patentes concedidas que perderam a validade por término do prazo, renúncia, falta de pagamento ou nulidade.",
    Reabre     = "Despachos que anulam a decisão anterior; o pedido volta à condição \"Em tramitação\".",
    `Em tramitação` = "Pedidos sem despacho com efeito jurídico ou cuja última decisão foi anulada.")
  quadro1 <- res$codigos_status |>
    group_by(efeito) |>
    summarise(codigos = paste0(codigo, " (", descricao, ")", collapse = "; "), .groups = "drop") |>
    bind_rows(tibble(efeito = "Em tramitação", codigos = "Demais despachos intermediários.")) |>
    mutate(efeito = factor(efeito, levels = names(desc_status)), definicao = desc_status[as.character(efeito)]) |>
    arrange(efeito) |>
    mutate(efeito = recode(as.character(efeito), Reabre = "Reabertura")) |>
    select(Status = efeito, `Definição operacional` = definicao, `Códigos de despacho (INPI)` = codigos)

  # Tabela 1 ------------------------------------------------------------------
  tabela1 <- res$tab_status |>
    transmute(`Status jurídico` = as.character(STATUS), `Quantidade de pedidos` = .fn(n),
              `Percentual do total (%)` = .fp(pct, 2), `Ano médio de depósito` = .fa(ano_medio)) |>
    bind_rows(tibble(`Status jurídico` = "Total", `Quantidade de pedidos` = .fn(N),
                     `Percentual do total (%)` = "100,00", `Ano médio de depósito` = "-"))

  # Tabela 2 ------------------------------------------------------------------
  tabela2 <- res$regioes |>
    left_join(res$taxas_regiao, by = "Regiao") |>
    left_join(res$tramitacao_regiao, by = "Regiao") |>
    transmute(`Região` = as.character(Regiao), `Pedidos` = .fn(n), `% do total` = .fp(pct),
              `% em tramitação` = .fp(pct_tramitacao), `Pedidos decididos` = .fn(n_decididos),
              `Concessão (%)` = .fp(concessao), `Indeferimento (%)` = .fp(indeferimento),
              `Arquivamento (%)` = .fp(arquivamento))

  # Tabela 3 ------------------------------------------------------------------
  tabela3 <- res$logit |>
    mutate(sig = case_when(p.value < 0.001 ~ "***", p.value < 0.01 ~ "**", p.value < 0.05 ~ "*", TRUE ~ ""),
           ordem_grupo = match(grupo, c("Região da universidade", "Campo tecnológico principal", "Controle"))) |>
    arrange(ordem_grupo, desc(estimate)) |>
    transmute(grupo, `Variável` = variavel, `OR` = .fp(estimate, 3),
              `IC 95%` = paste0("[", .fp(conf.low, 3), " – ", .fp(conf.high, 3), "]"),
              `Valor-p` = paste(if_else(p.value < 0.001, "< 0,001", .fp(p.value, 3)), sig))

  # Gráfico 1: 15 campos com mais pedidos -------------------------------------
  grafico1 <- head(res$campos, 15) |>
    transmute(`Campo tecnológico` = Campo, Setor, `Número de pedidos` = n, `Percentual (%)` = round(pct, 1))

  # Gráfico 2: pedidos por ano e região (formato largo: uma coluna por região) -
  grafico2 <- res$por_ano_regiao |>
    mutate(Regiao = factor(Regiao, levels = as.character(res$regioes$Regiao))) |>
    arrange(Regiao) |>
    pivot_wider(names_from = Regiao, values_from = n, values_fill = 0) |>
    arrange(ANO) |>
    rename(`Ano de depósito` = ANO)

  list(
    quadro1 = list(titulo = "Quadro 1 – Classificação dos pedidos de patente segundo os despachos publicados.",
                   dados = quadro1,
                   fonte = "Fonte: Autores (2026), com base nos códigos de despacho da RPI."),
    tabela1 = list(titulo = paste0("Tabela 1 – Distribuição dos pedidos de patente por status jurídico (", periodo, ")"),
                   dados = tabela1, fonte = FONTE_BADEPI),
    grafico1 = list(titulo = "Gráfico 1 – Principais campos tecnológicos dos pedidos de patente das universidades federais (Top 15)",
                    dados = grafico1, fonte = FONTE_BADEPI),
    tabela2 = list(titulo = "Tabela 2 – Distribuição regional dos pedidos e taxas de decisão entre os pedidos decididos",
                   dados = tabela2,
                   fonte = paste("Fonte: Autores (2026), com base nos dados da BADEPI/INPI. Nota: as taxas de concessão,",
                                 "indeferimento e arquivamento são calculadas sobre os pedidos com decisão final;",
                                 "as demais decisões (encerramento e extinção) completam 100%.")),
    grafico2 = list(titulo = "Gráfico 2 – Evolução anual dos depósitos de patentes das universidades federais por região",
                    dados = grafico2, fonte = FONTE_BADEPI),
    tabela3 = list(titulo = "Tabela 3 – Resultados do modelo de regressão logística para a probabilidade de concessão de patentes das universidades federais",
                   dados = tabela3,
                   fonte = paste0("Fonte: Autores (2026). Notas: n = ", .fn(res$logit_n), " pedidos decididos, dos quais ",
                                  .fn(res$logit_n_concedidos), " concedidos. Variável dependente: concessão (1 = concedida; ",
                                  "0 = indeferida, arquivada, encerrada ou extinta). Categorias de referência: região ",
                                  res$meta$ref_regiao, " e campo ", res$meta$ref_campo, ". OR > 1 indica maior chance de ",
                                  "concessão em relação à categoria de referência. *** p < 0,001; ** p < 0,01; * p < 0,05."))
  )
}

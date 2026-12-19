##### Arquivos editáveis de todos os quadros, tabelas e gráficos do artigo,
##### para a diagramação final na revista.
##### Entrada: output/resultados.rds (etapa 06). Conteúdo, títulos e fontes vêm de
##### R/tabelas_artigo.R, os mesmos usados por paper/artigo.qmd.
##### Saídas em output/editaveis/:
#####   graficos_e_tabelas.xlsx  uma aba por elemento; gráficos nativos do Excel
#####                            ligados às células (editar os dados atualiza o gráfico)
#####   graficos.pptx            gráficos nativos do PowerPoint (dados em "Editar dados")
#####   tabelas.docx             quadro e tabelas como tabelas do Word
#####   grafico1_campos.png, grafico2_regioes.png  imagens em 300 dpi (as do artigo)

source("R/config.R", encoding = "UTF-8")
source("R/tabelas_artigo.R", encoding = "UTF-8")
suppressPackageStartupMessages({ library(openxlsx2); library(mschart); library(officer); library(flextable) })

res <- readRDS(file.path(DIR_OUTPUT, "resultados.rds"))
el  <- elementos_artigo(res)
dir_ed <- file.path(DIR_OUTPUT, "editaveis")
dir.create(dir_ed, showWarnings = FALSE, recursive = TRUE)

AZUL <- "#3B6EA8"
# Mesmas cores, marcadores e linhas do Gráfico 2 do artigo (R/06_analises.R)
cores_reg   <- c(Sudeste = "#0072B2", Nordeste = "#D55E00", Sul = "#009E73", `Centro-Oeste` = "#CC79A7", Norte = "#E69F00")
simbolo_reg <- c(Sudeste = "circle", Nordeste = "triangle", Sul = "square", `Centro-Oeste` = "diamond", Norte = "x")
# (mschart só tem solid/dashed/dotted: Centro-Oeste fica tracejado e se distingue pela cor e pelo marcador)
linha_reg   <- c(Sudeste = "solid", Nordeste = "solid", Sul = "dashed", `Centro-Oeste` = "dashed", Norte = "dotted")

# Tabela 3 achatada: uma linha de título para cada grupo, como no artigo
tab3_plana <- function(d) {
  bind_rows(lapply(unique(d$grupo), function(g)
    bind_rows(tibble(`Variável` = g), select(filter(d, grupo == g), -grupo)))) |>
    mutate(across(everything(), ~ coalesce(.x, "")))
}
el$tabela3$plana <- tab3_plana(el$tabela3$dados)

# ------------------------------------------------------------------ gráficos
g1_dados <- el$grafico1$dados

grafico1_ms <- function(dados) {
  ms_barchart(dados, x = "Campo tecnológico", y = "Número de pedidos") |>
    chart_settings(dir = "horizontal", grouping = "clustered", gap_width = 35) |>
    chart_data_fill(values = c(`Número de pedidos` = AZUL)) |>
    chart_data_stroke(values = c(`Número de pedidos` = AZUL)) |>
    chart_data_labels(show_val = TRUE, position = "outEnd", num_fmt = "#,##0") |>
    chart_labels_text(values = fp_text(font.size = 8)) |>
    chart_ax_x(orientation = "maxMin") |>                     # maior campo no topo
    chart_ax_y(num_fmt = "#,##0", crosses = "max") |>         # eixo de valores embaixo
    chart_labels(xlab = NULL, ylab = "Número de pedidos") |>
    chart_theme(legend_position = "n", grid_major_line_x = fp_border(style = "none"),
                axis_title_y = fp_text(font.size = 10), axis_text_x = fp_text(font.size = 8),
                axis_text_y = fp_text(font.size = 8))
}

grafico2_ms <- function(dados) {
  regs <- setdiff(names(dados), "Ano de depósito")
  dados$`Ano de depósito` <- as.character(dados$`Ano de depósito`)
  ms_linechart(dados, x = "Ano de depósito", y = regs, asis = TRUE) |>
    chart_settings(style = "lineMarker") |>
    chart_data_smooth(values = setNames(rep(0, length(regs)), regs)) |>
    chart_data_stroke(values = cores_reg[regs]) |>
    chart_data_fill(values = cores_reg[regs]) |>
    chart_data_symbol(values = simbolo_reg[regs]) |>
    chart_data_line_style(values = linha_reg[regs]) |>
    chart_data_line_width(values = setNames(rep(1.75, length(regs)), regs)) |>
    chart_data_size(values = setNames(rep(5, length(regs)), regs)) |>
    chart_ax_y(num_fmt = "#,##0") |>
    chart_labels(xlab = "Ano de depósito", ylab = "Número de pedidos") |>
    chart_ax_x(rotation = -45) |>
    chart_theme(legend_position = "b", grid_major_line_x = fp_border(style = "none"), title_y_rot = 270,
                axis_title_x = fp_text(font.size = 10), axis_title_y = fp_text(font.size = 10),
                axis_text_x = fp_text(font.size = 8), axis_text_y = fp_text(font.size = 8),
                legend_text = fp_text(font.size = 9))
}

# ---------------------------------------------------------------------- Excel
wb <- wb_workbook(creator = "Autores") |> wb_set_base_font(font_size = 10, font_name = "Times New Roman")

leia <- tibble(
  Aba = c("Quadro 1", "Tabela 1", "Gráfico 1", "Tabela 2", "Gráfico 2", "Tabela 3"),
  `Conteúdo` = sapply(el[c("quadro1", "tabela1", "grafico1", "tabela2", "grafico2", "tabela3")], `[[`, "titulo"))
wb <- wb |> wb_add_worksheet("Leia-me") |>
  wb_add_data(x = "Arquivos editáveis dos quadros, tabelas e gráficos do artigo (uma aba por elemento).", dims = "A1") |>
  wb_add_data(x = "Nos gráficos, os dados ficam nas células à esquerda; o gráfico do Excel é ligado a elas.", dims = "A2") |>
  wb_add_data(x = leia, start_row = 4) |>
  wb_add_font(dims = "A1", bold = TRUE) |>
  wb_add_font(dims = "A4:B4", bold = TRUE) |>
  wb_set_col_widths(cols = 1:2, widths = c(12, 120))

# Escreve título, tabela e fonte; devolve a linha final da tabela
aba_tabela <- function(wb, aba, item, dados, larguras, quebra = FALSE, negrito_linhas = integer()) {
  ini <- 3; fim <- ini + nrow(dados); nc <- ncol(dados)
  area <- wb_dims(rows = ini:fim, cols = seq_len(nc))
  wb <- wb |> wb_add_worksheet(aba) |>
    wb_add_data(x = item$titulo, dims = "A1") |>
    wb_add_font(dims = "A1", bold = TRUE) |>
    wb_add_data(x = dados, start_row = ini) |>
    wb_add_font(dims = wb_dims(rows = ini, cols = seq_len(nc)), bold = TRUE) |>
    wb_add_border(dims = wb_dims(rows = ini, cols = seq_len(nc)),
                  top_border = "thin", bottom_border = "thin", left_border = NULL, right_border = NULL,
                  inner_hgrid = NULL, inner_vgrid = NULL) |>
    wb_add_border(dims = wb_dims(rows = fim, cols = seq_len(nc)),
                  top_border = NULL, bottom_border = "thin", left_border = NULL, right_border = NULL,
                  inner_hgrid = NULL, inner_vgrid = NULL) |>
    wb_add_cell_style(dims = area, vertical = "top", wrap_text = if (quebra) "1" else NULL) |>
    wb_add_data(x = item$fonte, dims = paste0("A", fim + 2)) |>
    wb_set_col_widths(cols = seq_len(nc), widths = larguras)
  for (i in negrito_linhas) wb <- wb |> wb_add_font(dims = wb_dims(rows = ini + i, cols = seq_len(nc)), bold = TRUE)
  wb
}

wb <- aba_tabela(wb, "Quadro 1", el$quadro1, el$quadro1$dados, c(14, 45, 80), quebra = TRUE)
wb <- aba_tabela(wb, "Tabela 1", el$tabela1, el$tabela1$dados, c(18, 22, 24, 22),
                 negrito_linhas = nrow(el$tabela1$dados))

# Gráfico 1: dados (A:E) + gráfico ligado às células
g1_xlsx <- g1_dados
wb <- aba_tabela(wb, "Gráfico 1", el$grafico1, g1_xlsx, c(55, 28, 18, 14))
wb <- wb |>
  wb_add_numfmt(sheet = "Gráfico 1", dims = wb_dims(rows = 4:(3 + nrow(g1_xlsx)), cols = 3), numfmt = "#,##0") |>
  wb_add_numfmt(sheet = "Gráfico 1", dims = wb_dims(rows = 4:(3 + nrow(g1_xlsx)), cols = 4), numfmt = "0.0")
d1 <- wb_data(wb, sheet = "Gráfico 1", dims = wb_dims(x = g1_xlsx, from_row = 3))
wb <- wb |> wb_add_mschart(sheet = "Gráfico 1", dims = "F3:Q30", graph = grafico1_ms(d1))

wb <- aba_tabela(wb, "Tabela 2", el$tabela2, el$tabela2$dados, c(14, 10, 11, 15, 17, 14, 17, 17))

# Gráfico 2: dados no formato largo (uma coluna por região) + gráfico ligado às células
g2_xlsx <- el$grafico2$dados
wb <- aba_tabela(wb, "Gráfico 2", el$grafico2, g2_xlsx, c(16, rep(13, ncol(g2_xlsx) - 1)))
d2 <- wb_data(wb, sheet = "Gráfico 2", dims = wb_dims(x = g2_xlsx, from_row = 3))
wb <- wb |> wb_add_mschart(sheet = "Gráfico 2", dims = "H3:T28", graph = grafico2_ms(d2))

linhas_grupo <- which(el$tabela3$plana$OR == "")
wb <- aba_tabela(wb, "Tabela 3", el$tabela3, el$tabela3$plana, c(58, 10, 22, 14), negrito_linhas = linhas_grupo)

arq_xlsx <- file.path(dir_ed, "graficos_e_tabelas.xlsx")
wb_save(wb, arq_xlsx, overwrite = TRUE)

# ----------------------------------------------------------------- PowerPoint
slide_grafico <- function(ppt, titulo, grafico, fonte) {
  ppt |> add_slide(layout = "Title and Content", master = "Office Theme") |>
    ph_with(value = fpar(ftext(titulo, fp_text(font.size = 16, bold = TRUE))), location = ph_location_type("title")) |>
    ph_with(value = grafico, location = ph_location(left = 0.4, top = 1.4, width = 9.2, height = 5.3)) |>
    ph_with(value = fpar(ftext(fonte, fp_text(font.size = 10))), location = ph_location(left = 0.4, top = 6.8, width = 9.2, height = 0.4))
}
d2_ppt <- el$grafico2$dados
ppt <- read_pptx() |>
  slide_grafico(el$grafico1$titulo, grafico1_ms(g1_dados), el$grafico1$fonte) |>
  slide_grafico(el$grafico2$titulo, grafico2_ms(d2_ppt), el$grafico2$fonte)
arq_pptx <- file.path(dir_ed, "graficos.pptx")
print(ppt, target = arq_pptx)

# ----------------------------------------------------------------------- Word
ft <- function(d) d |> flextable() |> font(fontname = "Times New Roman", part = "all") |>
  fontsize(size = 10, part = "all") |> theme_booktabs() |> autofit()
doc <- read_docx()
blocos <- list(
  list(el$quadro1, ft(el$quadro1$dados) |> width(j = 1:3, width = c(1, 2.2, 3.3)) |> fontsize(size = 8, part = "body")),
  list(el$tabela1, ft(el$tabela1$dados) |> bold(i = nrow(el$tabela1$dados))),
  list(el$tabela2, ft(el$tabela2$dados)),
  list(el$tabela3, el$tabela3$dados |> as_grouped_data(groups = "grupo") |> as_flextable(hide_grouplabel = TRUE) |>
         font(fontname = "Times New Roman", part = "all") |> fontsize(size = 9, part = "all") |>
         theme_booktabs() |> bold(i = ~ !is.na(grupo), part = "body") |> autofit()))
for (k in seq_along(blocos)) {
  b <- blocos[[k]]
  doc <- doc |> body_add_par(b[[1]]$titulo) |> body_add_flextable(b[[2]]) |> body_add_par(b[[1]]$fonte)
  if (k < length(blocos)) doc <- body_add_break(doc)
}
arq_docx <- file.path(dir_ed, "tabelas.docx")
print(doc, target = arq_docx)

# ------------------------------------------------------------ imagens 300 dpi
invisible(file.copy(file.path(DIR_OUTPUT, "figuras", c("grafico1_campos.png", "grafico2_regioes.png")), dir_ed, overwrite = TRUE))

stopifnot(file.exists(arq_xlsx, arq_pptx, arq_docx))
message("Arquivos editáveis em ", dir_ed, ": ", paste(list.files(dir_ed), collapse = ", "))

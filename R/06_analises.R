##### 06 - Análises do artigo
##### Gera todas as tabelas, figuras e estatísticas citadas no texto.
##### Saídas: output/resultados.rds (lido pelo paper/artigo.qmd), CSVs e figuras PNG.

source("R/config.R")
suppressPackageStartupMessages(library(broom))

a <- ler_parquet("analitica")
dir.create(file.path(DIR_OUTPUT, "figuras"), showWarnings = FALSE)
res <- list()

res$meta <- list(
  badepi = BADEPI_VERSAO, url = BADEPI_URL, acesso = BADEPI_ACESSO,
  ano_inicio = ANO_INICIO, ano_fim = ANO_FIM,
  data_referencia = DATA_REFERENCIA,
  regra_inatividade = APLICAR_REGRA_INATIVIDADE, meses_inatividade = MESES_INATIVIDADE,
  ref_regiao = REF_REGIAO, ref_campo = REF_CAMPO
)
res$fluxo <- read_csv(file.path(DIR_OUTPUT, "fluxo_amostra.csv"), show_col_types = FALSE)
res$n_total <- nrow(a)
res$natureza <- count(a, Natureza)
res$n_sem_campo <- sum(a$Campo == "Sem classificação")
res$n_universidades <- n_distinct(a$Sigla)
res$top_universidades <- count(a, Sigla, Regiao, sort = TRUE)
res$auditoria <- read_csv(file.path(DIR_OUTPUT, "auditoria_grafias.csv"), show_col_types = FALSE) %>%
  summarise(grafias = n(), so_sigla = sum(casou_por == "sigla"), manuais = sum(casou_por == "manual"))
res$codigos_status <- read_csv(file.path(DIR_REF, "despachos_status.csv"), show_col_types = FALSE,
                               col_types = cols(.default = "c"))
res$n_decididos <- sum(a$DECIDIDO)

# --- Comparação das regras de status -----------------------------------------
res$regras_status <- list(
  n_muda = sum(a$STATUS_REGRA_ANTIGA != a$STATUS_DESPACHO),
  muda_para = a %>% filter(STATUS_REGRA_ANTIGA != STATUS_DESPACHO) %>% count(STATUS_DESPACHO, sort = TRUE),
  n_inativos = sum(a$INATIVO),
  n_inativos_3_1 = sum(a$INATIVO & a$CD_ULTIMO_DESPACHO == "3.1", na.rm = TRUE)
)

# --- Validação manual da amostra (portal do INPI, ver R/07) -------------------
# status_ok/status_inpi foram preenchidos à mão; status_atual é o desta execução,
# que já incorpora as regras corrigidas a partir das divergências encontradas.
val <- read_csv2(ARQUIVO_VALIDACAO, col_types = cols(.default = "c")) %>%
  left_join(a %>% select(NO_PEDIDO, status_atual = STATUS), by = "NO_PEDIDO")
stopifnot(!anyNA(val$status_atual), !anyNA(val$universidade_ok), !anyNA(val$status_ok),
          !anyNA(val$status_inpi))
res$validacao <- list(
  n = nrow(val),
  universidade_ok = sum(val$universidade_ok == "S"),
  status_ok_inicial = sum(val$status_ok == "S"),
  status_ok_atual = sum(val$status_atual == val$status_inpi)
)

# --- Tabela 1: status jurídico ------------------------------------------------
res$tab_status <- a %>%
  group_by(STATUS) %>%
  summarise(n = n(), ano_medio = mean(ANO), .groups = "drop") %>%
  mutate(pct = 100 * n / sum(n))
write_csv(res$tab_status, file.path(DIR_OUTPUT, "tabela1_status.csv"))

# --- Evolução anual -----------------------------------------------------------
res$por_ano <- count(a, ANO)
res$por_ano_regiao <- count(a, ANO, Regiao)

# --- Gráfico 1: campos tecnológicos (campo principal, todos os depósitos) -----
com_campo <- filter(a, Campo != "Sem classificação")
res$n_com_campo <- nrow(com_campo)
res$campos <- com_campo %>%
  count(Campo, Setor, name = "n") %>%
  mutate(pct = 100 * n / sum(n)) %>%
  arrange(desc(n))
res$campo_status <- com_campo %>% count(Campo, STATUS) %>%
  pivot_wider(names_from = STATUS, values_from = n, values_fill = 0)
write_csv(res$campos, file.path(DIR_OUTPUT, "grafico1_campos.csv"))

top15 <- head(res$campos, 15)
top15 <- top15 %>%
  mutate(rotulo = paste0(formatC(n, format = "d", big.mark = ".", decimal.mark = ","), " (",
                         formatC(pct, format = "f", digits = 1, decimal.mark = ","), "%)"),
         Campo_rot = str_wrap(Campo, 40))
g1 <- ggplot(top15, aes(x = n, y = fct_reorder(Campo_rot, n))) +
  geom_col(fill = "#3B6EA8", width = 0.75) +
  geom_text(aes(label = rotulo), hjust = -0.08, size = 3) +
  scale_x_continuous(expand = expansion(mult = c(0, 0.30)),
                     labels = function(x) formatC(x, format = "d", big.mark = ".", decimal.mark = ",")) +
  labs(x = "Número de pedidos", y = NULL) +
  theme_minimal(base_size = 10) +
  theme(panel.grid.major.y = element_blank(), panel.grid.minor = element_blank())
ggsave(file.path(DIR_OUTPUT, "figuras", "grafico1_campos.png"), g1, width = 7, height = 4.5, dpi = 300, bg = "white")

# --- Gráfico 2: regiões -------------------------------------------------------
res$regioes <- count(a, Regiao) %>% mutate(pct = 100 * n / sum(n)) %>% arrange(desc(n))
write_csv(res$regioes, file.path(DIR_OUTPUT, "grafico2_regioes.csv"))

# Participação por período (para discutir a trajetória do Nordeste)
res$regiao_periodo <- a %>%
  mutate(periodo = cut(ANO, c(1999, 2009, 2016, 2024), labels = c("2000-2009", "2010-2016", "2017-2024"))) %>%
  count(periodo, Regiao) %>% group_by(periodo) %>% mutate(pct = 100 * n / sum(n)) %>% ungroup()

# Cores Okabe-Ito (seguras para daltonismo) + forma de ponto e tipo de linha
# por região + rótulo direto no fim de cada linha: a região não depende só da cor.
cores_reg  <- c(Sudeste = "#0072B2", Nordeste = "#D55E00", Sul = "#009E73",
                `Centro-Oeste` = "#CC79A7", Norte = "#E69F00")
formas_reg <- c(Sudeste = 16, Nordeste = 17, Sul = 15, `Centro-Oeste` = 18, Norte = 4)
linhas_reg <- c(Sudeste = "solid", Nordeste = "solid", Sul = "dashed",
                `Centro-Oeste` = "dotdash", Norte = "dotted")
rot_fim <- res$por_ano_regiao %>% filter(ANO == max(ANO)) %>%
  mutate(y_rot = n + case_when(Regiao == "Centro-Oeste" ~ 14, Regiao == "Norte" ~ -14, TRUE ~ 0))
g2 <- ggplot(res$por_ano_regiao, aes(ANO, n, colour = Regiao, shape = Regiao, linetype = Regiao)) +
  geom_line(linewidth = 0.7) + geom_point(size = 1.6) +
  geom_text(data = rot_fim, aes(y = y_rot, label = Regiao), nudge_x = 0.5, hjust = 0, size = 3, show.legend = FALSE) +
  scale_colour_manual(values = cores_reg) + scale_shape_manual(values = formas_reg) +
  scale_linetype_manual(values = linhas_reg) +
  scale_x_continuous(breaks = seq(2000, 2024, 4), expand = expansion(mult = c(0.02, 0.2))) +
  labs(x = "Ano de depósito", y = "Número de pedidos", colour = "Região", shape = "Região", linetype = "Região") +
  theme_minimal(base_size = 10) +
  theme(legend.position = "bottom", legend.key.width = unit(1.4, "cm"), panel.grid.minor = element_blank())
ggsave(file.path(DIR_OUTPUT, "figuras", "grafico2_regioes.png"), g2, width = 7, height = 4.2, dpi = 300, bg = "white")

# --- Região x status (pedidos com decisão final) ------------------------------
decididos <- filter(a, DECIDIDO) %>% mutate(STATUS = droplevels(STATUS))
tab_rs <- table(decididos$Regiao, decididos$STATUS)
res$qui <- chisq.test(tab_rs)
res$qui_v_cramer <- sqrt(unname(res$qui$statistic) / (sum(tab_rs) * (min(dim(tab_rs)) - 1)))
res$taxas_regiao <- decididos %>%
  group_by(Regiao) %>%
  summarise(n_decididos = n(),
            concessao = 100 * mean(STATUS == "Concedido"),
            indeferimento = 100 * mean(STATUS == "Indeferido"),
            arquivamento = 100 * mean(STATUS == "Arquivado"), .groups = "drop")
# Tramitação por região (backlog)
res$tramitacao_regiao <- a %>% group_by(Regiao) %>%
  summarise(pct_tramitacao = 100 * mean(STATUS == "Tramitação"), .groups = "drop")
write_csv(res$taxas_regiao, file.path(DIR_OUTPUT, "taxas_regiao.csv"))

# --- Regressão logística ------------------------------------------------------
# Amostra: pedidos com decisão final e campo tecnológico conhecido.
# Campos com menos de 50 pedidos decididos são agrupados em "Outros campos".
# Controle: ano de depósito (coortes mais antigas tiveram mais tempo para exame).
dados_logit <- decididos %>%
  filter(Campo != "Sem classificação") %>%
  mutate(Campo_m = fct_lump_min(Campo, min = 50, other_level = "Outros campos"),
         Campo_m = fct_relevel(Campo_m, REF_CAMPO),
         Regiao  = fct_relevel(factor(Regiao, levels = ORDEM_REGIAO), REF_REGIAO),
         ANO_c   = ANO - 2010)
modelo <- glm(CONCEDIDO ~ Regiao + Campo_m + ANO_c, family = binomial, data = dados_logit)
res$logit_n <- nobs(modelo)
res$logit_n_concedidos <- sum(dados_logit$CONCEDIDO)
res$logit <- tidy(modelo, exponentiate = TRUE, conf.int = TRUE) %>%
  filter(term != "(Intercept)") %>%
  mutate(grupo = case_when(str_starts(term, "Regiao") ~ "Região da universidade",
                           str_starts(term, "Campo_m") ~ "Campo tecnológico principal",
                           TRUE ~ "Controle"),
         variavel = term %>% str_remove("^Regiao|^Campo_m") %>%
           str_replace("^ANO_c$", "Ano de depósito (por ano)"))
res$logit_glance <- glance(modelo)
res$logit_aic_sem_ano <- AIC(update(modelo, . ~ . - ANO_c))
write_csv(res$logit, file.path(DIR_OUTPUT, "tabela2_logit.csv"))

# OR entre duas regiões (ex.: Sudeste vs Nordeste), com IC por Wald
contraste_or <- function(r1, r2) {
  b <- coef(modelo); V <- vcov(modelo)
  t1 <- paste0("Regiao", r1); t2 <- paste0("Regiao", r2)
  est <- b[t1] - b[t2]; se <- sqrt(V[t1, t1] + V[t2, t2] - 2 * V[t1, t2])
  c(or = exp(est), lo = exp(est - 1.96 * se), hi = exp(est + 1.96 * se),
    p = 2 * pnorm(-abs(est / se))) |> unname() |> setNames(c("or", "lo", "hi", "p"))
}
res$or_sudeste_nordeste <- contraste_or("Sudeste", "Nordeste")

# --- Indeferimentos -----------------------------------------------------------
indef <- filter(a, STATUS == "Indeferido")
res$indef_despacho <- count(indef, CD_DESPACHO_STATUS, sort = TRUE) %>% mutate(pct = 100 * n / sum(n))
res$indef_campo <- decididos %>%
  filter(Campo != "Sem classificação") %>%
  group_by(Campo) %>%
  summarise(n_decididos = n(), pct_indeferido = 100 * mean(STATUS == "Indeferido"),
            pct_concedido = 100 * mean(STATUS == "Concedido"), .groups = "drop") %>%
  filter(n_decididos >= 50) %>% arrange(desc(pct_indeferido))
# Motivo do arquivamento, pelo despacho que definiu o status
# (8.11 é a manutenção do arquivamento por falta de pagamento, 8.6)
res$arq_motivo <- filter(a, STATUS == "Arquivado") %>%
  mutate(motivo = case_when(
    CD_DESPACHO_STATUS == "11.2" ~ "exigencia",       # art. 36: exigência não cumprida
    CD_DESPACHO_STATUS %in% c("8.6", "8.11") ~ "pagamento",
    CD_DESPACHO_STATUS == "11.1.1" ~ "exame",         # art. 33: exame não requerido
    TRUE ~ "outros")) %>%
  count(motivo) %>% mutate(pct = 100 * n / sum(n))
res$tempo_indef_regiao <- indef %>%
  group_by(Regiao) %>%
  summarise(n = n(), media = mean(MESES_ATE_DECISAO), mediana = median(MESES_ATE_DECISAO), .groups = "drop") %>%
  arrange(desc(media))
res$tempo_decisao_status <- filter(a, DECIDIDO) %>% group_by(STATUS) %>%
  summarise(media = mean(MESES_ATE_DECISAO), mediana = median(MESES_ATE_DECISAO), .groups = "drop")
res$kw_tempo_indef <- kruskal.test(MESES_ATE_DECISAO ~ Regiao, data = indef)

# --- Comparação com a versão anterior do artigo (valores digitados à mão) ------
anterior <- tribble(
  ~indicador,                         ~artigo_anterior,
  "Total de pedidos",                 15174,
  "Tramitação (%)",                   49.70,
  "Concedido (%)",                    16.09,
  "Indeferido (%)",                   15.37,
  "Arquivado (%)",                    12.98,
  "Encerrado (%)",                    4.42,
  "Extinto (%)",                      1.42,
  "Sudeste (%)",                      36.65,
  "Nordeste (%)",                     33.33,
  "Produtos farmacêuticos (%)",       17.03
)
pct_status <- setNames(res$tab_status$pct, paste0(res$tab_status$STATUS, " (%)"))
pct_reg <- setNames(res$regioes$pct, paste0(res$regioes$Regiao, " (%)"))
atual <- c("Total de pedidos" = res$n_total, pct_status, pct_reg,
           "Produtos farmacêuticos (%)" = res$campos$pct[res$campos$Campo == "Produtos farmacêuticos"])
res$comparacao <- anterior %>% mutate(reproducao = round(unname(atual[indicador]), 2))
write_csv(res$comparacao, file.path(DIR_OUTPUT, "comparacao_artigo_anterior.csv"))

# --- Figura-síntese: conhecimento prévio -> lacunas -> contribuições ----------
f1 <- function(x, d = 1) formatC(x, format = "f", digits = d, big.mark = ".", decimal.mark = ",")
fi <- function(x) formatC(x, format = "d", big.mark = ".")
rp_ <- function(per, r) res$regiao_periodo$pct[res$regiao_periodo$periodo == per & res$regiao_periodo$Regiao == r]
tx_ <- function(r) res$taxas_regiao$concessao[res$taxas_regiao$Regiao == r]
colunas <- list(
  "Conhecimento prévio" = c(
    "Estudos universitários em geral locais/regionais (Ramos; Sartori, 2023; Senna; Oliveira Junior, 2024; Flôr; Silva, 2024; Couto Filho; Costa, 2025)",
    "Assimetrias regionais e efeito do contexto local (Mueller; Perucchi, 2014; Acosta; Coronado; Martínez, 2012; Soares; Torkomian; Nagano, 2020; Araújo et al., 2026)",
    "Tensão quantidade × qualidade, rigor farmacêutico e falhas de redação (Fisch; Block; Sandner, 2016; Sampat; Shadlen, 2017; Ferreira; Filgueiras, 2024)",
    "Exame lento (backlog) e custos do atraso na transferência (Harhoff; Wagner, 2009; Tong et al., 2018; Farre-Mensa et al., 2020)"),
  "Lacunas" = c(
    "Visão nacional e de longo prazo do conjunto das universidades federais",
    "Situação jurídica apurada pela sequência de despachos, e não pelo último despacho",
    "Diferenças regionais controladas por campo tecnológico e ano de depósito",
    "Rotina aberta e reprodutível a partir dos microdados"),
  "Contribuições deste estudo" = c(
    paste0(fi(res$n_total), " pedidos de ", res$n_universidades, " universidades federais (", res$meta$ano_inicio, "–", res$meta$ano_fim, "), com código reprodutível"),
    paste0("Nordeste passa de ", f1(rp_("2000-2009", "Nordeste")), "% para ", f1(rp_("2017-2024", "Nordeste")), "% dos depósitos (2000–2009 → 2017–2024)"),
    paste0("Concessão entre pedidos decididos: Sudeste ", f1(tx_("Sudeste")), "% × Nordeste ", f1(tx_("Nordeste")),
           "%; chances ", f1(res$or_sudeste_nordeste["or"]), " vezes maiores no Sudeste, com controles"),
    paste0("Ciências da vida lideram os depósitos, mas Produtos farmacêuticos tem só ",
           f1(res$indef_campo$pct_concedido[res$indef_campo$Campo == "Produtos farmacêuticos"]), "% de concessão"),
    paste0(f1(res$arq_motivo$pct[res$arq_motivo$motivo == "exigencia"]), "% dos arquivamentos por exigência não cumprida")))
larg <- 3.1; gap <- 0.55; alt_item <- 0.84
caixas <- imap_dfr(colunas, function(itens, titulo) {
  k <- match(titulo, names(colunas)); x0 <- (k - 1) * (larg + gap)
  tibble(coluna = titulo, k = k, x0 = x0, i = seq_along(itens),
         texto = str_wrap(itens, 38), y1 = -(seq_along(itens) - 1) * alt_item, y0 = y1 - alt_item + 0.1)
})
cab <- tibble(coluna = names(colunas), k = seq_along(colunas), x0 = (k - 1) * (larg + gap))
cores_col <- c("#E8EEF6", "#FBEFE3", "#E4F2EA"); bordas_col <- c("#0072B2", "#D55E00", "#009E73")
setas <- tibble(x = cab$x0[1:2] + larg + 0.06, xend = cab$x0[2:3] - 0.06, y = -1.6, yend = -1.6)
g3 <- ggplot() +
  geom_rect(data = caixas, aes(xmin = x0, xmax = x0 + larg, ymin = y0, ymax = y1, fill = factor(k), colour = factor(k)),
            linewidth = 0.4) +
  geom_text(data = caixas, aes(x = x0 + 0.08, y = (y0 + y1) / 2, label = texto), hjust = 0, size = 2.35, lineheight = 0.9) +
  geom_text(data = cab, aes(x = x0 + larg / 2, y = 0.32, label = coluna, colour = factor(k)), fontface = "bold", size = 3.4) +
  geom_segment(data = setas, aes(x = x, xend = xend, y = y, yend = yend),
               arrow = arrow(length = unit(0.25, "cm"), type = "closed"), linewidth = 0.8, colour = "grey35") +
  scale_fill_manual(values = cores_col, guide = "none") + scale_colour_manual(values = bordas_col, guide = "none") +
  coord_cartesian(clip = "off") + theme_void() + theme(plot.margin = margin(8, 8, 8, 8))
ggsave(file.path(DIR_OUTPUT, "figuras", "figura_sintese.png"), g3, width = 7.5, height = 4.6, dpi = 300, bg = "white")

saveRDS(res, file.path(DIR_OUTPUT, "resultados.rds"))
print(res$comparacao)
message("Qui-quadrado: ", round(res$qui$statistic, 2), " | logit n = ", res$logit_n)

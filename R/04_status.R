##### 04 - Classificação do status jurídico de cada pedido
#####
##### Os despachos de cada pedido são percorridos em ordem cronológica
##### (NO_RPI, DT_PUBLICACAO — ordena-se primeiro por NO_RPI porque a BADEPI v11
##### grava o ano errado em RPIs da última semana de dezembro, ex.: RPI 2660 de
##### 28/12/2021 registrada como 28/12/2022). Cada código em ref/despachos_status.csv tem um efeito:
##### - Concedido/Indeferido/Arquivado/Encerrado/Extinto: define o status;
##### - Reabre: anula a decisão anterior (recurso provido, desarquivamento,
#####   restauração, decisão anulada) e o pedido volta a "Tramitação";
##### - códigos ausentes da tabela (exigências, publicações, transferências,
#####   retificações...) não alteram o status.
##### O status final é o vigente após o último despacho com efeito. Isso evita que
##### uma patente concedida seja contada como "em tramitação" só porque o último
##### despacho publicado foi, por exemplo, uma transferência de titularidade (25.1).
#####
##### Regra de inatividade (desligada por padrão, ver config.R): pedido em
##### "Tramitação" sem nenhum despacho há mais de MESES_INATIVIDADE meses na
##### DATA_REFERENCIA seria reclassificado como "Arquivado". O efeito dela é gravado
##### em output/sensibilidade_inatividade.csv.
#####
##### Para comparação, também é calculado o status pela regra antiga do artigo
##### (somente o último despacho publicado).

source("R/config.R")

codigos <- read_csv(file.path(DIR_REF, "despachos_status.csv"), show_col_types = FALSE,
                    col_types = cols(.default = "c"))
stopifnot(!anyDuplicated(codigos$codigo))

amostra  <- ler_parquet("amostra_base")
despacho <- ler_parquet("amostra_despacho") %>%
  mutate(DT_PUBLICACAO = as_date(dmy_hms(DT_PUBLICACAO, quiet = TRUE)),
         NO_RPI = as.integer(NO_RPI)) %>%
  left_join(codigos %>% select(CD_DESPACH_RPI = codigo, efeito), by = "CD_DESPACH_RPI") %>%
  arrange(NO_PEDIDO, NO_RPI, DT_PUBLICACAO)
stopifnot(!anyNA(despacho$DT_PUBLICACAO))

# --- Máquina de estados -------------------------------------------------------
# Último despacho com efeito: se for "Reabre", o pedido está em tramitação.
ultimo_com_efeito <- despacho %>%
  filter(!is.na(efeito)) %>%
  group_by(NO_PEDIDO) %>%
  slice_tail(n = 1) %>%
  ungroup() %>%
  transmute(NO_PEDIDO,
            STATUS_DESPACHO = if_else(efeito == "Reabre", "Tramitação", efeito),
            CD_DESPACHO_STATUS = CD_DESPACH_RPI,
            DT_STATUS = if_else(efeito == "Reabre", as.Date(NA), DT_PUBLICACAO))

ultimo_qualquer <- despacho %>%
  group_by(NO_PEDIDO) %>%
  slice_tail(n = 1) %>%
  ungroup() %>%
  transmute(NO_PEDIDO, DT_ULTIMO_DESPACHO = DT_PUBLICACAO,
            CD_ULTIMO_DESPACHO = CD_DESPACH_RPI,
            STATUS_REGRA_ANTIGA = coalesce(if_else(efeito == "Reabre", NA, efeito), "Tramitação"))

status <- amostra %>%
  select(NO_PEDIDO, DT_ENTRADA_INPI) %>%
  left_join(ultimo_com_efeito, by = "NO_PEDIDO") %>%
  left_join(ultimo_qualquer, by = "NO_PEDIDO") %>%
  mutate(
    STATUS_DESPACHO     = coalesce(STATUS_DESPACHO, "Tramitação"),
    STATUS_REGRA_ANTIGA = coalesce(STATUS_REGRA_ANTIGA, "Tramitação"),
    # sem despachos: conta a inatividade desde a entrada no INPI
    DT_ULTIMA_MOVIMENTACAO = coalesce(DT_ULTIMO_DESPACHO, as_date(DT_ENTRADA_INPI)),
    MESES_SEM_ANDAMENTO = interval(DT_ULTIMA_MOVIMENTACAO, DATA_REFERENCIA) %/% months(1),
    INATIVO = STATUS_DESPACHO == "Tramitação" & MESES_SEM_ANDAMENTO > MESES_INATIVIDADE,
    STATUS = if_else(APLICAR_REGRA_INATIVIDADE & INATIVO, "Arquivado", STATUS_DESPACHO),
    STATUS = factor(STATUS, levels = ORDEM_STATUS)
  ) %>%
  select(-DT_ENTRADA_INPI)

stopifnot(nrow(status) == nrow(amostra), !anyNA(status$STATUS))
gravar_parquet(status, "status")

# --- Comparação entre regras --------------------------------------------------
comparacao <- status %>%
  count(STATUS_REGRA_ANTIGA, STATUS_DESPACHO, name = "n") %>%
  arrange(desc(n))
write_csv(comparacao, file.path(DIR_OUTPUT, "comparacao_regras_status.csv"))

status %>% filter(INATIVO) %>%
  count(CD_ULTIMO_DESPACHO, name = "n", sort = TRUE) %>%
  write_csv(file.path(DIR_OUTPUT, "sensibilidade_inatividade.csv"))

message("Status final:"); print(count(status, STATUS))
message("Pedidos cujo status muda em relação à regra do último despacho: ",
        sum(status$STATUS_REGRA_ANTIGA != status$STATUS_DESPACHO))
message("Pedidos atingidos pela regra de inatividade (> ", MESES_INATIVIDADE, " meses): ",
        sum(status$INATIVO), if (APLICAR_REGRA_INATIVIDADE) " (aplicada)" else " (não aplicada)")

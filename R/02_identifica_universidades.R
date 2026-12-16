##### 02 - Identificação das universidades federais como primeiro depositante
#####
##### Regras (descritas na Metodologia do artigo):
##### - só o depositante de primeira ordem (NO_ORDEM == 1) define a origem do pedido;
##### - regex estrita sobre o nome normalizado: nome oficial completo OU sigla,
#####   ambos com limites de palavra (\b) e espaços obrigatórios entre palavras;
##### - se um nome casar com mais de uma universidade, vence o nome oficial mais longo
#####   (ex.: "FEDERAL DO RIO GRANDE DO SUL" vence "FEDERAL DO RIO GRANDE");
##### - pontuação é tratada como espaço e as preposições de/do/da são intercambiáveis
#####   ("SAO JOAO DEL-REI", "FEDERAL DE TOCANTINS");
##### - nomes antigos, erros de digitação e falsos positivos ficam em ref/grafias_manuais.csv
#####   (Sigla vazia = excluir) e têm precedência sobre a regex.

source("R/config.R")

# Normalização usada só para o casamento: pontuação vira espaço
limpar_para_match <- function(x) limpar_texto(x) %>% str_replace_all("[^A-Z0-9 ]", " ") %>% str_squish()
# Preposições intercambiáveis no nome oficial
flex_preposicoes <- function(x) str_replace_all(x, "\\b(DE|DO|DA|DOS|DAS)\\b", "D(?:E|O|A|OS|AS)")

universidades <- read_csv(file.path(DIR_REF, "universidades.csv"), show_col_types = FALSE) %>%
  mutate(
    Nome_Limpo   = limpar_para_match(Nome),
    Tamanho_Nome = str_length(Nome_Limpo),
    regex_nome   = paste0("\\b", str_replace_all(flex_preposicoes(Nome_Limpo), " ", "\\\\s+"), "\\b"),
    regex_sigla  = paste0("\\b", limpar_para_match(Sigla), "\\b"),
    regex_final  = paste0(regex_nome, "|", regex_sigla)
  )
stopifnot(!anyDuplicated(universidades$Sigla))

primeiro_depositante <- ler_parquet("raw_depositante") %>%
  filter(NO_ORDEM == "1") %>%
  distinct(NO_PEDIDO, .keep_all = TRUE) %>%
  mutate(NM_LIMPO = limpar_para_match(NM_COMPLET_PFPJ))

# A busca é feita sobre os nomes distintos (muito menos linhas que pedidos)
nomes <- primeiro_depositante %>% distinct(NM_LIMPO) %>% filter(!is.na(NM_LIMPO))

matches <- map_dfr(seq_len(nrow(universidades)), function(i) {
  u <- universidades[i, ]
  nomes %>%
    filter(str_detect(NM_LIMPO, u$regex_final)) %>%
    mutate(Sigla = u$Sigla, Tamanho_Nome = u$Tamanho_Nome,
           casou_por = if_else(str_detect(NM_LIMPO, u$regex_nome), "nome", "sigla"))
})

nome_para_univ <- matches %>%
  group_by(NM_LIMPO) %>%
  mutate(n_candidatas = n()) %>%
  slice_max(Tamanho_Nome, n = 1, with_ties = FALSE) %>%
  ungroup() %>%
  select(NM_LIMPO, Sigla, casou_por, n_candidatas)

# Grafias manuais substituem o resultado da regex
manuais <- read_csv(file.path(DIR_REF, "grafias_manuais.csv"), show_col_types = FALSE,
                    col_types = cols(.default = "c")) %>%
  mutate(NM_LIMPO = limpar_para_match(grafia))
stopifnot(all(na.omit(manuais$Sigla) %in% universidades$Sigla))
nao_encontradas <- setdiff(manuais$NM_LIMPO, nomes$NM_LIMPO)
if (length(nao_encontradas)) warning("Grafias manuais ausentes dos dados: ", paste(nao_encontradas, collapse = "; "))

nome_para_univ <- nome_para_univ %>%
  filter(!NM_LIMPO %in% manuais$NM_LIMPO) %>%
  bind_rows(manuais %>% filter(!is.na(Sigla)) %>%
              transmute(NM_LIMPO, Sigla, casou_por = "manual", n_candidatas = 1L))

pedido_universidade <- primeiro_depositante %>%
  inner_join(nome_para_univ, by = "NM_LIMPO") %>%
  left_join(select(universidades, Sigla, Universidade = Nome, UF_Univ = UF, Regiao),
            by = "Sigla") %>%
  select(NO_PEDIDO, NM_COMPLET_PFPJ, NO_CNPJ_CPF, CD_UF_PFPJ,
         Universidade, Sigla, UF_Univ, Regiao)

stopifnot(!anyDuplicated(pedido_universidade$NO_PEDIDO))
gravar_parquet(pedido_universidade, "pedido_universidade")

# --- Auditoria: cada grafia distinta atribuída, com nº de pedidos -------------
auditoria <- primeiro_depositante %>%
  inner_join(nome_para_univ, by = "NM_LIMPO") %>%
  count(NM_LIMPO, Sigla, casou_por, n_candidatas, name = "n_pedidos") %>%
  arrange(Sigla, desc(n_pedidos))
write_csv(auditoria, file.path(DIR_OUTPUT, "auditoria_grafias.csv"))

message("Pedidos com universidade federal como 1º depositante: ", nrow(pedido_universidade))
message("Grafias distintas atribuídas: ", nrow(auditoria),
        " (", sum(auditoria$casou_por == "sigla"), " só pela sigla; ", sum(auditoria$casou_por == "manual"), " manuais; ",
        sum(auditoria$n_candidatas > 1), " com desempate)")

##### Filtra os dados com os pedidos da universidades
#####


depositantes_federais_finais <- read_delim("data_tidy/depositantes_federais_finais.csv")



# Criar vetor de pedidos
pedidos_ref <- depositantes_federais_finais$NO_PEDIDO


# Filtrar SEM join

deposito_univ <- deposito %>%
  filter(NO_PEDIDO %in% pedidos_ref)

depositante_univ <- depositante %>%
  filter(NO_ORDEM == 1) %>% 
  filter(NO_PEDIDO %in% pedidos_ref) %>% 
  full_join(select(depositantes_federais_finais, -c("NO_ORDEM", "NM_COMPLET_PFPJ", "NO_CNPJ_CPF"))) 

despacho_univ <- despacho %>%
  filter(NO_PEDIDO %in% pedidos_ref)

inventor_univ <- inventor %>% 
  filter(NO_PEDIDO %in% pedidos_ref)

ipc_univ <- ipc %>% 
  filter(NO_PEDIDO %in% pedidos_ref)

prioridade <- prioridade %>% mutate(NO_PEDIDO = as.character(NO_PEDIDO))

prioridade_univ <- prioridade %>% 
  filter(NO_PEDIDO %in% pedidos_ref)

pct <- pct %>% mutate(NO_PEDIDO = as.character(NO_PEDIDO))
pct_univ <- pct %>% 
  filter(NO_PEDIDO %in% pedidos_ref)




write_delim(deposito_univ, "data_tidy/deposito_univ.csv", delim = ";")
write_delim(depositante_univ, "data_tidy/depositante_univ.csv", delim = ";")
write_delim(despacho_univ, "data_tidy/despacho_univ.csv", delim = ";")
write_delim(inventor_univ, "data_tidy/inventor_univ.csv", delim = ";")
write_delim(ipc_univ, "data_tidy/ipc_univ.csv", delim = ";")
write_delim(pct_univ, "data_tidy/pct_univ.csv", delim = ";")
write_delim(prioridade_univ, "data_tidy/prioridade_univ.csv", delim = ";")




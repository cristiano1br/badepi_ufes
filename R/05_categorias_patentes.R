##### Classificacao das patentes 



library(dplyr)
library(readr)
library(lubridate)


# 2. Definir as listas de códigos para cada categoria

codigos_concedido <- c("9.1", "9.1.3", "16.1", "16.3", "21.8", "23.9", "24.4", "23.13", "201")
codigos_indeferido <- c("9.2", "9.2.4", "111", "23.7")
codigos_arquivado <- c("1.2", "3.6", "8.6", "8.11", "10.1", "11.1.1", "11.2", "11.4", "11.6", "11.21", "11.11",
                       "11.20", "112", "113", "15.22.1")
codigos_encerrado <- c("15.21")
codigos_extinto <- c("18.3", "21.1", "21.2", "21.6", "24.8", "24.10", "200")

# --- 3. Processamento e Classificação ---

# Definir a data de referência (Hoje)
data_referencia <- "2024-12-31"

df_classificado <- despacho_univ %>%
  # Converter data (dd/mm/yyyy HH:MM:SS)
  mutate(DT_PUBLICACAO_FMT = dmy_hms(DT_PUBLICACAO)) %>%
  
  # Agrupar por pedido e pegar o último despacho
  group_by(NO_PEDIDO) %>%
  arrange(desc(DT_PUBLICACAO_FMT), desc(NO_RPI)) %>%
  slice(1) %>%
  ungroup() %>%
  
  # Calcular meses decorridos desde o último despacho até hoje
  mutate(
    MESES_SEM_ANDAMENTO = interval(as_date(DT_PUBLICACAO_FMT), data_referencia) %/% months(1)
  ) %>%
  
  # Aplicar a classificação inicial baseada apenas nos códigos
  mutate(CATEGORIA_PRELIMINAR = case_when(
    CD_DESPACH_RPI %in% codigos_concedido ~ "Concedido",
    CD_DESPACH_RPI %in% codigos_indeferido ~ "Indeferido",
    CD_DESPACH_RPI %in% codigos_arquivado ~ "Arquivado",
    CD_DESPACH_RPI %in% codigos_extinto ~ "Extinto",
    CD_DESPACH_RPI %in% codigos_encerrado ~ "Encerrado",
    
    TRUE ~ "Tramitação"
  )) %>%
  
  # Aplicar a REGRA DOS 40 MESES
  # Se for "Tramitação" E tiver passado mais de 40 meses, vira "Arquivado"
  mutate(CATEGORIA_FINAL = case_when(
    CATEGORIA_PRELIMINAR == "Tramitação" & MESES_SEM_ANDAMENTO > 40 ~ "Arquivado",
    TRUE ~ CATEGORIA_PRELIMINAR
  )) %>%
  
  # Selecionar colunas para visualização
  select(NO_PEDIDO, 
         CD_DESPACH_RPI, 
         DT_PUBLICACAO, 
         MESES_SEM_ANDAMENTO, 
         CATEGORIA_PRELIMINAR, 
         CATEGORIA_FINAL)

# --- 4. Exibir Resultados ---
print(df_classificado)

# Verificar quantos foram reclassificados pela regra dos 40 meses
resumo_mudancas <- df_classificado %>%
  filter(CATEGORIA_PRELIMINAR != CATEGORIA_FINAL) %>%
  select(NO_PEDIDO, MESES_SEM_ANDAMENTO, CATEGORIA_PRELIMINAR, CATEGORIA_FINAL)

if(nrow(resumo_mudancas) > 0) {
  cat("\n--- Pedidos reclassificados para 'Arquivado' por inatividade (> 40 meses) ---\n")
  print(resumo_mudancas)
} else {
  cat("\nNenhum pedido em tramitação excedeu 40 meses de inatividade.\n")
}

# Opcional: Salvar em um novo arquivo CSV
write_delim(df_classificado, "data_tidy/patentes_classificadas.csv",  delim = ";")


# amostra_df_classificado    <- df_classificado    %>% filter(!!sym(nome_coluna_chave) %in% ids_selecionados)
# 
# write_delim(amostra_df_classificado, "resultados/amostra_df_classificado.csv",  delim = ";")

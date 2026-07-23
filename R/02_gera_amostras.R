##### Gera amostras aleatorias para colocar 

library(tidyverse)
library(fs) # biblioteca auxiliar para lidar com pastas (opcional, mas recomendada)

# --- 1. CONFIGURAÇÃO INICIAL ---

# DEFINA AQUI O NOME DA COLUNA QUE LIGA AS TABELAS
# Use names(deposito) no console para conferir se é "numero_pedido", "num_pedido", etc.
nome_coluna_chave <- "NO_PEDIDO" 

# Define a semente para garantir que o sorteio seja sempre o mesmo
set.seed(123)

# --- 2. GERAÇÃO DAS AMOSTRAS RELACIONAIS ---

# Passo A: Sorteia 30 IDs únicos na tabela principal (deposito)
ids_selecionados <- deposito_univ %>% 
  slice_sample(n = 20) %>% 
  pull(!!sym(nome_coluna_chave)) # O !!sym() converte a string no nome da coluna

# Passo B: Filtra todas as tabelas mantendo apenas esses IDs
# Usamos filter(coluna %in% lista_de_ids)

amostra_deposito    <- deposito_univ    %>% filter(!!sym(nome_coluna_chave) %in% ids_selecionados)
amostra_depositante <- depositante_univ %>% filter(!!sym(nome_coluna_chave) %in% ids_selecionados)
amostra_despacho    <- despacho_univ    %>% filter(!!sym(nome_coluna_chave) %in% ids_selecionados)
amostra_inventor    <- inventor_univ    %>% filter(!!sym(nome_coluna_chave) %in% ids_selecionados)
amostra_ipc         <- ipc_univ         %>% filter(!!sym(nome_coluna_chave) %in% ids_selecionados)
amostra_prioridade  <- prioridade_univ  %>% filter(!!sym(nome_coluna_chave) %in% ids_selecionados)
amostra_pct         <- pct_univ         %>% filter(!!sym(nome_coluna_chave) %in% ids_selecionados)

# --- 3. EXPORTAÇÃO PARA CSV ---

# Cria uma pasta para guardar as amostras (se não existir)
if (!dir.exists("data_tidy")) {
  dir.create("data_tidy")
}

# Função auxiliar para salvar mantendo o padrão brasileiro (separador ; e encoding)
salvar_amostra <- function(df, nome_arquivo) {
  write_delim(df, 
              file = paste0("data_tidy/", nome_arquivo), 
              delim = ";", # Usando ; igual aos arquivos de entrada
              na = "")     # Células vazias ficam sem texto
}

# Salva cada dataframe
salvar_amostra(amostra_deposito,    "amostra_deposito.csv")
salvar_amostra(amostra_depositante, "amostra_depositante.csv")
salvar_amostra(amostra_despacho,    "amostra_despacho.csv")
salvar_amostra(amostra_inventor,    "amostra_inventor.csv")
salvar_amostra(amostra_ipc,         "amostra_ipc.csv")
salvar_amostra(amostra_prioridade,  "amostra_prioridade.csv")
salvar_amostra(amostra_pct,         "amostra_pct.csv")

print("Amostras geradas e salvas na pasta 'amostras' com sucesso!")



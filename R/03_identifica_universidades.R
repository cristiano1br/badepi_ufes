###### Identifica as universidades federais como depositantes
########

library(tidyverse)
library(stringi)

# --- 1. CARREGAMENTO DA LISTA DE UNIVERSIDADES ---
csv_universidades <- "Nome,Sigla
Universidade de Brasília,UnB
Universidade Federal da Grande Dourados,UFGD
Universidade Federal de Goiás,UFG
Universidade Federal de Mato Grosso,UFMT
Universidade Federal de Mato Grosso do Sul,UFMS
Universidade Federal de Catalão,UFCAT
Universidade Federal de Jataí,UFJ
Universidade Federal de Rondonópolis,UFR
Universidade Federal da Bahia,UFBA
Universidade Federal do Sul da Bahia,UFSB
Universidade Federal do Recôncavo da Bahia,UFRB
Universidade Federal da Lusofonia Afro-Brasileira,UNILAB
Universidade Federal da Paraíba,UFPB
Universidade Federal do Cariri,UFCA
Universidade Federal de Alagoas,UFAL
Universidade Federal de Campina Grande,UFCG
Universidade Federal de Pernambuco,UFPE
Universidade Federal de Sergipe,UFS
Universidade Federal do Ceará,UFC
Universidade Federal do Maranhão,UFMA
Universidade Federal do Oeste da Bahia,UFOB
Universidade Federal do Piauí,UFPI
Universidade Federal do Rio Grande do Norte,UFRN
Universidade Federal do Vale do São Francisco,UNIVASF
Universidade Federal Rural de Pernambuco,UFRPE
Universidade Federal Rural do Semi-Árido,UFERSA
Universidade Federal de Rondônia,UNIR
Universidade Federal de Roraima,UFRR
Universidade Federal do Acre,UFAC
Universidade Federal do Amapá,UNIFAP
Universidade Federal do Amazonas,UFAM
Universidade Federal do Oeste do Pará,UFOPA
Universidade Federal do Pará,UFPA
Universidade Federal do Tocantins,UFT
Universidade Federal Rural da Amazônia,UFRA
Universidade Federal do Sul e Sudeste do Pará,UNIFESSPA
Universidade Federal de Alfenas,UNIFAL-MG
Universidade Federal de Itajubá,UNIFEI
Universidade Federal de Juiz de Fora,UFJF
Universidade Federal de Lavras,UFLA
Universidade Federal de Minas Gerais,UFMG
Universidade Federal de Ouro Preto,UFOP
Universidade Federal de São Carlos,UFSCar
Universidade Federal de São João del-Rei,UFSJ
Universidade Federal de São Paulo,UNIFESP
Universidade Federal de Uberlândia,UFU
Universidade Federal de Viçosa,UFV
Universidade Federal do ABC,UFABC
Universidade Federal do Espírito Santo,UFES
Universidade Federal do Estado do Rio de Janeiro,UNIRIO
Universidade Federal do Rio de Janeiro,UFRJ
Universidade Federal do Triângulo Mineiro,UFTM
Universidade Federal dos Vales do Jequitinhonha e Mucuri,UFVJM
Universidade Federal Fluminense,UFF
Universidade Federal Rural do Rio de Janeiro,UFRRJ
Universidade Tecnológica Federal do Paraná,UTFPR
Universidade Federal da Fronteira Sul,UFFS
Universidade Federal da Integração Latino-Americana,UNILA
Universidade Federal de Ciências da Saúde de Porto Alegre,UFCSPA
Universidade Federal de Pelotas,UFPel
Universidade Federal de Santa Catarina,UFSC
Universidade Federal de Santa Maria,UFSM
Universidade Federal do Pampa,UNIPAMPA
Universidade Federal do Paraná,UFPR
Universidade Federal do Rio Grande,FURG
Universidade Federal do Rio Grande do Sul,UFRGS
Universidade Federal do Agreste de Pernambuco,UFAPE
Universidade Federal do Delta do Parnaíba,UFDPar
Universidade Federal do Norte do Tocantins,UFNT"

tab_universidades <- read_csv(csv_universidades)

# --- 2. FUNÇÕES DE LIMPEZA E PREPARAÇÃO ---

# Função para padronizar texto (Maiúsculas e sem acentos)
limpar_texto <- function(texto) {
  texto %>%
    str_to_upper() %>%
    stri_trans_general("Latin-ASCII") %>%
    str_squish()
}

# 2.1 Preparar Tabela de Referência com REGEX ESTRITA
tab_universidades_clean <- tab_universidades %>%
  mutate(
    Nome_Limpo = limpar_texto(Nome),
    Sigla_Limpa = limpar_texto(Sigla),
    # Calcula o tamanho do nome para critério de desempate
    Tamanho_Nome = str_length(Nome_Limpo)
  ) %>%
  mutate(
    # AQUI ESTÁ A CORREÇÃO PRINCIPAL:
    # 1. \\b no início e fim: Garante "palavra inteira" (Evita que UFS pegue UFSB)
    # 2. \\s+ no lugar de espaços: Exige um espaço real. Não aceita ".*"
    #    Isso impede que "FEDERAL DA BAHIA" case com "FEDERAL DO SUL DA BAHIA"
    regex_nome = paste0("\\b", str_replace_all(Nome_Limpo, " ", "\\\\s+"), "\\b"),
    regex_sigla = paste0("\\b", Sigla_Limpa, "\\b"),
    
    # Padrão Final: Nome OU Sigla
    regex_final = paste0(regex_nome, "|", regex_sigla)
  )

# 2.2 Preparar Tabela de Depositantes (BADEPI)
# Assumindo que o dataframe 'depositante' já foi carregado anteriormente
depositante_prep <- depositante %>%
  select(NO_PEDIDO, NM_COMPLET_PFPJ, NO_CNPJ_CPF, NO_ORDEM) %>%
  mutate(
    NM_LIMPO = limpar_texto(NM_COMPLET_PFPJ)
  )

# --- 3. ALGORITMO DE IDENTIFICAÇÃO ---

print("Iniciando varredura com critérios estritos...")

lista_resultados <- list()

# Loop sobre cada universidade da lista oficial
for(i in 1:nrow(tab_universidades_clean)) {
  
  univ_nome <- tab_universidades_clean$Nome[i]
  univ_sigla <- tab_universidades_clean$Sigla[i]
  pattern <- tab_universidades_clean$regex_final[i]
  score_len <- tab_universidades_clean$Tamanho_Nome[i] # Peso pelo tamanho do nome
  
  # Filtra depositantes que correspondem ao padrão desta universidade
  match_temp <- depositante_prep %>%
    filter(str_detect(NM_LIMPO, pattern)) %>%
    mutate(
      Universidade_Identificada = univ_nome,
      Sigla_Identificada = univ_sigla,
      Score_Length = score_len # Guarda o tamanho do nome oficial
    )
  
  lista_resultados[[i]] <- match_temp
}

# Une todos os resultados encontrados
# filtra apenas as depositos em o primeiro depositante e universidade federal
# Para fins estatísticos, o requerente que aparece em primeira ordem no pedido determina a origem do pedido

todos_matches <- bind_rows(lista_resultados) %>% 
  filter(NO_ORDEM == 1)



# --- 4. RESOLUÇÃO DE CONFLITOS (PRIORIZA NOME MAIS LONGO) ---

# Se uma linha foi identificada como "UFBA" e "UFRB" ao mesmo tempo,
# escolhemos a que tem o 'Score_Length' maior (UFRB).
depositantes_federais_finais <- todos_matches %>%
  group_by(NO_PEDIDO, NM_COMPLET_PFPJ) %>%
  slice_max(order_by = Score_Length, n = 1, with_ties = FALSE) %>%
  ungroup() %>%
  select(-Score_Length, -NM_LIMPO) # Remove colunas auxiliares

# --- 5. GERAÇÃO DA TABELA DISTINTA (SEM NO_PEDIDO) ---
# Conforme solicitado: obter linhas distintas sem o número do pedido e nome original

universidades_identificadas_unicas <- todos_matches %>%
  select(-NO_PEDIDO, -NM_COMPLET_PFPJ) %>% # Remove colunas do pedido
  distinct() %>%                             # Remove duplicatas
  arrange(Universidade_Identificada)         # Ordena alfabeticamente

# --- 6. EXIBIÇÃO E EXPORTAÇÃO ---

print(paste("Total de pedidos identificados:", nrow(depositantes_federais_finais)))
print(paste("Total de Universidades únicas encontradas:", nrow(universidades_identificadas_unicas)))

# Exibe para conferência visual se UFBA, UFRB e UFOB estão separadas
print("Conferência Bahia:")
print(universidades_identificadas_unicas %>% 
        filter(str_detect(Universidade_Identificada, "Bahia")) %>% 
        select(NM_LIMPO, Sigla_Identificada))

# Salva os arquivos
if (!dir.exists("resultados")) dir.create("resultados")
write_delim(universidades_identificadas_unicas, "resultados/universidades_unicas_identificadas.csv", delim = ";")
if (!dir.exists("data_tidy")) dir.create("data_tidy")
write_delim(depositantes_federais_finais, "data_tidy/depositantes_federais_finais.csv", delim = ";")

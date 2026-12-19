# badepi_ufes

Propriedade Industrial do INPI das Universidades Federais: análise patentométrica reprodutível dos pedidos de patente das universidades federais brasileiras (2000–2024), a partir dos microdados da BADEPI v11.

## Como reproduzir

1. Baixe os CSVs da [BADEPI](https://www.gov.br/inpi/pt-br/inpi-data/dados-e-series-temporais/badepi) para `data/data_raw/` (arquivos listados em `R/config.R`).
2. Instale os pacotes: o projeto usa renv (ativado pelo `.Rprofile`); rode `Rscript -e 'renv::restore()'` para instalar as versões de `renv.lock`.
3. Na raiz do repositório:

```sh
Rscript run_all.R
```

## Estrutura

| Caminho | Conteúdo |
|---|---|
| `R/config.R` | Parâmetros únicos (período, regras de natureza, data de referência) |
| `R/01`–`R/06` | Pipeline: importação → identificação das universidades → recorte → status → tabela analítica → análises |
| `R/08_arquivos_editaveis.R` | Gráficos e tabelas em formato editável (Excel e PowerPoint com gráficos nativos, Word) em `output/editaveis/` |
| `R/tabelas_artigo.R` | Conteúdo, títulos e fontes das tabelas e gráficos, a partir de `output/resultados.rds` |
| `R/07_amostra_validacao.R` | Sorteia (semente fixa) 30 pedidos para conferência manual no portal do INPI; fora do `run_all.R` |
| `validacao/` | Planilha de validação manual (versionada; preencher as colunas finais) |
| `ref/` | Tabelas de referência versionadas (universidades, grafias manuais, códigos de despacho, campos tecnológicos) |
| `output/` | Saídas geradas (tabelas, figuras, auditorias, `resultados.rds`, arquivos editáveis) |

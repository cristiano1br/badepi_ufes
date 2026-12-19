# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

Reproducible patentometric analysis of patent filings by Brazilian federal universities (2000–2024) from INPI's BADEPI v11 microdata, plus the journal article built from it. Code, comments and article text are in Portuguese (pt-BR); keep new code and text consistent with that.

## Commands

Run everything from the repo root:

```sh
Rscript run_all.R        # full pipeline: raw CSVs -> data/data_tidy/*.parquet -> output/
Rscript run_all.R 4      # restart from step 4 (earlier parquet outputs must exist)
Rscript R/06_analises.R  # any single step can be run on its own
cd paper && quarto render artigo.qmd   # article -> paper/artigo.docx
```

There are no tests. Correctness checks are `stopifnot()` assertions inside the scripts (unique `NO_PEDIDO`, no NA region/status, row counts preserved). The full run takes about 40 s. renv is active (root `.Rprofile`; `paper/.Rprofile` activates the same project library when Quarto runs R in `paper/`). After adding a package, `renv::snapshot()`. `output/sessionInfo.txt` is written on each run.

`R/07_amostra_validacao.R` is not part of `run_all.R`: it draws a fixed-seed sample to `validacao/amostra_validacao_inpi.csv` for manual checking against the INPI portal and refuses to overwrite an existing (possibly filled-in) file.

## Architecture

- `R/config.R` is sourced by every step. It is the single place for paths, the per-file encoding of the raw CSVs, the period, PI/MU prefix rules (`natureza_pedido()`), the status reference date, and the logit reference categories. Change parameters here, not in step scripts.
- Steps `R/01`–`R/06` communicate **only through files**. They write parquet files to `data/data_tidy/` and analysis outputs to `output/`. `run_all.R` sources each one in a fresh environment, so nothing may rely on global-environment objects.
- `ref/` holds versioned reference tables that encode methodological decisions:
  - `universidades.csv`: the 69 universities with UF and region.
  - `grafias_manuais.csv`: old names, typos and false positives; an empty `Sigla` means exclude.
  - `despachos_status.csv`: dispatch code → status effect. This table also generates the article's Quadro 1.
  - `campos_tecnologicos.csv`: the 35 WIPO fields, labelled as in the BADEPI dictionary.
- `R/tabelas_artigo.R` (`elementos_artigo(res)`) holds the content, titles and source lines of Quadro 1, Tabelas 1–3 and Gráficos 1–2. Both `paper/artigo.qmd` and `R/08_arquivos_editaveis.R` use it, so change table content or captions there, not in the .qmd.
- `R/08_arquivos_editaveis.R` (last step of `run_all.R`) writes the editable files the journal asks for to `output/editaveis/`: an Excel workbook with native charts linked to the cells, a PowerPoint with native charts, the tables in Word, and the 300 dpi PNGs.
- `R/06_analises.R` saves every number the article cites into `output/resultados.rds`. `paper/artigo.qmd` only reads that file and formats values inline (pt-BR helpers `fn`/`fp`/`fa` in the setup chunk). **Never type a result number into the .qmd.** Add it to `res` in `06` and reference it inline.
- `paper/resposta_pareceristas.qmd` is the response to the reviewers. It also reads `resultados.rds`, so its numbers follow the analysis.
- `paper/template.docx` is the journal's original DOCX, used as the pandoc `reference-doc` for styles. `docs/` holds the previous, hand-built versions of the article.

## Key methodological rules (non-obvious, documented in the article)

- Origin of a filing = first applicant (`NO_ORDEM == 1`). University matching uses strict regex on the full name or acronym, after normalization (uppercase, no accents, punctuation → space, de/do/da interchangeable). Ties go to the longest official name. Review `output/auditoria_grafias.csv` after changing matching.
- Status comes from a state machine over dispatches in chronological order, **not** from the last dispatch. Codes absent from `despachos_status.csv` are neutral, and `Reabre` codes return the filing to "Tramitação".
- The old "40 months without dispatch → Arquivado" rule is **off** (`APLICAR_REGRA_INATIVIDADE`). Most filings it would hit are just waiting for examination (last dispatch 3.1).
- Technology field = field of the first IPC classification. The logit uses only decided filings, with controls for region, field (fields with < 50 decided filings lumped together) and filing year.

## Data

`data/` is gitignored (raw CSVs ≈ 1 GB, from the BADEPI page). Expected files are listed in `ARQUIVOS_RAW` in `R/config.R`. `deposito` is UTF-8. `depositante`, `despacho` and `inventor` are ISO-8859-1. `BADEPI_ACESSO` in `config.R` is the download date cited in the references (17 fev. 2026).

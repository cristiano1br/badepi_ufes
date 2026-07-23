###  Import
library(tidyverse)



depositante <- read_delim("data_raw/badepiv11_ptn_depositante.csv", 
                          delim = ";", escape_double = FALSE, locale = locale(encoding = "ISO-8859-1"), 
                          trim_ws = TRUE)

despacho <- read_delim("data_raw/badepiv11_ptn_despacho.csv", 
                       delim = ";", escape_double = FALSE, locale = locale(encoding = "ISO-8859-1"), 
                       trim_ws = TRUE)


deposito <- read_delim("data_raw/badepiv11_ptn_deposito.csv", 
                        delim = ";", escape_double = FALSE, locale = locale(encoding = "ISO-8859-1"), 
                        trim_ws = TRUE)


inventor <- read_delim("data_raw/badepiv11_ptn_inventor.csv", 
                     delim = ";", escape_double = FALSE, locale = locale(encoding = "ISO-8859-1"), 
                     trim_ws = TRUE)

ipc <- read_delim("data_raw/badepiv11_ptn_ipc_campo_tec.csv", 
                  delim = ";", escape_double = FALSE, locale = locale(encoding = "ISO-8859-1"), 
                  trim_ws = TRUE)



prioridade <- read_delim("data_raw/badepiv11_ptn_prioridade.csv", 
                         delim = ";", escape_double = FALSE, locale = locale(encoding = "ISO-8859-1"), 
                         trim_ws = TRUE)


pct <- read_delim("data_raw/badepiv11_ptn_pct.csv", 
                  delim = ";", escape_double = FALSE, locale = locale(encoding = "ISO-8859-1"), 
                  trim_ws = TRUE)




# GET .TXT FILE FOR AUTOMATIC MSPEC GENERATION ----
library(stringr)

# Set your folder path
folder <- "D:/P_pityusensis(Formentera)/2021/UV+VIS pictures/Barbaria_BAR/d_3/VI"

# 1) List .ORF files (case-insensitive)
files <- list.files(folder, pattern = "(?i)\\.orf$", full.names = FALSE)

# 2) Natural (numeric-aware) sort like Windows Explorer
files <- str_sort(files, numeric = TRUE)

# 3) Remove extension, then strip everything from "_d_" onward
base <- sub("(?i)\\.orf$", "", files, perl = TRUE)
base <- sub("_d_.*", "_d_", base, perl = TRUE)

# 4) Unique base names, then natural sort (to mirror Explorer’s list)
unique_base <- unique(base)
unique_base <- str_sort(unique_base, numeric = TRUE)
unique_base

# 5) Write to txt file
writeLines(unique_base, file.path(folder, "list.txt"))

P5171693. vis g95
P5182103 uv g100

# GET .TXT FILE FOR AUTOMATIC MSPEC GENERATION ----
library(stringr)

# Set your folder path
folder <- "D:/Muralis Italy/2025/UV+VIS/toRepeat_withHCmspecer/VI"

# 1) List .ORF files (case-insensitive)
files <- list.files(folder, pattern = "(?i)\\.orf$", full.names = FALSE)

# 2) Natural (numeric-aware) sort like Windows Explorer
files <- str_sort(files, numeric = TRUE)

# 3) Remove extension, then strip everything from "_d_" onward
base <- sub("(?i)\\.orf$", "", files, perl = TRUE)
base_d <- sub("_d_.*", "_d_", base, perl = TRUE)

base <- sub("(?i)\\.orf$", "", files, perl = TRUE)
base_dv <- sub("_v_.*", "_v_", base_d, perl = TRUE)

base <- sub("(?i)\\.orf$", "", files, perl = TRUE)
base_dvl <- sub("_l_.*", "_l_", base_dv, perl = TRUE)

base <- sub("(?i)\\.orf$", "", files, perl = TRUE)
base_dvlr <- sub("_r_.*", "_r_", base_dvl, perl = TRUE)

base <- sub("(?i)\\.orf$", "", files, perl = TRUE)
base_dvlrt <- sub("_t_.*", "_t_", base_dvlr, perl = TRUE)

base<-base_dvlrt

# 4) Unique base names, then natural sort (to mirror Explorer’s list)
unique_base <- unique(base)
unique_base <- str_sort(unique_base, numeric = TRUE)
unique_base

# 5) Write to txt file
writeLines(unique_base, file.path(folder, "list.txt"))


writeLines(base, file.path(folder, "base_.txt"))

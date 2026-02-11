########################################################
#### EXTRACT COLOUR AND AREA DATA FROM MLW OUTPUT  #####
########################################################

# Load required libraries
library(tidyverse)
library(data.table)
library(furrr)  # For parallel processing

# Define the main directory where your data is located
main_dir <- "C:/Users/abalo/Desktop/Post-tesis/Docencia/TFM Ferrán Soutullo/allOut_lio/"  # Update this with your folder path
main_dir <- "D:/MLW_out/muralis_nig"  # Update this with your folder path
main_dir <- "D:/MLW_out/pityusensis/Barbaria_bar/out_d3_notCorr"  # Update this with your folder path
main_dir <- "D:/MLW_out/pityusensis/Barbaria_bar/nfBar/out_nfBarCorr"
main_dir <- "D:/MLW_out/pityusensis/Barbaria_bar/nfBar/out_nfBarNotCorr"# Update this with your folder path

main_dir <- "C:/Users/abalo/Desktop/pit_natFeiner_2025/P01/_d_/out_cropHC4"# Update this with your folder path
main_dir <- "C:/Users/abalo/Desktop/pitRob/secondRound/popFalse/Output D/CS_d"

setwd(main_dir)

## 1.EXTRACT INFO ON CHANNEL VALUES FROM COLOUR_ FILES ------

# Function to recursively find all CSV files in folders starting with "out"
get_colour_files <- function(directory) {
  # Recursively list all subdirectories
  all_dirs <- list.dirs(directory, recursive = TRUE, full.names = TRUE)
  
  # Filter directories that start with "out"
  out_dirs <- unique(all_dirs[grepl("/out", all_dirs, ignore.case = TRUE)])  # Ensures directories are unique
  
  # Initialize an empty vector to store file paths
  csv_files <- character()
  
  # Loop through each "out" directory to find files starting with "Colour_"
  for (out_dir in out_dirs) {
    # List CSV files named "Colour_" within these "out" folders (non-recursively)
    csv_files_in_dir <- list.files(out_dir, pattern = "^Colour_.*\\.csv$", full.names = TRUE, recursive = FALSE)
    # Append to the master list
    csv_files <- c(csv_files, csv_files_in_dir)
  }
  
  # Return unique file paths to avoid duplicates
  return(unique(csv_files))
}

# Get all the Colour_ CSV files from the relevant folders
colour_files <- get_colour_files(main_dir)
head(colour_files)

## 1.a ASK USER WHICH FILES TO KEEP ----
keep_pattern <- readline(prompt = "Keep pattern_measurements files? (yes/no): ")

# Filter depending on choice
if (tolower(keep_pattern) %in% c("yes", "y")) {
  # Keep only files inside 'pattern_measurements'
  colour_files <- colour_files[grepl("pattern_measurements", colour_files)]
} else {
  # Keep only files NOT inside 'pattern_measurements'
  colour_files <- colour_files[!grepl("pattern_measurements", colour_files)]
}

# Check result
head(colour_files)
length(colour_files)

# Initialize an empty list to store data frames
colour_data_list <- list()

# Define the required columns to keep
required_columns <- c("Label", "UV_mean", "UV_sd", "SW_mean", "SW_sd", "MW_mean", "MW_sd", "LW_mean", "LW_sd")

# Define the patterns to match for valid rows
valid_patterns <- "uv|mel|all|col"

# Loop through each file and read it into a data frame, then append to the list
for (file in colour_files) {
  # Read the CSV file using fread and select required columns
  temp_df <- fread(file, select = required_columns)  
  
  # Filter rows based on the "Label" column to keep only those with "uv", "mel", "all", or "col"
  temp_df <- temp_df[grepl(valid_patterns, Label, ignore.case = TRUE), ]
  
  # Append to the list
  colour_data_list[[length(colour_data_list) + 1]] <- temp_df
}

# Combine all data frames into one using rbindlist
ColourData <- rbindlist(colour_data_list)

# Display the first few rows of the combined data frame
head(ColourData, 20)
#ColourData

## ColourData<-subset(ColourData, select = -c(lum))

### 2. SEGMENT THE INFO IN LABEL NAME -----------

# Remove leading "x_" from ColourData$Label if present
ColourData$Label <- sub("^x_", "", ColourData$Label)

## Correct weird names
ColourData$Label <- gsub("lcc","l_cc", ColourData$Label)

## Split info from colname
ColourData$sp <- sapply(strsplit(ColourData$Label, "_"), function(x) x[1])
ColourData$year <- sapply(strsplit(ColourData$Label, "_"), function(x) x[2])
ColourData$loc <- sapply(strsplit(ColourData$Label, "_"), function(x) x[3])
ColourData$id <- sapply(strsplit(ColourData$Label, "_"), function(x) x[4])
ColourData$roi <- sapply(strsplit(ColourData$Label, "_"), function(x) x[5])
ColourData$slice <- sapply(strsplit(ColourData$Label, "_"), function(x) x[7])

## Build the final roi column
ColourData$preslice <- sapply(strsplit(ColourData$slice, "-"), function(x) x[1])
ColourData$postslice <- sapply(strsplit(ColourData$slice, "-"), function(x) x[2])
ColourData$preslice
ColourData$postslice
table(ColourData$postslice)

## Concatenate roi and preslice to get the 6 different rois
ColourData$roi2 <- paste(ColourData$roi, ColourData$preslice, sep=".")
head(ColourData)
table(ColourData$roi2)

## There is file called lcc instead of l_cc (corrected above)
?gsub
ColourData$roi2 <- paste(ColourData$roi, ColourData$preslice, sep=".")
head(ColourData)
table(ColourData$roi2)
 # d.x1 l.flk l.ovs r.flk r.ovs  v.x1 
 #  904   900   902   896   896   904

## Individuals per sex and locality?
# 4 rows per roi2 
unique(ColourData$id)
table(ColourData$loc, ColourData$roi2)/4
#      d.x1 l.flk l.ovs r.flk r.ovs v.x1
#  al    62    62    62    62    62    0
#  alb   37    39    39    38    38    0
#  bot   37    37    37    38    38    0
#  den   36    36    36    32    32    0
#  god   76    76    76    76    76   76
#  gud   13    13    13    13    13    0
#  mur  123   124   124   123   123   73
#  pen   41    42    42    42    42    0
#  xat   28    28    28    28    28    0

## Add slice2
# Define patterns and their corresponding values
patterns <- c("all2" = "all", "col2" = "col", "mel2" = "mel", "uv.2" = "uv")

# Create the `slice2` column by matching patterns in `postslice`
ColourData[, slice2 := sapply(postslice, function(x) {
  # Find the matching pattern
  match <- names(patterns)[sapply(names(patterns), function(p) grepl(p, x))]
  # Return the corresponding value or NA if no match
  if (length(match) > 0) {
    return(patterns[match[1]])
  } else {
    return(NA)  # Return NA if no match
  }
})]

ColourData$slice2



### 3. EXTRACT AND ATTACH INFO ON THE AREA OF EACH SLICE ------

# Load required libraries
library(tidyverse)
library(data.table)

# Define the main directory where your data is located
# main_dir <- "E:/MLW_out/liolepis"  # Update this with your folder path

# Function to recursively find all CSV files named "Area_all_rois_"
get_area_files <- function(directory) {
  # Recursively list all subdirectories
  all_dirs <- list.dirs(directory, recursive = TRUE, full.names = TRUE)
  
  # Initialize an empty vector to store file paths
  area_files <- character()
  
  # Loop through each directory to find files starting with "Area_all_rois_"
  for (dir in all_dirs) {
    # List CSV files named "Area_all_rois_" within these folders (non-recursively)
    area_files_in_dir <- list.files(dir, pattern = "^Area_all_rois_.*\\.csv$", full.names = TRUE, recursive = FALSE)
    # Append to the master list
    area_files <- c(area_files, area_files_in_dir)
  }
  
  # Return unique file paths to avoid duplicates
  return(unique(area_files))
}

# Get all the Area_all_rois_ CSV files from the relevant folders
area_files <- get_area_files(main_dir)
head(area_files)

# Ask user which files to keep
## keep_pattern <- readline(prompt = "Keep pattern_measurements files? (yes/no): ")

# Filter depending on choice
if (tolower(keep_pattern) %in% c("yes", "y")) {
  # Keep only files inside 'pattern_measurements'
  area_files <- area_files[grepl("pattern_measurements", area_files)]
} else {
  # Keep only files NOT inside 'pattern_measurements'
  area_files <- area_files[!grepl("pattern_measurements", area_files)]
}

# Check result
head(area_files)
length(area_files)


# Initialize an empty list to store data frames
area_data_list <- list()

# Loop through each file, read it, rename columns, and append to the list
for (file in area_files) {
  # Read the CSV file, skipping the first column
  temp_df <- fread(file)[, -1, with = FALSE]
  
  # Define the expected new column names
  new_column_names <- c("lab", "uv", "all", "mel", "col")
  
  # Rename the columns to match the new column names
  setnames(temp_df, old = names(temp_df), new = new_column_names)
  
  # Append to the list
  area_data_list[[length(area_data_list) + 1]] <- temp_df
}

# Combine all data frames into one using rbindlist
AreaData <- rbindlist(area_data_list, fill = TRUE)

# Display the first few rows of the combined data frame
head(AreaData)


### SEGMENT THE INFO IN LABEL NAME -----------

# Remove leading "x_" from ColourData$Label if present
AreaData$lab <- sub("^x_", "", AreaData$lab)

## Correct weird names
AreaData$lab <- gsub("lcc","l_cc", AreaData$lab)

## Split info from colname
AreaData$sp <- sapply(strsplit(AreaData$lab, "_"), function(x) x[1])
AreaData$year <- sapply(strsplit(AreaData$lab, "_"), function(x) x[2])
AreaData$loc <- sapply(strsplit(AreaData$lab, "_"), function(x) x[3])
AreaData$id <- sapply(strsplit(AreaData$lab, "_"), function(x) x[4])
AreaData$roi <- sapply(strsplit(AreaData$lab, "_"), function(x) x[5])
AreaData$slice <- sapply(strsplit(AreaData$lab, "_"), function(x) x[7])
head(AreaData)

## Build the final roi column
AreaData$preslice <- sapply(strsplit(AreaData$slice, "-"), function(x) x[1])


## Concatenate roi and preslice to get the 6 different rois
AreaData$roi2 <- paste(AreaData$roi, AreaData$preslice, sep=".")
head(AreaData)
table(AreaData$roi2)

## Correct possible mistakes
## There is file called d2 instead of d
?gsub
# AreaData$roi<- gsub("d2","d", AreaData$roi)
AreaData$roi2 <- paste(AreaData$roi, AreaData$preslice, sep=".")
head(AreaData)
table(AreaData$roi2)

table(AreaData$id)
# d_x1 l_flk l_ovs r_flk r_ovs  v_x1 
#    149   149   149   149   149   149

## Individuals per sex and locality?
# 4 rows per roi2 
unique(AreaData$id)
table(AreaData$loc, AreaData$roi2)

### 4. COLLAPSE INFORMATION FROM AREADATA AND COLOURDATA

head(ColourData)
head(AreaData)

# Load required libraries
library(data.table)

# Ensure both data.tables are keyed by the matching columns for faster joins
ColourData1<-ColourData
setkey(ColourData1, sp, year, loc, id, roi2)
setkey(AreaData, sp, year, loc, id, roi2)

# Perform a join to bring in the matching AreaData rows into ColourData
# We use nomatch = NA to handle cases where there may be no match
ColourData1 <- AreaData[ColourData, nomatch = NA]

# Function to select the correct area column based on the value of slice2 in ColourData
get_slice_area <- function(slice2, uv, all, mel, col) {
  if (slice2 == "uv") {
    return(uv)
  } else if (slice2 == "all") {
    return(all)
  } else if (slice2 == "mel") {
    return(mel)
  } else if (slice2 == "col") {
    return(col)
  } else {
    return(NA)  # Return NA if no match found
  }
}

# Apply the function row-wise using mapply
ColourData1[, sliceArea := mapply(get_slice_area, slice2, uv, all, mel, col)]

# Display the first few rows of the updated ColourData
head(ColourData1)

## Merge to ColourData, rounding to preserve 4 decimals
ColourData$Area<- round(ColourData1$sliceArea,4)
head(ColourData)
rm(ColourData1)
# ColourData <- subset(ColourData, select = -c(areaROI , sliceArea.rel))


## 4. GET COUNT DATA FROM SUMMARY DATASETS ----

# Load required libraries
library(data.table)

# Define the main directory where your data is located
# main_dir <- "E:/vaucheri/2023/UV+VIS"  # Update this with your folder path

# Function to recursively find all CSV files named "Summary_"
get_summary_files <- function(directory) {
  # Recursively list all subdirectories
  all_dirs <- list.dirs(directory, recursive = TRUE, full.names = TRUE)
  
  # Initialize an empty vector to store file paths
  summary_files <- character()
  
  # Loop through each directory to find files starting with "Summary_"
  for (dir in all_dirs) {
    # List CSV files named "Summary_" within these folders (non-recursively)
    summary_files_in_dir <- list.files(dir, pattern = "^Summary_.*\\.csv$", full.names = TRUE, recursive = FALSE)
    # Append to the master list
    summary_files <- c(summary_files, summary_files_in_dir)
  }
  
  # Return unique file paths to avoid duplicates
  return(unique(summary_files))
}

# Get all the Summary_ CSV files from the relevant folders
summary_files <- get_summary_files(main_dir)
head(summary_files)

# Ask user which files to keep
## keep_pattern <- readline(prompt = "Keep pattern_measurements files? (yes/no): ")

# Filter depending on choice
if (tolower(keep_pattern) %in% c("yes", "y")) {
  # Keep only files inside 'pattern_measurements'
  summary_files <- summary_files[grepl("pattern_measurements", summary_files)]
} else {
  # Keep only files NOT inside 'pattern_measurements'
  summary_files <- summary_files[!grepl("pattern_measurements", summary_files)]
}

# Check result
head(summary_files)
length(summary_files)


# Initialize an empty list to store data frames
summary_data_list <- list()

# Loop through each file, read it, and retain only the first two columns
for (file in summary_files) {
  # Read the CSV file and select the first two columns
  temp_df <- fread(file, select = 1:2)
  
  # Rename the columns to "Slice" and "Count"
  setnames(temp_df, old = names(temp_df), new = c("Slice", "Count"))
  
  # Append to the list
  summary_data_list[[length(summary_data_list) + 1]] <- temp_df
}

# Combine all data frames into one using rbindlist
SummaryData <- rbindlist(summary_data_list, fill = TRUE)

# Display the first few rows of the combined data frame
head(SummaryData)
head(ColourData)




### SEGMENT THE INFO IN LABEL NAME -----------

# Remove leading "x_" from ColourData$Label if present
SummaryData$Slice <- sub("^x_", "", SummaryData$Slice)

## Correct weird names
SummaryData$Slice <- gsub("lcc","l_cc", SummaryData$Slice)

## Split info from colname
SummaryData$sp <- sapply(strsplit(SummaryData$Slice , "_"), function(x) x[1])
SummaryData$year <- sapply(strsplit(SummaryData$Slice , "_"), function(x) x[2])
SummaryData$loc <- sapply(strsplit(SummaryData$Slice , "_"), function(x) x[3])
SummaryData$id <- sapply(strsplit(SummaryData$Slice , "_"), function(x) x[4])
SummaryData$roi <- sapply(strsplit(SummaryData$Slice , "_"), function(x) x[5])
SummaryData$slice <- sapply(strsplit(SummaryData$Slice , "_"), function(x) x[7])
head(SummaryData)

## Build the final roi column
SummaryData$slice <- gsub(".png", "", SummaryData$slice)
SummaryData$preslice <- sapply(strsplit(SummaryData$slice, "-"), function(x) x[1])


## Concatenate roi and preslice to get the 6 different rois
SummaryData$roi2 <- paste(SummaryData$roi, SummaryData$preslice, sep=".")
head(SummaryData)
table(SummaryData$roi2)

## Correct possible mistakes
## There is file called d2 instead of d
?gsub
# AreaData$roi<- gsub("d2","d", AreaData$roi)
SummaryData$roi2 <- paste(SummaryData$roi, SummaryData$preslice, sep=".")
head(SummaryData)
table(SummaryData$roi2)
# d_x1 l_flk l_ovs r_flk r_ovs  v_x1 
#    149   149   149   149   149   149

## Individuals per sex and locality?
# 4 rows per roi2 
unique(SummaryData$id)
table(SummaryData$loc, SummaryData$roi2)

# save.image("D:/MLW_out/muralis_nig/dataNig.RData")

### 5. ADD INFO ON COUNT (blobs and brokeness) TO COLOURDATA --------

# Ensure both data.tables are loaded
library(data.table)

# Remove the ".png" extension from the Slice column in SummaryData
SummaryData$Slice
ColourData$Label
SummaryData[, Slice := sub("\\.png$", "", Slice)]

# Set the key for the merge operation
# Convert ColourData to a data.table if not already
setDT(ColourData)
setkey(ColourData, Label)
setkey(SummaryData, Slice)

names(ColourData)
names(SummaryData)
SummaryData<-SummaryData[,1:2]

# Perform the merge to add the Count column to ColourData
ColourData <- SummaryData[ColourData, on = .(Slice = Label), nomatch = NA]

# Rename the Slice column back to Label to match ColourData's original structure
setnames(ColourData, "Slice", "Label")
names(ColourData)


## Turn back into dataframe
ColourData<-as.data.frame(ColourData)
head(ColourData)


## 6. SOME CHECKS & UNIQUE IDENTIFIER ----

## Split label:

## If label starts with x
# df_check <- ColourData %>% separate(col = Label, into = c("x", "species", "year", "pop", "ID", "view", "cc", "slice_type"), sep = "_")

## If label starts with species
df_check <- ColourData %>% separate(col = Label, into = c("species", "year", "pop", "ID", "view", "cc", "slice_type"), sep = "_")

## Checks:
# Names of populations we have
sort(unique(df_check$pop))

## Rows per population (they should be multiples of 24)
table(df_check$pop)

## Sample size per pop
## Each luzard should have 6 ROIs, with each producing 4 clusters (6*4=24)
table(df_check$pop)/24

## Individual bag names (can be repeated across pops)
sort(unique(df_check$ID))
table(df_check$ID)

## Different sliceTypes (everything different from flk-all2, flk-col2, flk-mel2, flk-uv.2
## ovs-all2, ovs-col2, ovs-mel2, ovs-uv.2, x1-all2, x1-col2, x1-mel2, x1-uv.2 is non-meaningful)
table(df_check$slice_type)

## Unique identifiers:
ColourData$unique_identifier <- paste(df_check$species, df_check$year, df_check$pop, df_check$ID, sep = "_")
names(ColourData)

## Reorder columns:
ColourData1 <- ColourData[c(22, 1, 3:10, 11:21, 2)]
dim(ColourData1)
head(ColourData1)

## 7. STORE DATAFRAME ----

main_dir <- "C:/Users/abalo/Desktop/pit_natFeiner_2025/P01/_d_/out_cropHC4"# Update this with your folder path
setwd(main_dir)

## We're done!
# write.csv(ColourData1, "ColourData_lio.csv")
# write.csv(ColourData1, "ColourData_nig.csv")
# write.csv(ColourData1, "ColourData_pit_nf_NotCorr.csv")
write.csv(ColourData1, "ColourData_nf10_Default.csv")
write.csv(ColourData1, "ColourData_nf10_highPass46.csv")
write.csv(ColourData1, "ColourData_CS_d.csv")




## 666. ADD INFO FROM MORPHOMETRIC EXCEL --------
library(readxl)
nigR_morph <- read_excel("E:/MLW_out/muralis_nig/MLW analysis/muralis24.xlsx", sheet = "morphomuralis")
head(nigR_morph)

# Convert the `code` and sex variable to lowercase in nigR_morph data frames
nigR_morph$code <- tolower(nigR_morph$code)
nigR_morph$sex <- tolower(nigR_morph$sex)

## find which codes are mismatched in nigR_morph and nig.ovs.uv_lr
ColourData$code <- paste(ColourData$loc, ColourData$id, sep="_")
head(ColourData)
codes_in_nigR_not_in_ColourData <- setdiff(nigR_morph$code, ColourData$code)
codes_in_ColourData_not_in_nigR <- setdiff(ColourData$code, nigR_morph$code)
codes_in_nigR_not_in_ColourData
codes_in_ColourData_not_in_nigR

# Remove rows from nigR_morph that have the codes in codes_in_nigR_not_in_ColourData
codes_in_nigR_not_in_ColourData <- setdiff(nigR_morph$code, ColourData$code)
nigR_morph <- nigR_morph[!nigR_morph$code %in% codes_in_nigR_not_in_ColourData, ]

# Remove rows from ColourData that have the codes in codes_in_ColourData_not_in_nigR
codes_in_ColourData_not_in_nigR <- setdiff(ColourData$code, nigR_morph$code)
ColourData <- ColourData[!ColourData$code %in% codes_in_ColourData_not_in_nigR, ]

sort(nigR_morph$code)
sort(unique(ColourData$code))

## Names as in ColourData
# nigR_morph$code [50] <- "ou_k14b"
# nigR_morph$code [54] <- "ou_k4b"
# nigR_morph$code [55] <- "ou_k5b"
# codes_in_nigR_not_in_ColourData <- setdiff(nigR_morph$code, ColourData$code)
# codes_in_ColourData_not_in_nigR <- setdiff(ColourData$code, nigR_morph$code)
# codes_in_nigR_not_in_ColourData
# codes_in_ColourData_not_in_nigR
## Now the only mismatch is ou_m71, for which i think i don't have pictures

## Merge by combination of loc and id
ColourData2<-merge(ColourData, nigR_morph, by ="code")
head(ColourData2)
names(ColourData2)

## Check everything is ok (we didnt lose any lizard with colour)  

table(ColourData2$loc, ColourData2$roi2)/4
#     d.x1 l.flk l.ovs r.flk r.ovs v.x1
#  az   73    73    73    73    73   73
#  dr   31    31    31    31    31   31
#  ds   30    30    30    30    30   30
#  fu   39    39    39    38    38   39
#  lc   15    15    15    15    15   15
#  pl   37    36    36    36    36   37




# QC AND COMPUTE VARIABLES FROM LIZWIZ OUTPUT ----


# Load required libraries
library(tidyverse)
library(data.table)
library(furrr)  # For parallel processing
library(readr)
library(dplyr)
library(pavo)
library(ggpubr)
library(ggplot2)
#install.packages("vioplot")
library(latticeExtra)
library(ggpubr)
library(rstatix)
library(car)
library(vioplot)
library(psych)
library(lattice)
library(plotly)
library(ggplot2)
library(ggridges)
library(forcats)


## 1. IMPORT DATA ----

# Define the main directory where your data is located

# path <- "C:/Users/abalo/Desktop/Post-tesis/Docencia/TFM Ferrán Soutullo/allOut_lio/" # Update this with your folder path

# path <- "D:/MLW_out/muralis_nig"

# path <- "D:/MLW_out/pityusensis/Barbaria_bar/out_d3_notCorr"


main_dir <- "C:/Users/abalo/Desktop/pit_natFeiner_2025/P01/_d_/out_cropHC4"# Update this with your folder path
path<- main_dir
setwd(path)


# Import the dataset 
library(readr)
# clusterPerRow <- read_csv("ColourData_pit_probCorr.csv")
# clusterPerRow <- read_csv("ColourData_nig.csv")
clusterPerRow <- read_csv("ColourData_nf10_Default.csv")
clusterPerRow <- read_csv("ColourData_nf10_highPass46.csv")
# clusterPerRow<-as.data.frame(ColourData1)
clusterPerRow<-as.data.frame(clusterPerRow)
colnames(clusterPerRow)[1] <- "index"
head(clusterPerRow)
names(clusterPerRow)


# Make sure it's a data.table
setDT(clusterPerRow)


## Important variables:
## Label = capitalized label at the colour cluster level (original)
## unique identifier = species_year_pop_id at the level of individual

## IMPORT DATA PITROB ----
## 1. IMPORT DATA ----
# Define the main directory where your data is located
# main_dir <- "C:/Users/abalo/Desktop/pitRob/Evocolour_an_2022_v2" # Update this with your folder path
path <- "C:/Users/abalo/Desktop/pitRob/" # Update this with your folder path
setwd(path)

library(readr)
# clusterPerRow <- read_csv("LizWiz/data/Podarcis_pityusensis_LizWiz_outputs_and_sample_info_IP_2025-06-19.csv")

clusterPerRow <- read_csv("clusterPerRow1_af.csv")

clusterPerRow <- read_excel("clusterPerRow1_sr.xlsx", sheet = "clusterPerRow1_af_cs_bar")

clusterPerRow<-as.data.frame(clusterPerRow)

head(clusterPerRow)
names(clusterPerRow)

## Check one row per Label name
clusterPerRow[clusterPerRow$Label=="pit_2022_MAL_R86_l_cc_ovs-uv.2",]

## Rename some IP variables
## I do this change to distinguish that this column contains all the slice info, not just the ROI and colour cluster, but also the lizard ID. 
?colnames
# colnames(clusterPerRow)[2] <- "fullSliceTag"
names(clusterPerRow)
head(clusterPerRow)

# Make sure it's a data.table
setDT(clusterPerRow)

# Assuming the variable is called 'Label'
clusterPerRow[, unique_identifier := do.call(paste, c(tstrsplit(Label, "_", fixed = TRUE)[1:4], sep = "_"))]
head(clusterPerRow)[,1:5]


## Important variables:
## Label = capitalized label at the colour cluster level
## fullSliceTag = non capitalized version of label
## unique identifier = species_year_pop_id at the level of individual


## 2. CREATE USML + LUM ----------

# Calculate the lum column as the sum of UV_mean, SW_mean, MW_mean, and LW_mean
clusterPerRow$lum <- clusterPerRow$UV_mean + clusterPerRow$SW_mean + clusterPerRow$MW_mean + clusterPerRow$LW_mean

# Calculate the u, s, m, and l columns as the ratios of each mean to lum
clusterPerRow$u <- clusterPerRow$UV_mean / clusterPerRow$lum
clusterPerRow$s <- clusterPerRow$SW_mean / clusterPerRow$lum
clusterPerRow$m <- clusterPerRow$MW_mean / clusterPerRow$lum
clusterPerRow$l <- clusterPerRow$LW_mean / clusterPerRow$lum

# Calculate lum.s, which divides lum/4 (its maximum value) to get a measure of luminance in the 0-1 range
clusterPerRow$lum.s <- clusterPerRow$lum/4
plot(clusterPerRow$lum)
plot(clusterPerRow$lum.s)

# View the updated data frame
names(clusterPerRow)
clusterPerRow$unique_identifier
clusterPerRow$Label


## 3. SEGMENT THE INFO IN LABEL NAME -----------

## If names start with x_
clusterPerRow$Label <- gsub("x_","",clusterPerRow$Label)


## Split info from colname
clusterPerRow$sp <- sapply(strsplit(clusterPerRow$Label, "_"), function(x) x[1])
clusterPerRow$loc <- sapply(strsplit(clusterPerRow$Label, "_"), function(x) x[3])
clusterPerRow$id <- sapply(strsplit(clusterPerRow$Label, "_"), function(x) x[4])
clusterPerRow$roi <- sapply(strsplit(clusterPerRow$Label, "_"), function(x) x[5])
clusterPerRow$slice <- sapply(strsplit(clusterPerRow$Label, "_"), function(x) x[7])

## Build the final roi column
clusterPerRow$preslice <- sapply(strsplit(clusterPerRow$slice, "-"), function(x) x[1])
clusterPerRow$postslice <- sapply(strsplit(clusterPerRow$slice, "-"), function(x) x[2])
clusterPerRow$preslice
clusterPerRow$postslice

## Concatenate roi and preslice to get the 6 different rois per individuals
## roi2 = roi (dorsal, left ovs, left flk, right ovw, right flk, ventral)
clusterPerRow$roi2 <- paste(clusterPerRow$roi, clusterPerRow$preslice, sep=".")
head(clusterPerRow)

## Get counts on rows per roi2
table(clusterPerRow$roi2)
# d.x1 l.flk l.ovs r.flk r.ovs  v.x1 
# 5296  5312  5312  5316  5316  5324 

## Individuals per sex and locality?
# We divide by 4 because there should be 4 rows per roi2 per ID lizard
## Some lizards lack some pictures
unique(clusterPerRow$id)
table_roi_by_loc<-table(clusterPerRow$loc, clusterPerRow$roi2)/4
table_roi_by_loc


## 3a. FIND OUT WHICH LIZARDS ARE LACKING WHICH REGIONS -------
clusterPerRow1<-clusterPerRow
table(clusterPerRow1$unique_identifier, clusterPerRow1$roi2)

## What happens with these lizards?
table(clusterPerRow1[clusterPerRow1$unique_identifier=="CS_E82", "roi2"])
table(clusterPerRow1[clusterPerRow1$unique_identifier=="CAN_R66", "roi2"])

# Step 1: Count rows per unique_identifier and roi2
roi_counts <- clusterPerRow1 %>%
  group_by(unique_identifier, roi2) %>%
  tally(name = "n")

# Step 2: Create a complete grid of expected combinations (every unique_identifier × every roi2 level)
expected <- expand.grid(unique_identifier = unique(clusterPerRow1$unique_identifier),
                        roi2 = unique(clusterPerRow1$roi2),
                        stringsAsFactors = FALSE)

# Step 3: Join actual with expected and replace missing combinations with 0
roi_full <- expected %>%
  left_join(roi_counts, by = c("unique_identifier", "roi2")) %>%
  mutate(n = ifelse(is.na(n), 0, n))

# Step 4: Filter where count is not 4
wrong_counts <- roi_full %>%
  filter(n != 4)

# View the result
?arrange
wrong_counts<-arrange(wrong_counts, by = unique_identifier)
print(wrong_counts)


## 35 ROIS LACKING, 

## To call SPECIFIC individualS BY NAME
table(clusterPerRow1[clusterPerRow1$unique_identifier=="pit_2021_PUJ_G04", "roi2"]) # Lizard lacking rois
table(clusterPerRow1[clusterPerRow1$unique_identifier=="pit_2023_VER_R61", "roi2"]) # Lizard not lacking rois


## OPTIONAL: SAVE CLUSTERPERROW 
# write.csv(clusterPerRow1, "clusterPerRow1_bfsr.csv")



##  4. IDENTIFY NON-MEANINGFUL/PROBLEMATIC OBSERVATIONS -----------

## In its current form, postslice includes info on the slice (uv, mel, col, all), but also on the quality of the measure (labels like "NOUV" or ".f" or "f.shrink". This should be decoupled. Create column that specifies the slice.

## The reason for this is to identify all measures where the colour and area are wrong because there was virtually no uv or mel in the ROI and the MLW stored non-meaningful data (either duplicated the whole ROI -all slice- or a random tiny blob etc) just because later steps in the code need "something" there. This step allows us later to change the area of this slices to 0 and the colours to "something else" (e.g. the corresponding col slice in the same ROI, NAs, drop from df, etc).

## 4a. WEIRD OBSERVATIONS TYPE 1: MLW WORKED PROPERLY, BUT COULD NOT FIND A SPECIFIC COLOUR IN SPECIFIC ROI ----

## FIRST, WE WANT TO IDENTIFY WEIRD ROWS WHERE THE MLW COULD NOT FIND BLOBS OF COLOUR LARGE ENOUGH TO STORE (OR FOUND NO BLOBS AT ALL).

table(clusterPerRow$postslice)
#         all2         col2         mel2       NOmel2       NOuv.2         uv.2        uv# .2f uv.2f.shrink 
#         7969         7969         7843          126         1078         6429          389           73 


## FIX MELANIN AREA < 0.08 
## For the melanin cluster absence of mel or retention of largest particle <0.08 is not flagged in Label. We can manually detect and correct these values of Area (we don't care about colour of mel)

clusterPerRow <- clusterPerRow %>%
  mutate(
    postslice = ifelse(postslice == "mel2" & Area < 0.08, "mel2.f", postslice),
  )

table(clusterPerRow$postslice)



# Convert clusterPerRow to a data.table if not already
setDT(clusterPerRow)

# Define patterns and their corresponding values
patterns <- c("all2" = "all", "col2" = "col", "mel2" = "mel", "uv.2" = "uv")

# Create the `slice2` column by matching patterns in `postslice`
## This variable slice2 will be equal to all observations regardless of their quality
clusterPerRow[, slice2 := sapply(postslice, function(x) {
  # Find the matching pattern
  match <- names(patterns)[sapply(names(patterns), function(p) grepl(p, x))]
  # Return the corresponding value or NA if no match
  if (length(match) > 0) {
    return(patterns[match[1]])
  } else {
    return(NA)  # Return NA if no match
  }
})]

### Create the `slQuality` column based on exact matches -----
clusterPerRow[, slQuality := ifelse(postslice %in% c("all2", "mel2", "col2", "uv.2"), 1, 0)]
table(clusterPerRow$slQuality)
#     0     1 
#  1772 30104

# Display the updated data
clusterPerRow<-as.data.frame(clusterPerRow)
head(clusterPerRow[,c(1,2,3,7)])

## Concatenate roi2 and slice2 to get the 24 different types of clusters (e.g. uv cluster in right ovs roi)
table(clusterPerRow$roi2,clusterPerRow$slice2, clusterPerRow$loc)
clusterPerRow$roi2slice2 <- paste(clusterPerRow$roi2, clusterPerRow$slice2, sep="_")
head(clusterPerRow)

## Get counts on rows per roi2
table_roi2slice2 <- table(clusterPerRow$roi2slice2)
table_roi2slice2
table_roi2slice2_byloc <- table(clusterPerRow$roi2slice2, clusterPerRow$loc)
table_roi2slice2_byloc

## CREATE THE VARIABLE UNIQUE_IDENTIFIER_RO2SLICE2
clusterPerRow$id_clus<-paste(clusterPerRow$unique_identifier, clusterPerRow$roi2slice2, sep="_")
head(clusterPerRow$id_clus)


## 4b. IMPORTANT STEP: DECIDE IF YOU WANT TO REPLACE AREA AND PATTERN DATA IN THESE ROWS CORRESPONDING TO THE ABSENCE OF A SPECIFIC COLOUR CLUSTER WITH NAS OR 0. ----

# Set clusterPerRow to your data.table if not already
# Ensure it's a data.table
setDT(clusterPerRow)

# Define the variables to set to NA (IVAN's og script with more variables)
vars_to_na <- c(
  "Area", "Count", "TotalArea", "AverageSize", "XArea", "Perim", "Major", "Minor",
  "Angle", "Circ", "Solidity", "Feret", "FeretX", "FeretY", "FeretAngle", "MinFeret"
)

# Define the variables to set to NA (my script with Area and Count)
vars_to_na <- c(
  "Area", "Count"
)

# Set them to 0 where slQuality == 0
names(clusterPerRow)
clusterPerRow[slQuality == 0, (vars_to_na) := lapply(.SD, function(x) 0), .SDcols = vars_to_na]
clusterPerRow[clusterPerRow$slQuality == 0,] ## Find out how to print all rows

# Set them to NA where slQuality == 0
# clusterPerRow[slQuality == 0, (vars_to_na) := lapply(.SD, function(x) NA), .SDcols = vars_to_na]
# clusterPerRow[clusterPerRow$slQuality == 0,] ## Find out how to print all rows

## 4c. WEIRD OBSERVATIONS TYPE 2: MLW WAS DISTURBED WHILE WORKING. THESE PRODUCES NONSENSICAL SLICES WITH SLQ == 1 BUT AREA AND COUNT != 0 ----
## OCCASIONALLY, THE MLW MAY STORE NaNs or NAs FOR A SPECIFIC COLOUR CLUSTERS WHEN PROCESSING AN IMAGE
## THIS TYPICALLY OCCURS IF PRESSING A KEY WHILE THE MLW IS WORKING, OR SWITCHING WINDOWS ETC.
## IN THIS STEP WE IDENTIFY AND FLAG THIS TYPE OF WEIRD OBSERVATION ROWS IN THE DF.

## Are there lizards with sqL == 1 but Count == 0?
table(clusterPerRow$slQuality, clusterPerRow$Count)

clusterPerRow_0count_1sqL<-subset(clusterPerRow,clusterPerRow$Count==0& clusterPerRow$slQuality==1)
dim(clusterPerRow_0count_1sqL)
clusterPerRow_0count_1sqL[,c("id_clus", "u", "s", "m", "l", "Area", "Count", "slQuality")]

## Are there lizards with sqL == 1 but Area == 0?
table(clusterPerRow$slQuality, clusterPerRow$Area)

clusterPerRow_0Area_1sqL<-subset(clusterPerRow,clusterPerRow$Area==0& clusterPerRow$slQuality==1)
dim(clusterPerRow_0Area_1sqL)
clusterPerRow_0Area_1sqL[,c("id_clus", "u", "s", "m", "l", "Area", "Count", "slQuality")]

# Get unique ids in each subset
ids_count0 <- unique(clusterPerRow_0count_1sqL$id_clus)
ids_area0  <- unique(clusterPerRow_0Area_1sqL$id_clus)

# Ids unique to each subset
ids_only_in_count0 <- setdiff(ids_count0, ids_area0)
ids_only_in_area0  <- setdiff(ids_area0, ids_count0)

# Ids shared by both subsets
ids_in_both <- intersect(ids_count0, ids_area0)

# Print results
cat("id_clus only in Count == 0 subset:\n")
print(ids_only_in_count0)

cat("\nid_clus only in Area == 0 subset:\n")
print(ids_only_in_area0)

cat("\nid_clus in both subsets:\n")
print(ids_in_both)

## THERE ARE 33 SLICES (COLOUR CLUSTERS WITHIN ROIS THAT PRODUCE NANS, TURNED INTO NA IN IVAN'S SCRIPT)
## 23 have 0 for both count and area
## All 33 have NAs for channel readings
## THEY ARE MOSTLY FLANKS, ALTHOUGH THERE IS ONE OVS.
## THEY ARE ALL UV SLICES

## FIX: RERUN THE MLW ON THESE IMAGES ON THIS LIZARDS?
## CHECK FLK FROM THE OTHER FLK


## FLAG THEM AS NOT MEANINGFUL 
# Make sure it's a data.table
setDT(clusterPerRow)

# Combined rule for FLAG
# Apply the combined logic using vectorized ifelse()
# Set FLAG = 1 when slice2 is "all" or "col", otherwise 0
clusterPerRow[, FLAG := ifelse(
  slice2 %in% c("all", "col"),
  1,
  # Add FLAG: 0 if Count == 0 OR Area == 0, else 1
  ifelse(Count == 0 | Area == 0, 0, 1)  
)]


table(clusterPerRow$FLAG, useNA="ifany")

## Store the 33 rows with slq=1 and FLAG=0
names(clusterPerRow)
clusterPerRow_0count_1sqL<-subset(clusterPerRow,clusterPerRow$Count==0 & clusterPerRow$slQuality==1)
dim(clusterPerRow_0count_1sqL)
clusterPerRow_0count_1sqL[,c("id_clus", "u", "s", "m", "l", "Area", "Count", "slQuality", "FLAG")]

## Table of FLAG against slQuality
?table
table(clusterPerRow$FLAG, clusterPerRow$slQuality, useNA ="ifany")
#         0     1
#   0  1772    33
#   1     0 30071
## slQ == 0 means that mlw worked as it should and stored non-meaningful when lizards lacks UV or mel patches.
## FLAG == 0 but slQ == 1 means that mlw broke and stored NANs instead of meaningful data
## This means that 33 rows correspond to clusters that failed because MLW suddenly broke
## 1772 rows correspond to clusters where MLW worked properly and stored non-meaningful data


## 4d. CHECK WHAT IS WRONG WITH TYPE 2 WEIRD OBS IN FLANKS AND UV NAS -----

## What ROIs are present?
table(clusterPerRow_0count_1sqL$roi2slice2)

## What ID and rois are present?
table(clusterPerRow_0count_1sqL$unique_identifier)
table(clusterPerRow_0count_1sqL$unique_identifier, clusterPerRow_0count_1sqL$roi2slice2)

# ROIs of interest (UV on flank/OVS, both sides)
uv_rois <- c("l.flk_uv","r.flk_uv","l.ovs_uv","r.ovs_uv")

# helper: swap left/right
swap_side <- function(x){
  x <- sub("^l\\.", "R.", x)  # temporary mark
  x <- sub("^r\\.", "l.", x)
  x <- sub("^R\\.", "r.", x)
  x
}

# (A) exact problematic (same id + same roi2slice2)
prob_pairs <- clusterPerRow_0count_1sqL %>%
  distinct(unique_identifier, roi2slice2) %>%
  mutate(source = "problematic")

# (B) contralateral partner (same id + opposite side for same region)
partner_pairs <- clusterPerRow_0count_1sqL %>%
  transmute(unique_identifier,
            roi2slice2 = swap_side(roi2slice2),
            source = "partner") %>%
  distinct()

# Union of (A) and (B)
both_pairs <- bind_rows(prob_pairs, partner_pairs) %>% distinct()

# Keep only those rows in the main table, restricted to UV flank/OVS
clusterPerRow_problematic_lizards <- clusterPerRow %>%
  inner_join(both_pairs, by = c("unique_identifier","roi2slice2")) %>%
  filter(roi2slice2 %in% uv_rois)

# Optional: if a row matches both sources (can happen), collapse source tags
clusterPerRow_problematic_lizards <- clusterPerRow_problematic_lizards %>%
  group_by(unique_identifier, roi2slice2, Label) %>%
  mutate(source = paste(sort(unique(source)), collapse = "+")) %>%
  ungroup()

# Build the "no-flag" version: drop the actually flagged observations
clusterPerRow_problematic_lizards_noflag0 <- clusterPerRow_problematic_lizards %>%
  filter(!Label %in% clusterPerRow_0count_1sqL$Label)

# Quick check
table(clusterPerRow_problematic_lizards_noflag0$postslice)
# NOuv.2   uv.2 
# 14      17 


## Next, check the distribution of area in the corresponding the lizards "normal" side, compared to the whole dataset

## flk
boxplot(subset(clusterPerRow_problematic_lizards_noflag0,roi2slice2=="l.flk_uv"|roi2slice2=="r.flk_uv")$Area)
boxplot(subset(clusterPerRow,roi2slice2=="l.flk_uv"|roi2slice2=="r.flk_uv")$Area)
## Romove couple of stupidly large Area values
clusterPerRoww<-subset(clusterPerRow, Area < 20000)
boxplot(subset(clusterPerRoww,roi2slice2=="l.flk_uv"|roi2slice2=="r.flk_uv")$Area)
## 2 out of 31 rows are normal, the rest have areas close to zero


## Next, check the distribution of Count in the corresponding the lizards "normal" side, compared to the whole dataset
class(clusterPerRow_problematic_lizards_noflag0$Count)
clusterPerRow_problematic_lizards_noflag0$Count<-as.integer(clusterPerRow_problematic_lizards_noflag0$Count)
boxplot(clusterPerRow_problematic_lizards_noflag0$Count)
clusterPerRow$Count<-as.integer(clusterPerRow$Count)
boxplot(subset(clusterPerRow,roi2slice2=="l.flk_uv"|roi2slice2=="r.flk_uv")$Count) 
## Again, most problemtic lizards show low Count values in their "normal" side. 

## Conclusion: Type 2 observations likely correspond to lizards with very low levels of uv coloration. Would be wise to eliminate, replace with NA, or replace with corresponding col usml values.



## 4f. CHECK IF THERE ARE OTHER PROBLEMATIC NANS OR NAS BESIDES TYPE 1 AND TYPE 2 ----

## NAs 
## DF containing all rows where usml = NA
colourNA<-clusterPerRow[is.na(clusterPerRow$u|clusterPerRow$s|clusterPerRow$m|clusterPerRow$l|clusterPerRow$u|lum),] # 39 matching observations, 32 corresponding to type 2 errors (FLAG == 0, slQ == 1; mlw was interrupted), and 7 corresponding to type 1 non-meaningful data (slQ == 0, FLAG == 0) where roi lacks uv or mel cluster)
table(colourNA$slQuality,colourNA$FLAG, colourNA$roi2slice2)
table(colourNA$slQuality,colourNA$FLAG)
dim(colourNA)

## DF containing all rows where Area = NA
areaNA<-clusterPerRow[is.na(clusterPerRow$Area),] # 0 matching observations
dim(areaNA)

## DF containing all rows where count = NA
countNA<-subset(clusterPerRow, slice2=="uv"|slice2=="mel")[is.na(subset(clusterPerRow, slice2=="uv"|slice2=="mel")$Count),] # 0 matching observations
dim(countNA)

## Are all problematic observations flagged?
table(colourNA$FLAG)
table(areaNA$FLAG)
table(countNA$FLAG)
## YES, all problematic observations have FLAG == 0

## NAN
## DF containing all rows where usml = NAN
colourNAN<-clusterPerRow[is.nan(clusterPerRow$u|clusterPerRow$s|clusterPerRow$m|clusterPerRow$l|clusterPerRow$u|lum),] # 0 matching observations
dim(colourNAN)

## DF containing all rows where Area = NAN
areaNAN<-clusterPerRow[is.nan(clusterPerRow$Area),] # 0 matching observations
dim(areaNAN)

## DF containing all rows where count = NAN
countNAN<-subset(clusterPerRow, slice2=="uv"|slice2=="mel")[is.nan(subset(clusterPerRow, slice2=="uv"|slice2=="mel")$Count),] # 0 matching observations
dim(countNAN)

## Are all problematic observations flagged?
table(colourNAN$FLAG)
table(areaNAN$FLAG)
table(countNAN$FLAG)

## 
table(clusterPerRow$slQuality, clusterPerRow$FLAG, useNA="ifany")

### ALL PROBLEMATIC OBSERVATIONS ARE FLAGGED BY FLAG = 0 ----
#                                                                          FLAG
#                                                                        0     1
#  MLW stored non-meaningful data because colour is absent  ---->  0  1772     0 
# MLW stored NANs because disturbed while working (REDO)    ---->  1    33 30071

## 1772     OBSERVATION CAN BE SAFELY CONSIDERED AS THE LIZARD LACKING THE COLOUR
## 33 OBSERVATIONS ARE PROBABLY LIZARDS WITH LITTLE UV IN FLANKS


## 4g. slQ == 0; CORRECTIONS FOR COLOUR DATA WHEN SLQUALITY = 0 ----
###  ONE OPTION IS TO REPLACE WITH THE VALUES OF COL CLUSTER CORRESPONDING TO THE SAME COMBINATION OF UNIQUE_IDENTIFIER, AND ROI2 ----
head(clusterPerRow)
table(clusterPerRow$postslice)

# Convert clusterPerRow to a data.table if not already
setDT(clusterPerRow)

# Create reference data table with `slQuality = 1` and `slice2 = "all"`
reference_data <- clusterPerRow[slQuality == 1 & slice2 == "col", .(unique_identifier, roi2, u, s, m, l, lum, lum.s)]
head(reference_data)

# Create a copy of clusterPerRow to modify
clusterPerRow_copy <- copy(clusterPerRow)

head(clusterPerRow_copy$unique_identifier)

# Merge the original data with reference data to get values for rows with `slQuality = 0`
clusterPerRow_copy[slQuality == 0, `:=`(
  u = reference_data[clusterPerRow_copy[slQuality == 0, .(unique_identifier, roi2)], on = .(unique_identifier, roi2), u],
  s = reference_data[clusterPerRow_copy[slQuality == 0, .(unique_identifier, roi2)], on = .(unique_identifier, roi2), s],
  m = reference_data[clusterPerRow_copy[slQuality == 0, .(unique_identifier, roi2)], on = .(unique_identifier, roi2), m],
  l = reference_data[clusterPerRow_copy[slQuality == 0, .(unique_identifier, roi2)], on = .(unique_identifier, roi2), l],
  lum = reference_data[clusterPerRow_copy[slQuality == 0, .(unique_identifier, roi2)], on = .(unique_identifier, roi2), lum],
  lum.s = reference_data[clusterPerRow_copy[slQuality == 0, .(unique_identifier, roi2)], on = .(unique_identifier, roi2), lum.s]
)]

# Verify the results
print(head(clusterPerRow_copy))

# Substitute clusterPerRow with clusterPerRow_copy
clusterPerRow <- clusterPerRow_copy
head(clusterPerRow)

 ## 4h. FLAG == 0; CORRECTION FOR COLOUR DATA WHEN FLAG = 0  ----
 ### ANOTHER OPTION IS TO REPLACE WITH THE VALUES OF COL CORRESPONDING TO THE SAME COMBINATION OF UNIQUE_IDENTIFIER  AND ROI2 # ----
 head(clusterPerRow)
 table(clusterPerRow$postslice)
 
 # Convert clusterPerRow to a data.table if not already
 setDT(clusterPerRow)
 
 # Create reference data table with `FLAG = 1` and `slice2 = "col"`
 reference_data <- clusterPerRow[FLAG == 1 & slice2 == "col", .(unique_identifier, roi2, u, s, m, l, lum, lum.s)]
 head(reference_data)
 
 # Create a copy of clusterPerRow to modify
 clusterPerRow_copy <- copy(clusterPerRow)
 
 head(clusterPerRow_copy$unique_identifier)
 
 # Merge the original data with reference data to get values for rows with `FLAG = 0`
 clusterPerRow_copy[FLAG == 0, `:=`(
   u = reference_data[clusterPerRow_copy[FLAG == 0, .(unique_identifier, roi2)], on = .(unique_identifier, roi2), u],
  s = reference_data[clusterPerRow_copy[FLAG == 0, .(unique_identifier, roi2)], on = .(unique_identifier, roi2), s],
   m = reference_data[clusterPerRow_copy[FLAG == 0, .(unique_identifier, roi2)], on = .(unique_identifier, roi2), m],
   l = reference_data[clusterPerRow_copy[FLAG == 0, .(unique_identifier, roi2)], on = .(unique_identifier, roi2), l],
   lum = reference_data[clusterPerRow_copy[FLAG == 0, .(unique_identifier, roi2)], on = .(unique_identifier, roi2),  lum],
   lum.s = reference_data[clusterPerRow_copy[FLAG == 0, .(unique_identifier, roi2)], on = .(unique_identifier, roi2),  lum.s]
)]
 
 # Verify the results
 print(head(clusterPerRow_copy))

 # Substitute clusterPerRow with clusterPerRow_copy
clusterPerRow <- clusterPerRow_copy
head(clusterPerRow)


## Set area to 0 when FLAG == 0

# Define the variables to set to NA (IVAN's og script with more variables)
vars_to_na <- c(
  "Area", "Count", "TotalArea", "AverageSize", "XArea", "Perim", "Major", "Minor",
  "Angle", "Circ", "Solidity", "Feret", "FeretX", "FeretY", "FeretAngle", "MinFeret"
)

# Define the variables to set to NA (my script with Area and Count)
vars_to_na <- c(
  "Area", "Count"
)

# Set them to 0 where FLAG == 0
names(clusterPerRow)
clusterPerRow[FLAG == 0, (vars_to_na) := lapply(.SD, function(x) 0), .SDcols = vars_to_na]
clusterPerRow[clusterPerRow$FLAG == 0,] ## Find out how to print all rows


## 4i. CHECK NON-SENSICAL AREAS ----

### Dorsum ----
range(subset(clusterPerRow,roi2slice2=="d.x1_uv")$Area)
range(subset(clusterPerRow,roi2slice2=="d.x1_col")$Area)
range(subset(clusterPerRow,roi2slice2=="d.x1_mel")$Area)

plot(subset(clusterPerRow,roi2slice2=="d.x1_uv")$Area)
plot(subset(clusterPerRow,roi2slice2=="d.x1_col")$Area)
plot(subset(clusterPerRow,roi2slice2=="d.x1_mel")$Area)

### Belly ----
range(subset(clusterPerRow,roi2slice2=="v.x1_uv")$Area) # one outlier
range(subset(clusterPerRow,roi2slice2=="v.x1_col")$Area)
range(subset(clusterPerRow,roi2slice2=="v.x1_mel")$Area)

plot(subset(clusterPerRow,roi2slice2=="v.x1_uv")$Area) # one outlier
plot(subset(clusterPerRow,roi2slice2=="v.x1_col")$Area)
plot(subset(clusterPerRow,roi2slice2=="v.x1_mel")$Area)

## Check outlier
out<-subset(clusterPerRow,roi2slice2=="v.x1_uv"& Area>150)
out$Area
out$unique_identifier # "pit_2023_VIN_R23"
out_pit_2023_VIN_R23_v.x1_uv<-subset(clusterPerRow,unique_identifier=="pit_2023_VIN_R23"& roi2=="v.x1")
out[,c("Area", "roi2slice2")] ## UV slice is too large....

### lflk ----
range(subset(clusterPerRow,roi2slice2=="l.flk_uv")$Area) # one outlier
range(subset(clusterPerRow,roi2slice2=="l.flk_col")$Area)
range(subset(clusterPerRow,roi2slice2=="l.flk_mel")$Area)

plot(subset(clusterPerRow,roi2slice2=="l.flk_uv")$Area) # one outlier
plot(subset(clusterPerRow,roi2slice2=="l.flk_col")$Area)
plot(subset(clusterPerRow,roi2slice2=="l.flk_mel")$Area)

## Check outlier
out<-subset(clusterPerRow,roi2slice2=="l.flk_col"& Area>300)
out$Area
out$unique_identifier # "pit_2022_EUL_R50"
out_pit_2022_EUL_R50<-subset(clusterPerRow,unique_identifier=="pit_2022_EUL_R50"& roi2=="l.flk")
out_pit_2022_EUL_R50[,c("Area", "roi2slice2")] ## all values are large, probably error when setting scale....


### rflk ----
range(subset(clusterPerRow,roi2slice2=="r.flk_uv")$Area) # two outlier
range(subset(clusterPerRow,roi2slice2=="r.flk_col")$Area)
range(subset(clusterPerRow,roi2slice2=="r.flk_mel")$Area)

plot(subset(clusterPerRow,roi2slice2=="r.flk_uv")$Area) # two outlier
plot(subset(clusterPerRow,roi2slice2=="r.flk_col")$Area)
plot(subset(clusterPerRow,roi2slice2=="r.flk_mel")$Area)


sum(subset(clusterPerRow,roi2slice2=="r.flk_col")$Area >500000)

## Check outlier
out<-subset(clusterPerRow,roi2slice2=="r.flk_col"& Area>500000)
out$Area

## the two (or more) IDs you want to keep
outU <- unique(out$unique_identifier)
outU
# "pit_2022_ESC_R59" "pit_2022_SAL_R40"

## now subset by ANY of those IDs + the roi filter
out_pit_2022_ESC_R59_pit_2022_SAL_R40_r.flk <- subset(clusterPerRow,
                   unique_identifier %in% outU & roi2 == "r.flk")

out_pit_2022_ESC_R59_pit_2022_SAL_R40_r.flk[,c("unique_identifier","Area", "roi2slice2")] ## all values are large, probably error when setting scale....


### lovs ----
range(subset(clusterPerRow,roi2slice2=="l.ovs_uv")$Area) # one outlier
range(subset(clusterPerRow,roi2slice2=="l.ovs_col")$Area)
range(subset(clusterPerRow,roi2slice2=="l.ovs_mel")$Area)

plot(subset(clusterPerRow,roi2slice2=="l.ovs_uv")$Area) # one outlier
plot(subset(clusterPerRow,roi2slice2=="l.ovs_col")$Area)
plot(subset(clusterPerRow,roi2slice2=="l.ovs_mel")$Area)

## Check outlier
out<-subset(clusterPerRow,roi2slice2=="l.ovs_mel"& Area>80)
out$Area
out$unique_identifier # "pit_2022_EUL_R50"
out_pit_2022_EUL_R50_lovs<-subset(clusterPerRow,unique_identifier=="pit_2022_EUL_R50"& roi2=="l.ovs")
out_pit_2022_EUL_R50_lovs[,c("Area", "roi2slice2")] ## all values are large, probably error when setting scale....

### rovs ----

range(subset(clusterPerRow,roi2slice2=="r.ovs_uv")$Area) # two outlier
range(subset(clusterPerRow,roi2slice2=="r.ovs_col")$Area)
range(subset(clusterPerRow,roi2slice2=="r.ovs_mel")$Area)

plot(subset(clusterPerRow,roi2slice2=="r.ovs_uv")$Area) # two outlier
plot(subset(clusterPerRow,roi2slice2=="r.ovs_col")$Area)
plot(subset(clusterPerRow,roi2slice2=="r.ovs_mel")$Area)


sum(subset(clusterPerRow,roi2slice2=="r.ovs_mel")$Area >50000)

## Check outlier
out<-subset(clusterPerRow,roi2slice2=="r.ovs_col"& Area>50000)
out$Area

## the two (or more) IDs you want to keep
outU <- unique(out$unique_identifier)
outU
# "pit_2022_ESC_R59" "pit_2022_SAL_R40"

## now subset by ANY of those IDs + the roi filter
out_pit_2022_ESC_R59_pit_2022_SAL_R40_r.ovs <- subset(clusterPerRow,
                                                      unique_identifier %in% outU & roi2 == "r.ovs")

out_pit_2022_ESC_R59_pit_2022_SAL_R40_r.ovs[,c("unique_identifier","Area", "roi2slice2")] ## all values are large, probably error when setting scale....


## 5. OBTAIN TCS COLOUR VARIABLES (THETA, PHI, R.ACHIEVED) ------
## CREATE A TCS COLSPACE OBJECT
## Creating a tcs object with hue, luminance, and saturation information using the Pavo package:
library(pavo)
cd.tcs <- colspace(clusterPerRow, space = "tcs", qcatch = "Qi")
head(cd.tcs)
## Columns in the TCS colspace object:
## u, s, m, and l: Exact copies of our segments, but relative to each
## other (sum = 1) to remove achromatic information.

## u.r, s.r, m.r, l.r: Stimulation of receptors for a given hue; same
## as u, s, m, and l, although their sum is zero instead of one.
## Take u and subtract the average value of u, s, m, l (1/4 = 0.25).
## You get u.r. Repeat for every receptor.

## X, Y, Z: Coordinates for a given color patch in the TCS as per
## Stoddard & Prum (2008). Am. Nat. 171(6), 755-776.

## h.theta: Angle in the XY plane (s, m, l). By default is given in
## radians and with sign indicating direction.
## It varies from 0 to pi (anticlockwise) and from 0 to -pi
## (clockwise). The reference axis is the positive x axis.
## Can be transformed to make it more understandable. It is a measure
## of Hue. Value ranges from -pi to +pi.

## h.phi: Elevation in the Z angle (UV). Another measure of Hue,
## although representing only the UV component.
## Values range from  -pi/2 to +pi/2.

## r.vec, r.max and r.achieved: Vectors of distance from the origin.
## Each value of hue in the TCS may correspond to an infinite number
## of colors varying in saturation.
## However, the relative nature of the usml segments we input entails
## that the segment is a tetrahedron, not a sphere.
## This means that the distance from the center is specific of each hue.
## The maximum possible value of R (distance from center, and a
## measure of saturation is hue-specific).
## r.vec is the distance, r.max is the maximum specific of that hue,
## and r.achieved is r.vec/r.max. It ranges from 0-1.
## It is more informative than r.vec for standardized comparison of
## saturation among color patches differing in their hue.
## That is, virtually all of them when we measure them in the real world.

### Interactive plots in the TCS that allows you to rotate to understand better ####
#### Plot points and show the whole TCS
# tcsplot(cd.tcs, alpha=0.2, size =0.01, hspin=T)
?tcsplot
head(cd.tcs)
plot(cd.tcs$h.phi)
plot(cd.tcs$h.theta)

## Adding names to pavo object:
row.names(cd.tcs) <- paste0(clusterPerRow$unique_identifier,"_", clusterPerRow$roi2,"_", clusterPerRow$slice2)
head(cd.tcs)

## Plot using different colours for differnt slice2
# Segment each column name by underscores and retain the nth element
cd.tcs$sp <- sapply(strsplit(rownames(cd.tcs), "_"), function(x) x[1])
cd.tcs$year <- sapply(strsplit(rownames(cd.tcs), "_"), function(x) x[2])
cd.tcs$loc <- sapply(strsplit(rownames(cd.tcs), "_"), function(x) x[3])
cd.tcs$id <- sapply(strsplit(rownames(cd.tcs), "_"), function(x) x[4])
cd.tcs$roi2 <- sapply(strsplit(rownames(cd.tcs), "_"), function(x) x[5])
cd.tcs$slice2 <- sapply(strsplit(rownames(cd.tcs), "_"), function(x) x[6])

cd.tcs$roi2_slice2<-paste(cd.tcs$roi2, cd.tcs$slice2, sep="_")
head(cd.tcs)


# Check sample size per slice2
table(cd.tcs$slice2)

# Create a named vector for class-to-color mapping
class_to_color <- c(all = "red", col = "yellowgreen", mel = "black", 
                    uv = "purple")

# Map the classes in slice2 to colors
spp_colors <- class_to_color[cd.tcs$slice2]

# Remove the names from the sppp_colors vector
spp_colors <- unname(spp_colors)

# Check
spp_colors[1:5]

# keep unique values in sppp_colors
sliceCol<-unique(spp_colors)
sliceCol

#### Plot points colored by sliceCol 

# tcsplot(cd.tcs, alpha=0.2, col = sliceCol, size =0.01, hspin=T)


## 5a. RECALCULATE THE ANGLES IN A MORE INTUITIVE WAY ---------

## Converting negative angles into its positive equivalent.
### To convert a negative radiant angle, you add + 2*pi
cd.tcs <- cd.tcs %>%
  mutate(h.theta_c = ifelse(h.theta < 0, h.theta + 2 * pi, h.theta))

## Okay but h theta grows from red to blue. It would be more intuitive if, as it happens with wl of peak reflectance H1, h theta grows from blue to red. For that we take the absolute value of substracting -2*pi.
cd.tcs$h.theta_c <- abs(cd.tcs$h.theta_c -2*pi)

## We can now change the reference axis so that it "falls" between the reds and blues (few lizards fall there). ## For that we substract 90 degrees (pi/2) so that the reference axis is now facing opposite to the green (middle wl) vertex of the TCS (mid distance between red and blue)
cd.tcs$h.theta_c_shifted <- cd.tcs$h.theta_c - pi/2

# Ensure angles remain within the range [0, 2π] by summing 2pi to all angles that are now negative, and letting all other angles remain unaffected
cd.tcs$h.theta_c_shifted <- ifelse(
  cd.tcs$h.theta_c_shifted < 0,
  cd.tcs$h.theta_c_shifted + 2*pi,
  cd.tcs$h.theta_c_shifted
)

# Check results
plot(cd.tcs$h.theta)
plot(cd.tcs$h.theta_c_shifted)
plot(cd.tcs$h.theta, cd.tcs$h.theta_c_shifted)

## INTERPRETATION: SMALL VALUES OF HTHETAC (0) CORRESPOND TO BLUE HUES, AND GROW TOWARD A MAX VALUE OF 2PI (6.28) WITH HIGH VALUES REPRESENTING REDS AND MID VALUES (pi) REPRESENTING GREENS.

## Transform negative values in h.phi also to positive
##  This is not necessarily needed. In its raw format, h.phi varies from -pi/2 to +pi/2 (180º, 0 being at the level of the achromatic center in the TCS, and negative values meaning little UV component in the final patch hue). You can convert it by adding pi/2 to all values, so that it now varies from 0 to pi (180º, with the level of the achromatic center at pi/2 =1.57.

plot(cd.tcs$h.phi)
cd.tcs <- cd.tcs %>%
  mutate(h.phi_c =  h.phi + pi/2)

plot(cd.tcs$h.phi)
plot(cd.tcs$h.phi_c)


### ADD DATA TO COLOUR DATA
head(clusterPerRow)
head(cd.tcs)
clusterPerRow$h.theta <- cd.tcs$h.theta
clusterPerRow$h.phi <- cd.tcs$h.phi
clusterPerRow$r.ac <- cd.tcs$r.achieved
clusterPerRow$h.thetac <- cd.tcs$h.theta_c_shifted
clusterPerRow$h.phic <- cd.tcs$h.phi_c


## 5.b. PLOTS TO GET AN IDEA OF VARIATION ----
## Names of roi2 and col2 for combining
head(clusterPerRow)
names(clusterPerRow)
table(clusterPerRow$roi2)
table(clusterPerRow$slice2)
table(clusterPerRow$roi2slice2)


## Plots
vioplot(h.thetac~loc, subset(clusterPerRow, roi2 == "d.x1" & slice2 == "col"))
vioplot(h.thetac~loc, subset(clusterPerRow, roi2 == "l.flk" & slice2 == "col"))

vioplot(h.phic~loc, subset(clusterPerRow, roi2 == "l.ovs" & slice2 == "col"))
vioplot(h.phic~loc, subset(clusterPerRow, roi2 == "l.ovs" & slice2 == "uv"))

## It's important to consider low luminance may distort chromatic variables 
vioplot(lum.s~loc, subset(clusterPerRow, roi2 == "d.x1" & slice2 == "col"))
vioplot(h.thetac~loc, subset(clusterPerRow, roi2 == "d.x1" & slice2 == "col"))

## Relationship between chromatic variables and luminance in dorsal non-uv, non-mel cluster (col cluster)
d.x1_col<-subset(clusterPerRow, roi2 == "d.x1" & slice2 == "col")
plot(d.x1_col$lum.s, d.x1_col$h.thetac) # Darker = less variation in hue
plot(d.x1_col$lum.s, d.x1_col$r.ac) # Darker = lower saturation

## Relationship between chromatic variables and luminance in pooled dataset
plot(clusterPerRow$lum.s, clusterPerRow$h.thetac) # REDS AND BLUES ARE TYPICALLY DARK AND VARY LITTLE IN LUMINANCE 
plot(clusterPerRow$lum.s, clusterPerRow$r.ac) # a SMALL NUMBER OF OUTLIERS WITH SATURATION CLOSE TO 1

## Relationship between chromatic variables and luminance in dorsal dataset
plot(d.x1_col$lum.s, d.x1_col$h.thetac) # REDS AND BLUES ARE TYPICALLY DARK AND VARY LITTLE IN LUMINANCE 
plot(d.x1_col$lum.s, d.x1_col$r.ac) # a SMALL NUMBER OF OUTLIERS WITH SATURATION CLOSE TO 1


## Check by locality
d.x1_col$loc<-as.factor(d.x1_col$loc)
# Violinplot
violin(h.thetac~loc, subset(d.x1_col))

## Ridges plot
library(ggridges)

## h.thetac
## dorsum
ggplot(subset(clusterPerRow, roi2 == "d.x1" & slice2 == "col"),
       aes(x = h.thetac,
           y = fct_reorder(loc, h.thetac, .fun = median),
           fill = loc)) +
  geom_density_ridges(rel_min_height = 0.01, scale = 1, color = "white") +
  labs(y = "Locality", x = "h.thetac") +
  theme_minimal(base_size = 9) +
  theme(
    axis.text.y = element_text(size = 7),
    legend.position = "none"
  )

## belly
ggplot(subset(clusterPerRow, roi2 == "v.x1" & slice2 == "col"),
       aes(x = h.thetac,
           y = fct_reorder(loc, h.thetac, .fun = median),
           fill = loc)) +
  geom_density_ridges(rel_min_height = 0.01, scale = 1, color = "white") +
  labs(y = "Locality", x = "h.thetac") +
  theme_minimal(base_size = 9) +
  theme(
    axis.text.y = element_text(size = 7),
    legend.position = "none"
  )

## left flk
ggplot(subset(clusterPerRow, roi2 == "l.flk" & slice2 == "col"),
       aes(x = h.thetac,
           y = fct_reorder(loc, h.thetac, .fun = median),
           fill = loc)) +
  geom_density_ridges(rel_min_height = 0.01, scale = 1, color = "white") +
  labs(y = "Locality", x = "h.thetac") +
  theme_minimal(base_size = 9) +
  theme(
    axis.text.y = element_text(size = 7),
    legend.position = "none"
  )

## left ovs
ggplot(subset(clusterPerRow, roi2 == "l.ovs" & slice2 == "col"),
       aes(x = h.thetac,
           y = fct_reorder(loc, h.thetac, .fun = median),
           fill = loc)) +
  geom_density_ridges(rel_min_height = 0.01, scale = 1, color = "white") +
  labs(y = "Locality", x = "h.thetac") +
  theme_minimal(base_size = 9) +
  theme(
    axis.text.y = element_text(size = 7),
    legend.position = "none"
  )

## right ovs
ggplot(subset(clusterPerRow, roi2 == "r.ovs" & slice2 == "col"),
       aes(x = h.thetac,
           y = fct_reorder(loc, h.thetac, .fun = median),
           fill = loc)) +
  geom_density_ridges(rel_min_height = 0.01, scale = 1, color = "white") +
  labs(y = "Locality", x = "h.thetac") +
  theme_minimal(base_size = 9) +
  theme(
    axis.text.y = element_text(size = 7),
    legend.position = "none"
  )

## right flk
ggplot(subset(clusterPerRow, roi2 == "r.flk" & slice2 == "col"),
       aes(x = h.thetac,
           y = fct_reorder(loc, h.thetac, .fun = median),
           fill = loc)) +
  geom_density_ridges(rel_min_height = 0.01, scale = 1, color = "white") +
  labs(y = "Locality", x = "h.thetac") +
  theme_minimal(base_size = 9) +
  theme(
    axis.text.y = element_text(size = 7),
    legend.position = "none"
  )


## lum.s
## dorsum
ggplot(subset(clusterPerRow, roi2 == "d.x1" & slice2 == "col"),
       aes(x = lum.s,
           y = fct_reorder(loc, lum.s, .fun = median),
           fill = loc)) +
  geom_density_ridges(rel_min_height = 0.01, scale = 1, color = "white") +
  labs(y = "Locality", x = "lum.s") +
  theme_minimal(base_size = 9) +
  theme(
    axis.text.y = element_text(size = 7),
    legend.position = "none"
  )




### Are Barbaria lizards really that weird? ----
library(plotly)

## Plot barbaria lizards dorsal h.thetac
bar<-subset(clusterPerRow, loc=="BAR")
# bar<-subset(clusterPerRow, loc=="bar")

bar<-as.data.frame(bar)

table(bar$roi2slice2)
table(bar$unique_identifier)
unique(bar$unique_identifier) # 25 individuals

table(bar$unique_identifier, bar$roi2)

barS <- bar[,c("unique_identifier","h.thetac", "roi2slice2", "Area")]
barS

## Keep only dorsums
barS_sub <- barS %>% 
  filter(roi2slice2 == "d.x1_col")

## Plot using plot_ly
?plot_ly
plot_ly(
  barS_sub,
  x = ~"d.x1_col",
  y = ~h.thetac,
  type = "box",
  boxpoints = "all",
  jitter = 0.5,
  pointpos = 0,
  marker = list(opacity = 0.6),
  text = ~paste0(
    "ID: ", unique_identifier, "<br>",
    "Area: ", round(Area, 2), "<br>",
    "h.thetac: ", round(h.thetac, 2)
  ),
  hoverinfo = "text"
)

## BAR_E67 is a copper-blue lizard, but the distribution is not particularly patchy



## COMPARE WITH HIGHEST H THETA VALUE FROM TRU
tru_d<-subset(clusterPerRow, loc=="TRU"&roi2slice2=="d.x1_col")
## Keep only dorsums
tru_d_sub <- tru_d %>% 
  filter(roi2slice2 == "d.x1_col")

## Plot using plot_ly
?plot_ly
plot_ly(
  tru_d_sub,
  x = ~"d.x1_col",
  y = ~h.thetac,
  type = "box",
  boxpoints = "all",
  jitter = 0.5,
  pointpos = 0,
  marker = list(opacity = 0.6),
  text = ~paste0(
    "ID: ", unique_identifier, "<br>",
    "Area: ", round(Area, 2), "<br>",
    "h.thetac: ", round(h.thetac, 2)
  ),
  hoverinfo = "text"
)


## I ALSO WANT TO CHECK CALA SAONA
CS_d<-subset(clusterPerRow, loc=="CS"&roi2slice2=="d.x1_col")
## Keep only dorsums
CS_d_sub <- CS_d %>% 
  filter(roi2slice2 == "d.x1_col")

## Plot using plot_ly
?plot_ly
plot_ly(
  CS_d_sub,
  x = ~"d.x1_col",
  y = ~h.thetac,
  type = "box",
  boxpoints = "all",
  jitter = 0.5,
  pointpos = 0,
  marker = list(opacity = 0.6),
  text = ~paste0(
    "ID: ", unique_identifier, "<br>",
    "Area: ", round(Area, 2), "<br>",
    "h.thetac: ", round(h.thetac, 2)
  ),
  hoverinfo = "text"
)

## G75 IS IN FACT A BRIGHT BLUE LIZARD....


## 6. GET RELATIVE AREAS -----------

# Create the areaROI column based on the Area value where slice2 == "all"
clusterPerRow[, areaROI := Area[slice2 == "all"], by = .(sp, year, loc, id, roi2)]

# Display the first few rows of the updated clusterPerRow
head(clusterPerRow)

## If you dont like data.table format
clusterPerRow<-as.data.frame(clusterPerRow)

## Get relative areas
clusterPerRow$Area.rel <- clusterPerRow$Area/clusterPerRow$areaROI
head(clusterPerRow)


## 7. ADD INFO ON COUNT (BROKENESS) TO clusterPerRow ----
# Ensure both data.tables are loaded
library(data.table)

#### Add brokeness to clusterPerRow ----
## This is an index that scales up with the fragmentation of the patch in different blobs, correcting by total patch size. It takes value closest to zero when there is a single patch and the patch is huge. It takes largest values when the patch is small and fragmented 
clusterPerRow <- clusterPerRow %>%
  mutate(brk = Count / Area) %>%   # Create the new variable
  mutate(brk = ifelse(is.nan(brk), NA, brk))  # Replace NaN values with NA

## It's distribution is very skewed
plot(clusterPerRow$brk)

## adding the log of brk to clusterPerRow
plot(log(clusterPerRow$brk))
hist(log(clusterPerRow$brk))
clusterPerRow$log.brk<-log(clusterPerRow$brk)

dim(clusterPerRow)

clusterPerRow<-as.data.frame(clusterPerRow)
clusterPerRow2<-clusterPerRow



## 8. CHECK COLOUR CLUSTERS BASED ON THEIR A.REL ----
## Dorsal col cluster
d.x1_col<-subset(clusterPerRow, roi2slice2=="d.x1_col")

range(d.x1_col$Area.rel)
boxplot(d.x1_col$Area.rel)
violin(Area.rel~loc, d.x1_col)
violin(lum.s~loc, d.x1_col)
plot(Area.rel~lum.s, d.x1_col) ## THIS IS IMPORTANT BECAUSE SUGGESTS d_col CLUSTER IS BASICALLY THE WHOLE DORSUM IN DARKER LIZARDS. SINCE MLW WORKS ON WITHIN-BODY CONTRAST, DARK SKIN IN MELANIC LIZARDS IS CONSIDERED COL, NOT MEL CLUSTER. MEL CLUSTER IS BETTER UNDERSTOOD AS DARK CONTRASTING PATTERNS. LIZARDS THAT ARE UNIFORMLY DARK SEEM TO HAVE LARGE COL CLUSTERS AND SMALL MEL CLUSTERS.

## DORSAL UV cluster
table(clusterPerRow$roi2slice2)
d.x1_uv<-subset(clusterPerRow, roi2slice2=="d.x1_uv")

range(d.x1_uv$Area.rel)
boxplot(d.x1_uv$Area.rel)
violin(Area.rel~loc, d.x1_uv)
plot(Area.rel~lum.s, d.x1_uv) ## THE COL CLUSTER IN THE BELLY SHOWS NO RELATIOSHIP BETWEEN AREA AND LUMINANCE.

## VENTRAL col cluster
table(clusterPerRow$roi2slice2)
v.x1_col<-subset(clusterPerRow, roi2slice2=="v.x1_col")

range(v.x1_col$Area.rel)
boxplot(v.x1_col$Area.rel)
violin(Area.rel~loc, v.x1_col)
plot(Area.rel~lum.s, v.x1_col) ## THE col CLUSTER IN THE BELLY VARIES covers almost all the belly in most lizards and is mostly independent of luminance if there are no melanic lizards


## VENTRAL UV col cluster
table(clusterPerRow$roi2slice2)
v.x1_uv<-subset(clusterPerRow, roi2slice2=="v.x1_uv")

range(v.x1_uv$Area.rel)
boxplot(v.x1_uv$Area.rel)
violin(Area.rel~loc, v.x1_uv)
plot(Area.rel~lum.s, v.x1_uv) ## THE UV CLUSTER IN THE BELLY VARIES GREATLY AMONG INDIVIDUALS, BUT QUITE CONSISTENTLY ACROSS LUMINANCE LEVELS. IT COVERS 20% OF BELLY IN THE LIZARDS WITH HIGHEST LEVELS.


## 9. BUILDING DATASET AT THE INDIVIDUAL LEVEL, WITH ONE LIZARD PER ROW ----

head(clusterPerRow)
names(clusterPerRow)

## 9a. BUILDING DATASET WITH MORPHOLOGY AND ONE ROW PER INDIVIDUAL LIZARD ----
## Create dataset with one row per individual
head(clusterPerRow)
names(clusterPerRow)

# Make sure it's a data.table
setDT(clusterPerRow)

# Select one row per unique_identifier, keeping only the first 3 columns
lizPerRow <- clusterPerRow[
  , .SD[1], by = unique_identifier  # one row per group
][
  , .SD, .SDcols = c(1:3)  # only the first three columns
]

### Pityusensis ----
# Select one row per unique_identifier
 lizPerRow <- clusterPerRow[
   , .SD[1], by = unique_identifier  # one row per group
 ][
   , .SD, .SDcols = c(1:3, 29:60)  
 ]
# 
names(lizPerRow)

## 9b. GETTING INFO ON DIFFERENT COLOUR CLUSTERS ----

## THERE ARE TWO MAIN TYPES OF CLUSTERS: UV & MEL, AND COL & ALL. THE INFORMATION ON SLQ AND FLAG IS RELEVANT ONLY FOR UV AND MEL, BECAUSE THOSE TWO CLUSTERS ARE DETERMINED AS "EXCEEDINGLY UV-REFLECTIVE" AND "EXCEEDINGLY NON-REFLECTIVE" PIXEL AREAS, BASED ON CONTRAST WITH NEIGHBOURING PIXELS. THIS IS WHY MOST PIXELS IN MELANIC LIZARDS GET ASSIGNED TO THE COL CLUSTER, BECAUSE THE MLW DOES NOT FIND CONTRASTING DARK PATTERNS. COL IS THE BACKGROUND, SO THAT SOME PIXELS WILL ALWAYS BE ASSIGNED THERE, AND THE SAME ARGUMENT APPLIES EVEN MORE TO ALL. HENCE,THERE WILL NEVER PRODUCE SLQ = 0. INTERRUPTING THE MLW MID-PROCESSING SHOULD NOT INDUCE ERRORS AFFECTING COL AND ALL, BUT THEY COULD AFFECT UV AND MEL. THE NUMBER OF USEFUL COLUMNS FROM CLUSTERPERROW TO TRANSFER TO LIZPERROW DATABASE DIFFERS BETWEEN COL/ALL AND UV/MEL. UV AND MEL HAVE INFORMATION ON PATTERN (NUMBER OF BLOBS, BROKENESS, ETC). THE INFO ON BLOBS AND  IS CURRENTLY NOT OBTAINED IN MLW FOR THE "COL" AND "ALL" CLUSTERS.
clusterPerRow2<-clusterPerRow

## UV CLUSTERS ----
## Add usml + lum + area + blobs + of UV in OVS to dataset with one row per individual -----

## Split data of UV slice in OVS
nig.ovs.uv <-subset(clusterPerRow2, slice2 =="uv"&(roi2=="r.ovs"|roi2=="l.ovs"))
head(nig.ovs.uv)

# Convert relevant columns to numeric if they aren't already
numeric_cols <- c("Count", "u", "s", "m", "l", "h.thetac", "h.phic", "r.ac", "lum.s", "Area", "areaROI", "Area.rel","log.brk", "slQuality", "FLAG")
# Convert only the listed columns to numeric
nig.ovs.uv[, (numeric_cols) := lapply(.SD, as.numeric), .SDcols = numeric_cols]

## Average left and right values by unique_identifier (unique combinations of loc_id)
nig.ovs.uv_lr <- nig.ovs.uv %>%
  filter(roi2 == "l.ovs" | roi2 == "r.ovs") %>%
  group_by(sp, loc, id, unique_identifier) %>%
  # group_by(unique_identifier) %>%
  dplyr::summarize(dplyr::across(all_of(numeric_cols), mean, na.rm = TRUE))
names(nig.ovs.uv_lr)

## Change names of area variables because they are horrible
## These new names correspond to number of blobs, area in mm, area of the ROI in mm, relative area, and slQuality
colnames(nig.ovs.uv_lr)[c(5, 14:19)] <-c("blobs","a.mm","a.mmROI","a.rel","log.brk", "slQ", "FLAG")

## Join to main data unique_identifierd as uv.OVS_
## Add label to all cols to copy 
colnames(nig.ovs.uv_lr)[5:19] <- paste0("OVS.uv_", colnames(nig.ovs.uv_lr)[5:19])


names(nig.ovs.uv_lr)
names(lizPerRow)

## find which unique_identifiers are mismatched in lizPerRow (morphology info) and nig.ovs.uv_lr
unique_identifiers_in_nigR_not_in_clusterPerRow <- setdiff(lizPerRow$unique_identifier, nig.ovs.uv_lr$unique_identifier)
unique_identifiers_in_clusterPerRow_not_in_nigR <- setdiff(nig.ovs.uv_lr$unique_identifier, lizPerRow$unique_identifier)
unique_identifiers_in_nigR_not_in_clusterPerRow
unique_identifiers_in_clusterPerRow_not_in_nigR

## Merge by unique_identifier
names(nig.ovs.uv_lr[,c(4:19)])
lizPerRow1 <- merge(lizPerRow, nig.ovs.uv_lr[,c(4:19)], by ="unique_identifier", all.x = TRUE)
head(lizPerRow1)
names(lizPerRow1)
## We have now count + usml + lum + areas of uv in ovs



## Add usml + lum + area + blobs of uv in venter to dataset with one row per individual -----

## Split data of uv slice in venter
nig.v.uv <-subset(clusterPerRow2, slice2 =="uv" & roi2=="v.x1")
head(nig.v.uv)

# Convert relevant columns to numeric if they aren't already
numeric_cols <- c("Count", "u", "s", "m", "l", "h.thetac", "h.phic", "r.ac", "lum.s", "Area", "areaROI", "Area.rel","log.brk", "slQuality", "FLAG")
# Convert only the listed columns to numeric
nig.v.uv[, (numeric_cols) := lapply(.SD, as.numeric), .SDcols = numeric_cols]

# Select only the specified columns along with the grouping columns
nig.v.uv <- nig.v.uv %>%
  dplyr::select(sp, loc, id, unique_identifier, all_of(numeric_cols))
names(nig.v.uv)

## Change names of area variables because they are horrible
## These new names correspond to number of blobs, area in mm, area of the ROI in mm, relative area, and slQuality
colnames(nig.v.uv)[c(5, 14:19)] <-c("blobs","a.mm","a.mmROI","a.rel","log.brk", "slQ", "FLAG")

## Join to main data unique_identifierd as uv.OVS_
## Add label to all cols to copy 
colnames(nig.v.uv)[5:19] <- paste0("v.uv_", colnames(nig.v.uv)[5:19])

names(nig.v.uv)
names(lizPerRow)

## find which unique_identifiers are mismatched in lizPerRow (morphology info) and nig.ovs.uv_lr
unique_identifiers_in_nigR_not_in_clusterPerRow <- setdiff(lizPerRow$unique_identifier, nig.v.uv$unique_identifier)
unique_identifiers_in_clusterPerRow_not_in_nigR <- setdiff(nig.v.uv$unique_identifier, lizPerRow$unique_identifier)
unique_identifiers_in_nigR_not_in_clusterPerRow
#  [1] "pit_2021_BAR_E78" "pit_2021_PUJ_G04" "pit_2021_PUJ_G25" "pit_2021_SFX_G50" "pit_2021_SFX_G55" # "pit_2021_TRU_F07" "pit_2022_CAN_R55" "pit_2022_CS_E82" 
#  [9] "pit_2022_DEL_R12" "pit_2022_MAL_R60" "pit_2022_MJ_F79"  "pit_2022_MUR_R17" "pit_2022_MUR_R29" # "pit_2022_POR_R70" "pit_2022_TAG_R74" "pit_2022_TAR_R24"
# [17] "pit_2023_BOS_R49" "pit_2023_DRA_R23" "pit_2023_GOR_R61" "pit_2023_GOR_R66" "pit_2023_NEL_R49" # "pit_2023_VER_R15"
unique_identifiers_in_clusterPerRow_not_in_nigR

## Merge by unique_identifier
names(nig.v.uv[,c(4:19)])
lizPerRow1 <- merge(lizPerRow1, nig.v.uv[,c(4:19)], by ="unique_identifier", all.x = TRUE)
head(lizPerRow1)
names(lizPerRow1)

## We have now usml + area + lum of uv in belly


## Add usml + lum + area + blobs of uv in dorsum to dataset with one row per individual -----

## Split data of uv slice in dorsum
nig.d.uv <-subset(clusterPerRow2, slice2 =="uv" & roi2=="d.x1")
head(nig.d.uv)

# Convert relevant columns to numeric if they aren't already
numeric_cols <- c("Count", "u", "s", "m", "l", "h.thetac", "h.phic", "r.ac", "lum.s", "Area", "areaROI", "Area.rel","log.brk", "slQuality", "FLAG")
# Convert only the listed columns to numeric
nig.d.uv[, (numeric_cols) := lapply(.SD, as.numeric), .SDcols = numeric_cols]

# Select only the specified columns along with the grouping columns
nig.d.uv <- nig.d.uv %>%
  dplyr::select(sp, loc, id, unique_identifier, all_of(numeric_cols))
names(nig.d.uv)

## Change names of area variables because they are horrible
## These new names correspond to number of blobs, area in mm, area of the ROI in mm, relative area, and slQuality
colnames(nig.d.uv)[c(5, 14:19)] <-c("blobs","a.mm","a.mmROI","a.rel","log.brk", "slQ", "FLAG")

## Join to main data unique_identifierd as uv.OVS_
## Add label to all cols to copy 
colnames(nig.d.uv)[5:19] <- paste0("d.uv_", colnames(nig.d.uv)[5:19])

names(nig.d.uv)
names(lizPerRow)

## find which unique_identifiers are mismatched in lizPerRow (morphology info) and nig.ovs.uv_lr
unique_identifiers_in_nigR_not_in_clusterPerRow <- setdiff(lizPerRow$unique_identifier, nig.d.uv$unique_identifier)
unique_identifiers_in_clusterPerRow_not_in_nigR <- setdiff(nig.d.uv$unique_identifier, lizPerRow$unique_identifier)
unique_identifiers_in_nigR_not_in_clusterPerRow
#  [1] "pit_2021_PUJ_G04" "pit_2021_PUJ_G83" "pit_2022_CS_E82"  "pit_2022_DEL_R12" "pit_2022_ESC_R04" # "pit_2022_EUL_R01" "pit_2022_EUL_R64" "pit_2022_EUL_R86"
#  [9] "pit_2022_MAL_R01" "pit_2022_MAL_R71" "pit_2022_MJ_F77"  "pit_2022_MJ_F79"  "pit_2022_PLA_R64" # "pit_2023_GRA_R21" "pit_2023_GRA_R53" "pit_2023_NAB_R24"
# [17] "pit_2023_NAB_R85" "pit_2023_VER_R61"
unique_identifiers_in_clusterPerRow_not_in_nigR

## Merge by unique_identifier
names(nig.d.uv[,c(4:19)])
lizPerRow1 <- merge(lizPerRow1, nig.d.uv[,c(4:19)], by ="unique_identifier", all.x = TRUE)
head(lizPerRow1)
names(lizPerRow1)

## We have now usml + area + lum of uv in belly


## Add usml + lum + area + pattern of uv in flk to dataset with one row per individual -----

## Split data of uv slice in dorsum
nig.flk.uv <-subset(clusterPerRow2, slice2 =="uv"&(roi2=="r.flk"|roi2=="l.flk"))
head(nig.flk.uv)

# Convert relevant columns to numeric if they aren't already
numeric_cols <- c("Count", "u", "s", "m", "l", "h.thetac", "h.phic", "r.ac", "lum.s", "Area", "areaROI", "Area.rel","log.brk", "slQuality", "FLAG")
# Convert only the listed columns to numeric
nig.flk.uv[, (numeric_cols) := lapply(.SD, as.numeric), .SDcols = numeric_cols]

## Average left and right values by unique_identifier (unique combinations of loc_id)
nig.flk.uv_lr <- nig.flk.uv %>%
  filter(roi2 == "l.flk" | roi2 == "r.flk") %>%
  group_by(sp, loc, id, unique_identifier) %>%
  # group_by(unique_identifier) %>%
  dplyr::summarize(dplyr::across(all_of(numeric_cols), mean, na.rm = TRUE))
names(nig.ovs.uv_lr)

## Change names of area variables because they are horrible
## These new names correspond to number of blobs, area in mm, area of the ROI in mm, relative area, and slQuality
colnames(nig.flk.uv_lr)[c(5, 14:19)] <-c("blobs","a.mm","a.mmROI","a.rel","log.brk", "slQ", "FLAG")

## Join to main data unique_identifierd as uv.OVS_
## Add label to all cols to copy 
colnames(nig.flk.uv_lr)[5:19] <- paste0("flk.uv_", colnames(nig.flk.uv_lr)[5:19])

names(nig.flk.uv_lr)
names(lizPerRow)

## find which unique_identifiers are mismatched in lizPerRow (morphology info) and nig.ovs.uv_lr
unique_identifiers_in_nigR_not_in_clusterPerRow <- setdiff(lizPerRow$unique_identifier, nig.flk.uv_lr$unique_identifier)
unique_identifiers_in_clusterPerRow_not_in_nigR <- setdiff(nig.flk.uv_lr$unique_identifier, lizPerRow$unique_identifier)
unique_identifiers_in_nigR_not_in_clusterPerRow
unique_identifiers_in_clusterPerRow_not_in_nigR

## Merge by unique_identifier
names(nig.flk.uv_lr[,c(4:19)])
lizPerRow1 <- merge(lizPerRow1, nig.flk.uv_lr[,c(4:19)], by ="unique_identifier", all.x = TRUE)
head(lizPerRow1)
names(lizPerRow1)

## We have now usml + area + lum of uv in flk

## MEL CLUSTERS ----
## Get lum + area + blobs of mel in OVS ------

## Split data of mel slice in OVS
nig.ovs.mel <-subset(clusterPerRow2, slice2 =="mel"&(roi2=="r.ovs"|roi2=="l.ovs"))
head(nig.ovs.mel)

# Convert relevant columns to numeric if they aren't already
numeric_cols <- c("Count", "lum.s", "Area", "areaROI", "Area.rel","log.brk",  "slQuality", "FLAG")
nig.ovs.mel[, (numeric_cols) := lapply(.SD, as.numeric), .SDcols = numeric_cols]

## Average left and right values by unique_identifier (unique combinations of loc_id)
nig.ovs.mel_lr <- nig.ovs.mel %>%
  filter(roi2 == "l.ovs" | roi2 == "r.ovs") %>%
  group_by(sp, loc, id, unique_identifier) %>%
  dplyr::summarize(dplyr::across(all_of(numeric_cols), mean, na.rm = TRUE))

## Change names of area variables because they are horrible
## These new names correspond to area in mm, area of the ROI in mm, relative area, and slQuality
names(nig.ovs.mel_lr)
colnames(nig.ovs.mel_lr)[5:12] <-c("blobs", "lum.s", "a.mm","a.mmROI","a.rel","log.brk", "slQ", "FLAG")

## Join to main data unique_identifierd as uv.OVS_
## Add label to all cols to copy 
colnames(nig.ovs.mel_lr)[5:12] <- paste0("OVS.mel_", colnames(nig.ovs.mel_lr)[5:12])

## find which unique_identifiers are mismatched in morphology and colour
unique_identifiers_in_lizPerRow_not_in_clusterPerRow <- setdiff(lizPerRow$unique_identifier, nig.ovs.mel_lr$unique_identifier)
unique_identifiers_in_clusterPerRow_not_in_lizPerRow <- setdiff(nig.ovs.mel_lr$unique_identifier, lizPerRow$unique_identifier)
unique_identifiers_in_lizPerRow_not_in_clusterPerRow
unique_identifiers_in_clusterPerRow_not_in_lizPerRow

## Join to lizPerRow
## Merge by unique_identifier
names(nig.ovs.mel_lr[,c(4:12)])
lizPerRow1 <- merge(lizPerRow1, nig.ovs.mel_lr[,c(4:12)], by ="unique_identifier", all.x = TRUE)
head(lizPerRow1)
names(lizPerRow1)
## We have now blobs + lum + areas of mel in ovs


## Get lum + area + blobs of mel in dor ------
table(clusterPerRow2$roi2)

## Split data of mel slice in dor
nig.d.mel <-subset(clusterPerRow2, slice2 =="mel"&roi2=="d.x1")
head(nig.d.mel)

# Convert relevant columns to numeric if they aren't already
numeric_cols <- c("Count", "lum.s", "Area", "areaROI", "Area.rel", "log.brk",  "slQuality", "FLAG")
nig.d.mel[, (numeric_cols) := lapply(.SD, as.numeric), .SDcols = numeric_cols]

# Select only the specified columns along with the grouping columns
nig.d.mel <- nig.d.mel %>%
  dplyr::select(sp, loc, id, unique_identifier, all_of(numeric_cols))

## Change names of area variables because they are horrible
## These new names correspond to area in mm, area of the ROI in mm, relative area, and slQuality
colnames(nig.d.mel)[5:12] <-c("blobs", "lum.s", "a.mm","a.mmROI","a.rel", "log.brk","slQ", "FLAG")

## Join to main data unique_identifierd as uv.OVS_
## Add label to all cols to copy 
colnames(nig.d.mel)[5:12] <- paste0("d.mel_", colnames(nig.d.mel)[5:12])

## find which unique_identifiers are mismatched in morphology and colour
unique_identifiers_in_lizPerRow_not_in_clusterPerRow <- setdiff(lizPerRow$unique_identifier, nig.d.mel$unique_identifier)
unique_identifiers_in_clusterPerRow_not_in_lizPerRow <- setdiff(nig.d.mel$unique_identifier, lizPerRow$unique_identifier)
unique_identifiers_in_lizPerRow_not_in_clusterPerRow
#  [1] "pit_2021_PUJ_G04" "pit_2021_PUJ_G83" "pit_2022_CS_E82"  "pit_2022_DEL_R12" "pit_2022_ESC_R04" # "pit_2022_EUL_R01" "pit_2022_EUL_R64" "pit_2022_EUL_R86"
#  [9] "pit_2022_MAL_R01" "pit_2022_MAL_R71" "pit_2022_MJ_F77"  "pit_2022_MJ_F79"  "pit_2022_PLA_R64" # "pit_2023_GRA_R21" "pit_2023_GRA_R53" "pit_2023_NAB_R24"
# [17] "pit_2023_NAB_R85" "pit_2023_VER_R61"
unique_identifiers_in_clusterPerRow_not_in_lizPerRow

## Check a random lizard to confirm that it lacks dorsal image
pit_2021_PUJ_G04<-clusterPerRow[unique_identifier=="pit_2021_PUJ_G04",]
rm(pit_2021_PUJ_G04)

## Join to lizPerRow
## Merge by unique_identifier
names(nig.d.mel[,c(4:12)])
lizPerRow1 <- merge(lizPerRow1, nig.d.mel[,c(4:12)], by ="unique_identifier", all.x = TRUE)
head(lizPerRow1)
names(lizPerRow1)

## We have now blobs + lum + areas of mel in dor


## Get lum + area + blobs of mel in vent ------ 
table(clusterPerRow2$roi2)

## Split data of mel slice in dor
nig.v.mel <-subset(clusterPerRow2, slice2 =="mel"&roi2=="v.x1")
head(nig.v.mel)

# Convert relevant columns to numeric if they aren't already
numeric_cols <- c("Count", "lum.s", "Area", "areaROI", "Area.rel", "log.brk",  "slQuality", "FLAG")
nig.v.mel[, (numeric_cols) := lapply(.SD, as.numeric), .SDcols = numeric_cols]

# Select only the specified columns along with the grouping columns
nig.v.mel <- nig.v.mel %>%
  dplyr::select(sp, loc, id, unique_identifier, all_of(numeric_cols))

## Change names of area variables because they are horrible
## These new names correspond to area in mm, area of the ROI in mm, relative area, and slQuality
colnames(nig.v.mel)[5:12] <-c("blobs", "lum.s", "a.mm","a.mmROI","a.rel","log.brk", "slQ", "FLAG")

## Join to main data unique_identifier
## Add label to all cols to copy 
colnames(nig.v.mel)[5:12] <- paste0("v.mel_", colnames(nig.v.mel)[5:12])

## find which unique_identifiers are mismatched in morphology and colour
unique_identifiers_in_lizPerRow_not_in_clusterPerRow <- setdiff(lizPerRow$unique_identifier, nig.v.mel$unique_identifier)
unique_identifiers_in_clusterPerRow_not_in_lizPerRow <- setdiff(nig.v.mel$unique_identifier, lizPerRow$unique_identifier)
unique_identifiers_in_lizPerRow_not_in_clusterPerRow
#  [1] "pit_2021_BAR_E78" "pit_2021_PUJ_G04" "pit_2021_PUJ_G25" "pit_2021_SFX_G50" "pit_2021_SFX_G55" # "pit_2021_TRU_F07" "pit_2022_CAN_R55" "pit_2022_CS_E82" 
#  [9] "pit_2022_DEL_R12" "pit_2022_MAL_R60" "pit_2022_MJ_F79"  "pit_2022_MUR_R17" "pit_2022_MUR_R29" # "pit_2022_POR_R70" "pit_2022_TAG_R74" "pit_2022_TAR_R24"
# [17] "pit_2023_BOS_R49" "pit_2023_DRA_R23" "pit_2023_GOR_R61" "pit_2023_GOR_R66" "pit_2023_NEL_R49" # "pit_2023_VER_R15"
unique_identifiers_in_clusterPerRow_not_in_lizPerRow

## Check a random lizard to confirm that it lacks ventral image
pit_2021_BAR_E78<-clusterPerRow[unique_identifier=="pit_2021_BAR_E78",]
rm(pit_2021_BAR_E78)

## Join to lizPerRow
## Merge by unique_identifier
names(nig.v.mel[,c(4:12)])
lizPerRow1 <- merge(lizPerRow1, nig.v.mel[,c(4:12)], by ="unique_identifier", all.x = TRUE)
head(lizPerRow1)
names(lizPerRow1)

## Get lum + area + blobs of mel in flank ------ 
table(clusterPerRow2$roi2)

## Split data of mel slice in OVS
nig.flk.mel <-subset(clusterPerRow2, slice2 =="mel"&(roi2=="r.flk"|roi2=="l.flk"))
head(nig.flk.mel)

# Convert relevant columns to numeric if they aren't already
numeric_cols <- c("Count", "lum.s", "Area", "areaROI", "Area.rel","log.brk",  "slQuality", "FLAG")
nig.flk.mel[, (numeric_cols) := lapply(.SD, as.numeric), .SDcols = numeric_cols]

## Average left and right values by unique_identifier (unique combinations of loc_id)
nig.flk.mel_lr <- nig.flk.mel %>%
  filter(roi2 == "l.flk" | roi2 == "r.flk") %>%
  group_by(sp, loc, id, unique_identifier) %>%
  dplyr::summarize(dplyr::across(all_of(numeric_cols), mean, na.rm = TRUE))

## Change names of area variables because they are horrible
## These new names correspond to area in mm, area of the ROI in mm, relative area, and slQuality
colnames(nig.flk.mel_lr)[5:12] <-c("blobs", "lum.s", "a.mm","a.mmROI","a.rel", "log.brk", "slQ", "FLAG")

## Join to main data unique_identifierd as uv.flk_
## Add label to all cols to copy 
colnames(nig.flk.mel_lr)[5:12] <- paste0("flk.mel_", colnames(nig.flk.mel_lr)[5:12])

## find which unique_identifiers are mismatched in morphology and colour
unique_identifiers_in_lizPerRow_not_in_clusterPerRow <- setdiff(lizPerRow$unique_identifier, nig.flk.mel_lr$unique_identifier)
unique_identifiers_in_clusterPerRow_not_in_lizPerRow <- setdiff(nig.flk.mel_lr$unique_identifier, lizPerRow$unique_identifier)
unique_identifiers_in_lizPerRow_not_in_clusterPerRow
unique_identifiers_in_clusterPerRow_not_in_lizPerRow

## Check a random lizard to confirm that it lacks ventral image
# pit_2021_BAR_E78<-clusterPerRow[unique_identifier=="pit_2021_BAR_E78",]
# rm(pit_2021_BAR_E78)

## Join to lizPerRow
## Merge by unique_identifier
names(nig.flk.mel_lr[,c(4:12)])
lizPerRow1 <- merge(lizPerRow1, nig.flk.mel_lr[,c(4:12)], by ="unique_identifier", all.x = TRUE)
head(lizPerRow1)
names(lizPerRow1)
## We have now blobs + lum + areas of mel in flank

## COL CLUSTERS ----
## Add usml + lum + area  of col in OVS to dataset with one row per individual ----

## Split data of UV slice in OVS
nig.ovs.col <-subset(clusterPerRow2, slice2 =="col"&(roi2=="r.ovs"|roi2=="l.ovs"))
head(nig.ovs.col)

# Convert relevant columns to numeric if they aren't already
numeric_cols <- c("u", "s", "m", "l", "h.thetac", "h.phic", "r.ac", "lum.s", "Area", "areaROI", "Area.rel")
nig.ovs.col[, (numeric_cols) := lapply(.SD, as.numeric), .SDcols = numeric_cols]

## Average left and right values by unique_identifier (unique combinations of loc_id)
nig.ovs.col_lr <- nig.ovs.col %>%
  filter(roi2 == "l.ovs" | roi2 == "r.ovs") %>%
  group_by(sp, loc, id, unique_identifier) %>%
  dplyr::summarize(dplyr::across(all_of(numeric_cols), mean, na.rm = TRUE))
names(nig.ovs.col_lr)

## Change names of area variables because they are horrible
## These new names correspond to number of blobs, area in mm, area of the ROI in mm, relative area, and slQuality
colnames(nig.ovs.col_lr)[c(13:15)] <-c("a.mm","a.mmROI","a.rel")
colnames(nig.ovs.col_lr)

## Join to main data by unique_identifier
## Add label to all cols to copy 
colnames(nig.ovs.col_lr)[5:15] <- paste0("OVS.col_", colnames(nig.ovs.col_lr)[5:15])

## find which unique_identifiers are mismatched in lizPerRow (morphology info) and nig.ovs.col_lr
unique_identifiers_in_lizPerRow_not_in_clusterPerRow <- setdiff(lizPerRow$unique_identifier, nig.ovs.col_lr$unique_identifier)
unique_identifiers_in_clusterPerRow_not_in_lizPerRow <- setdiff(nig.ovs.col_lr$unique_identifier, lizPerRow$unique_identifier)
unique_identifiers_in_lizPerRow_not_in_clusterPerRow
unique_identifiers_in_clusterPerRow_not_in_lizPerRow

## Merge by unique_identifier
names(nig.ovs.col_lr[,c(4:15)])
lizPerRow1 <- merge(lizPerRow1, nig.ovs.col_lr[,c(4:15)], by ="unique_identifier", all.x = TRUE)
head(lizPerRow1)
names(lizPerRow1)
## We have now count + usml + lum + areas of col in ovs


## Add usml + lum + area of col in dor to dataset with one row per individual -----

## Split data of col slice in dor
table(clusterPerRow2$roi2)
table(clusterPerRow2$slice2)
table(clusterPerRow2$FLAG)
table(clusterPerRow2$slQuality)

nig.d.col <-subset(clusterPerRow2, slice2 =="col" & roi2=="d.x1")
head(nig.d.col)

# Convert relevant columns to numeric if they aren't already
numeric_cols <- c("u", "s", "m", "l", "h.thetac", "h.phic", "r.ac", "lum.s", "Area", "areaROI", "Area.rel")
nig.d.col[, (numeric_cols) := lapply(.SD, as.numeric), .SDcols = numeric_cols]

# Select only the specified columns along with the grouping columns
nig.d.col <- nig.d.col %>%
  dplyr::select(sp, loc, id, unique_identifier, all_of(numeric_cols))

## Change names of area variables because they are horrible
## These new names correspond to number of blobs, area in mm, area of the ROI in mm, relative area, and slQuality
colnames(nig.d.col)[c(13:15)] <-c("a.mm","a.mmROI","a.rel")
colnames(nig.d.col)

## Join to main data unique_identifierd as col.d_
## Add label to all cols to copy 
colnames(nig.d.col)[5:15] <- paste0("d.col_", colnames(nig.d.col)[5:15])

## find which unique_identifiers are mismatched in morphology and colour
unique_identifiers_in_lizPerRow_not_in_clusterPerRow <- setdiff(lizPerRow$unique_identifier, nig.d.col$unique_identifier)
unique_identifiers_in_clusterPerRow_not_in_lizPerRow <- setdiff(nig.d.col$unique_identifier, lizPerRow$unique_identifier)
unique_identifiers_in_lizPerRow_not_in_clusterPerRow
unique_identifiers_in_clusterPerRow_not_in_lizPerRow

## Check a random lizard to confirm that it lacks ventral image
# pit_2021_BAR_E78<-clusterPerRow[unique_identifier=="pit_2021_BAR_E78",]
# rm(pit_2021_BAR_E78)

## Join to lizPerRow
## Merge by unique_identifier
names(nig.d.col[,c(4:15)])
lizPerRow1 <- merge(lizPerRow1, nig.d.col[,c(4:15)], by ="unique_identifier", all.x = TRUE)
head(lizPerRow1)
names(lizPerRow1)
## We have now usml + lum + area of col in dor


## Add usml + lum + area of col in venter to dataset with one row per individual -----

## Split data of col slice in venter
table(clusterPerRow2$roi2)
nig.v.col <-subset(clusterPerRow2, slice2 =="col" & roi2=="v.x1")
head(nig.d.col)

# Convert relevant columns to numeric if they aren't already
numeric_cols <- c("u", "s", "m", "l", "h.thetac", "h.phic", "r.ac", "lum.s", "Area", "areaROI", "Area.rel")
nig.v.col[, (numeric_cols) := lapply(.SD, as.numeric), .SDcols = numeric_cols]

# Select only the specified columns along with the grouping columns
nig.v.col <- nig.v.col %>%
  dplyr::select(sp, loc, id, unique_identifier, all_of(numeric_cols))

## Change names of area variables because they are horrible
## These new names correspond to number of blobs, area in mm, area of the ROI in mm, relative area, and slQuality
colnames(nig.v.col)[c(13:15)] <-c("a.mm","a.mmROI","a.rel")
colnames(nig.v.col)

## Join to main data unique_identifierd as col.d_
## Add label to all cols to copy 
colnames(nig.v.col)[5:15] <- paste0("v.col_", colnames(nig.v.col)[5:15])

## find which unique_identifiers are mismatched in morphology and colour
unique_identifiers_in_lizPerRow_not_in_clusterPerRow <- setdiff(lizPerRow$unique_identifier, nig.v.col$unique_identifier)
unique_identifiers_in_clusterPerRow_not_in_lizPerRow <- setdiff(nig.v.col$unique_identifier, lizPerRow$unique_identifier)
unique_identifiers_in_lizPerRow_not_in_clusterPerRow
unique_identifiers_in_clusterPerRow_not_in_lizPerRow

## Check a random lizard to confirm that it lacks ventral image
# pit_2021_BAR_E78<-clusterPerRow[unique_identifier=="pit_2021_BAR_E78",]
# rm(pit_2021_BAR_E78)

## Join to lizPerRow
## Merge by unique_identifier
names(nig.v.col[,c(4:15)])
lizPerRow1 <- merge(lizPerRow1, nig.v.col[,c(4:15)], by ="unique_identifier", all.x = TRUE)
head(lizPerRow1)
names(lizPerRow1)
## We have now usml + lum of col in venter


## Add usml + lum + area of col in flanks to dataset with one row per individual -----
nig.flk.col <-subset(clusterPerRow2, slice2 =="col"&(roi2=="r.flk"|roi2=="l.flk"))
head(nig.flk.col)

# Convert relevant columns to numeric if they aren't already
numeric_cols <- c("u", "s", "m", "l", "h.thetac", "h.phic", "r.ac", "lum.s", "Area", "areaROI", "Area.rel")
nig.flk.col[, (numeric_cols) := lapply(.SD, as.numeric), .SDcols = numeric_cols]

## Average left and right values by unique_identifier (unique combinations of loc_id)
nig.flk.col_lr <- nig.flk.col %>%
  filter(roi2 == "r.flk" | roi2 == "l.flk") %>%
  group_by(sp, loc, id, unique_identifier) %>%
  dplyr::summarize(dplyr::across(all_of(numeric_cols), mean, na.rm = TRUE))
names(nig.flk.col_lr)

## Change names of area variables because they are horrible
## These new names correspond to number of blobs, area in mm, area of the ROI in mm, relative area, and slQuality
colnames(nig.flk.col_lr)[c(13:15)] <-c("a.mm","a.mmROI","a.rel")
colnames(nig.flk.col_lr)

## Join to main data by unique_identifier
## Add label to all cols to copy 
colnames(nig.flk.col_lr)[5:15] <- paste0("flk.col_", colnames(nig.flk.col_lr)[5:15])

## find which unique_identifiers are mismatched in lizPerRow (morphology info) and nig.ovs.col_lr
unique_identifiers_in_lizPerRow_not_in_clusterPerRow <- setdiff(lizPerRow$unique_identifier, nig.flk.col_lr$unique_identifier)
unique_identifiers_in_clusterPerRow_not_in_lizPerRow <- setdiff(nig.flk.col_lr$unique_identifier, lizPerRow$unique_identifier)
unique_identifiers_in_lizPerRow_not_in_clusterPerRow
unique_identifiers_in_clusterPerRow_not_in_lizPerRow

## Merge by unique_identifier
names(nig.flk.col_lr[,c(4:15)])
lizPerRow1 <- merge(lizPerRow1, nig.flk.col_lr[,c(4:15)], by ="unique_identifier", all.x = TRUE)
head(lizPerRow1)
names(lizPerRow1)
## We have now count + usml + lum + areas of col in flanks

## lizPerRow1 SHOULD HAVE ??? COLUMNS BY NOW 


## ALL CLUSTERS ----

## Add usml + lum + area  of all in OVS to dataset with one row per individual ----

## Split data of UV slice in OVS
nig.ovs.all <-subset(clusterPerRow2, slice2 =="all"&(roi2=="r.ovs"|roi2=="l.ovs"))
head(nig.ovs.all)

# Convert relevant columns to numeric if they aren't already
numeric_cols <- c("u", "s", "m", "l", "h.thetac", "h.phic", "r.ac", "lum.s", "Area", "areaROI", "Area.rel")
nig.ovs.all[, (numeric_cols) := lapply(.SD, as.numeric), .SDcols = numeric_cols]

## Average left and right values by unique_identifier (unique combinations of loc_id)
nig.ovs.all_lr <- nig.ovs.all %>%
  filter(roi2 == "l.ovs" | roi2 == "r.ovs") %>%
  group_by(sp, loc, id, unique_identifier) %>%
  dplyr::summarize(dplyr::across(all_of(numeric_cols), mean, na.rm = TRUE))
names(nig.ovs.all_lr)

## Change names of area variables because they are horrible
## These new names correspond to number of blobs, area in mm, area of the ROI in mm, relative area, and slQuality
colnames(nig.ovs.all_lr)[c(13:15)] <-c("a.mm","a.mmROI","a.rel")
colnames(nig.ovs.all_lr)

## Join to main data by unique_identifier
## Add label to all cols to copy 
colnames(nig.ovs.all_lr)[5:15] <- paste0("OVS.all_", colnames(nig.ovs.all_lr)[5:15])

## find which unique_identifiers are mismatched in lizPerRow (morphology info) and nig.ovs.col_lr
unique_identifiers_in_lizPerRow_not_in_clusterPerRow <- setdiff(lizPerRow$unique_identifier, nig.ovs.all_lr$unique_identifier)
unique_identifiers_in_clusterPerRow_not_in_lizPerRow <- setdiff(nig.ovs.all_lr$unique_identifier, lizPerRow$unique_identifier)
unique_identifiers_in_lizPerRow_not_in_clusterPerRow
unique_identifiers_in_clusterPerRow_not_in_lizPerRow

## Merge by unique_identifier
names(nig.ovs.all_lr[,c(4:15)])
lizPerRow1 <- merge(lizPerRow1, nig.ovs.all_lr[,c(4:15)], by ="unique_identifier", all.x = TRUE)
head(lizPerRow1)
names(lizPerRow1)
## We have now count + usml + lum + areas of col in ovs



## Add usml + lum + area of all in dor to dataset with one row per individual -----

## Split data of col slice in dor
table(clusterPerRow2$roi2)

nig.d.all <-subset(clusterPerRow2, slice2 =="all" & roi2=="d.x1")
head(nig.d.all)

# Convert relevant columns to numeric if they aren't already
numeric_cols <- c("u", "s", "m", "l", "h.thetac", "h.phic", "r.ac", "lum.s", "Area", "areaROI", "Area.rel")
nig.d.all[, (numeric_cols) := lapply(.SD, as.numeric), .SDcols = numeric_cols]

# Select only the specified columns along with the grouping columns
nig.d.all <- nig.d.all %>%
  dplyr::select(sp, loc, id, unique_identifier, all_of(numeric_cols))

## Change names of area variables because they are horrible
## These new names correspond to number of blobs, area in mm, area of the ROI in mm, relative area, and slQuality
colnames(nig.d.all)[c(13:15)] <-c("a.mm","a.mmROI","a.rel")
colnames(nig.d.all)

## Join to main data unique_identifierd as col.d_
## Add label to all cols to copy 
colnames(nig.d.all)[5:15] <- paste0("d.all_", colnames(nig.d.all)[5:15])

## find which unique_identifiers are mismatched in morphology and colour
unique_identifiers_in_lizPerRow_not_in_clusterPerRow <- setdiff(lizPerRow$unique_identifier, nig.d.all$unique_identifier)
unique_identifiers_in_clusterPerRow_not_in_lizPerRow <- setdiff(nig.d.all$unique_identifier, lizPerRow$unique_identifier)
unique_identifiers_in_lizPerRow_not_in_clusterPerRow
unique_identifiers_in_clusterPerRow_not_in_lizPerRow

## Check a random lizard to confirm that it lacks ventral image
# pit_2021_BAR_E78<-clusterPerRow[unique_identifier=="pit_2021_BAR_E78",]
# rm(pit_2021_BAR_E78)

## Join to lizPerRow
## Merge by unique_identifier
names(nig.d.all[,c(4:15)])
lizPerRow1 <- merge(lizPerRow1, nig.d.all[,c(4:15)], by ="unique_identifier", all.x = TRUE)
head(lizPerRow1)
names(lizPerRow1)
## We have now usml + lum of col in dor


## Add usml + lum + area of all in venter to dataset with one row per individual -----

## Split data of col slice in venter
table(clusterPerRow2$roi2)
nig.v.all <-subset(clusterPerRow2, slice2 =="all" & roi2=="v.x1")
head(nig.v.all)

# Convert relevant columns to numeric if they aren't already
numeric_cols <- c("u", "s", "m", "l", "h.thetac", "h.phic", "r.ac", "lum.s", "Area", "areaROI", "Area.rel")
nig.v.all[, (numeric_cols) := lapply(.SD, as.numeric), .SDcols = numeric_cols]

# Select only the specified columns along with the grouping columns
nig.v.all <- nig.v.all %>%
  dplyr::select(sp, loc, id, unique_identifier, all_of(numeric_cols))

## Change names of area variables because they are horrible
## These new names correspond to number of blobs, area in mm, area of the ROI in mm, relative area, and slQuality
colnames(nig.v.all)[c(13:15)] <-c("a.mm","a.mmROI","a.rel")
colnames(nig.v.all)

## Join to main data unique_identifierd as col.v_
## Add label to all cols to copy 
colnames(nig.v.all)[5:15] <- paste0("v.all_", colnames(nig.v.all)[5:15])

## find which unique_identifiers are mismatched in morphology and colour
unique_identifiers_in_lizPerRow_not_in_clusterPerRow <- setdiff(lizPerRow$unique_identifier, nig.v.all$unique_identifier)
unique_identifiers_in_clusterPerRow_not_in_lizPerRow <- setdiff(nig.v.all$unique_identifier, lizPerRow$unique_identifier)
unique_identifiers_in_lizPerRow_not_in_clusterPerRow
#  [1] "pit_2021_BAR_E78" "pit_2021_PUJ_G04" "pit_2021_PUJ_G25" "pit_2021_SFX_G50" "pit_2021_SFX_G55" # "pit_2021_TRU_F07" "pit_2022_CAN_R55" "pit_2022_CS_E82" 
#  [9] "pit_2022_DEL_R12" "pit_2022_MAL_R60" "pit_2022_MJ_F79"  "pit_2022_MUR_R17" "pit_2022_MUR_R29" # "pit_2022_POR_R70" "pit_2022_TAG_R74" "pit_2022_TAR_R24"
# [17] "pit_2023_BOS_R49" "pit_2023_DRA_R23" "pit_2023_GOR_R61" "pit_2023_GOR_R66" "pit_2023_NEL_R49" # "pit_2023_VER_R15"
unique_identifiers_in_clusterPerRow_not_in_lizPerRow

## Check a random lizard to confirm that it lacks ventral image
# pit_2021_BAR_E78<-clusterPerRow[unique_identifier=="pit_2021_BAR_E78",]
# rm(pit_2021_BAR_E78)

## Join to lizPerRow
## Merge by unique_identifier
names(nig.v.all[,c(4:15)])
lizPerRow1 <- merge(lizPerRow1, nig.v.all[,c(4:15)], by ="unique_identifier", all.x = TRUE)
head(lizPerRow1)
names(lizPerRow1)
## We have now usml + lum of col in venter


## Add usml + lum + area of all in flanks to dataset with one row per individual -----

## Split data of col slice in venter
table(clusterPerRow2$roi2)
nig.flk.all <-subset(clusterPerRow2, slice2 =="all" & (roi2=="l.flk"| roi2 =="r.flk"))
head(nig.flk.all)

# Convert relevant columns to numeric if they aren't already
numeric_cols <- c("u", "s", "m", "l", "h.thetac", "h.phic", "r.ac", "lum.s", "Area", "areaROI", "Area.rel")
nig.flk.all[, (numeric_cols) := lapply(.SD, as.numeric), .SDcols = numeric_cols]

## Average left and right values by unique_identifier (unique combinations of loc_id)
nig.flk.all_lr <- nig.flk.all %>%
  filter(roi2 == "l.flk" | roi2 == "r.flk") %>%
  group_by(sp, loc, id, unique_identifier) %>%
  dplyr::summarize(dplyr::across(all_of(numeric_cols), mean, na.rm = TRUE))

## Change names of area variables because they are horrible
## These new names correspond to number of blobs, area in mm, area of the ROI in mm, relative area, and slQuality
colnames(nig.flk.all_lr)[c(13:15)] <-c("a.mm","a.mmROI","a.rel")
colnames(nig.flk.all_lr)

## Join to main data unique_identifierd as col.flk_
## Add label to all cols to copy 
colnames(nig.flk.all_lr)[5:15] <- paste0("flk.all_", colnames(nig.flk.all_lr)[5:15])

## find which unique_identifiers are mismatched in morphology and colour
unique_identifiers_in_lizPerRow_not_in_clusterPerRow <- setdiff(lizPerRow$unique_identifier, nig.flk.all_lr$unique_identifier)
unique_identifiers_in_clusterPerRow_not_in_lizPerRow <- setdiff(nig.flk.all_lr$unique_identifier, lizPerRow$unique_identifier)
unique_identifiers_in_lizPerRow_not_in_clusterPerRow
unique_identifiers_in_clusterPerRow_not_in_lizPerRow

## Check a random lizard to confirm that it lacks ventral image
# pit_2021_BAR_E78<-clusterPerRow[unique_identifier=="pit_2021_BAR_E78",]
# rm(pit_2021_BAR_E78)

## Join to lizPerRow
## Merge by unique_identifier
names(nig.flk.all_lr[,c(4:15)])
lizPerRow1 <- merge(lizPerRow1, nig.flk.all_lr[,c(4:15)], by ="unique_identifier", all.x = TRUE)
head(lizPerRow1)
names(lizPerRow1)
## We have now usml + lum of col in flanks

## lizPerRow1 SHOULD HAVE 197 COLUMNS BY NOW 

## LEFT SIDE NOT AVERAGING ----

## left ovs ----
## Add usml + lum + area + blobs of uv in LEFT OVS to dataset with one row per individual -----

## Split data of uv slice in venter
nig.lovs.uv <-subset(clusterPerRow2, slice2 =="uv" & roi2=="l.ovs")
head(nig.lovs.uv)

# Convert relevant columns to numeric if they aren't already
numeric_cols <- c("Count", "u", "s", "m", "l", "h.thetac", "h.phic", "r.ac", "lum.s", "Area", "areaROI", "Area.rel","log.brk", "slQuality", "FLAG")
# Convert only the listed columns to numeric
nig.lovs.uv[, (numeric_cols) := lapply(.SD, as.numeric), .SDcols = numeric_cols]

# Select only the specified columns along with the grouping columns
nig.lovs.uv <- nig.lovs.uv %>%
  dplyr::select(sp, loc, id, unique_identifier, all_of(numeric_cols))
names(nig.v.uv)

## Change names of area variables because they are horrible
## These new names correspond to number of blobs, area in mm, area of the ROI in mm, relative area, and slQuality
colnames(nig.lovs.uv)[c(5, 14:19)] <-c("blobs","a.mm","a.mmROI","a.rel","log.brk", "slQ", "FLAG")

## Join to main data unique_identifierd as uv.OVS_
## Add label to all cols to copy 
colnames(nig.lovs.uv)[5:19] <- paste0("lovs.uv_", colnames(nig.lovs.uv)[5:19])

names(nig.lovs.uv)
names(lizPerRow)

## find which unique_identifiers are mismatched in lizPerRow (morphology info) and nig.ovs.uv_lr
unique_identifiers_in_nigR_not_in_clusterPerRow <- setdiff(lizPerRow$unique_identifier, nig.lovs.uv$unique_identifier)
unique_identifiers_in_clusterPerRow_not_in_nigR <- setdiff(nig.lovs.uv$unique_identifier, lizPerRow$unique_identifier)
unique_identifiers_in_nigR_not_in_clusterPerRow
#  [1] "pit_2021_BAR_E19" "pit_2021_MOL_E26" "pit_2021_PUJ_G82" "pit_2022_ALG_R93" "pit_2022_CS_E82"  # "pit_2022_DEL_R89" "pit_2022_IBI_R22" "pit_2022_IBI_R23"
#  [9] "pit_2022_MAL_R01" "pit_2022_MAL_R60" "pit_2022_MJ_F11"  "pit_2022_POU_R92" "pit_2022_TAR_R24" # "pit_2022_VED_R92" "pit_2023_CON_R71" "pit_2023_NEL_R26"
unique_identifiers_in_clusterPerRow_not_in_nigR

## Merge by unique_identifier
names(nig.v.uv[,c(4:19)])
lizPerRow1 <- merge(lizPerRow1, nig.lovs.uv[,c(4:19)], by ="unique_identifier", all.x = TRUE)
head(lizPerRow1)
names(lizPerRow1)
## We have now usml + lum + area + blobs of uv in lovs

## Get lum + area + blobs of mel in lovs ------ 
table(clusterPerRow2$roi2)

## Split data of mel slice in dor
nig.lovs.mel <-subset(clusterPerRow2, slice2 =="mel"&roi2=="l.ovs")
head(nig.lovs.mel)

# Convert relevant columns to numeric if they aren't already
numeric_cols <- c("Count", "lum.s", "Area", "areaROI", "Area.rel", "log.brk",  "slQuality", "FLAG")
nig.lovs.mel[, (numeric_cols) := lapply(.SD, as.numeric), .SDcols = numeric_cols]

# Select only the specified columns along with the grouping columns
nig.lovs.mel <- nig.lovs.mel %>%
  dplyr::select(sp, loc, id, unique_identifier, all_of(numeric_cols))

## Change names of area variables because they are horrible
## These new names correspond to area in mm, area of the ROI in mm, relative area, and slQuality
colnames(nig.lovs.mel)[5:12] <-c("blobs", "lum.s", "a.mm","a.mmROI","a.rel","log.brk", "slQ", "FLAG")

## Join to main data unique_identifier
## Add label to all cols to copy 
colnames(nig.lovs.mel)[5:12] <- paste0("lovs.mel_", colnames(nig.lovs.mel)[5:12])

## find which unique_identifiers are mismatched in morphology and colour
unique_identifiers_in_lizPerRow_not_in_clusterPerRow <- setdiff(lizPerRow$unique_identifier, nig.lovs.mel$unique_identifier)
unique_identifiers_in_clusterPerRow_not_in_lizPerRow <- setdiff(nig.lovs.mel$unique_identifier, lizPerRow$unique_identifier)
unique_identifiers_in_lizPerRow_not_in_clusterPerRow
#  [1] "pit_2021_BAR_E19" "pit_2021_MOL_E26" "pit_2021_PUJ_G82" "pit_2022_ALG_R93" "pit_2022_CS_E82"  # "pit_2022_DEL_R89" "pit_2022_IBI_R22" "pit_2022_IBI_R23"
#  [9] "pit_2022_MAL_R01" "pit_2022_MAL_R60" "pit_2022_MJ_F11"  "pit_2022_POU_R92" "pit_2022_TAR_R24" # "pit_2022_VED_R92" "pit_2023_CON_R71" "pit_2023_NEL_R26"
unique_identifiers_in_clusterPerRow_not_in_lizPerRow

## Check a random lizard to confirm that it lacks ventral image
# pit_2021_BAR_E78<-clusterPerRow[unique_identifier=="pit_2021_BAR_E78",]
# rm(pit_2021_BAR_E78)

## Join to lizPerRow
## Merge by unique_identifier
names(nig.lovs.mel[,c(4:12)])
lizPerRow1 <- merge(lizPerRow1, nig.lovs.mel[,c(4:12)], by ="unique_identifier", all.x = TRUE)
head(lizPerRow1)
names(lizPerRow1)
# We now have lum + area + blobs of mel in lovs

## Add usml + lum + area of col in lovs to dataset with one row per individual -----

## Split data of col slice in lovs
nig.lovs.col <-subset(clusterPerRow2, slice2 =="col" & roi2=="l.ovs")
head(nig.lovs.col)

# Convert relevant columns to numeric if they aren't already
numeric_cols <- c("u", "s", "m", "l", "h.thetac", "h.phic", "r.ac", "lum.s", "Area","areaROI","Area.rel")
nig.lovs.col[, (numeric_cols) := lapply(.SD, as.numeric), .SDcols = numeric_cols]

# Select only the specified columns along with the grouping columns
nig.lovs.col <- nig.lovs.col %>%
  dplyr::select(sp, loc, id, unique_identifier, all_of(numeric_cols))

## Change names of area variables because they are horrible
## These new names correspond to number of blobs, area in mm, area of the ROI in mm, relative area, and slQuality
colnames(nig.lovs.col)[c(13:15)] <-c("a.mm","a.mmROI","a.rel")
colnames(nig.lovs.col)

## Join to main data unique_identifierd as col.d_
## Add label to all cols to copy 
colnames(nig.lovs.col)[5:15] <- paste0("lovs.col_", colnames(nig.lovs.col)[5:15])

## find which unique_identifiers are mismatched in morphology and colour
unique_identifiers_in_lizPerRow_not_in_clusterPerRow <- setdiff(lizPerRow$unique_identifier, nig.lovs.col$unique_identifier)
unique_identifiers_in_clusterPerRow_not_in_lizPerRow <- setdiff(nig.lovs.col$unique_identifier, lizPerRow$unique_identifier)
unique_identifiers_in_lizPerRow_not_in_clusterPerRow
#  [1] "pit_2021_BAR_E19" "pit_2021_MOL_E26" "pit_2021_PUJ_G82" "pit_2022_ALG_R93" "pit_2022_CS_E82"  # "pit_2022_DEL_R89" "pit_2022_IBI_R22" "pit_2022_IBI_R23"
#  [9] "pit_2022_MAL_R01" "pit_2022_MAL_R60" "pit_2022_MJ_F11"  "pit_2022_POU_R92" "pit_2022_TAR_R24" # "pit_2022_VED_R92" "pit_2023_CON_R71" "pit_2023_NEL_R26"
unique_identifiers_in_clusterPerRow_not_in_lizPerRow

## Check a random lizard to confirm that it lacks ventral image
# pit_2021_BAR_E78<-clusterPerRow[unique_identifier=="pit_2021_BAR_E78",]
# rm(pit_2021_BAR_E78)

## Join to lizPerRow
## Merge by unique_identifier
names(nig.lovs.col[,c(4:15)])
lizPerRow1 <- merge(lizPerRow1, nig.lovs.col[,c(4:15)], by ="unique_identifier", all.x = TRUE)
head(lizPerRow1)
names(lizPerRow1)
## We have now usml + lum of col in lovs

## Add usml + lum + area of all in lovs to dataset with one row per individual -----

## Split data of col slice in venter
table(clusterPerRow2$roi2)
nig.lovs.all <-subset(clusterPerRow2, slice2 =="all" & roi2=="l.ovs")
head(nig.lovs.all)

# Convert relevant columns to numeric if they aren't already
numeric_cols <- c("u", "s", "m", "l", "h.thetac", "h.phic", "r.ac", "lum.s", "Area","areaROI","Area.rel")
nig.lovs.all[, (numeric_cols) := lapply(.SD, as.numeric), .SDcols = numeric_cols]

# Select only the specified columns along with the grouping columns
nig.lovs.all <- nig.lovs.all %>%
  dplyr::select(sp, loc, id, unique_identifier, all_of(numeric_cols))

## Change names of area variables because they are horrible
## These new names correspond to number of blobs, area in mm, area of the ROI in mm, relative area, and slQuality
colnames(nig.lovs.all)[c(13:15)] <-c("a.mm","a.mmROI","a.rel")
colnames(nig.lovs.all)

## Join to main data unique_identifierd as col.v_
## Add label to all cols to copy 
colnames(nig.lovs.all)[5:15] <- paste0("lovs.all_", colnames(nig.lovs.all)[5:15])

## find which unique_identifiers are mismatched in morphology and colour
unique_identifiers_in_lizPerRow_not_in_clusterPerRow <- setdiff(lizPerRow$unique_identifier, nig.lovs.all$unique_identifier)
unique_identifiers_in_clusterPerRow_not_in_lizPerRow <- setdiff(nig.lovs.all$unique_identifier, lizPerRow$unique_identifier)
unique_identifiers_in_lizPerRow_not_in_clusterPerRow
#  [1] "pit_2021_BAR_E78" "pit_2021_PUJ_G04" "pit_2021_PUJ_G25" "pit_2021_SFX_G50" "pit_2021_SFX_G55" # "pit_2021_TRU_F07" "pit_2022_CAN_R55" "pit_2022_CS_E82" 
#  [9] "pit_2022_DEL_R12" "pit_2022_MAL_R60" "pit_2022_MJ_F79"  "pit_2022_MUR_R17" "pit_2022_MUR_R29" # "pit_2022_POR_R70" "pit_2022_TAG_R74" "pit_2022_TAR_R24"
# [17] "pit_2023_BOS_R49" "pit_2023_DRA_R23" "pit_2023_GOR_R61" "pit_2023_GOR_R66" "pit_2023_NEL_R49" # "pit_2023_VER_R15"
unique_identifiers_in_clusterPerRow_not_in_lizPerRow

## Check a random lizard to confirm that it lacks ventral image
# pit_2021_BAR_E78<-clusterPerRow[unique_identifier=="pit_2021_BAR_E78",]
# rm(pit_2021_BAR_E78)

## Join to lizPerRow
## Merge by unique_identifier
names(nig.lovs.all[,c(4:15)])
lizPerRow1 <- merge(lizPerRow1, nig.lovs.all[,c(4:15)], by ="unique_identifier", all.x = TRUE)
head(lizPerRow1)
names(lizPerRow1)
## We have now usml + lum of col in venter


## left flk ----

## Add usml + lum + area + blobs of uv in l.flk to dataset with one row per individual -----

## Split data of uv slice in venter
nig.lflk.uv <-subset(clusterPerRow2, slice2 =="uv" & roi2=="l.flk")
head(nig.lflk.uv)

# Convert relevant columns to numeric if they aren't already
numeric_cols <- c("Count", "u", "s", "m", "l", "h.thetac", "h.phic", "r.ac", "lum.s", "Area", "areaROI", "Area.rel","log.brk", "slQuality", "FLAG")
# Convert only the listed columns to numeric
nig.lflk.uv[, (numeric_cols) := lapply(.SD, as.numeric), .SDcols = numeric_cols]

# Select only the specified columns along with the grouping columns
nig.lflk.uv <- nig.lflk.uv %>%
  dplyr::select(sp, loc, id, unique_identifier, all_of(numeric_cols))
names(nig.v.uv)

## Change names of area variables because they are horrible
## These new names correspond to number of blobs, area in mm, area of the ROI in mm, relative area, and slQuality
colnames(nig.lflk.uv)[c(5, 14:19)] <-c("blobs","a.mm","a.mmROI","a.rel","log.brk", "slQ", "FLAG")

## Join to main data unique_identifierd as uv.flk_
## Add label to all cols to copy 
colnames(nig.lflk.uv)[5:19] <- paste0("lflk.uv_", colnames(nig.lflk.uv)[5:19])

names(nig.lflk.uv)
names(lizPerRow)

## find which unique_identifiers are mismatched in lizPerRow (morphology info) and nig.flk.uv_lr
unique_identifiers_in_nigR_not_in_clusterPerRow <- setdiff(lizPerRow$unique_identifier, nig.lflk.uv$unique_identifier)
unique_identifiers_in_clusterPerRow_not_in_nigR <- setdiff(nig.lflk.uv$unique_identifier, lizPerRow$unique_identifier)
unique_identifiers_in_nigR_not_in_clusterPerRow
#  [1] "pit_2021_BAR_E19" "pit_2021_MOL_E26" "pit_2021_PUJ_G82" "pit_2022_ALG_R93" "pit_2022_CS_E82"  # "pit_2022_DEL_R89" "pit_2022_IBI_R22" "pit_2022_IBI_R23"
#  [9] "pit_2022_MAL_R01" "pit_2022_MAL_R60" "pit_2022_MJ_F11"  "pit_2022_POU_R92" "pit_2022_TAR_R24" # "pit_2022_VED_R92" "pit_2023_CON_R71" "pit_2023_NEL_R26"
unique_identifiers_in_clusterPerRow_not_in_nigR

## Merge by unique_identifier
names(nig.v.uv[,c(4:19)])
lizPerRow1 <- merge(lizPerRow1, nig.lflk.uv[,c(4:19)], by ="unique_identifier", all.x = TRUE)
head(lizPerRow1)
names(lizPerRow1)
## We have now usml + lum + area + blobs of uv in lflk

## Get lum + area + blobs of mel in lflk ------ 
table(clusterPerRow2$roi2)

## Split data of mel slice in dor
nig.lflk.mel <-subset(clusterPerRow2, slice2 =="mel"&roi2=="l.flk")
head(nig.lflk.mel)

# Convert relevant columns to numeric if they aren't already
numeric_cols <- c("Count", "lum.s", "Area", "areaROI", "Area.rel", "log.brk",  "slQuality", "FLAG")
nig.lflk.mel[, (numeric_cols) := lapply(.SD, as.numeric), .SDcols = numeric_cols]

# Select only the specified columns along with the grouping columns
nig.lflk.mel <- nig.lflk.mel %>%
  dplyr::select(sp, loc, id, unique_identifier, all_of(numeric_cols))

## Change names of area variables because they are horrible
## These new names correspond to area in mm, area of the ROI in mm, relative area, and slQuality
colnames(nig.lflk.mel)[5:12] <-c("blobs", "lum.s", "a.mm","a.mmROI","a.rel","log.brk", "slQ", "FLAG")

## Join to main data unique_identifier
## Add label to all cols to copy 
colnames(nig.lflk.mel)[5:12] <- paste0("lflk.mel_", colnames(nig.lflk.mel)[5:12])

## find which unique_identifiers are mismatched in morphology and colour
unique_identifiers_in_lizPerRow_not_in_clusterPerRow <- setdiff(lizPerRow$unique_identifier, nig.lflk.mel$unique_identifier)
unique_identifiers_in_clusterPerRow_not_in_lizPerRow <- setdiff(nig.lflk.mel$unique_identifier, lizPerRow$unique_identifier)
unique_identifiers_in_lizPerRow_not_in_clusterPerRow
#  [1] "pit_2021_BAR_E19" "pit_2021_MOL_E26" "pit_2021_PUJ_G82" "pit_2022_ALG_R93" "pit_2022_CS_E82"  # "pit_2022_DEL_R89" "pit_2022_IBI_R22" "pit_2022_IBI_R23"
#  [9] "pit_2022_MAL_R01" "pit_2022_MAL_R60" "pit_2022_MJ_F11"  "pit_2022_POU_R92" "pit_2022_TAR_R24" # "pit_2022_VED_R92" "pit_2023_CON_R71" "pit_2023_NEL_R26"
unique_identifiers_in_clusterPerRow_not_in_lizPerRow

## Check a random lizard to confirm that it lacks ventral image
# pit_2021_BAR_E78<-clusterPerRow[unique_identifier=="pit_2021_BAR_E78",]
# rm(pit_2021_BAR_E78)

## Join to lizPerRow
## Merge by unique_identifier
names(nig.lflk.mel[,c(4:12)])
lizPerRow1 <- merge(lizPerRow1, nig.lflk.mel[,c(4:12)], by ="unique_identifier", all.x = TRUE)
head(lizPerRow1)
names(lizPerRow1)
# We now have lum + area + blobs of mel in lflk

## Add usml + lum + area of col in lflk to dataset with one row per individual -----

## Split data of col slice in lflk
nig.lflk.col <-subset(clusterPerRow2, slice2 =="col" & roi2=="l.flk")
head(nig.lflk.col)

# Convert relevant columns to numeric if they aren't already
numeric_cols <- c("u", "s", "m", "l", "h.thetac", "h.phic", "r.ac", "lum.s", "Area", "areaROI", "Area.rel")
nig.lflk.col[, (numeric_cols) := lapply(.SD, as.numeric), .SDcols = numeric_cols]

# Select only the specified columns along with the grouping columns
nig.lflk.col <- nig.lflk.col %>%
  dplyr::select(sp, loc, id, unique_identifier, all_of(numeric_cols))

## Change names of area variables because they are horrible
## These new names correspond to number of blobs, area in mm, area of the ROI in mm, relative area, and slQuality
colnames(nig.lflk.col)[c(13:15)] <-c("a.mm","a.mmROI","a.rel")
colnames(nig.lflk.col)

## Join to main data unique_identifierd as col.d_
## Add label to all cols to copy 
colnames(nig.lflk.col)[5:15] <- paste0("lflk.col_", colnames(nig.lflk.col)[5:15])

## find which unique_identifiers are mismatched in morphology and colour
unique_identifiers_in_lizPerRow_not_in_clusterPerRow <- setdiff(lizPerRow$unique_identifier, nig.lflk.col$unique_identifier)
unique_identifiers_in_clusterPerRow_not_in_lizPerRow <- setdiff(nig.lflk.col$unique_identifier, lizPerRow$unique_identifier)
unique_identifiers_in_lizPerRow_not_in_clusterPerRow
#  [1] "pit_2021_BAR_E19" "pit_2021_MOL_E26" "pit_2021_PUJ_G82" "pit_2022_ALG_R93" "pit_2022_CS_E82"  # "pit_2022_DEL_R89" "pit_2022_IBI_R22" "pit_2022_IBI_R23"
#  [9] "pit_2022_MAL_R01" "pit_2022_MAL_R60" "pit_2022_MJ_F11"  "pit_2022_POU_R92" "pit_2022_TAR_R24" # "pit_2022_VED_R92" "pit_2023_CON_R71" "pit_2023_NEL_R26"
unique_identifiers_in_clusterPerRow_not_in_lizPerRow

## Check a random lizard to confirm that it lacks ventral image
# pit_2021_BAR_E78<-clusterPerRow[unique_identifier=="pit_2021_BAR_E78",]
# rm(pit_2021_BAR_E78)

## Join to lizPerRow
## Merge by unique_identifier
names(nig.lflk.col[,c(4:15)])
lizPerRow1 <- merge(lizPerRow1, nig.lflk.col[,c(4:15)], by ="unique_identifier", all.x = TRUE)
head(lizPerRow1)
names(lizPerRow1)
## We have now usml + lum of col in lflk

## Add usml + lum + area of all in lflk to dataset with one row per individual -----

## Split data of col slice in venter
table(clusterPerRow2$roi2)
nig.lflk.all <-subset(clusterPerRow2, slice2 =="all" & roi2=="l.flk")
head(nig.lflk.all)

# Convert relevant columns to numeric if they aren't already
numeric_cols <- c("u", "s", "m", "l", "h.thetac", "h.phic", "r.ac", "lum.s", "Area", "areaROI", "Area.rel")
nig.lflk.all[, (numeric_cols) := lapply(.SD, as.numeric), .SDcols = numeric_cols]

# Select only the specified columns along with the grouping columns
nig.lflk.all <- nig.lflk.all %>%
  dplyr::select(sp, loc, id, unique_identifier, all_of(numeric_cols))

## Change names of area variables because they are horrible
## These new names correspond to number of blobs, area in mm, area of the ROI in mm, relative area, and slQuality
colnames(nig.lflk.all)[c(13:15)] <-c("a.mm","a.mmROI","a.rel")
colnames(nig.lflk.all)

## Join to main data unique_identifierd as col.v_
## Add label to all cols to copy 
colnames(nig.lflk.all)[5:15] <- paste0("lflk.all_", colnames(nig.lflk.all)[5:15])

## find which unique_identifiers are mismatched in morphology and colour
unique_identifiers_in_lizPerRow_not_in_clusterPerRow <- setdiff(lizPerRow$unique_identifier, nig.lflk.all$unique_identifier)
unique_identifiers_in_clusterPerRow_not_in_lizPerRow <- setdiff(nig.lflk.all$unique_identifier, lizPerRow$unique_identifier)
unique_identifiers_in_lizPerRow_not_in_clusterPerRow
#  [1] "pit_2021_BAR_E78" "pit_2021_PUJ_G04" "pit_2021_PUJ_G25" "pit_2021_SFX_G50" "pit_2021_SFX_G55" # "pit_2021_TRU_F07" "pit_2022_CAN_R55" "pit_2022_CS_E82" 
#  [9] "pit_2022_DEL_R12" "pit_2022_MAL_R60" "pit_2022_MJ_F79"  "pit_2022_MUR_R17" "pit_2022_MUR_R29" # "pit_2022_POR_R70" "pit_2022_TAG_R74" "pit_2022_TAR_R24"
# [17] "pit_2023_BOS_R49" "pit_2023_DRA_R23" "pit_2023_GOR_R61" "pit_2023_GOR_R66" "pit_2023_NEL_R49" # "pit_2023_VER_R15"
unique_identifiers_in_clusterPerRow_not_in_lizPerRow

## Check a random lizard to confirm that it lacks ventral image
# pit_2021_BAR_E78<-clusterPerRow[unique_identifier=="pit_2021_BAR_E78",]
# rm(pit_2021_BAR_E78)

## Join to lizPerRow
## Merge by unique_identifier
names(nig.lflk.all[,c(4:15)])
lizPerRow1 <- merge(lizPerRow1, nig.lflk.all[,c(4:15)], by ="unique_identifier", all.x = TRUE)
head(lizPerRow1)
names(lizPerRow1)
## We have now usml + lum of col in venter


## RIGHT SIDE NOT AVERAGING ----

## right ovs ----
## Add usml + lum + area + blobs of uv in LEFT OVS to dataset with one row per individual -----

## Split data of uv slice in venter
nig.rovs.uv <-subset(clusterPerRow2, slice2 =="uv" & roi2=="r.ovs")
head(nig.rovs.uv)

# Convert relevant columns to numeric if they aren't already
numeric_cols <- c("Count", "u", "s", "m", "l", "h.thetac", "h.phic", "r.ac", "lum.s", "Area", "areaROI", "Area.rel","log.brk", "slQuality", "FLAG")
# Convert only the listed columns to numeric
nig.rovs.uv[, (numeric_cols) := lapply(.SD, as.numeric), .SDcols = numeric_cols]

# Select only the specified columns along with the grouping columns
nig.rovs.uv <- nig.rovs.uv %>%
  dplyr::select(sp, loc, id, unique_identifier, all_of(numeric_cols))
names(nig.v.uv)

## Change names of area variables because they are horrible
## These new names correspond to number of blobs, area in mm, area of the ROI in mm, relative area, and slQuality
colnames(nig.rovs.uv)[c(5, 14:19)] <-c("blobs","a.mm","a.mmROI","a.rel","log.brk", "slQ", "FLAG")

## Join to main data unique_identifierd as uv.OVS_
## Add label to all cols to copy 
colnames(nig.rovs.uv)[5:19] <- paste0("rovs.uv_", colnames(nig.rovs.uv)[5:19])

names(nig.rovs.uv)
names(lizPerRow)

## find which unique_identifiers are mismatched in lizPerRow (morphology info) and nig.ovs.uv_lr
unique_identifiers_in_nigR_not_in_clusterPerRow <- setdiff(lizPerRow$unique_identifier, nig.rovs.uv$unique_identifier)
unique_identifiers_in_clusterPerRow_not_in_nigR <- setdiff(nig.rovs.uv$unique_identifier, lizPerRow$unique_identifier)
unique_identifiers_in_nigR_not_in_clusterPerRow
#  [1] "pit_2021_BAR_E19" "pit_2021_MOL_E26" "pit_2021_PUJ_G82" "pit_2022_ALG_R93" "pit_2022_CS_E82"  # "pit_2022_DEL_R89" "pit_2022_IBI_R22" "pit_2022_IBI_R23"
#  [9] "pit_2022_MAL_R01" "pit_2022_MAL_R60" "pit_2022_MJ_F11"  "pit_2022_POU_R92" "pit_2022_TAR_R24" # "pit_2022_VED_R92" "pit_2023_CON_R71" "pit_2023_NEL_R26"
unique_identifiers_in_clusterPerRow_not_in_nigR

## Merge by unique_identifier
names(nig.v.uv[,c(4:19)])
lizPerRow1 <- merge(lizPerRow1, nig.rovs.uv[,c(4:19)], by ="unique_identifier", all.x = TRUE)
head(lizPerRow1)
names(lizPerRow1)
## We have now usml + lum + area + blobs of uv in rovs

## Get lum + area + blobs of mel in rovs ------ 
table(clusterPerRow2$roi2)

## Split data of mel slice in dor
nig.rovs.mel <-subset(clusterPerRow2, slice2 =="mel"&roi2=="r.ovs")
head(nig.rovs.mel)

# Convert relevant columns to numeric if they aren't already
numeric_cols <- c("Count", "lum.s", "Area", "areaROI", "Area.rel", "log.brk",  "slQuality", "FLAG")
nig.rovs.mel[, (numeric_cols) := lapply(.SD, as.numeric), .SDcols = numeric_cols]

# Select only the specified columns along with the grouping columns
nig.rovs.mel <- nig.rovs.mel %>%
  dplyr::select(sp, loc, id, unique_identifier, all_of(numeric_cols))

## Change names of area variables because they are horrible
## These new names correspond to area in mm, area of the ROI in mm, relative area, and slQuality
colnames(nig.rovs.mel)[5:12] <-c("blobs", "lum.s", "a.mm","a.mmROI","a.rel","log.brk", "slQ", "FLAG")

## Join to main data unique_identifier
## Add label to all cols to copy 
colnames(nig.rovs.mel)[5:12] <- paste0("rovs.mel_", colnames(nig.rovs.mel)[5:12])

## find which unique_identifiers are mismatched in morphology and colour
unique_identifiers_in_lizPerRow_not_in_clusterPerRow <- setdiff(lizPerRow$unique_identifier, nig.rovs.mel$unique_identifier)
unique_identifiers_in_clusterPerRow_not_in_lizPerRow <- setdiff(nig.rovs.mel$unique_identifier, lizPerRow$unique_identifier)
unique_identifiers_in_lizPerRow_not_in_clusterPerRow
#  [1] "pit_2021_BAR_E19" "pit_2021_MOL_E26" "pit_2021_PUJ_G82" "pit_2022_ALG_R93" "pit_2022_CS_E82"  # "pit_2022_DEL_R89" "pit_2022_IBI_R22" "pit_2022_IBI_R23"
#  [9] "pit_2022_MAL_R01" "pit_2022_MAL_R60" "pit_2022_MJ_F11"  "pit_2022_POU_R92" "pit_2022_TAR_R24" # "pit_2022_VED_R92" "pit_2023_CON_R71" "pit_2023_NEL_R26"
unique_identifiers_in_clusterPerRow_not_in_lizPerRow

## Check a random lizard to confirm that it lacks ventral image
# pit_2021_BAR_E78<-clusterPerRow[unique_identifier=="pit_2021_BAR_E78",]
# rm(pit_2021_BAR_E78)

## Join to lizPerRow
## Merge by unique_identifier
names(nig.rovs.mel[,c(4:12)])
lizPerRow1 <- merge(lizPerRow1, nig.rovs.mel[,c(4:12)], by ="unique_identifier", all.x = TRUE)
head(lizPerRow1)
names(lizPerRow1)
# We now have lum + area + blobs of mel in rovs

## Add usml + lum + area of col in rovs to dataset with one row per individual -----

## Split data of col slice in rovs
nig.rovs.col <-subset(clusterPerRow2, slice2 =="col" & roi2=="r.ovs")
head(nig.rovs.col)

# Convert relevant columns to numeric if they aren't already
numeric_cols <- c("u", "s", "m", "l", "h.thetac", "h.phic", "r.ac", "lum.s", "Area", "areaROI", "Area.rel")
nig.rovs.col[, (numeric_cols) := lapply(.SD, as.numeric), .SDcols = numeric_cols]

# Select only the specified columns along with the grouping columns
nig.rovs.col <- nig.rovs.col %>%
  dplyr::select(sp, loc, id, unique_identifier, all_of(numeric_cols))

## Change names of area variables because they are horrible
## These new names correspond to number of blobs, area in mm, area of the ROI in mm, relative area, and slQuality
colnames(nig.rovs.col)[c(13:15)] <-c("a.mm","a.mmROI","a.rel")
colnames(nig.rovs.col)

## Join to main data unique_identifierd as col.d_
## Add label to all cols to copy 
colnames(nig.rovs.col)[5:15] <- paste0("rovs.col_", colnames(nig.rovs.col)[5:15])

## find which unique_identifiers are mismatched in morphology and colour
unique_identifiers_in_lizPerRow_not_in_clusterPerRow <- setdiff(lizPerRow$unique_identifier, nig.rovs.col$unique_identifier)
unique_identifiers_in_clusterPerRow_not_in_lizPerRow <- setdiff(nig.rovs.col$unique_identifier, lizPerRow$unique_identifier)
unique_identifiers_in_lizPerRow_not_in_clusterPerRow
#  [1] "pit_2021_BAR_E19" "pit_2021_MOL_E26" "pit_2021_PUJ_G82" "pit_2022_ALG_R93" "pit_2022_CS_E82"  # "pit_2022_DEL_R89" "pit_2022_IBI_R22" "pit_2022_IBI_R23"
#  [9] "pit_2022_MAL_R01" "pit_2022_MAL_R60" "pit_2022_MJ_F11"  "pit_2022_POU_R92" "pit_2022_TAR_R24" # "pit_2022_VED_R92" "pit_2023_CON_R71" "pit_2023_NEL_R26"
unique_identifiers_in_clusterPerRow_not_in_lizPerRow

## Check a random lizard to confirm that it lacks ventral image
# pit_2021_BAR_E78<-clusterPerRow[unique_identifier=="pit_2021_BAR_E78",]
# rm(pit_2021_BAR_E78)

## Join to lizPerRow
## Merge by unique_identifier
names(nig.rovs.col[,c(4:15)])
lizPerRow1 <- merge(lizPerRow1, nig.rovs.col[,c(4:15)], by ="unique_identifier", all.x = TRUE)
head(lizPerRow1)
names(lizPerRow1)
## We have now usml + lum of col in rovs

## Add usml + lum + area of all in rovs to dataset with one row per individual -----

## Split data of col slice in venter
table(clusterPerRow2$roi2)
nig.rovs.all <-subset(clusterPerRow2, slice2 =="all" & roi2=="r.ovs")
head(nig.rovs.all)

# Convert relevant columns to numeric if they aren't already
numeric_cols <- c("u", "s", "m", "l", "h.thetac", "h.phic", "r.ac", "lum.s", "Area", "areaROI", "Area.rel")
nig.rovs.all[, (numeric_cols) := lapply(.SD, as.numeric), .SDcols = numeric_cols]

# Select only the specified columns along with the grouping columns
nig.rovs.all <- nig.rovs.all %>%
  dplyr::select(sp, loc, id, unique_identifier, all_of(numeric_cols))

## Change names of area variables because they are horrible
## These new names correspond to number of blobs, area in mm, area of the ROI in mm, relative area, and slQuality
colnames(nig.rovs.all)[c(13:15)] <-c("a.mm","a.mmROI","a.rel")
colnames(nig.rovs.all)

## Join to main data unique_identifierd as col.v_
## Add label to all cols to copy 
colnames(nig.rovs.all)[5:15] <- paste0("rovs.all_", colnames(nig.rovs.all)[5:15])

## find which unique_identifiers are mismatched in morphology and colour
unique_identifiers_in_lizPerRow_not_in_clusterPerRow <- setdiff(lizPerRow$unique_identifier, nig.rovs.all$unique_identifier)
unique_identifiers_in_clusterPerRow_not_in_lizPerRow <- setdiff(nig.rovs.all$unique_identifier, lizPerRow$unique_identifier)
unique_identifiers_in_lizPerRow_not_in_clusterPerRow
#  [1] "pit_2021_BAR_E78" "pit_2021_PUJ_G04" "pit_2021_PUJ_G25" "pit_2021_SFX_G50" "pit_2021_SFX_G55" # "pit_2021_TRU_F07" "pit_2022_CAN_R55" "pit_2022_CS_E82" 
#  [9] "pit_2022_DEL_R12" "pit_2022_MAL_R60" "pit_2022_MJ_F79"  "pit_2022_MUR_R17" "pit_2022_MUR_R29" # "pit_2022_POR_R70" "pit_2022_TAG_R74" "pit_2022_TAR_R24"
# [17] "pit_2023_BOS_R49" "pit_2023_DRA_R23" "pit_2023_GOR_R61" "pit_2023_GOR_R66" "pit_2023_NEL_R49" # "pit_2023_VER_R15"
unique_identifiers_in_clusterPerRow_not_in_lizPerRow

## Check a random lizard to confirm that it lacks ventral image
# pit_2021_BAR_E78<-clusterPerRow[unique_identifier=="pit_2021_BAR_E78",]
# rm(pit_2021_BAR_E78)

## Join to lizPerRow
## Merge by unique_identifier
names(nig.rovs.all[,c(4:15)])
lizPerRow1 <- merge(lizPerRow1, nig.rovs.all[,c(4:15)], by ="unique_identifier", all.x = TRUE)
head(lizPerRow1)
names(lizPerRow1)
## We have now usml + lum of col in venter


## right flk ----

## Add usml + lum + area + blobs of uv in r.flk to dataset with one row per individual -----

## Split data of uv slice in venter
nig.rflk.uv <-subset(clusterPerRow2, slice2 =="uv" & roi2=="r.flk")
head(nig.rflk.uv)

# Convert relevant columns to numeric if they aren't already
numeric_cols <- c("Count", "u", "s", "m", "l", "h.thetac", "h.phic", "r.ac", "lum.s", "Area", "areaROI", "Area.rel","log.brk", "slQuality", "FLAG")
# Convert only the listed columns to numeric
nig.rflk.uv[, (numeric_cols) := lapply(.SD, as.numeric), .SDcols = numeric_cols]

# Select only the specified columns along with the grouping columns
nig.rflk.uv <- nig.rflk.uv %>%
  dplyr::select(sp, loc, id, unique_identifier, all_of(numeric_cols))
names(nig.v.uv)

## Change names of area variables because they are horrible
## These new names correspond to number of blobs, area in mm, area of the ROI in mm, relative area, and slQuality
colnames(nig.rflk.uv)[c(5, 14:19)] <-c("blobs","a.mm","a.mmROI","a.rel","log.brk", "slQ", "FLAG")

## Join to main data unique_identifierd as uv.flk_
## Add label to all cols to copy 
colnames(nig.rflk.uv)[5:19] <- paste0("rflk.uv_", colnames(nig.rflk.uv)[5:19])

names(nig.rflk.uv)
names(lizPerRow)

## find which unique_identifiers are mismatched in lizPerRow (morphology info) and nig.flk.uv_lr
unique_identifiers_in_nigR_not_in_clusterPerRow <- setdiff(lizPerRow$unique_identifier, nig.rflk.uv$unique_identifier)
unique_identifiers_in_clusterPerRow_not_in_nigR <- setdiff(nig.rflk.uv$unique_identifier, lizPerRow$unique_identifier)
unique_identifiers_in_nigR_not_in_clusterPerRow
#  [1] "pit_2021_BAR_E19" "pit_2021_MOL_E26" "pit_2021_PUJ_G82" "pit_2022_ALG_R93" "pit_2022_CS_E82"  # "pit_2022_DEL_R89" "pit_2022_IBI_R22" "pit_2022_IBI_R23"
#  [9] "pit_2022_MAL_R01" "pit_2022_MAL_R60" "pit_2022_MJ_F11"  "pit_2022_POU_R92" "pit_2022_TAR_R24" # "pit_2022_VED_R92" "pit_2023_CON_R71" "pit_2023_NEL_R26"
unique_identifiers_in_clusterPerRow_not_in_nigR

## Merge by unique_identifier
names(nig.v.uv[,c(4:19)])
lizPerRow1 <- merge(lizPerRow1, nig.rflk.uv[,c(4:19)], by ="unique_identifier", all.x = TRUE)
head(lizPerRow1)
names(lizPerRow1)
## We have now usml + lum + area + blobs of uv in rflk

## Get lum + area + blobs of mel in rflk ------ 
table(clusterPerRow2$roi2)

## Split data of mel slice in dor
nig.rflk.mel <-subset(clusterPerRow2, slice2 =="mel"&roi2=="r.flk")
head(nig.rflk.mel)

# Convert relevant columns to numeric if they aren't already
numeric_cols <- c("Count", "lum.s", "Area", "areaROI", "Area.rel", "log.brk",  "slQuality", "FLAG")
nig.rflk.mel[, (numeric_cols) := lapply(.SD, as.numeric), .SDcols = numeric_cols]

# Select only the specified columns along with the grouping columns
nig.rflk.mel <- nig.rflk.mel %>%
  dplyr::select(sp, loc, id, unique_identifier, all_of(numeric_cols))

## Change names of area variables because they are horrible
## These new names correspond to area in mm, area of the ROI in mm, relative area, and slQuality
colnames(nig.rflk.mel)[5:12] <-c("blobs", "lum.s", "a.mm","a.mmROI","a.rel","log.brk", "slQ", "FLAG")

## Join to main data unique_identifier
## Add label to all cols to copy 
colnames(nig.rflk.mel)[5:12] <- paste0("rflk.mel_", colnames(nig.rflk.mel)[5:12])

## find which unique_identifiers are mismatched in morphology and colour
unique_identifiers_in_lizPerRow_not_in_clusterPerRow <- setdiff(lizPerRow$unique_identifier, nig.rflk.mel$unique_identifier)
unique_identifiers_in_clusterPerRow_not_in_lizPerRow <- setdiff(nig.rflk.mel$unique_identifier, lizPerRow$unique_identifier)
unique_identifiers_in_lizPerRow_not_in_clusterPerRow
#  [1] "pit_2021_BAR_E19" "pit_2021_MOL_E26" "pit_2021_PUJ_G82" "pit_2022_ALG_R93" "pit_2022_CS_E82"  # "pit_2022_DEL_R89" "pit_2022_IBI_R22" "pit_2022_IBI_R23"
#  [9] "pit_2022_MAL_R01" "pit_2022_MAL_R60" "pit_2022_MJ_F11"  "pit_2022_POU_R92" "pit_2022_TAR_R24" # "pit_2022_VED_R92" "pit_2023_CON_R71" "pit_2023_NEL_R26"
unique_identifiers_in_clusterPerRow_not_in_lizPerRow

## Check a random lizard to confirm that it lacks ventral image
# pit_2021_BAR_E78<-clusterPerRow[unique_identifier=="pit_2021_BAR_E78",]
# rm(pit_2021_BAR_E78)

## Join to lizPerRow
## Merge by unique_identifier
names(nig.rflk.mel[,c(4:12)])
lizPerRow1 <- merge(lizPerRow1, nig.rflk.mel[,c(4:12)], by ="unique_identifier", all.x = TRUE)
head(lizPerRow1)
names(lizPerRow1)
# We now have lum + area + blobs of mel in rflk

## Add usml + lum + area of col in rflk to dataset with one row per individual -----

## Split data of col slice in rflk
nig.rflk.col <-subset(clusterPerRow2, slice2 =="col" & roi2=="r.flk")
head(nig.rflk.col)

# Convert relevant columns to numeric if they aren't already
numeric_cols <- c("u", "s", "m", "l", "h.thetac", "h.phic", "r.ac", "lum.s", "Area", "areaROI", "Area.rel")
nig.rflk.col[, (numeric_cols) := lapply(.SD, as.numeric), .SDcols = numeric_cols]

# Select only the specified columns along with the grouping columns
nig.rflk.col <- nig.rflk.col %>%
  dplyr::select(sp, loc, id, unique_identifier, all_of(numeric_cols))

## Change names of area variables because they are horrible
## These new names correspond to number of blobs, area in mm, area of the ROI in mm, relative area, and slQuality
colnames(nig.rflk.col)[c(13:15)] <-c("a.mm","a.mmROI","a.rel")
colnames(nig.rflk.col)

## Join to main data unique_identifierd as col.d_
## Add label to all cols to copy 
colnames(nig.rflk.col)[5:15] <- paste0("rflk.col_", colnames(nig.rflk.col)[5:15])

## find which unique_identifiers are mismatched in morphology and colour
unique_identifiers_in_lizPerRow_not_in_clusterPerRow <- setdiff(lizPerRow$unique_identifier, nig.rflk.col$unique_identifier)
unique_identifiers_in_clusterPerRow_not_in_lizPerRow <- setdiff(nig.rflk.col$unique_identifier, lizPerRow$unique_identifier)
unique_identifiers_in_lizPerRow_not_in_clusterPerRow
#  [1] "pit_2021_BAR_E19" "pit_2021_MOL_E26" "pit_2021_PUJ_G82" "pit_2022_ALG_R93" "pit_2022_CS_E82"  # "pit_2022_DEL_R89" "pit_2022_IBI_R22" "pit_2022_IBI_R23"
#  [9] "pit_2022_MAL_R01" "pit_2022_MAL_R60" "pit_2022_MJ_F11"  "pit_2022_POU_R92" "pit_2022_TAR_R24" # "pit_2022_VED_R92" "pit_2023_CON_R71" "pit_2023_NEL_R26"
unique_identifiers_in_clusterPerRow_not_in_lizPerRow

## Check a random lizard to confirm that it lacks ventral image
# pit_2021_BAR_E78<-clusterPerRow[unique_identifier=="pit_2021_BAR_E78",]
# rm(pit_2021_BAR_E78)

## Join to lizPerRow
## Merge by unique_identifier
names(nig.rflk.col[,c(4:15)])
lizPerRow1 <- merge(lizPerRow1, nig.rflk.col[,c(4:15)], by ="unique_identifier", all.x = TRUE)
head(lizPerRow1)
names(lizPerRow1)
## We have now usml + lum of col in rflk

## Add usml + lum + area of all in rflk to dataset with one row per individual -----

## Split data of col slice in venter
table(clusterPerRow2$roi2)
nig.rflk.all <-subset(clusterPerRow2, slice2 =="all" & roi2=="r.flk")
head(nig.rflk.all)

# Convert relevant columns to numeric if they aren't already
numeric_cols <- c("u", "s", "m", "l", "h.thetac", "h.phic", "r.ac", "lum.s", "Area", "areaROI", "Area.rel")
nig.rflk.all[, (numeric_cols) := lapply(.SD, as.numeric), .SDcols = numeric_cols]

# Select only the specified columns along with the grouping columns
nig.rflk.all <- nig.rflk.all %>%
  dplyr::select(sp, loc, id, unique_identifier, all_of(numeric_cols))

## Change names of area variables because they are horrible
## These new names correspond to number of blobs, area in mm, area of the ROI in mm, relative area, and slQuality
colnames(nig.rflk.all)[c(13:15)] <-c("a.mm","a.mmROI","a.rel")
colnames(nig.rflk.all)

## Join to main data unique_identifierd as col.v_
## Add label to all cols to copy 
colnames(nig.rflk.all)[5:15] <- paste0("rflk.all_", colnames(nig.rflk.all)[5:15])

## find which unique_identifiers are mismatched in morphology and colour
unique_identifiers_in_lizPerRow_not_in_clusterPerRow <- setdiff(lizPerRow$unique_identifier, nig.rflk.all$unique_identifier)
unique_identifiers_in_clusterPerRow_not_in_lizPerRow <- setdiff(nig.rflk.all$unique_identifier, lizPerRow$unique_identifier)
unique_identifiers_in_lizPerRow_not_in_clusterPerRow
#  [1] "pit_2021_BAR_E78" "pit_2021_PUJ_G04" "pit_2021_PUJ_G25" "pit_2021_SFX_G50" "pit_2021_SFX_G55" # "pit_2021_TRU_F07" "pit_2022_CAN_R55" "pit_2022_CS_E82" 
#  [9] "pit_2022_DEL_R12" "pit_2022_MAL_R60" "pit_2022_MJ_F79"  "pit_2022_MUR_R17" "pit_2022_MUR_R29" # "pit_2022_POR_R70" "pit_2022_TAG_R74" "pit_2022_TAR_R24"
# [17] "pit_2023_BOS_R49" "pit_2023_DRA_R23" "pit_2023_GOR_R61" "pit_2023_GOR_R66" "pit_2023_NEL_R49" # "pit_2023_VER_R15"
unique_identifiers_in_clusterPerRow_not_in_lizPerRow

## Check a random lizard to confirm that it lacks ventral image
# pit_2021_BAR_E78<-clusterPerRow[unique_identifier=="pit_2021_BAR_E78",]
# rm(pit_2021_BAR_E78)

## Join to lizPerRow
## Merge by unique_identifier
names(nig.rflk.all[,c(4:15)])
lizPerRow1 <- merge(lizPerRow1, nig.rflk.all[,c(4:15)], by ="unique_identifier", all.x = TRUE)
head(lizPerRow1)
names(lizPerRow1)
## We have now usml + lum of col in venter



## 10. CHECK IF THE AREAS MAKE SENSE (REDUNDANT WITH 4.I.) ----
boxplot(lizPerRow1$rovs.col_a.mm) # no clear outliers
boxplot(lizPerRow1$rovs.uv_a.mm)
boxplot(lizPerRow1$rovs.mel_a.mm)
boxplot(lizPerRow1$rovs.all_a.mm)

boxplot(lizPerRow1$rflk.col_a.mm) # no clear outliers (same as ovs)
boxplot(lizPerRow1$rflk.uv_a.mm)
boxplot(lizPerRow1$rflk.mel_a.mm)
boxplot(lizPerRow1$rflk.all_a.mm)

## Who?
out<-subset(lizPerRow1, rovs.uv_a.mm > 2000)
out$unique_identifier
# [1] "pit_2022_ESC_R59" "pit_2022_SAL_R40"
out$rovs.uv_a.mm
out$rovs.col_a.mm
out$rovs.mel_a.mm
out$rovs.all_a.mm
out$rflk.col_a.mm
out$rflk.uv_a.mm
out$rflk.mel_a.mm
out$rflk.all_a.mm
## Check if the error is pervasive in outlier lizards

boxplot(lizPerRow1$lovs.col_a.mm) # No clear outlier
boxplot(lizPerRow1$lovs.uv_a.mm)
boxplot(lizPerRow1$lovs.mel_a.mm)
boxplot(lizPerRow1$lovs.all_a.mm)

boxplot(lizPerRow1$lflk.col_a.mm) # no clear outlier (same as ovs)
boxplot(lizPerRow1$lflk.uv_a.mm)
boxplot(lizPerRow1$lflk.mel_a.mm)
boxplot(lizPerRow1$lflk.all_a.mm)

## Who?
out<-subset(lizPerRow1, lovs.uv_a.mm > 60)
out$unique_identifier
# [1] "pit_2022_EUL_R50"
out$lovs.uv_a.mm
out$lovs.col_a.mm
out$lovs.mel_a.mm
out$lovs.all_a.mm
out$lflk.col_a.mm
out$lflk.uv_a.mm
out$lflk.mel_a.mm
out$lflk.all_a.mm
## Error in this lizard when setting the scale?

## belly 
boxplot(lizPerRow1$v.col_a.mm) # no outliers
boxplot(lizPerRow1$v.uv_a.mm)
boxplot(lizPerRow1$v.mel_a.mm)
boxplot(lizPerRow1$v.all_a.mm)

## dorsum
boxplot(lizPerRow1$d.col_a.mm) # no outliers
boxplot(lizPerRow1$d.uv_a.mm)
boxplot(lizPerRow1$d.mel_a.mm)
boxplot(lizPerRow1$d.all_a.mm)


## Ofcourse, in the relative area these outliers do not stand out
boxplot(lizPerRow1$lovs.col_a.rel) 
boxplot(lizPerRow1$lovs.uv_a.rel)
boxplot(lizPerRow1$lovs.mel_a.rel)
boxplot(lizPerRow1$lovs.all_a.rel)

## 11. CHECK IF THE AREA.REL MAKE SENSE ---- 
## Most of them are around 1 (not perfectly 1) because mlw drops small chunks of pixels from uv and mel cluster.

## Belly ----
lizPerRow1$v.all_a.rel1 <-lizPerRow1$v.uv_a.rel + lizPerRow1$v.mel_a.rel + lizPerRow1$v.col_a.rel 
plot(lizPerRow1$v.all_a.rel1,lizPerRow1$v.all_a.rel) # 1 outlier

out<- subset(lizPerRow1, v.all_a.rel1>1.06)
# plot(out$v.all_a.rel1,out$v.all_a.rel) # 1 outlier
out$unique_identifier # pit_2023_VIN_R23
out$v.uv_a.rel # Suspiciously large, seems like the area of uv slice is wrong
out$v.mel_a.rel
out$v.col_a.rel
out$v.all_a.rel 

out$v.uv_a.mm
out$v.uv_a.mmROI
out$v.all_a.mm

out$v.mel_a.mm
out$v.col_a.mm # Also, mel + col > all, which does not make sense. 


## MANUAL FIX FOR WEIRD LIZARD, recalculating the area of uv cluster as the difference of all-mel-col
# # Find the row where unique_identifier is "pit_2023_VIN_R23"
# roi_index <- which(lizPerRow1$unique_identifier == "pit_2023_VIN_R23")
# 
# # Check if the row exists
# if (length(roi_index) == 1) {
#   # Perform the subtraction and update v.uv_a.mm
#   lizPerRow1$v.uv_a.mm[roi_index] <- lizPerRow1$v.all_a.mm[roi_index] - 
#     lizPerRow1$v.mel_a.mm[roi_index] - 
#     lizPerRow1$v.col_a.mm[roi_index]
# } else {
#   warning("The specified unique_identifier was not found or appears more than once.")
# }
# 
# # Recalculate v.uv_a.rel as the ratio
# lizPerRow1$v.uv_a.rel[roi_index] <- lizPerRow1$v.uv_a.mm[roi_index] / lizPerRow1$v.all_a.mm[roi_index]

# Find the row where unique_identifier is "pit_2023_VIN_R23"
roi_index <- which(lizPerRow1$unique_identifier == "pit_2023_VIN_R23")

# Check if the row exists
if (length(roi_index) == 1) {
  # Set the specified values to NA
  lizPerRow1$v.uv_a.mm[roi_index]   <- NA
  lizPerRow1$v.mel_a.mm[roi_index]  <- NA
  lizPerRow1$v.col_a.mm[roi_index]   <- NA
  lizPerRow1$v.all_a.mm[roi_index]   <- NA# Adjust column name if needed
  lizPerRow1$v.uv_a.rel[roi_index]   <- NA
  lizPerRow1$v.mel_a.rel[roi_index]  <- NA
  lizPerRow1$v.col_a.rel[roi_index]   <- NA
  lizPerRow1$v.all_a.rel[roi_index]   <- NA# Adjust column name if needed
} else {
  warning("The specified unique_identifier was not found or appears more than once.")
}

## Check the corrected dataset
## Belly corrected ----
lizPerRow1$v.all_a.rel1 <-lizPerRow1$v.uv_a.rel + lizPerRow1$v.mel_a.rel + lizPerRow1$v.col_a.rel 
plot(lizPerRow1$v.all_a.rel1,lizPerRow1$v.all_a.rel) # 

## Dorsum ----
lizPerRow1$d.all_a.rel1 <-lizPerRow1$d.uv_a.rel + lizPerRow1$d.mel_a.rel + lizPerRow1$d.col_a.rel 
plot(lizPerRow1$d.all_a.rel1,lizPerRow1$d.all_a.rel)

## Left ovs ----
lizPerRow1$lovs.all_a.rel1 <-lizPerRow1$lovs.uv_a.rel + lizPerRow1$lovs.mel_a.rel + lizPerRow1$lovs.col_a.rel 
plot(lizPerRow1$lovs.all_a.rel1,lizPerRow1$lovs.all_a.rel)

## Left flank ----
lizPerRow1$lflk.all_a.rel1 <-lizPerRow1$lflk.uv_a.rel + lizPerRow1$lflk.mel_a.rel + lizPerRow1$lflk.col_a.rel 
plot(lizPerRow1$lflk.all_a.rel1,lizPerRow1$lflk.all_a.rel)

## Right ovs ----
lizPerRow1$rovs.all_a.rel1 <-lizPerRow1$rovs.uv_a.rel + lizPerRow1$rovs.mel_a.rel + lizPerRow1$rovs.col_a.rel 
plot(lizPerRow1$rovs.all_a.rel1,lizPerRow1$rovs.all_a.rel)

## Right flank ----
lizPerRow1$rflk.all_a.rel1 <-lizPerRow1$rflk.uv_a.rel + lizPerRow1$rflk.mel_a.rel + lizPerRow1$rflk.col_a.rel 
plot(lizPerRow1$rflk.all_a.rel1,lizPerRow1$rflk.all_a.rel)

## ALL OF THEM SHOULD BE AROUND 1

## Eliminate useless columns
# lizPerRow1 <- subset(lizPerRow1, select = -c(v.col_a.mm1, d.col_a.mm1, lovs.col_a.mm1, rovs.col_a.mm1))
names(lizPerRow1)
lizPerRow1 <- subset(lizPerRow1, select = -c(v.all_a.rel1, d.all_a.rel1, lovs.all_a.rel1, lflk.all_a.rel1, rovs.all_a.rel1, rflk.all_a.rel1))
names(lizPerRow1)




## 12. OBTAIN COLUV INFORMATION FOR BELLY, OVS, AND DORSUM ----

## BELLY ----

# Create the weight for the v.uv and v.col based on their areas
# lizPerRow1$v.col_a.mm <- lizPerRow1$v.mel_a.mmROI - lizPerRow1$v.mel_a.mm - lizPerRow1$v.uv_a.mm
uv_weight <- lizPerRow1$v.uv_a.mm / (lizPerRow1$v.uv_a.mm + lizPerRow1$v.col_a.mm)
col_weight <- lizPerRow1$v.col_a.mm / (lizPerRow1$v.uv_a.mm + lizPerRow1$v.col_a.mm)
hist(uv_weight)
hist(col_weight)
range(uv_weight, na.rm=T)
range(col_weight, na.rm=T)
plot(uv_weight + col_weight)


# Create new variables for u, s, m, and l based on weighted averages
lizPerRow1$v.coluv_u <- uv_weight * lizPerRow1$v.uv_u + col_weight * lizPerRow1$v.col_u
lizPerRow1$v.coluv_s <- uv_weight * lizPerRow1$v.uv_s + col_weight * lizPerRow1$v.col_s
lizPerRow1$v.coluv_m <- uv_weight * lizPerRow1$v.uv_m + col_weight * lizPerRow1$v.col_m
lizPerRow1$v.coluv_l <- uv_weight * lizPerRow1$v.uv_l + col_weight * lizPerRow1$v.col_l
lizPerRow1$v.coluv_u + lizPerRow1$v.coluv_s + lizPerRow1$v.coluv_m + lizPerRow1$v.coluv_l

# Check correspondence in u channel
plot(lizPerRow1$v.coluv_u, lizPerRow1$v.col_u)

# Add lum.s
lizPerRow1$v.coluv_lum.s <- uv_weight * lizPerRow1$v.uv_lum.s + col_weight * lizPerRow1$v.col_lum.s

# Add h.thetac
lizPerRow1$v.coluv_h.thetac <- uv_weight * lizPerRow1$v.uv_h.thetac + col_weight * lizPerRow1$v.col_h.thetac
# Add h.phic
lizPerRow1$v.coluv_h.phic <- uv_weight * lizPerRow1$v.uv_h.phic + col_weight * lizPerRow1$v.col_h.phic

## Add areas
lizPerRow1$v.coluv_a.mm <- lizPerRow1$v.uv_a.mm + lizPerRow1$v.col_a.mm
lizPerRow1$v.coluv_a.rel <- lizPerRow1$v.uv_a.rel + lizPerRow1$v.col_a.rel
names(lizPerRow1)

## DORSUM ----
# Create the weight for the d.uv and d.col based on their areas
# lizPerRow1$d.col_a.mm <- lizPerRow1$d.mel_a.mmROI - lizPerRow1$d.mel_a.mm - lizPerRow1$d.uv_a.mm
uv_weight <- lizPerRow1$d.uv_a.mm / (lizPerRow1$d.uv_a.mm + lizPerRow1$d.col_a.mm)
col_weight <- lizPerRow1$d.col_a.mm / (lizPerRow1$d.uv_a.mm + lizPerRow1$d.col_a.mm)
hist(uv_weight)
hist(col_weight)
range(uv_weight, na.rm=T)
range(col_weight, na.rm=T)
plot(uv_weight + col_weight)


# Create new variables for u, s, m, and l based on weighted averages
lizPerRow1$d.coluv_u <- uv_weight * lizPerRow1$d.uv_u + col_weight * lizPerRow1$d.col_u
lizPerRow1$d.coluv_s <- uv_weight * lizPerRow1$d.uv_s + col_weight * lizPerRow1$d.col_s
lizPerRow1$d.coluv_m <- uv_weight * lizPerRow1$d.uv_m + col_weight * lizPerRow1$d.col_m
lizPerRow1$d.coluv_l <- uv_weight * lizPerRow1$d.uv_l + col_weight * lizPerRow1$d.col_l
lizPerRow1$d.coluv_u + lizPerRow1$d.coluv_s + lizPerRow1$d.coluv_m + lizPerRow1$d.coluv_l

# Check correspondence in u channel
plot(lizPerRow1$d.coluv_u, lizPerRow1$d.col_u)

# Add lum.s
lizPerRow1$d.coluv_lum.s <- uv_weight * lizPerRow1$d.uv_lum.s + col_weight * lizPerRow1$d.col_lum.s

# Add h.thetac
lizPerRow1$d.coluv_h.thetac <- uv_weight * lizPerRow1$d.uv_h.thetac + col_weight * lizPerRow1$d.col_h.thetac
# Add h.phic
lizPerRow1$d.coluv_h.phic <- uv_weight * lizPerRow1$d.uv_h.phic + col_weight * lizPerRow1$d.col_h.phic

## Add areas
lizPerRow1$d.coluv_a.mm <- lizPerRow1$d.uv_a.mm + lizPerRow1$d.col_a.mm
lizPerRow1$d.coluv_a.rel <- lizPerRow1$d.uv_a.rel + lizPerRow1$d.col_a.rel
names(lizPerRow1)


## LEFT OVS ----

# Create the relative weights of col and uv
uv_weight <- lizPerRow1$lovs.uv_a.mm / (lizPerRow1$lovs.uv_a.mm + lizPerRow1$lovs.col_a.mm)
col_weight <- lizPerRow1$lovs.col_a.mm / (lizPerRow1$lovs.uv_a.mm + lizPerRow1$lovs.col_a.mm)
hist(uv_weight)
hist(col_weight)
range(uv_weight, na.rm=T)
range(col_weight, na.rm=T)
plot(uv_weight + col_weight)


# Create new variables for u, s, m, and l based on weighted averages
lizPerRow1$lovs.coluv_u <- uv_weight * lizPerRow1$lovs.uv_u + col_weight * lizPerRow1$lovs.col_u
lizPerRow1$lovs.coluv_s <- uv_weight * lizPerRow1$lovs.uv_s + col_weight * lizPerRow1$lovs.col_s
lizPerRow1$lovs.coluv_m <- uv_weight * lizPerRow1$lovs.uv_m + col_weight * lizPerRow1$lovs.col_m
lizPerRow1$lovs.coluv_l <- uv_weight * lizPerRow1$lovs.uv_l + col_weight * lizPerRow1$lovs.col_l
lizPerRow1$lovs.coluv_u + lizPerRow1$lovs.coluv_s + lizPerRow1$lovs.coluv_m + lizPerRow1$lovs.coluv_l

# Check correspondence in u channel
plot(lizPerRow1$lovs.coluv_u, lizPerRow1$lovs.col_u)

# Add lum.s
lizPerRow1$lovs.coluv_lum.s <- uv_weight * lizPerRow1$lovs.uv_lum.s + col_weight * lizPerRow1$lovs.col_lum.s

# Add h.thetac
lizPerRow1$lovs.coluv_h.thetac <- uv_weight * lizPerRow1$lovs.uv_h.thetac + col_weight * lizPerRow1$lovs.col_h.thetac
# Add h.phic
lizPerRow1$lovs.coluv_h.phic <- uv_weight * lizPerRow1$lovs.uv_h.phic + col_weight * lizPerRow1$lovs.col_h.phic

## Add areas
lizPerRow1$lovs.coluv_a.mm <- lizPerRow1$lovs.uv_a.mm + lizPerRow1$lovs.col_a.mm
lizPerRow1$lovs.coluv_a.rel <- lizPerRow1$lovs.uv_a.rel + lizPerRow1$lovs.col_a.rel
names(lizPerRow1)


## LEFT FLANK ----

# Create the relative weights of col and uv
uv_weight <- lizPerRow1$lflk.uv_a.mm / (lizPerRow1$lflk.uv_a.mm + lizPerRow1$lflk.col_a.mm)
col_weight <- lizPerRow1$lflk.col_a.mm / (lizPerRow1$lflk.uv_a.mm + lizPerRow1$lflk.col_a.mm)
hist(uv_weight)
hist(col_weight)
range(uv_weight, na.rm=T)
range(col_weight, na.rm=T)
plot(uv_weight + col_weight)


# Create new variables for u, s, m, and l based on weighted averages
lizPerRow1$lflk.coluv_u <- uv_weight * lizPerRow1$lflk.uv_u + col_weight * lizPerRow1$lflk.col_u
lizPerRow1$lflk.coluv_s <- uv_weight * lizPerRow1$lflk.uv_s + col_weight * lizPerRow1$lflk.col_s
lizPerRow1$lflk.coluv_m <- uv_weight * lizPerRow1$lflk.uv_m + col_weight * lizPerRow1$lflk.col_m
lizPerRow1$lflk.coluv_l <- uv_weight * lizPerRow1$lflk.uv_l + col_weight * lizPerRow1$lflk.col_l
lizPerRow1$lflk.coluv_u + lizPerRow1$lflk.coluv_s + lizPerRow1$lflk.coluv_m + lizPerRow1$lflk.coluv_l

# Check correspondence in u channel
plot(lizPerRow1$lflk.coluv_u, lizPerRow1$lflk.col_u)

# Add lum.s
lizPerRow1$lflk.coluv_lum.s <- uv_weight * lizPerRow1$lflk.uv_lum.s + col_weight * lizPerRow1$lflk.col_lum.s

# Add h.thetac
lizPerRow1$lflk.coluv_h.thetac <- uv_weight * lizPerRow1$lflk.uv_h.thetac + col_weight * lizPerRow1$lflk.col_h.thetac
# Add h.phic
lizPerRow1$lflk.coluv_h.phic <- uv_weight * lizPerRow1$lflk.uv_h.phic + col_weight * lizPerRow1$lflk.col_h.phic

## Add areas
lizPerRow1$lflk.coluv_a.mm <- lizPerRow1$lflk.uv_a.mm + lizPerRow1$lflk.col_a.mm
lizPerRow1$lflk.coluv_a.rel <- lizPerRow1$lflk.uv_a.rel + lizPerRow1$lflk.col_a.rel
names(lizPerRow1)


## RIGHT OVS ----

# Create the relative weights of col and uv
uv_weight <- lizPerRow1$rovs.uv_a.mm / (lizPerRow1$rovs.uv_a.mm + lizPerRow1$rovs.col_a.mm)
col_weight <- lizPerRow1$rovs.col_a.mm / (lizPerRow1$rovs.uv_a.mm + lizPerRow1$rovs.col_a.mm)
hist(uv_weight)
hist(col_weight)
range(uv_weight, na.rm=T)
range(col_weight, na.rm=T)
plot(uv_weight + col_weight)


# Create new variables for u, s, m, and l based on weighted averages
lizPerRow1$rovs.coluv_u <- uv_weight * lizPerRow1$rovs.uv_u + col_weight * lizPerRow1$rovs.col_u
lizPerRow1$rovs.coluv_s <- uv_weight * lizPerRow1$rovs.uv_s + col_weight * lizPerRow1$rovs.col_s
lizPerRow1$rovs.coluv_m <- uv_weight * lizPerRow1$rovs.uv_m + col_weight * lizPerRow1$rovs.col_m
lizPerRow1$rovs.coluv_l <- uv_weight * lizPerRow1$rovs.uv_l + col_weight * lizPerRow1$rovs.col_l
lizPerRow1$rovs.coluv_u + lizPerRow1$rovs.coluv_s + lizPerRow1$rovs.coluv_m + lizPerRow1$rovs.coluv_l

# Check correspondence in u channel
plot(lizPerRow1$rovs.coluv_u, lizPerRow1$rovs.col_u)

# Add lum.s
lizPerRow1$rovs.coluv_lum.s <- uv_weight * lizPerRow1$rovs.uv_lum.s + col_weight * lizPerRow1$rovs.col_lum.s

# Add h.thetac
lizPerRow1$rovs.coluv_h.thetac <- uv_weight * lizPerRow1$rovs.uv_h.thetac + col_weight * lizPerRow1$rovs.col_h.thetac
# Add h.phic
lizPerRow1$rovs.coluv_h.phic <- uv_weight * lizPerRow1$rovs.uv_h.phic + col_weight * lizPerRow1$rovs.col_h.phic

## Add areas
lizPerRow1$rovs.coluv_a.mm <- lizPerRow1$rovs.uv_a.mm + lizPerRow1$rovs.col_a.mm
lizPerRow1$rovs.coluv_a.rel <- lizPerRow1$rovs.uv_a.rel + lizPerRow1$rovs.col_a.rel
names(lizPerRow1)


## RIGHT FLANK ----

# Create the relative weights of col and uv
uv_weight <- lizPerRow1$rflk.uv_a.mm / (lizPerRow1$rflk.uv_a.mm + lizPerRow1$rflk.col_a.mm)
col_weight <- lizPerRow1$rflk.col_a.mm / (lizPerRow1$rflk.uv_a.mm + lizPerRow1$rflk.col_a.mm)
hist(uv_weight)
hist(col_weight)
range(uv_weight, na.rm=T)
range(col_weight, na.rm=T)
plot(uv_weight + col_weight)


# Create new variables for u, s, m, and l based on weighted averages
lizPerRow1$rflk.coluv_u <- uv_weight * lizPerRow1$rflk.uv_u + col_weight * lizPerRow1$rflk.col_u
lizPerRow1$rflk.coluv_s <- uv_weight * lizPerRow1$rflk.uv_s + col_weight * lizPerRow1$rflk.col_s
lizPerRow1$rflk.coluv_m <- uv_weight * lizPerRow1$rflk.uv_m + col_weight * lizPerRow1$rflk.col_m
lizPerRow1$rflk.coluv_l <- uv_weight * lizPerRow1$rflk.uv_l + col_weight * lizPerRow1$rflk.col_l
lizPerRow1$rflk.coluv_u + lizPerRow1$rflk.coluv_s + lizPerRow1$rflk.coluv_m + lizPerRow1$rflk.coluv_l

# Check correspondence in u channel
plot(lizPerRow1$rflk.coluv_u, lizPerRow1$rflk.col_u)

# Add lum.s
lizPerRow1$rflk.coluv_lum.s <- uv_weight * lizPerRow1$rflk.uv_lum.s + col_weight * lizPerRow1$rflk.col_lum.s

# Add h.thetac
lizPerRow1$rflk.coluv_h.thetac <- uv_weight * lizPerRow1$rflk.uv_h.thetac + col_weight * lizPerRow1$rflk.col_h.thetac
# Add h.phic
lizPerRow1$rflk.coluv_h.phic <- uv_weight * lizPerRow1$rflk.uv_h.phic + col_weight * lizPerRow1$rflk.col_h.phic

## Add areas
lizPerRow1$rflk.coluv_a.mm <- lizPerRow1$rflk.uv_a.mm + lizPerRow1$rflk.col_a.mm
lizPerRow1$rflk.coluv_a.rel <- lizPerRow1$rflk.uv_a.rel + lizPerRow1$rflk.col_a.rel
names(lizPerRow1)



## Extract data ----

# path <- "C:/Users/abalo/Desktop/pitRob/" # Update this with your folder path
# path <- "C:/Users/abalo/Desktop/Post-tesis/Docencia/TFM Ferrán Soutullo/allOut_lio/" # Update this with your folder path
setwd(path)
# write.csv(lizPerRow1, "lizPerRow1_lio.csv")
# write.csv(lizPerRow1, "lizPerRow1_nig.csv")
# write.csv(lizPerRow1, "lizPerRow1_pit_nf_NotCorr.csv")
# write.csv(lizPerRow1, "lizPerRow1_nf10_Default.csv")
# write.csv(lizPerRow1, "lizPerRow1_nf10_highPass46.csv")
# write.csv(lizPerRow1, "lizPerRow1_pit_sr_15nov25.csv")
names(lizPerRow1)




## 13. JOIN WITH MORPHOMETRY/OTHER DATA ----
### IGNORE FOR PITROB ----

library(readxl)
# morphoR <- read_excel("C:/Users/abalo/Desktop/Post-tesis/Docencia/TFM Ferrán Soutullo/allOut_lio/liolepis_morfo_2025.xlsx", sheet = "lioR")

morphoR <- read_excel("C:/Users/abalo/Desktop/Post-tesis/Docencia/TFM Andrés Perales/muralis24_ap.xlsx", sheet = "morphomuralis")

head(morphoR)
morphoR$tot

# OPTIONAL: Convert the `code` and sex variable to lowercase in pitR_morph data frames
morphoR$unique_identifier <- tolower(morphoR$unique_identifier)
morphoR$sex <- tolower(morphoR$sex)

## OPTIONAL: iF YOUR UNIQUE IDENTIFIERS START WITH X_
morphoR$unique_identifier<-gsub("x_", "", morphoR$unique_identifier)

## Change names of lizards that have been misnamed in the mspec file
lizPerRow1$unique_identifier<-gsub("lio_2025_al_k41", "lio_2025_al_k46",lizPerRow1$unique_identifier)

## Find which codes are mismatched in morphoR and lizPerRow1
codes_in_morfoR_not_in_lizPerRow1 <- setdiff(morphoR$unique_identifier, lizPerRow1$unique_identifier)
codes_in_lizPerRow1_not_in_morphoR <- setdiff(lizPerRow1$unique_identifier, morphoR$unique_identifier)
codes_in_morfoR_not_in_lizPerRow1
codes_in_lizPerRow1_not_in_morphoR

# Remove rows from MorphoR that have the unique_identifier in codes_in_morfoR_not_in_lizPerRow1
morphoR <- morphoR[!morphoR$unique_identifier %in% codes_in_morfoR_not_in_lizPerRow1, ]

# Remove rows from ColourData that have the codes in codes_in_ColourData_not_in_pitR
lizPerRow2 <- lizPerRow1[!lizPerRow1$unique_identifier %in% codes_in_lizPerRow1_not_in_morphoR, ]

sort(lizPerRow2$unique_identifier)
sort(unique(lizPerRow2$unique_identifier))

## Merge by combination of loc and id
lizPerRow2<-merge(morphoR,lizPerRow2, by ="unique_identifier")
head(lizPerRow2)
names(lizPerRow2)
lizPerRow2$tot
lizPerRow1<-lizPerRow2

### FOR pitRob RESUME HERE ----
## Check everything is ok (we didnt lose any lizard with colour)

## Split info from colname
lizPerRow1$sp <- sapply(strsplit(lizPerRow1$unique_identifier , "_"), function(x) x[1])
lizPerRow1$year <- sapply(strsplit(lizPerRow1$unique_identifier , "_"), function(x) x[2])
lizPerRow1$loc <- sapply(strsplit(lizPerRow1$unique_identifier , "_"), function(x) x[3])
lizPerRow1$id <- sapply(strsplit(lizPerRow1$unique_identifier , "_"), function(x) x[4])
head(lizPerRow1)

## Sample size per sex
table_sexloc<-table(lizPerRow1$sex, lizPerRow1$loc)
table_sexloc
#    AGN ALG BAR BOS CAN CAR CAS CON CS CUL DAU DEL DRA ESC ESP EUL FRA GOR GRA IBI #MAL MAR MJ MOL MUR NAB NEG NEL PEN
#  F  16  10   9  10  17   2  11  15 16  15  12  17  25  16  17  15  15  16  15  16  #17  15 16  12  18  15   7  13  17
#  J   0   0   4   0   0   0   0   0  0   0   0   0   0   0   0   0   0   0   0   0   #0   0  1   5   0   0   0   0   0
#  M  16  10  12  15  17   4  17  15 14  15   5  17  25  17  17  15  15  15  15  20  #18  15 19  18  16  15  10  17  17
#   
#    PLA POR POU PUJ RAT ROD SAL SFX TAG TAR TER TOR TRU VED VER VIN
#  F  10  10  11  22  16  19  13  18  17  10   0  15   3  14  16  20
#  J   0   0   0   2   0   0   0   4   0   0   0   0   0   0   0   0
#  M  10  10  11  20  16  20  16  16  19  11   5  15  18  25  15  18

## Extract data ----

# path <- "C:/Users/abalo/Desktop/pitRob/" # Update this with your folder path
# path <- "C:/Users/abalo/Desktop/Post-tesis/Docencia/TFM Ferrán Soutullo/allOut_lio/" # Update this with your folder path
setwd(path)
# write.csv(lizPerRow1, "lizPerRow1_lio.csv")
# write.csv(lizPerRow1, "lizPerRow1_nig.csv")
write.csv(lizPerRow1, "lizPerRow1_pit.csv")
names(lizPerRow1)
save.image("C:/Users/abalo/Desktop/pitRob/dataPitQC.RData")





## 14. RELATIVE MORPHOMETRIC MEASUREMENTS (optional) ----
table(lizPerRow1$sex, lizPerRow1$loc)

## Add relative head length and relative head width ----
plot(lizPerRow1$svl, lizPerRow1$hl)
plot(lizPerRow1$svl, lizPerRow1$hw)

# Assign colors based on sex
colors <- ifelse(lizPerRow1$sex == "m", "firebrick", 
                 ifelse(lizPerRow1$sex == "f", "purple", "grey"))  # optional: grey for unknowns
colors <- ifelse(lizPerRow1$sex == "M", "firebrick", 
                 ifelse(lizPerRow1$sex == "F", "purple", "grey"))

# Plot
plot(
  lizPerRow1$svl, 
  #lizPerRow1$hl,
  lizPerRow1$headlength,
     col = colors,
     pch = 16,
     xlab = "SVL",
     ylab = "Head Length",
     main = "SVL vs Head Length by Sex")

# Add a legend
legend("topleft", legend = c("Male", "Female"), 
       col = c("firebrick", "purple"), pch = 16)

plot(
  lizPerRow1$svl, lizPerRow1$headwidth,
  col = colors,
  pch = 16,
  xlab = "SVL",
  ylab = "Head Width",
  main = "SVL vs Head Width by Sex")

# Add a legend
legend("topleft", legend = c("Male", "Female"), 
       col = c("firebrick", "purple"), pch = 16)

## Calculate residulas against body size, by sex, and add to lizperrow
# Remove any existing column that may be interfering
# Make sure it's a data.table
setDT(lizPerRow1)
if ("hl.res" %in% names(lizPerRow1)) lizPerRow1[, hl.res := NULL]
# Create log variables
lizPerRow1[, log_head := log(hl)]
lizPerRow1[, log_svl := log(svl)]

# Keep only complete rows and get their indices
complete_idx <- which(complete.cases(lizPerRow1[, .(log_head, log_svl, sex)]))

# Fit model
fit_sex <- lm(log_head ~ log_svl * sex, data = lizPerRow1[complete_idx])

# Create a new column with NA and assign residuals correctly
lizPerRow1[, hl.res := NA_real_]
lizPerRow1[complete_idx, hl.res := residuals(fit_sex)]


## Plot to see absence of correlation with svl
ggplot(lizPerRow1, aes(x = svl, y = hl.res, color = sex)) +
  geom_point() +
  geom_smooth(method = "lm", formula = y ~ x, se = FALSE) +
  labs(title = "Log Head Length vs Log SVL by Sex",
       x = "log(SVL)",
       y = "log(Head Length)")+
  theme_classic()



## 15. EXTRACT DATA ----

# path <- "C:/Users/abalo/Desktop/pitRob/" # Update this with your folder path
setwd(path)
# write.csv(lizPerRow1, "lizPerRow1_lio.csv")
# write.csv(lizPerRow1, "lizPerRow1_nig.csv")
names(lizPerRow1)


### EXPLORING THE DATA (SCRIPT GETS MESSIER FROM NOW ON) -----

### OPTIONAL (IMPORT A LIZPERROW CSV FILE TO EXPLORE) ----

# path <- "D:/MLW_out/muralis_nig"
setwd(path)

# lizPerRow1_ <- read_csv("lizPerRow_nig.csv")

## OPTIONAL: Eliminate juvenile lizards
table(lizPerRow1$sex)
lizPerRow1$sex<- ifelse(lizPerRow1$sex=="NA", "M", lizPerRow1$sex)
table(lizPerRow1$sex)
lizPerRow1_ <- subset (lizPerRow1, sex!="J")
lizPerRow1_$sex<-as.factor(lizPerRow1_$sex)
lizPerRow1_$sex<-droplevels(lizPerRow1_$sex)
table(lizPerRow1_$sex)

## 16. GROUPED BOXPLOTS OF VARIABLES BY SEX AND LOC  --------

# Define the order of the levels for the interaction of sex and loc
head(lizPerRow1_)
# lizPerRow1_$sexloc <- factor(interaction(lizPerRow1_$sex, lizPerRow1_$loc))

## for pitRob
lizPerRow1_$sexloc <- factor(interaction(lizPerRow1_$sex, lizPerRow1_$abbpop))

?table
table(lizPerRow1_$sexloc, useNA="ifany")

hist(lizPerRow1_$lovs.uv_a.rel)
### Boxplot grouped by sexloc
ggplot(lizPerRow1_, aes(x = sex, 
                  y = lovs.uv_a.rel, 
                 # y = lflk.uv_a.rel,
                 # y = d.mel_a.rel,
                 # y = v.col_h.thetac,
                 # y = v.col_lum.s,
                  fill = sexloc,
                  color = sexloc)) +
  geom_boxplot(outlier.shape = NA, 
               #color = "black", # To specify colour of boxplot outline
               alpha = 0.4,
               show.legend = F) +  # Box plot with custom fill colors
  geom_jitter(aes(color = sexloc, 
                  # shape = ifelse(sexloc %in% c("f.br", "f.gr"), "triangle", "circle")
                  ), 
              size = 3, 
              alpha = 0.7,
              show.legend = F, 
              position = position_jitterdodge(jitter.width = 0.65, dodge.width = 0.75)) +  # Jittered points aligned with boxplots
  scale_shape_manual(values = c("triangle" = 17, "circle" = 16)) +  # Assign specific shapes
  scale_x_discrete(labels = c("f" = "Female", "m" = "Male")) +  # Custom x-axis labels for sex
 # labs(y = "UV reflectance in OVS (%)", x = "Sex") +  # Axis labels
  theme_classic() +  # Classic theme
  theme(axis.text.x = element_text(size = 20, color="black"),  # Larger x-axis text size
        axis.text.y = element_text(size = 20, color="black"),  # Larger y-axis text size
        axis.title.y = element_text(size = 24, face = "bold", 
                                    margin = margin(r = 15)),  # Add space between y-axis title and labels
        axis.title.x = element_text(size = 24, face = "bold", 
                                    margin = margin(t = 15)),  # Add space between x-axis title and labels
        plot.margin = margin(t = 10, r = 5, b = 10, l = 5))  # Increase the top margin of the plot




## 17. CHECK RELATIONSHIPS BETWEEN AREA, LUMINANCE, AND COLOUR ----


# library(readr)
# lizPerRow1 <- read_csv("D:/MLW_out/muralis_nig/lizPerRow1_nig.csv")

plot(lizPerRow1$d.uv_u)
plot(lizPerRow1$v.uv_u)
plot(lizPerRow1$lovs.uv_u)

plot(lizPerRow1$d.uv_a.rel)
plot(lizPerRow1$v.uv_a.rel)
plot(lizPerRow1$lovs.uv_a.rel)

plot(lizPerRow1$d.mel_lum.s)
plot(lizPerRow1$v.mel_lum.s)
plot(lizPerRow1$lovs.mel_lum.s)

plot(lizPerRow1$d.mel_a.rel)
plot(lizPerRow1$v.mel_a.rel)
plot(lizPerRow1$lovs.mel_a.rel)


## 17.a REL BETWEEN COL_A.REL AND LUM.S (aka what happens with melanic lizards?) ----

## The d.col cluster takes everything in melanic/darker lizards (COUNTERINTUITIVE)
plot(lizPerRow1$d.col_lum.s, lizPerRow1$d.col_a.rel)

## The mel cluster is really small in lizards with darker mel (same effect as above)
plot(lizPerRow1$d.mel_lum.s, lizPerRow1$d.mel_a.rel)

## BY LOCALITY (max 6 combinations)
ggplot(lizPerRow1, aes(x = d.col_lum.s, 
                       y = d.col_a.rel, 
                       shape = loc,   # shape by location
                       color = loc
                       )) +  # keep color if you want both
  geom_point(size = 2) +  # increase size
  #geom_smooth(method = "lm", formula = y ~ x, se = FALSE) +
  theme_classic()

## For pitRob use this one, since it allows <6 groups
## PLOT TO SHOW THAT MOST DORSAL PIXELS FROM MELANIC POPULATIONS GET LUMPED INTO THE COL CLUSTER (INSTEAD OF THE MEL CLUSTER)

lizPerRow1$loc <- tolower(lizPerRow1$abbpop)

ggplot(lizPerRow1, aes(x = d.col_lum.s, y = d.col_a.rel, color = loc)) +
  geom_text(aes(label = abbpop), size = 2) +
  theme_classic()


ggplot(lizPerRow1, aes(x = d.col_lum.s, 
                       y = d.col_a.rel)) +  # keep color if you want both
  geom_point(size = 2) +  # increase size
  #geom_smooth(method = "lm", formula = y ~ x, se = FALSE) +
  theme_classic()

ggplot(lizPerRow1, aes(x = d.mel_lum.s, 
                       y = d.mel_a.rel, 
                       shape = loc,   # shape by location
                       color = loc)) +  # keep color if you want both
  geom_point(size = 2) +  # increase size
  #geom_smooth(method = "lm", formula = y ~ x, se = FALSE) +
  theme_classic()

## However this effect does not affect the belly
plot(lizPerRow1$v.col_lum.s, lizPerRow1$v.col_a.rel)
plot(lizPerRow1$v.mel_lum.s, lizPerRow1$v.mel_a.rel)
plot(lizPerRow1$v.col_lum.s, lizPerRow1$v.mel_a.rel)

## BY LOCALITY
ggplot(lizPerRow1, aes(x = v.col_lum.s, 
                       y = v.col_a.rel, 
                       shape = loc,   # shape by location
                       color = loc)) +  # keep color if you want both
  geom_point(size = 2) +  # increase size
  #geom_smooth(method = "lm", formula = y ~ x, se = FALSE) +
  theme_classic()


## 17.b UV LUMINANCE AND AREA ----

## THERE IS A WEAK, POSITIVE CORR BETWEEN U AND A.REL (absent/neg in dorsum)
## OFC, U TAKES HIGHER VALUES IN THE OVS.UV CLUSTER THAN IN THE V.UV OR D.UV
ggplot(lizPerRow1, aes(x = v.uv_u, y = v.uv_a.rel)) +
  geom_point() +
  geom_smooth(method = "lm", formula = y ~ x, se = FALSE) +
  theme_classic()

ggplot(subset(lizPerRow1, d.uv_FLAG !=0), aes(x = d.uv_u, y = d.uv_a.rel)) +
  geom_point() +
  geom_smooth(method = "lm", formula = y ~ x, se = FALSE) +
  theme_classic()

ggplot(lizPerRow1, aes(x = lovs.uv_u, y = lovs.uv_a.rel)) +
  geom_point() +
  geom_smooth(method = "lm", formula = y ~ x, se = FALSE) +
  theme_classic()

ggplot(lizPerRow1, aes(x = lovs.uv_u, 
                       y = lovs.uv_a.rel, 
                       shape = loc,   # shape by location
                       color = loc)) +  # keep color if you want both
  geom_point(size = 2) +  # increase size
  #geom_smooth(method = "lm", formula = y ~ x, se = FALSE) +
  theme_classic()

ggplot(lizPerRow1, aes(x = v.coluv_u, y = v.coluv_a.rel)) +
  geom_point() +
  geom_smooth(method = "lm", formula = y ~ x, se = FALSE) +
  theme_classic()


## 17.c REL BETWEEN COL_U AND UV_U ----

### HOW TO DETECT GLARES ----

### Is uv different from col in the uv channel?  ----
plot(lizPerRow1$d.col_u, lizPerRow1$d.uv_u)

### Scatter plots colored by a.rel----

## Scatter plot of col_u channel vs uv_u channel in dorsum, colour by FLAG
ggplot(lizPerRow1, aes(x = d.col_u, y = d.uv_u, color = d.uv_FLAG)) +
  geom_point() +
  # geom_smooth(method = "lm", formula = y ~ x, se = FALSE) +
  geom_abline(slope = 1, intercept = 0, linetype = "dashed", color = "black") +
  theme_classic()

## Same plot but coloring by relative area of uv clsuter
ggplot(lizPerRow1, aes(x = d.col_u, y = d.uv_u, color = d.uv_a.rel)) +
  geom_point() +
  # geom_smooth(method = "lm", formula = y ~ x, se = FALSE) +
  geom_abline(slope = 1, intercept = 0, linetype = "dashed", color = "black") +
  theme_classic()

## Same plot in the belly
ggplot(lizPerRow1, aes(x = v.col_u, y = v.uv_u, color = v.uv_a.rel)) +
  geom_point() +
  # geom_smooth(method = "lm", formula = y ~ x, se = FALSE) +
  geom_abline(slope = 1, intercept = 0, linetype = "dashed", color = "black") +
  theme_classic()

## Same plot in the lovs
ggplot(lizPerRow1, aes(x = lovs.col_u, y = lovs.uv_u, color = lovs.uv_a.rel)) +
  geom_point() +
  # geom_smooth(method = "lm", formula = y ~ x, se = FALSE) +
  geom_abline(slope = 1, intercept = 0, linetype = "dashed", color = "black") +
  theme_classic()


### Hphic histograms ----
## H.phic has a slightly bimodal distribution, with a depression around pi/2, which corresponds to the relative stimulation of u channel being ca. 0.25 (value expected if even stimulation across channel). This means that there are few colour patches showing flat stimulation across channels included in the UV channel. 
plot(lizPerRow1$v.uv_u, lizPerRow1$v.uv_h.phic)


hist(lizPerRow1$v.uv_h.phic)
hist(lizPerRow1$d.uv_h.phic)
hist(lizPerRow1$lovs.uv_h.phic)
hist(lizPerRow1$lflk.uv_h.phic)

hist(lizPerRow1$v.uv_u)
hist(lizPerRow1$d.uv_u)
hist(lizPerRow1$lovs.uv_u)
hist(lizPerRow1$lflk.uv_u)



## 15.c REL BTW COL_lum.s AND UV_lum.s BY H.PHIC ----
#### I THINK THESE PLOST ARE THE MOST REVEAING FOR GLARES----
## In these plots, "true" Uv clusters will appear mostly close to the 1:1 line (not especially brighter than adjacent col pixels) and with a bright blue colour fill (very UV-biased in their hue). Datapoints that are much higher in the y axis (uv cluster) yet with a dark fill are likely heavily influenced by glares.

## Identify if it is a glare or true uv based on differences across channels between v.uv and v.col
ggplot(lizPerRow1, aes(x = v.col_lum.s, y = v.uv_lum.s, color = v.uv_h.phic)) +
  geom_point() +
  # geom_smooth(method = "lm", formula = y ~ x, se = FALSE) +
  geom_abline(slope = 1, intercept = 0, linetype = "dashed", color = "black") +
  theme_classic()

## dorsum
ggplot(lizPerRow1, aes(x = d.col_lum.s, y = d.uv_lum.s, color = d.uv_h.phic)) +
  geom_point() +
  # geom_smooth(method = "lm", formula = y ~ x, se = FALSE) +
  geom_abline(slope = 1, intercept = 0, linetype = "dashed", color = "black") +
  theme_classic()

## lovs
ggplot(lizPerRow1, aes(x = lovs.col_lum.s, y = lovs.uv_lum.s, color = lovs.uv_h.phic)) +
  geom_point() +
  # geom_smooth(method = "lm", formula = y ~ x, se = FALSE) +
  geom_abline(slope = 1, intercept = 0, linetype = "dashed", color = "black") +
  theme_classic()

## UV CLUSTER IS FREQUENTLY A BIT BRIGHTER THAN COL CLUSTER. THIS SUGGESTS UV CLUSTER IS OFTEN A BIT INFLUENCED BY GLARES. IN DORSUM AND BELLY UV CLUSTERS HAVE RATHER LOW LEVELS OF H.PHIC. IN OVS, MOST UV CLUSTERS SHOW HIGH LEVELS OF HPHIC AND THERE ARE FEW CANDIDATES AS BEING GLARES (HIGH IN Y AXIS BUT LOW LEVEL OF H.PHIC).

### BASED ON h.phic? ----
## Plot in the dorsum
ggplot(lizPerRow1, aes(x = d.col_h.phic, y = d.uv_h.phic, color = d.uv_lum.s)) +
  geom_point() +
  # geom_smooth(method = "lm", formula = y ~ x, se = FALSE) +
  geom_abline(slope = 1, intercept = 0, linetype = "dashed", color = "black") +
  theme_classic()

## Same plot in the belly
ggplot(lizPerRow1, aes(x = v.col_h.phic, y = v.uv_h.phic, color = v.uv_lum.s)) +
  geom_point() +
  # geom_smooth(method = "lm", formula = y ~ x, se = FALSE) +
  geom_abline(slope = 1, intercept = 0, linetype = "dashed", color = "black") +
  theme_classic()

## Same plot in the lovs
ggplot(lizPerRow1, aes(x = lovs.col_h.phic, y = lovs.uv_h.phic, color = lovs.uv_lum.s)) +
  geom_point() +
  # geom_smooth(method = "lm", formula = y ~ x, se = FALSE) +
  geom_abline(slope = 1, intercept = 0, linetype = "dashed", color = "black") +
  theme_classic()


## TO DO: CHECK LIZARDS FALLING RIGTH ON THE 1:1 REGRESSION LINE TO CHECK IF THEY REPRESENT GLARES/ COLOUR CLUSTERS THAT ARE BEST IGNORED

## 15.d GLARE DETECTION AND FLAGGING, BASED ON LUM.S AND WITH RESIDUALS OF u? ----

# lizPerRow1<-read_excel("C:/Users/abalo/Desktop/Post-tesis/Docencia/TFM Andrés Perales# /nigPred.xlsx", sheet="lizPerRow1_nig_og")
# head(lizPerRow1)

### LOVS ----

# STEP 1 — Compute residuals of h.phic in uv vs col clusters
model <- lm(
  lovs.uv_u ~ lovs.col_u,
  data = lizPerRow1,
  na.action = na.exclude
)

plot(lovs.uv_u ~ lovs.col_u, data = lizPerRow1)
plot(lovs.uv_h.phic ~ lovs.col_h.phic, data = lizPerRow1)


lizPerRow1$resid_u_on_col <- resid(model)

ggplot(lizPerRow1,
       aes(x = lovs.col_lum.s,
           y = lovs.uv_lum.s,
           color = resid_u_on_col)) +
  geom_point(alpha = 1) +
  geom_abline(slope = 1, intercept = 0, linetype = "dashed") +
  theme_classic() +
  scale_color_gradient2(low = "cyan", mid = "blue", high = "red")

# STEP 2 — Compute UV–visible luminance deviation
lizPerRow1$delta_lum <- lizPerRow1$lovs.uv_lum.s - lizPerRow1$lovs.col_lum.s

# STEP 3 — Define statistical thresholds as 2 sd of diff in delta_lum...
thr_lum <- mean(lizPerRow1$delta_lum, na.rm = TRUE) + 2*sd(lizPerRow1$delta_lum, na.rm = TRUE)
## ... And 75% in the residuals of uv_hphic on col_h.phic 
# boxplot(lizPerRow1$resid_u_on_col)
thr_resid <- quantile(lizPerRow1$resid_u_on_col, probs = 0.5, na.rm = TRUE)  # lowest 75%

# STEP 4 — Define a Glare Likelihood Index (GLI)
lizPerRow1$GLI <- scale(lizPerRow1$delta_lum) - scale(lizPerRow1$resid_u_on_col)
# Scale 0-1 version
lizPerRow1$GLI01 <- (lizPerRow1$GLI - min(lizPerRow1$GLI, na.rm=TRUE)) / 
  (max(lizPerRow1$GLI, na.rm=TRUE) - min(lizPerRow1$GLI, na.rm=TRUE))

# STEP 5 — Flag potential glare points
lizPerRow1$lovs.uv_glareFlag <- lizPerRow1$delta_lum > thr_lum &
  lizPerRow1$resid_u_on_col < thr_resid

# Inspect
table(lizPerRow1$lovs.uv_glareFlag)

ggplot(lizPerRow1,
       aes(x = lovs.col_lum.s,
           y = lovs.uv_lum.s)) +
  
  # base cloud: faint grey
  geom_point(color = "black", alpha = 0.4, size = 2) +
  
  # flagged glare: red outline + white fill
  geom_point(data = subset(lizPerRow1, lovs.uv_glareFlag == TRUE),
             aes(x = lovs.col_lum.s,
                 y = lovs.uv_lum.s),
             color = "red",
             fill = "white",
             size = 3.5,
             stroke = 1.2,
             shape = 21) +
  
  geom_abline(slope = 1, intercept = 0, linetype = "dashed") +
  theme_classic() +
  labs(title = "UV–Visible Luminance with Glare Candidates Highlighted")



# STEP 6 — Kernel density contour on the UV–visible plane
library(ggplot2)

ggplot(lizPerRow1,
       aes(x = lovs.col_lum.s,
           y = lovs.uv_lum.s)) +
  
  stat_density_2d(aes(fill = after_stat(level)),
                  geom = "polygon",
                  alpha = 0.35,
                  contour = TRUE) +
  
  geom_point(aes(color = GLI01), size = 1.5) +
  
  geom_abline(slope = 1, intercept = 0, linetype = "dashed") +
  
  scale_color_gradient2(low = "cyan", mid = "blue", high = "red") +
  scale_fill_viridis_c(option = "C") +
  
  theme_classic() +
  labs(color = "GLI (0–1)",
       fill = "Density",
       x = "Visible luminance",
       y = "UV luminance")


### LFLK ----

# STEP 1 — Compute residuals of u in uv vs col clusters

plot(lflk.uv_u ~ lflk.col_u, data = lizPerRow1)
plot(lflk.uv_h.phic ~ lflk.col_h.phic, data = lizPerRow1)

model <- lm(
  lflk.uv_u ~ lflk.col_u,
  data = lizPerRow1,
  na.action = na.exclude
)

lizPerRow1$resid_u_on_col <- resid(model)

## Visualize
ggplot(lizPerRow1,
       aes(x = lflk.col_lum.s,
           y = lflk.uv_lum.s,
           color = resid_u_on_col)) +
  geom_point(alpha = 1) +
  geom_abline(slope = 1, intercept = 0, linetype = "dashed") +
  theme_classic() +
  scale_color_gradient2(low = "cyan", mid = "blue", high = "red")

# STEP 2 — Compute UV–visible luminance deviation
lizPerRow1$delta_lum <- lizPerRow1$lflk.uv_lum.s - lizPerRow1$lflk.col_lum.s

# STEP 3 — Define statistical thresholds as 2 sd of diff in delta_lum...
thr_lum <- mean(lizPerRow1$delta_lum, na.rm = TRUE) + 2*sd(lizPerRow1$delta_lum, na.rm = TRUE)
## ... And 50% in the residuals of uv_hphic on col_h.phic
# boxplot(lizPerRow1$resid_u_on_col, na.rm = TRUE)
thr_resid <- quantile(lizPerRow1$resid_u_on_col, probs = 0.5 , na.rm = TRUE)  # lowest 50%

# STEP 4 — Define a Glare Likelihood Index (GLI)
lizPerRow1$GLI <- scale(lizPerRow1$delta_lum) - scale(lizPerRow1$resid_u_on_col)
# Scale 0-1 version
lizPerRow1$GLI01 <- (lizPerRow1$GLI - min(lizPerRow1$GLI, na.rm=TRUE)) / 
  (max(lizPerRow1$GLI, na.rm=TRUE) - min(lizPerRow1$GLI, na.rm=TRUE))

# STEP 5 — Flag potential glare points
lizPerRow1$lflk.uv_glareFlag <- lizPerRow1$delta_lum > thr_lum &
  lizPerRow1$resid_u_on_col < thr_resid

# Inspect
table(lizPerRow1$lflk.uv_glareFlag)

ggplot(lizPerRow1,
       aes(x = lflk.col_lum.s,
           y = lflk.uv_lum.s)) +
  
  # base cloud: faint grey
  geom_point(color = "black", alpha = 0.4, size = 2) +
  
  # flagged glare: red outline + white fill
  geom_point(data = subset(lizPerRow1, lflk.uv_glareFlag == TRUE),
             aes(x = lflk.col_lum.s,
                 y = lflk.uv_lum.s),
             color = "red",
             fill = "white",
             size = 3.5,
             stroke = 1.2,
             shape = 21) +
  
  geom_abline(slope = 1, intercept = 0, linetype = "dashed") +
  theme_classic() +
  labs(title = "UV–Visible Luminance with Glare Candidates Highlighted")


### Belly ----

# STEP 1 — Compute residuals of u in uv vs col clusters

plot(v.uv_u ~ v.col_u, data = lizPerRow1)
plot(v.uv_h.phic ~ v.col_h.phic, data = lizPerRow1)

model <- lm(
  v.uv_u ~ v.col_u,
  data = lizPerRow1,
  na.action = na.exclude
)

lizPerRow1$resid_u_on_col <- resid(model)

## Visualize
ggplot(lizPerRow1,
       aes(x = v.col_lum.s,
           y = v.uv_lum.s,
           color = resid_u_on_col)) +
  geom_point(alpha = 1) +
  geom_abline(slope = 1, intercept = 0, linetype = "dashed") +
  theme_classic() +
  scale_color_gradient2(low = "cyan", mid = "blue", high = "red")

# STEP 2 — Compute UV–visible luminance deviation
lizPerRow1$delta_lum <- lizPerRow1$v.uv_lum.s - lizPerRow1$v.col_lum.s

# STEP 3 — Define statistical thresholds as 2 sd of diff in delta_lum...
thr_lum <- mean(lizPerRow1$delta_lum, na.rm = TRUE) + 2*sd(lizPerRow1$delta_lum, na.rm = TRUE)
## ... And 50% in the residuals of uv_hphic on col_h.phic
# boxplot(lizPerRow1$resid_u_on_col, na.rm = TRUE)
thr_resid <- quantile(lizPerRow1$resid_u_on_col, probs = 0.5 , na.rm = TRUE)  # lowest 50%

# STEP 4 — Define a Glare Likelihood Index (GLI)
lizPerRow1$GLI <- scale(lizPerRow1$delta_lum) - scale(lizPerRow1$resid_u_on_col)
# Scale 0-1 version
lizPerRow1$GLI01 <- (lizPerRow1$GLI - min(lizPerRow1$GLI, na.rm=TRUE)) / 
  (max(lizPerRow1$GLI, na.rm=TRUE) - min(lizPerRow1$GLI, na.rm=TRUE))

# STEP 5 — Flag potential glare points
lizPerRow1$v.uv_glareFlag <- lizPerRow1$delta_lum > thr_lum &
  lizPerRow1$resid_u_on_col < thr_resid

# Inspect
table(lizPerRow1$v.uv_glareFlag)

ggplot(lizPerRow1,
       aes(x = v.col_lum.s,
           y = v.uv_lum.s)) +
  
  # base cloud: faint grey
  geom_point(color = "black", alpha = 0.4, size = 2) +
  
  # flagged glare: red outline + white fill
  geom_point(data = subset(lizPerRow1, v.uv_glareFlag == TRUE),
             aes(x = v.col_lum.s,
                 y = v.uv_lum.s),
             color = "red",
             fill = "white",
             size = 3.5,
             stroke = 1.2,
             shape = 21) +
  
  geom_abline(slope = 1, intercept = 0, linetype = "dashed") +
  theme_classic() +
  labs(title = "UV–Visible Luminance with Glare Candidates Highlighted")

### Dorsal ----

# STEP 1 — Compute residuals of u in uv vs col clusters

plot(d.uv_u ~ d.col_u, data = lizPerRow1)
plot(d.uv_h.phic ~ d.col_h.phic, data = lizPerRow1)

model <- lm(
  d.uv_u ~ d.col_u,
  data = lizPerRow1,
  na.action = na.exclude
)

lizPerRow1$resid_u_on_col <- resid(model)

## Visualize
ggplot(lizPerRow1,
       aes(x = d.col_lum.s,
           y = d.uv_lum.s,
           color = resid_u_on_col)) +
  geom_point(alpha = 1) +
  geom_abline(slope = 1, intercept = 0, linetype = "dashed") +
  theme_classic() +
  scale_color_gradient2(low = "cyan", mid = "blue", high = "red")

# STEP 2 — Compute UV–visible luminance deviation
lizPerRow1$delta_lum <- lizPerRow1$d.uv_lum.s - lizPerRow1$d.col_lum.s

# STEP 3 — Define statistical thresholds as 2 sd of diff in delta_lum...
thr_lum <- mean(lizPerRow1$delta_lum, na.rm = TRUE) + 2*sd(lizPerRow1$delta_lum, na.rm = TRUE)
## ... And 50% in the residuals of uv_hphic on col_h.phic
# boxplot(lizPerRow1$resid_u_on_col, na.rm = TRUE)
thr_resid <- quantile(lizPerRow1$resid_u_on_col, probs = 0.5 , na.rm = TRUE)  # lowest 50%

# STEP 4 — Define a Glare Likelihood Index (GLI)
lizPerRow1$GLI <- scale(lizPerRow1$delta_lum) - scale(lizPerRow1$resid_u_on_col)
# Scale 0-1 version
lizPerRow1$GLI01 <- (lizPerRow1$GLI - min(lizPerRow1$GLI, na.rm=TRUE)) / 
  (max(lizPerRow1$GLI, na.rm=TRUE) - min(lizPerRow1$GLI, na.rm=TRUE))

# STEP 5 — Flag potential glare points
lizPerRow1$d.uv_glareFlag <- lizPerRow1$delta_lum > thr_lum &
  lizPerRow1$resid_u_on_col < thr_resid

# Inspect
table(lizPerRow1$d.uv_glareFlag)

ggplot(lizPerRow1,
       aes(x = d.col_lum.s,
           y = d.uv_lum.s)) +
  
  # base cloud: faint grey
  geom_point(color = "black", alpha = 0.4, size = 2) +
  
  # flagged glare: red outline + white fill
  geom_point(data = subset(lizPerRow1, d.uv_glareFlag == TRUE),
             aes(x = d.col_lum.s,
                 y = d.uv_lum.s),
             color = "red",
             fill = "white",
             size = 3.5,
             stroke = 1.2,
             shape = 21) +
  
  geom_abline(slope = 1, intercept = 0, linetype = "dashed") +
  theme_classic() +
  labs(title = "UV–Visible Luminance with Glare Candidates Highlighted")


### ROVS ----

# STEP 1 — Compute residuals of u in uv vs col clusters

plot(rovs.uv_u ~ rovs.col_u, data = lizPerRow1)
plot(rovs.uv_h.phic ~ rovs.col_h.phic, data = lizPerRow1)

model <- lm(
  rovs.uv_u ~ rovs.col_u,
  data = lizPerRow1,
  na.action = na.exclude
)

lizPerRow1$resid_u_on_col <- resid(model)

## Visualize
ggplot(lizPerRow1,
       aes(x = rovs.col_lum.s,
           y = rovs.uv_lum.s,
           color = resid_u_on_col)) +
  geom_point(alpha = 1) +
  geom_abline(slope = 1, intercept = 0, linetype = "dashed") +
  theme_classic() +
  scale_color_gradient2(low = "cyan", mid = "blue", high = "red") 
  # theme(legend.position = "none")

# STEP 2 — Compute UV–visible luminance deviation
lizPerRow1$delta_lum <- lizPerRow1$rovs.uv_lum.s - lizPerRow1$rovs.col_lum.s

# STEP 3 — Define statistical thresholds as 2 sd of diff in delta_lum...
thr_lum <- mean(lizPerRow1$delta_lum, na.rm = TRUE) + 2*sd(lizPerRow1$delta_lum, na.rm = TRUE)
## ... And 50% in the residuals of uv_hphic on col_h.phic
# boxplot(lizPerRow1$resid_u_on_col, na.rm = TRUE)
thr_resid <- quantile(lizPerRow1$resid_u_on_col, probs = 0.5 , na.rm = TRUE)  # lowest 50%

# STEP 4 — Define a Glare Likelihood Index (GLI)
lizPerRow1$GLI <- scale(lizPerRow1$delta_lum) - scale(lizPerRow1$resid_u_on_col)
# Scale 0-1 version
lizPerRow1$GLI01 <- (lizPerRow1$GLI - min(lizPerRow1$GLI, na.rm=TRUE)) / 
  (max(lizPerRow1$GLI, na.rm=TRUE) - min(lizPerRow1$GLI, na.rm=TRUE))

# STEP 5 — Flag potential glare points
lizPerRow1$rovs.uv_glareFlag <- lizPerRow1$delta_lum > thr_lum &
  lizPerRow1$resid_u_on_col < thr_resid

# Inspect
table(lizPerRow1$rovs.uv_glareFlag)

ggplot(lizPerRow1,
       aes(x = rovs.col_lum.s,
           y = rovs.uv_lum.s)) +
  
  # base cloud: faint grey
  geom_point(color = "black", alpha = 0.4, size = 2) +
  
  # flagged glare: red outline + white fill
  geom_point(data = subset(lizPerRow1, rovs.uv_glareFlag == TRUE),
             aes(x = rovs.col_lum.s,
                 y = rovs.uv_lum.s),
             color = "red",
             fill = "white",
             size = 3.5,
             stroke = 1.2,
             shape = 21) +
  
  geom_abline(slope = 1, intercept = 0, linetype = "dashed") +
  theme_classic() +
  labs(title = "UV–Visible Luminance with Glare Candidates Highlighted")


### RFLK ----

# STEP 1 — Compute residuals of u in uv vs col clusters

plot(rflk.uv_u ~ rflk.col_u, data = lizPerRow1)
plot(rflk.uv_h.phic ~ rflk.col_h.phic, data = lizPerRow1)

model <- lm(
  rflk.uv_u ~ rflk.col_u,
  data = lizPerRow1,
  na.action = na.exclude
)

lizPerRow1$resid_u_on_col <- resid(model)

## Visualize
ggplot(lizPerRow1,
       aes(x = rflk.col_lum.s,
           y = rflk.uv_lum.s,
           color = resid_u_on_col)) +
  geom_point(alpha = 1) +
  geom_abline(slope = 1, intercept = 0, linetype = "dashed") +
  theme_classic() +
  scale_color_gradient2(low = "cyan", mid = "blue", high = "red")

# STEP 2 — Compute UV–visible luminance deviation
lizPerRow1$delta_lum <- lizPerRow1$rflk.uv_lum.s - lizPerRow1$rflk.col_lum.s

# STEP 3 — Define statistical thresholds as 2 sd of diff in delta_lum...
thr_lum <- mean(lizPerRow1$delta_lum, na.rm = TRUE) + 2*sd(lizPerRow1$delta_lum, na.rm = TRUE)
## ... And 50% in the residuals of uv_hphic on col_h.phic
# boxplot(lizPerRow1$resid_u_on_col, na.rm = TRUE)
thr_resid <- quantile(lizPerRow1$resid_u_on_col, probs = 0.5 , na.rm = TRUE)  # lowest 50%

# STEP 4 — Define a Glare Likelihood Index (GLI)
lizPerRow1$GLI <- scale(lizPerRow1$delta_lum) - scale(lizPerRow1$resid_u_on_col)
# Scale 0-1 version
lizPerRow1$GLI01 <- (lizPerRow1$GLI - min(lizPerRow1$GLI, na.rm=TRUE)) / 
  (max(lizPerRow1$GLI, na.rm=TRUE) - min(lizPerRow1$GLI, na.rm=TRUE))

# STEP 5 — Flag potential glare points
lizPerRow1$rflk.uv_glareFlag <- lizPerRow1$delta_lum > thr_lum &
  lizPerRow1$resid_u_on_col < thr_resid

# Inspect
table(lizPerRow1$rflk.uv_glareFlag)

ggplot(lizPerRow1,
       aes(x = rflk.col_lum.s,
           y = rflk.uv_lum.s)) +
  
  # base cloud: faint grey
  geom_point(color = "black", alpha = 0.4, size = 2) +
  
  # flagged glare: red outline + white fill
  geom_point(data = subset(lizPerRow1, rflk.uv_glareFlag == TRUE),
             aes(x = rflk.col_lum.s,
                 y = rflk.uv_lum.s),
             color = "red",
             fill = "white",
             size = 3.5,
             stroke = 1.2,
             shape = 21) +
  
  geom_abline(slope = 1, intercept = 0, linetype = "dashed") +
  theme_classic() +
  labs(title = "UV–Visible Luminance with Glare Candidates Highlighted")

## Delete useless columns 
names(lizPerRow1)

lizPerRow1<-as.data.frame(lizPerRow1)
lizPerRow1 <- lizPerRow1[, !(names(lizPerRow1) %in% 
                               c("resid_u_on_col", "delta_lum", "GLI", "GLI01"))]
names(lizPerRow1)




## 17.d IS HUE COLOUR AFFECTED BY EITHER LUM OR AREA? ----
## Relationship between h.thetac and lum.s by a.rel in the v.col cluster

## BELLY
hist(lizPerRow1$v.col_h.thetac)
hist(lizPerRow1$v.col_lum.s)

ggplot(lizPerRow1, aes(x = v.col_lum.s, y = v.col_h.thetac, color = v.col_a.rel)) +
  geom_point() +
  # geom_smooth(method = "lm", formula = y ~ x, se = FALSE) +
  # geom_abline(slope = 1, intercept = 0, linetype = "dashed", color = "black") +
  theme_classic()

## IT SEEMS THAT "BLUE" AND "RED" BELLIES TEND TO BE DARKER, WHILE INTERMEDIATE HUES ARE MORE VARIED IN LUM
## AREA IS NOT PARTICULARLY RELATED WITH HUE OR LUMINANCE

## DORSUM
hist(lizPerRow1$d.col_h.thetac)
hist(lizPerRow1$d.col_lum.s)

ggplot(lizPerRow1, aes(x = d.col_lum.s, y = d.col_h.thetac, color = d.col_a.rel)) +
  geom_point() +
  # geom_smooth(method = "lm", formula = y ~ x, se = FALSE) +
  # geom_abline(slope = 1, intercept = 0, linetype = "dashed", color = "black") +
  theme_classic()

## IT SEEMS THAT DARKER DORSUMS TEND TO LACK UV AND MEL CLUSTERS (A.REL==1) AND SHOW GREENISH HUES (H.THETAC==5), WHILE INTERMEDIATE HUES ARE MORE VARIED IN AREA AND LUMINANCE
## AREA IS NOT PARTICULARLY RELATED WITH HUE OR LUMINANCE

## LOVS
hist(lizPerRow1$lovs.col_h.thetac)
hist(lizPerRow1$lovs.col_lum.s)

ggplot(lizPerRow1, aes(x = lovs.col_lum.s, y = lovs.col_h.thetac, color = lovs.col_a.rel)) +
  geom_point() +
  # geom_smooth(method = "lm", formula = y ~ x, se = FALSE) +
  # geom_abline(slope = 1, intercept = 0, linetype = "dashed", color = "black") +
  theme_classic()

## SAME PATTERN AS BELLIES

## LFLANK
hist(lizPerRow1$lflk.col_h.thetac)
hist(lizPerRow1$lflk.col_lum.s)

ggplot(lizPerRow1, aes(x = lflk.col_lum.s, y = lflk.col_h.thetac, color = lflk.col_a.rel)) +
  geom_point() +
  # geom_smooth(method = "lm", formula = y ~ x, se = FALSE) +
  # geom_abline(slope = 1, intercept = 0, linetype = "dashed", color = "black") +
  theme_classic()

## SAME PATTERN AS BELLIES



### 17.b REL BETWEEN HUE THETA OF THE UV CLUSTER AND HUE THETA OF THE COL CLUSTER ----
## iT IS FAIRLY REASONABLE TO FIND SOME DEGREE OF MISALIGNMENT AS H.THETA OF UV CLUSTER MIGHT BE BASED ON FEW PIXELS THAT SHOULD BE GENERALLY DARK IN THE LW, MW AND SW.


## Belly
ggplot(lizPerRow1, aes(x = v.uv_h.thetac, y = v.col_h.thetac)) +
  geom_point() +
  geom_smooth(method = "lm", formula = y ~ x, se = FALSE) +
  theme_classic()

ggplot(lizPerRow1, aes(x = v.uv_h.thetac, y = v.col_h.thetac, color = loc)) +
  geom_point() +
  #geom_smooth(method = "lm", formula = y ~ x, se = FALSE) +
  theme_classic()

## Dorsum
ggplot(lizPerRow1, aes(x = d.uv_h.thetac, y = d.col_h.thetac, color = loc)) +
  geom_point() +
  #geom_smooth(method = "lm", formula = y ~ x, se = FALSE) +
  theme_classic()

## left ovs
ggplot(lizPerRow1, aes(x = lovs.uv_h.thetac, y = lovs.col_h.thetac, color = loc)) +
  geom_point() +
  #geom_smooth(method = "lm", formula = y ~ x, se = FALSE) +
  theme_classic()



## 18. EXTRACT DATA ----

# path <- "C:/Users/abalo/Desktop/pitRob/" # Update this with your folder path
setwd(path)
path
names(lizPerRow1)
# write.csv(lizPerRow1, "lizPerRow1_lio.csv")
# write.csv(lizPerRow1, "lizPerRow1_nig.csv")

# write.csv(lizPerRow1, "lizPerRow1_pit-16nov25.csv")
# save.image("C:/Users/abalo/Desktop/pitRob/dataPitQC.RData")
# write.csv(lizPerRow1, "C:/Users/abalo/Desktop/Post-tesis/Docencia/TFM Andrés Perales/nigPred_glareFlag.csv")

## 664. IMPORTANT TABLES AND OBSERVATIONS ----
table_roi_by_loc
table_roi2slice2
table_roi2slice2_byloc




## DORSAL AND VENTRAL BEHAVE DIFFERENTLY WITH RESPECT TO UV CLUSTER SEGMENTATION.



## 665. THINGS TO FIX ----

##### 665.a Lacking mspecs ----

print(wrong_counts)
unique(wrong_counts$unique_identifier) ## 16 individuals
## 35 ROIS LACKING, WHICH CORRESPOND TO MLW OUTPUTS FROM PICTURES THAT ARE NOT IN THE DATA FOLDER
## FIX: CHECK PICTURES THAT ARE LACKING IN THE DATA FOLDER 
#    unique_identifier  roi2 n
# 1   pit_2021_PUJ_G83  d.x1 0
# 2   pit_2022_DEL_R12  d.x1 0
# 3   pit_2022_DEL_R12 r.flk 0
# 4   pit_2022_DEL_R12 r.ovs 0
# 6   pit_2022_DEL_R89 l.flk 0
# 7   pit_2022_DEL_R89 l.ovs 0
# 8   pit_2022_ESC_R04  d.x1 0
# 9   pit_2022_EUL_R01  d.x1 0
# 10  pit_2022_IBI_R23 l.flk 0
# 11  pit_2022_IBI_R23 l.ovs 0
# 12  pit_2022_MAL_R01  d.x1 0
# 13  pit_2022_MAL_R01 l.flk 0
# 14  pit_2022_MAL_R01 l.ovs 0
# 15  pit_2022_MAL_R60 l.flk 0
# 16  pit_2022_MAL_R60 l.ovs 0
# 18  pit_2022_MAL_R71  d.x1 0
# 19  pit_2022_MAL_R71 r.flk 0
# 20  pit_2022_MAL_R71 r.ovs 0
# 22  pit_2022_PLA_R64  d.x1 0
# 23  pit_2022_VED_R92 l.flk 0
# 24  pit_2022_VED_R92 l.ovs 0
# 25  pit_2023_CON_R71 l.flk 0
# 26  pit_2023_CON_R71 l.ovs 0
# 27  pit_2023_GRA_R21  d.x1 0
# 28  pit_2023_GRA_R21 r.flk 0
# 29  pit_2023_GRA_R21 r.ovs 0
# 30  pit_2023_NAB_R85  d.x1 0
# 31  pit_2023_NAB_R85 r.flk 0
# 32  pit_2023_NAB_R85 r.ovs 0
# 33  pit_2023_VER_R61  d.x1 0
# 34  pit_2023_VER_R61 r.flk 0
# 35  pit_2023_VER_R61 r.ovs 0

# ##### 665.b. TYPE ii WEIRD OBS ----

## THERE ARE 31 SLICES (COLOUR CLUSTERS WITHIN ROIS THAT PRODUCE NANS, TURNED INTO NA IN IVAN'S SCRIPT)
## 22 have 0 for both count and area
## All 31 have NAs for channel readings
## THEY ARE MOSTLY FLANKS, ALTHOUGH THERE IS ONE OVS.
## THEY ARE ALL UV SLICES

## FIX: RERUN THE MLW ON THESE IMAGES ON THIS LIZARDS
## CHECK FLK FROM THE OTHER FLK

## FLAG THEM AS NOT MEANINGFUL 

# > cat("id_clus only in Count == 0 subset:\n")
# id_clus only in Count == 0 subset:
# > print(ids_only_in_count0)
# [1] "pit_2021_PUJ_G90_r.flk_uv" "pit_2022_CS_G30_l.flk_uv"  "pit_2022_CS_G31_l.flk_uv"  "pit_2022_CS_G34_r.flk_uv" #  "pit_2022_CS_G47_r.flk_uv" 
# [6] "pit_2022_CS_G56_r.flk_uv"  "pit_2022_CS_G63_r.flk_uv"  "pit_2022_POR_R76_r.ovs_uv" "pit_2022_POR_R76_r.flk_uv"
# > cat("\nid_clus only in Area == 0 subset:\n")
# 
# id_clus only in Area == 0 subset:
# > print(ids_only_in_area0)
# character(0)
# > cat("\nid_clus in both subsets:\n")
# 
# id_clus in both subsets:
# > print(ids_in_both)
#  [1] "pit_2021_MOL_E57_r.flk_uv"  "pit_2021_TRU_A58_l.flk_uv"  "pit_2021_TRU_E50_l.flk_uv"  "pit_2022_AGN_R93_r# .flk_uv"  "pit_2022_CAN_R49_l.flk_uv" 
#  [6] "pit_2022_CS_G56_l.flk_uv"   "pit_2022_DAU_R63_l.flk_uv"  "pit_2022_DEL_R79_r.flk_uv"  "pit_2022_ESC_R46_l# .flk_uv"  "pit_2022_IBI_R59_l.flk_uv" 
# [11] "pit_2022_MAL_R03_r.flk_uv"  "pit_2022_MAL_R30_r.flk_uv"  "pit_2022_PLA_R79_l.flk_uv"  "pit_2022_POR_R10_r# .flk_uv"  "pit_2022_POU_R116_l.flk_uv"
# [16] "pit_2022_SAL_R84_l.flk_uv"  "pit_2022_SAL_R90_l.flk_uv"  "pit_2022_TAG_R64_l.flk_uv"  "pit_2023_FRA_R21_r# .flk_uv"  "pit_2023_VER_R67_r.flk_uv" 
# [21] "pit_2023_VIN_R106_r.flk_uv" "pit_2023_VIN_R72_l.flk_uv" 
# 

fix<-subset(clusterPerRow2, FLAG==0&slQuality==1)
write.csv(fix, "fix")


##### 665.c. WEIRD AREA VALUES ----

out_pit_2023_VIN_R23_v.x1_uv[,c("Area", "roi2slice2")] ## UV slice is too large....


out_pit_2022_EUL_R50[,c("Area", "roi2slice2")] ## all values are large, probably error when setting scale....

out_pit_2022_ESC_R59_pit_2022_SAL_R40_r.flk[,c("unique_identifier","Area", "roi2slice2")] ## all values are large, probably error when setting scale....

out_pit_2022_EUL_R50_lovs<-subset(clusterPerRow,unique_identifier=="pit_2022_EUL_R50"& roi2=="l.ovs")
out_pit_2022_EUL_R50_lovs[,c("Area", "roi2slice2")] ## all values are large, probably error when setting scale....same indiv has large values in lflk (same image)

out_pit_2022_ESC_R59_pit_2022_SAL_R40_r.ovs[,c("unique_identifier","Area", "roi2slice2")] ## all values are large, probably error when setting scale........same indiv has large values in rflk (same image)




## 666. ABBANDONATE OGNI SPERANZA VOI CH'ENTRATE ----


## Check lizards with higher lum.s in v.uv_lum.s . Area there glares
## Redo barbaria check h.thetac
## Mail to Tobias and roberto with script and check the 102 and weirdos




# Plotting luminance by roi2
ggplot(clusterPerRow, aes(x = seq_along(lum.s), y = lum.s, color = factor(roi2))) +
  geom_point() +
  labs(x = "Index", y = "Lum.s", color = "roi2") +
  theme_classic()

## PLOTS I DID WITH TOBIAS, PROBABLY REMOVE 
# Display the first few rows of the updated clusterPerRow to confirm the change
head(clusterPerRow)
names(clusterPerRow)
table(clusterPerRow$slice2)
copyC<-clusterPerRow
copyC$roi2slice2<-paste(copyC$roi2, copyC$slice2, sep="_")
table(copyC$roi2slice2)

glox <- subset(copyC, roi2slice2=="ld.ovs_uv")
plot(glox$Area, glox$h.thetac)
plot(copyC$Area, copyC$h.thetac)

glox <- subset(copyC, roi2slice2=="v.x1_mel")
plot(glox$Area, glox$h.thetac)


## CHECK WHATS WEIRD WITH BARB LIZARDS ----

bar<-subset(lizPerRow1, abbpop=="BAR")

plot(bar$d.col_lum.s, bar$d.col_h.thetac)

# Assign colors based on sex
colors <- ifelse(bar$sex == "M", "firebrick", 
                 ifelse(bar$sex == "F", "purple", "grey"))  # optional: grey for unknowns

# Plot
plot(
  bar$d.col_lum.s, bar$d.col_h.thetac,
  col = colors,
  pch = 16)

# Add a legend
legend("topleft", legend = c("Male", "Female"), 
       col = c("firebrick", "purple"), pch = 16)

plot(bar$d.col_h.thetac) ## all colours
plot(bar$v.col_h.thetac) ## blueish



## Find out which lizards lack which regions -------
clusterPerRow1<-clusterPerRow
clusterPerRow1$unique_identifier<-paste(clusterPerRow1$loc,clusterPerRow1$id, sep="_")
table(clusterPerRow1$unique_identifier, clusterPerRow1$roi2)
# Create the table
tab <- table(clusterPerRow1$unique_identifier, clusterPerRow1$roi2)

# Convert the table to a data frame
tab_df <- as.data.frame(tab)

# Filter rows where Freq (the frequency column) is different from zero
tab_filtered <- tab_df[tab_df$Freq != 4, ]

# View the filtered table
print(tab_filtered)

table(lizPerRow1$sex)


# CHANGE NAMES IN FOLDER WITH MSPEC FILES AND RAW PICTURES ----
# Author: Javier Abalos / 24-03-2026 

## Purpose ----
# This script contains TWO complementary workflows for handling
# .ORF image files and .mspec files generated with ImageJ.
#
## Background ---- 
# .mspec files are text files that tell ImageJ which pair of
# .ORF images should be combined. This information appears in
# the second line, starting with:
#
#   files=
#
# Depending on how the .mspec files were generated, the .ORF
# filenames may appear in one of two formats:
#
# 1) ORIGINAL FORMAT
#    Example:
#    P4240030.ORF
#
# 2) PREFIXED / RENAMED FORMAT
#    Example:
#    x_mur_2025_az_a8_d_P4240030.ORF
#
# This script therefore includes BOTH directions:
#
# PART 1
# Restore original ORF filenames and update .mspec files.
# This removes the prefix from .ORF files and from the
# "files=" line inside .mspec files.
#
# PART 2
# Add .mspec basename as prefix to ORF files and update .mspec.
# This does the opposite: it reads each .mspec name, uses that
# basename as a prefix, renames the relevant .ORF files, and
# updates the "files=" line accordingly.
#

# PART 1: Restore original ORF filenames ----
# This section is used when:
# - the .ORF files already have the added prefix, and
# - the .mspec files also refer to the prefixed names,
# but you want to restore the original image names
# (e.g. P4240030.ORF).


## 1. Helper functions ----

### 1.1. Folder chooser ----
# Cross-platform helper to let the user choose the working
# folder containing both .mspec and .ORF files.
choose_folder <- function() {
  if (.Platform$OS.type == "windows") {
    folder <- utils::choose.dir(caption = "Choose folder containing .mspec and .ORF files")
  } else {
    if (!requireNamespace("tcltk", quietly = TRUE)) {
      stop("On non-Windows systems, package 'tcltk' is needed to choose a folder.")
    }
    folder <- tcltk::tk_choose.dir(caption = "Choose folder containing .mspec and .ORF files")
  }
  
  if (is.na(folder) || folder == "") stop("No folder selected.")
  return(folder)
}

### 1.2. Extract original ORF filename ----
# This helper removes everything before the original picture
# name, assuming the original name starts with P and ends in
# .ORF.
#
# Example:
# x_mur_2025_az_a8_d_P4240030.ORF  ->  P4240030.ORF
extract_original_orf <- function(x) {
  out <- sub("^.*?(P[0-9]+\\.ORF)$", "\\1", x, perl = TRUE)
  if (identical(out, x) && !grepl("P[0-9]+\\.ORF$", x, perl = TRUE)) {
    return(NA_character_)
  }
  out
}


## 2. Choose folder ----

folder <- choose_folder()

cat("Selected folder:\n", folder, "\n\n")


## 3. Rename ORF files ----

# Find all .ORF files in the selected folder
orf_files <- list.files(folder, pattern = "\\.ORF$", full.names = TRUE, ignore.case = FALSE)
orf_files

if (length(orf_files) == 0) {
  cat("No .ORF files found in this folder.\n")
} else {
  cat("Renaming .ORF files...\n")
  
  for (old_path in orf_files) {
    old_name <- basename(old_path)
    new_name <- extract_original_orf(old_name)
    
    # If the pattern is not recognised, skip the file
    if (is.na(new_name)) {
      cat("  Skipped (pattern not recognised):", old_name, "\n")
      next
    }
    
    # If the filename is already restored, do nothing
    if (old_name == new_name) {
      cat("  Already OK:", old_name, "\n")
      next
    }
    
    new_path <- file.path(folder, new_name)
    
    # Safety check: do not overwrite an existing file
    if (file.exists(new_path)) {
      cat("  Cannot rename", old_name, "->", new_name,
          "(target already exists)\n")
      next
    }
    
    ok <- file.rename(old_path, new_path)
    
    if (ok) {
      cat("  Renamed:", old_name, "->", new_name, "\n")
    } else {
      cat("  Failed:", old_name, "->", new_name, "\n")
    }
  }
}

cat("\n")


## 4. Update .mspec files ----

# Find all .mspec files in the selected folder
mspec_files <- list.files(folder, pattern = "\\.mspec$", full.names = TRUE, ignore.case = TRUE)
mspec_files

if (length(mspec_files) == 0) {
  cat("No .mspec files found in this folder.\n")
} else {
  cat("Updating .mspec files...\n")
  
  for (mspec in mspec_files) {
    lines <- readLines(mspec, warn = FALSE)
    
    # Find the line(s) starting with "files="
    idx <- grep("^files=", lines)
    
    if (length(idx) == 0) {
      cat("  Skipped (no files= line):", basename(mspec), "\n")
      next
    }
    
    # Usually there is only one such line, but this loop allows
    # updating all matching lines if more than one exists
    for (i in idx) {
      current_line <- lines[i]
      file_part <- sub("^files=", "", current_line)
      file_names <- strsplit(file_part, ",", fixed = TRUE)[[1]]
      
      # Restore original names inside the .mspec file
      restored_names <- vapply(file_names, function(fn) {
        restored <- extract_original_orf(fn)
        if (is.na(restored)) fn else restored
      }, character(1))
      
      lines[i] <- paste0("files=", paste(restored_names, collapse = ","))
    }
    
    writeLines(lines, mspec, useBytes = TRUE)
    cat("  Updated:", basename(mspec), "\n")
  }
}

cat("\nDone.\n")



# PART 2: Add .mspec basename as prefix ----
# This section is used in the opposite situation:
# - the .ORF files are in their original form
#   (e.g. P4240030.ORF)
# - the .mspec files also contain the original names
# and you want to rename the ORF files by adding the basename
# of each .mspec file as a prefix, while updating the "files="
# line inside the .mspec accordingly.


## 1. Helper functions ----

### 1.1. Folder chooser ----
# Same cross-platform helper as above, defined again here to
# keep this second workflow self-contained.
choose_folder <- function() {
  if (.Platform$OS.type == "windows") {
    folder <- utils::choose.dir(caption = "Choose folder containing .mspec and .ORF files")
  } else {
    if (!requireNamespace("tcltk", quietly = TRUE)) {
      stop("On non-Windows systems, package 'tcltk' is needed to choose a folder.")
    }
    folder <- tcltk::tk_choose.dir(caption = "Choose folder containing .mspec and .ORF files")
  }
  
  if (is.na(folder) || folder == "") stop("No folder selected.")
  return(folder)
}


## 2. Choose folder ----

folder <- choose_folder()
cat("Selected folder:\n", folder, "\n\n")


## 3. Find .mspec files ----

mspec_files <- list.files(folder, pattern = "\\.mspec$", full.names = TRUE, ignore.case = TRUE)
mspec_files

if (length(mspec_files) == 0) {
  stop("No .mspec files found in this folder.")
}

cat("Processing .mspec files...\n")


## 4. Process each .mspec file ----

for (mspec_path in mspec_files) {
  
  mspec_name <- basename(mspec_path)
  
  # The prefix to add is the .mspec filename without extension
  prefix <- tools::file_path_sans_ext(mspec_name)   # e.g. x_mur_2025_az_a8_d_
  
  cat("\n----------------------------------------\n")
  cat("Processing:", mspec_name, "\n")
  cat("Prefix:", prefix, "\n")
  
  # Read the .mspec file as plain text
  lines <- readLines(mspec_path, warn = FALSE)
  
  # Find the line starting with files=
  idx <- grep("^files=", lines)
  
  if (length(idx) == 0) {
    cat("  Skipped: no files= line found.\n")
    next
  }
  
  # Usually just one such line
  i <- idx[1]
  current_line <- lines[i]
  
  # Extract the filenames listed after files=
  file_part <- sub("^files=", "", current_line)
  file_names <- strsplit(file_part, ",", fixed = TRUE)[[1]]
  file_names <- trimws(file_names)
  
  if (length(file_names) == 0) {
    cat("  Skipped: files= line is empty.\n")
    next
  }
  
  # Vector that will store the updated filenames
  new_file_names <- character(length(file_names))
  
  for (j in seq_along(file_names)) {
    old_name <- file_names[j]
    old_path <- file.path(folder, old_name)
    new_name <- paste0(prefix, old_name)
    new_path <- file.path(folder, new_name)
    
    # If the ORF file does not exist, warn and leave name
    # unchanged in the .mspec unless an already-renamed version
    # exists
    if (!file.exists(old_path)) {
      cat("  Missing ORF file:", old_name, "\n")
      
      # Maybe it was already renamed
      if (file.exists(new_path)) {
        cat("    Already renamed file found:", new_name, "\n")
        new_file_names[j] <- new_name
      } else {
        cat("    No matching file found. Leaving unchanged in .mspec.\n")
        new_file_names[j] <- old_name
      }
      next
    }
    
    # Safety: do not overwrite an existing file
    if (file.exists(new_path)) {
      cat("  Cannot rename", old_name, "->", new_name, 
          "(target already exists)\n")
      new_file_names[j] <- old_name
      next
    }
    
    ok <- file.rename(old_path, new_path)
    
    if (ok) {
      cat("  Renamed:", old_name, "->", new_name, "\n")
      new_file_names[j] <- new_name
    } else {
      cat("  Failed:", old_name, "->", new_name, "\n")
      new_file_names[j] <- old_name
    }
  }
  
  # Update the files= line in the .mspec
  lines[i] <- paste0("files=", paste(new_file_names, collapse = ","))
  
  # Write the modified .mspec back to disk
  writeLines(lines, mspec_path, useBytes = TRUE)
  cat("  Updated .mspec line.\n")
}

cat("\nDone.\n")

# END ----
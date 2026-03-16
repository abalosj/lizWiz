
# README – Batch Re-running of lizWiz output (4bins) to get output based on Podarcis vision

This set of three ImageJ macros allows batch re-running of the lizWiz pipeline on the same multispectral `.mspec` images used previously to generate ROI files corresponding to Dorsal, Ventral, left side and right side (ovs+flank) main ROIs. The system consists of one **recursive controller macro** and two **worker macros** that process Dorso-Ventral and Lateral images respectively.

## Files included

The workflow requires the following three macros:

```
reRun_lizWiz_recursive.ijm
reRun_lizWiz_DorVen_pitRob.ijm
reRun_lizWiz_lat_pitRob.ijm
```

### Role of each macro

**reRun_lizWiz_recursive.ijm**
Main controller macro.
Recursively scans the `.mspec` directory tree, determines whether each image is Dorso-Ventral or Lateral based on the folder name, finds the appropriate ROI files, and calls the appropriate worker macro.

**reRun_lizWiz_DorVen_pitRob.ijm**
Worker macro that processes **dorsal and ventral images**.

**reRun_lizWiz_lat_pitRob.ijm**
Worker macro that processes **lateral images**.

---

# Installation

1. Copy the three `.ijm` files into the **ImageJ plugins folder**.

Example:

```
ImageJ/plugins/
```

2. Restart ImageJ so the macros become available.

---

# Configuration (IMPORTANT)

Before running the recursive macro, open:

```
reRun_lizWiz_recursive.ijm
```

and modify **lines 8 and 9** so that they point to the correct location of the worker macros.

Example:

```
LAT_MACRO_PATH    = "C:/ImageJ/plugins/reRun_lizWiz_lat_pitRob.ijm";
DORVEN_MACRO_PATH = "C:/ImageJ/plugins/reRun_lizWiz_DorVen_pitRob.ijm";
```

Use **forward slashes (`/`)** in the paths.

---

# Required folder structure

The script assumes that `.mspec` images and ROI outputs follow the same hierarchical structure.

Example:

```
mspecs/
   PopulationA/
      D/
      V/
      LI/
      LD/

outputs/
   PopulationA/
      D/
      V/
      LI/
      LD/
```

Where:

* **D / V** → Dorso-ventral images
* **LI / LD** → Lateral images

The script also works with lowercase folder names, for example:

```
mspecs/
   PopulationA/
      d/
      v/
      l/
      r/

outputs/
   PopulationA/
      d/
      v/
      l/
      r/
```
Where:

* **d / v** → Dorso-ventral images
* **l / r** → Lateral images

The recursive macro detects which worker macro to use based on these folder names.

---

# Running the batch pipeline

1. Launch ImageJ.

2. Run the macro:

```
Plugins → Macros → reRun_lizWiz_recursive
```

3. The macro will ask you to select three folders:

### 1. `.mspec` root folder

Example:

```
.../mspecs/
```

### 2. ROI root folder

Example:

```
.../outputs/
```

This folder should contain the ROI zip files produced by the previous LizWiz analysis.

### 3. Output folder

Example:

```
.../out/
```

New LizWiz outputs will be written here, preserving the same folder structure as the input data.

---

# Automatic skipping of completed files

The recursive macro checks whether a result already exists before processing a file.

If the output folder already contains a file starting with:

```
Colour_*.csv
```

the corresponding `.mspec` image is **skipped** to avoid recomputing analyses that have already been completed.

Example log message:

```
SKIP (Colour csv already exists): .../x_vau_2023_tz_b4_r_cc/
```

---

# Typical workflow

1. Run the original LizWiz analysis to generate ROI files.
2. Use these macros to **re-run LizWiz analyses automatically** for all images.
3. Already processed individuals are skipped automatically, allowing safe re-runs if the batch was interrupted.

---


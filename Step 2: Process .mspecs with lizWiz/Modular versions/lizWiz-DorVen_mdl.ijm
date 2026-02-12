// =====================================================================================
// Multispectral Lizard Wizard — Refactored
// =====================================================================================
//
// PURPOSE:
//   Extract colour and pattern variables from .mspec images generated with the
//   MICA toolbox plugin for ImageJ.
//
// REQUIREMENTS:
//   - A folder containing raw images and .mspec files.
//   - MICA toolbox plugin installed in ImageJ.
//
// OUTPUT:
//   - Cone-catch colour measurements (CSV)
//   - ROI sets (ZIP)
//   - Binary masks and particle analysis tables (PNG, CSV)
//   - Pattern measurements with user-chosen adaptive thresholding
//
// AUTHORS:  Original by [original author], refactored for maintainability.
// =====================================================================================


// =====================================================================================
// CONFIGURATION — Edit these constants to adjust default behaviour
// =====================================================================================

// Cone-catch model used for spectral conversion
var CONE_CATCH_MODEL  = "Olympus 0 Silver Novoflex D65 to 4tramos D65";
var DESATURATION      = 0.010;
var REPLACE_VALUE     = 0.001;

// Default adaptive-thresholding parameters for melanin (MW channel)
var MEL_HIGH_PASS     = 36;
var MEL_LOW_PASS      = 16;
var MEL_THRESHOLD     = 0.90;

// Default adaptive-thresholding parameters for UV channel
var UV_HIGH_PASS      = 16;
var UV_LOW_PASS       = 150;
var UV_THRESHOLD      = 0.77;

// Minimum particle area (mm²) to keep after filtering
var MIN_PARTICLE_AREA = 0.08;

// Shrink factor when no particles are found (creates a near-zero placeholder ROI)
var SHRINK_FACTOR     = 0.001;

// Initial line coordinates for scale-bar selection (pixels)
var SCALE_LINE_X1 = 744;
var SCALE_LINE_Y1 = 576;
var SCALE_LINE_X2 = 1392;
var SCALE_LINE_Y2 = 588;

// Default polygon coordinates for body-region selection
var DEFAULT_POLYGON_X = newArray(1170,1134,1104,1122,1176,1518,2010,2424,2850,3120,3378,3684,3900,3948,3714,3264,2856,2646,2208,1812,1572,1368);
var DEFAULT_POLYGON_Y = newArray(1104,1290,1440,1566,1620,1638,1572,1536,1482,1452,1392,1386,1362,900,822,786,774,780,846,900,948,984);

// Enlarge offset (pixels) used in the second pass to mask outside region
var ENLARGE_OFFSET = 2;


// =====================================================================================
// HELPER FUNCTIONS
// =====================================================================================


// -------------------------------------------------------------------------------------
// getScaleFromSelection()
//   Measures the current selection (line or bounding box) and asks the user for
//   the known physical length. Returns values via global variables because
//   ImageJ macro language does not support returning multiple values from functions.
//
//   Sets globals: _scaleLength, _rulerLength, _scaleInfo
// -------------------------------------------------------------------------------------
var _scaleLength = 0;
var _rulerLength = 0;
var _scaleInfo   = "";

function getScaleFromSelection() {
    if (selectionType() == 5 || selectionType() == 6) {
        // Straight or segmented line — Pythagorean distance
        getSelectionCoordinates(xCoords, yCoords);
        _scaleLength = pow(pow(xCoords[0] - xCoords[1], 2) + pow(yCoords[0] - yCoords[1], 2), 0.5);
    } else {
        // Other shape — use average bounding-box dimensions
        waitForUser("The selection isn't a line, so the tool will take the average bounds (w+h)/2");
        getSelectionBounds(x, y, selWidth, selHeight);
        _scaleLength = (selWidth + selHeight) / 2;
    }

    Dialog.create("Scale Bar");
    Dialog.addMessage("How long is the scale bar?");
    Dialog.addNumber("Length, diameter or bounding box dimensions (e.g. in mm)", 10);
    Dialog.show();
    _rulerLength = Dialog.getNumber();

    if (!(_rulerLength >= 0 || _rulerLength <= 0)) {
        waitForUser("Error", "Please only enter numbers in the scale bar length");
        return;
    }

    roiManager("Add");
    roiManager("Select", 0);
    roiManager("Rename", "Scale Bar_" + _scaleLength + "_" + _rulerLength);
    _scaleInfo = getInfo("selection.name");
    run("Labels...", "color=white font=12 show use draw");
    print(_scaleInfo);
    run("Set Scale...", "distance=" + _scaleLength + " known=" + _rulerLength + " pixel=1 unit=mm global");
}


// -------------------------------------------------------------------------------------
// applyScale()
//   Applies a previously determined scale to the current image.
// -------------------------------------------------------------------------------------
function applyScale() {
    run("Set Scale...", "distance=" + _scaleLength + " known=" + _rulerLength + " pixel=1 unit=mm global");
}


// -------------------------------------------------------------------------------------
// selectBodyRegion()
//   Lets the user draw or adjust a polygon ROI for the body region.
//   Adds it to the ROI Manager as "x1" at position 1.
// -------------------------------------------------------------------------------------
function selectBodyRegion() {
    setTool("polygon");
    makePolygon(
        DEFAULT_POLYGON_X[0],  DEFAULT_POLYGON_Y[0],
        DEFAULT_POLYGON_X[1],  DEFAULT_POLYGON_Y[1],
        DEFAULT_POLYGON_X[2],  DEFAULT_POLYGON_Y[2],
        DEFAULT_POLYGON_X[3],  DEFAULT_POLYGON_Y[3],
        DEFAULT_POLYGON_X[4],  DEFAULT_POLYGON_Y[4],
        DEFAULT_POLYGON_X[5],  DEFAULT_POLYGON_Y[5],
        DEFAULT_POLYGON_X[6],  DEFAULT_POLYGON_Y[6],
        DEFAULT_POLYGON_X[7],  DEFAULT_POLYGON_Y[7],
        DEFAULT_POLYGON_X[8],  DEFAULT_POLYGON_Y[8],
        DEFAULT_POLYGON_X[9],  DEFAULT_POLYGON_Y[9],
        DEFAULT_POLYGON_X[10], DEFAULT_POLYGON_Y[10],
        DEFAULT_POLYGON_X[11], DEFAULT_POLYGON_Y[11],
        DEFAULT_POLYGON_X[12], DEFAULT_POLYGON_Y[12],
        DEFAULT_POLYGON_X[13], DEFAULT_POLYGON_Y[13],
        DEFAULT_POLYGON_X[14], DEFAULT_POLYGON_Y[14],
        DEFAULT_POLYGON_X[15], DEFAULT_POLYGON_Y[15],
        DEFAULT_POLYGON_X[16], DEFAULT_POLYGON_Y[16],
        DEFAULT_POLYGON_X[17], DEFAULT_POLYGON_Y[17],
        DEFAULT_POLYGON_X[18], DEFAULT_POLYGON_Y[18],
        DEFAULT_POLYGON_X[19], DEFAULT_POLYGON_Y[19],
        DEFAULT_POLYGON_X[20], DEFAULT_POLYGON_Y[20],
        DEFAULT_POLYGON_X[21], DEFAULT_POLYGON_Y[21]
    );
    waitForUser("Select areas", "Select the ROI and click OK or press cancel to stop");
    roiManager("Add");
    roiManager("Select", 1);
    roiManager("Rename", "x1");
}


// -------------------------------------------------------------------------------------
// maskOutsideROI(roiIndex)
//   Sets all pixels outside the given ROI to NaN across the entire stack.
//   This prevents artefacts from concave body outlines.
// -------------------------------------------------------------------------------------
function maskOutsideROI(roiIndex) {
    roiManager("Select", roiIndex);
    run("Make Inverse");
    run("Set...", "value=NaN stack");
    run("Make Inverse");
    roiManager("Show None");
}


// -------------------------------------------------------------------------------------
// maskOutsideROIWithEnlarge(roiIndex, offset)
//   Like maskOutsideROI but first enlarges the ROI by `offset` pixels,
//   then masks outside. Also shrinks back afterward.
// -------------------------------------------------------------------------------------
function maskOutsideROIWithEnlarge(roiIndex, offset) {
    roiManager("Select", roiIndex);
    run("Enlarge...", "enlarge=" + offset);
    roiManager("Update");
    run("Make Inverse");
    run("Set...", "value=NaN stack");
    run("Make Inverse");
    roiManager("Show None");
}

// -------------------------------------------------------------------------------------
// shrinkBackROI(roiIndex, offset)
//   Shrinks the ROI back after enlarging, masks outside again.
// -------------------------------------------------------------------------------------
function shrinkBackROI(roiIndex, offset) {
    roiManager("Select", roiIndex);
    run("Enlarge...", "enlarge=-" + offset);
    roiManager("Update");
    run("Make Inverse");
    run("Set...", "value=NaN stack");
    run("Make Inverse");
    roiManager("Show None");
}


// -------------------------------------------------------------------------------------
// findLargestParticleIndex()
//   Scans the current Results table (excluding the last 4 summary rows) to find
//   the row with the largest "Area" value.
//   Returns the index of that row.
// -------------------------------------------------------------------------------------
function findLargestParticleIndex() {
    maxArea = -1;
    idx = -1;
    for (n = 0; n < nResults - 4; n++) {
        area = getResult("Area", n);
        if (area > maxArea) {
            maxArea = area;
            idx = n;
        }
    }
    return idx;
}


// -------------------------------------------------------------------------------------
// closeWindowIfOpen(windowName)
//   Safely closes a named window if it is currently open.
// -------------------------------------------------------------------------------------
function closeWindowIfOpen(windowName) {
    if (isOpen(windowName)) {
        selectWindow(windowName);
        run("Close");
    }
}


// -------------------------------------------------------------------------------------
// closeResultsAndSummary()
//   Closes both "Results" and "Summary" windows if they exist.
// -------------------------------------------------------------------------------------
function closeResultsAndSummary() {
    closeWindowIfOpen("Results");
    closeWindowIfOpen("Summary");
}


// -------------------------------------------------------------------------------------
// filterParticlesFromAT(wholeRoiIndex, atRoiIndex, filteredName, shrinkName, smallName)
//
//   Core particle-filtering routine used after every Adaptive Thresholding step.
//
//   wholeRoiIndex : ROI Manager index of the whole-body region (e.g. "x1")
//   atRoiIndex    : ROI Manager index of the raw AT output ROI
//   filteredName  : name for the combined filtered ROI (e.g. "x1-melf")
//   shrinkName    : name if zero particles found (e.g. "x1-melf.shrink")
//   smallName     : name if only small particles found (e.g. "x1-melf2")
//
//   After this function, the AT ROI at `atRoiIndex` is replaced by a single
//   filtered ROI at position `atRoiIndex`.
// -------------------------------------------------------------------------------------
function filterParticlesFromAT(wholeRoiIndex, atRoiIndex, filteredName, shrinkName, smallName) {
    run("Set Measurements...", "area perimeter bounding fit shape feret's display redirect=None decimal=3");

    if (nImages == 0) return;

    nPreExistingROIs = roiManager("count");

    // Create binary mask from the AT contour
    roiManager("Select", atRoiIndex);
    run("Create Mask");

    // Analyse particles within the whole-body region, filtering by minimum area
    roiManager("Select", wholeRoiIndex);
    run("Analyze Particles...",
        "size=" + MIN_PARTICLE_AREA + "-Infinity circularity=0.00-1.00 show=[Overlay Masks] add composite");

    nParticles = roiManager("count");
    particleDiff = nParticles - nPreExistingROIs;

    if (particleDiff > 0) {
        // --- Case 1: Some particles pass the size filter ---
        print("Particles found for " + filteredName);

        indexes = newArray(particleDiff);
        for (j = nPreExistingROIs; j < nParticles; j++) {
            indexes[j - nPreExistingROIs] = j;
        }

        // Combine all qualifying particles into one ROI
        roiManager("select", indexes);
        roiManager("Combine");
        roiManager("Add");

        // Remove individual particle ROIs
        roiManager("Select", indexes);
        roiManager("Delete");

        // Rename combined ROI and remove the raw AT ROI
        roiManager("Select", nPreExistingROIs);
        roiManager("Rename", filteredName);
        roiManager("Select", atRoiIndex);
        roiManager("Delete");

    } else {
        // No particles above minimum area — check if there are any particles at all
        roiManager("Select", wholeRoiIndex);
        run("Analyze Particles...", "circularity=0.00-1.00 show=Overlay summarize add composite");

        nParticlesCheck = nResults;

        if (nParticlesCheck == 0) {
            // --- Case 2: Absolutely no particles — create a tiny placeholder ROI ---
            print("Zero particles in AT for " + filteredName + " — creating placeholder");

            roiManager("Select", wholeRoiIndex);
            run("Scale... ", "x=" + SHRINK_FACTOR + " y=" + SHRINK_FACTOR + " centered");
            roiManager("Add");
            roiManager("Select", nPreExistingROIs);
            roiManager("Rename", shrinkName);
            roiManager("Select", atRoiIndex);
            roiManager("Delete");

            closeWindowIfOpen("Summary");

        } else {
            // --- Case 3: Only small particles — keep the largest one ---
            print("Only small particles found for " + filteredName + " — retaining largest");

            run("Summarize");
            idx = findLargestParticleIndex();

            // Add the largest particle as a new ROI
            roiManager("Select", idx + nPreExistingROIs);
            roiManager("Add");

            // Delete all small-particle ROIs (keep only the new combined one)
            nRois = roiManager("Count");
            deleteRoi = newArray(nRois - nPreExistingROIs - 1);
            for (p = 0; p < deleteRoi.length; p++) {
                deleteRoi[p] = p + nPreExistingROIs;
            }
            roiManager("Select", deleteRoi);
            roiManager("Delete");

            // The largest-particle ROI is now at position `nPreExistingROIs`
            // but after deletion it sits at atRoiIndex+1; rename and clean up
            roiManager("Select", atRoiIndex + 1);
            roiManager("Rename", smallName);
            roiManager("Select", atRoiIndex);
            roiManager("Delete");

            closeResultsAndSummary();
        }
    }

    // Close the binary mask
    selectImage("Mask");
    close();
}


// -------------------------------------------------------------------------------------
// resolveOverlapAndBuildROIs(outputFolder, title, isSecondPass)
//
//   After melanin and UV filtering, this function:
//     1. Loads the saved melanin ROIs
//     2. Checks for spatial overlap between UV and melanin contours
//     3. Creates non-overlapping "mel2" and "col2" ROIs
//
//   outputFolder : path where ROI ZIPs were saved
//   title        : image title for file naming
//   isSecondPass : boolean, true if this is the user-thresholded pass
// -------------------------------------------------------------------------------------
function resolveOverlapAndBuildROIs(outputFolder, title) {
    // Remove redundant intermediate ROIs (keep scale bar and UV contour)
    roiManager("Select", newArray(1, 2));
    roiManager("Delete");

    // Reload the melanin-based ROIs
    roiManager("Open", outputFolder + "ROI_" + title + ".zip");

    // Check for spatial overlap between UV (index 1) and melanin (index 5)
    roiManager("Select", newArray(1, 5));
    roiManager("AND");

    if (selectionType() > -1) {
        // --- Overlap exists ---
        print("Overlap Found between UV and MEL");

        roiManager("Add");
        roiManager("Select", 6);
        roiManager("Rename", "overlap");

        // mel2 = melanin XOR overlap (remove overlapping pixels from melanin)
        roiManager("Select", newArray(5, 6));
        roiManager("XOR");
        roiManager("Add");
        roiManager("Select", 7);
        roiManager("Rename", "x1-mel2");

        // col2 = whole body XOR UV XOR mel2 (the remaining "colour" region)
        roiManager("Select", newArray(1, 3, 7));
        roiManager("XOR");
        roiManager("Add");
        roiManager("Select", 8);
        roiManager("Rename", "x1-col2");

        // Clean up temporary ROIs
        roiManager("Select", newArray(2, 4, 5, 6));
        roiManager("Delete");

    } else {
        // --- No overlap ---
        print("No overlap found between UV and MEL");

        roiManager("Select", 2);
        roiManager("Delete");
        roiManager("Select", 3);
        roiManager("Delete");

        // Reload to get correct ordering (scale bar, uv, x1, mel, col)
        roiManager("Open", outputFolder + "ROI_" + title + ".zip");
        roiManager("Select", newArray(4, 5, 7));
        roiManager("Delete");
        roiManager("Select", 3);
        roiManager("Rename", "x1-mel2");
        roiManager("Select", 4);
        roiManager("Rename", "x1-col2");

        // col2 still includes UV — remove it via XOR
        roiManager("Select", newArray(1, 2, 3));
        roiManager("XOR");
        roiManager("Add");
        roiManager("Select", 5);
        roiManager("Rename", "x1-col2");
        roiManager("Select", 4);
        roiManager("Delete");
    }
}


// -------------------------------------------------------------------------------------
// handleNoUVParticlesSecondPass(outputFolder, title)
//
//   When the second-pass UV adaptive thresholding finds no UV ROI at all,
//   this function creates a dummy UV ROI and rearranges the ROI manager
//   to maintain consistent ordering: [scale, uv, x1, mel, col].
// -------------------------------------------------------------------------------------
function handleNoUVParticlesSecondPass(outputFolder, title) {
    print("NO UV particles found by Adaptive Thresholding");

    roiManager("Select All");
    roiManager("Delete");

    // Reload melanin ROIs
    roiManager("Open", outputFolder + "ROI_" + title + ".zip");

    // Create a tiny dummy UV ROI
    makeRectangle(0, 0, 10, 10);
    roiManager("Add");
    roiManager("Select", roiManager("Count") - 1);
    roiManager("Rename", "x1-uv.2f.shrink");

    // Rearrange into correct order: [scale, uv, x1-all2, mel, col]
    // Duplicate and reorder entries 1-3 to sit after the UV dummy
    roiManager("Select", 1);
    roiManager("Add");
    roiManager("Select", 2);
    roiManager("Add");
    roiManager("Select", 3);
    roiManager("Add");
    roiManager("Select", 3);
    roiManager("Delete");
    roiManager("Select", 2);
    roiManager("Delete");
    roiManager("Select", 1);
    roiManager("Delete");

    roiManager("Select", 4);
    roiManager("Rename", "x1-mel2");
    roiManager("Select", 3);
    roiManager("Rename", "x1-col2");

    // Re-copy col2 at end to maintain expected count
    roiManager("Select", 3);
    roiManager("Add");
    roiManager("Select", 3);
    roiManager("Delete");
}


// -------------------------------------------------------------------------------------
// finaliseSegmentation(coneCatchTitle, ccName)
//   Restores normal LUT, renames the whole-body ROI, and prompts for inspection.
// -------------------------------------------------------------------------------------
function finaliseSegmentation(coneCatchTitle, ccName) {
    selectImage(coneCatchTitle);
    run("Invert LUTs");
    roiManager("Select", 2);
    roiManager("Rename", "x1-all2");
    roiManager("Show None");
    run("Set Measurements...", "display redirect=None decimal=3");
    selectImage(ccName);
    waitForUser("Examine segmentation",
        "The multispectral wizard lizard waved its wand\n" +
        "to unweave the wyrm's wavebands\n" +
        "Shall the incantations proceed?");
}


// -------------------------------------------------------------------------------------
// measureAndSaveColour(coneCatchTitle, outputFolder)
//   Measures all cone-catch channels across ROIs and saves colour CSV + ROI ZIP.
//   Returns the image title.
// -------------------------------------------------------------------------------------
function measureAndSaveColour(coneCatchTitle, outputFolder) {
    selectWindow("Log");
    saveAs("Text", outputFolder + coneCatchTitle + "_" + _scaleInfo + ".txt");

    selectWindow(coneCatchTitle);
    run("Measure ROIs");

    title = getTitle();
    saveAs("Results", outputFolder + "Colour_" + title + ".csv");
    return title;
}


// -------------------------------------------------------------------------------------
// analysePatternForROI(coneCatchTitle, roiIndex, wholeRoiIndex, outputFolder)
//
//   Creates a binary mask for the given ROI, runs particle analysis within the
//   whole-body region, and saves summary + per-particle CSV files and a PNG mask.
//
//   Returns an array: [maskFilePath, maskBaseName] for downstream cropping.
// -------------------------------------------------------------------------------------
function analysePatternForROI(coneCatchTitle, roiIndex, wholeRoiIndex, outputFolder) {
    run("Set Measurements...", "area perimeter bounding fit shape feret's display redirect=None decimal=3");

    selectWindow(coneCatchTitle);
    title = getTitle();

    roiManager("Select", roiIndex);
    sel = getInfo("selection.name");

    run("Create Mask");
    rename(title + "_" + sel);
    maskTitle = getTitle();
    saveAs("PNG", outputFolder + maskTitle);

    maskFilePath = outputFolder + maskTitle + ".png";
    maskBaseName = outputFolder + maskTitle;

    roiManager("Select", wholeRoiIndex);
    run("Analyze Particles...",
        "size=0-Infinity circularity=0.0-1.00 show=Overlay clear summarize composite");
    saveAs("Results", outputFolder + "Summary_" + maskTitle + ".csv");

    run("Summarize");
    saveAs("Results", outputFolder + "Area_by_particle_" + maskTitle + ".csv");

    close("Summary_" + maskTitle + ".csv");
    close("Area_by_particle_" + maskTitle + ".csv");

    return maskTitle;
}


// -------------------------------------------------------------------------------------
// saveAreaAllROIs(coneCatchTitle, roiIndices, outputFolder, baseName)
//   Measures area for a set of ROIs and saves the results.
// -------------------------------------------------------------------------------------
function saveAreaAllROIs(coneCatchTitle, roiIndices, outputFolder, baseName) {
    run("Set Measurements...", "area display redirect=None decimal=3");
    roiManager("Select", roiIndices);
    roiManager("Multi Measure");
    saveAs("Results", outputFolder + "Area_all_rois_" + baseName + ".csv");
    close("Area_all_rois_*");
}


// -------------------------------------------------------------------------------------
// userCropPattern(maskFilePath, maskBaseName, roiFilePath)
//   Lets the user select a rectangular crop from the melanin mask for pattern
//   extraction. Loops until the user is satisfied or cancels.
// -------------------------------------------------------------------------------------
function userCropPattern(maskFilePath, maskBaseName, roiFilePath) {
    OKcrop = false;
    while (OKcrop == false) {
        open(maskFilePath);
        run("ROI Manager...");
        roiManager("Open", roiFilePath);

        // Remove the first 4 ROIs (scale, uv, x1, mel) to show only col
        for (d = 0; d < 4; d++) {
            roiManager("Select", 0);
            roiManager("Delete");
        }
        roiManager("Show All");
        setTool("Rectangular");
        waitForUser("select area");

        if (selectionType() == 0) {
            run("Crop");
            Dialog.create("Pattern extraction");
            Dialog.addCheckbox("is this ok?", false);
            Dialog.show();
            OKcrop = Dialog.getCheckbox();
            if (OKcrop == true) {
                saveAs("PNG", maskBaseName + "_pat");
            } else {
                roiManager("Deselect");
                roiManager("Delete");
                close("*");
            }
        } else {
            // User did not make a rectangular selection — skip cropping
            OKcrop = true;
        }
    }
    roiManager("Deselect");
    roiManager("Delete");
    close("*");
}


// -------------------------------------------------------------------------------------
// askAdaptiveThresholdParams()
//   Interactive loop: lets the user try different AT parameters on the MW channel
//   until satisfied. Returns the argument string used.
//   Sets global _atArguments.
// -------------------------------------------------------------------------------------
var _atArguments = "";

function askAdaptiveThresholdParams() {
    OKparams = false;
    while (OKparams == false) {
        Dialog.create("Adaptive Thresholding");
        Dialog.addNumber("High_Pass", MEL_HIGH_PASS);
        Dialog.addNumber("Low_Pass",  MEL_LOW_PASS);
        Dialog.addNumber("Threshold", MEL_THRESHOLD);
        Dialog.show();

        hp = Dialog.getNumber();
        lp = Dialog.getNumber();
        th = Dialog.getNumber();

        _atArguments = "high_pass=" + hp + " low_pass=" + lp + " threshold=" + th + " image=MW";
        print(_atArguments);
        run("Adaptive Thresholding", _atArguments);

        Dialog.create("Adaptive Thresholding");
        Dialog.addCheckbox("is this ok?", false);
        Dialog.show();
        OKparams = Dialog.getCheckbox();

        if (OKparams == false) {
            roiManager("Select", 3);
            roiManager("Delete");
            roiManager("Select", 2);
            roiManager("Delete");
        }
    }
}


// =====================================================================================
// PASS 1 — DEFAULT THRESHOLDING
// =====================================================================================
//   Processes the image with fixed default AT parameters, performs melanin and UV
//   segmentation, resolves overlap, measures colour and pattern.
//
//   Parameters:
//     ccName, coneCatchTitle : identifiers of the cone-catch image
//     newOutputFolder        : output directory for this specimen
// =====================================================================================
function runPass1(ccName, coneCatchTitle, newOutputFolder) {

    // ---- Body region selection ----
    selectWindow(coneCatchTitle);
    selectBodyRegion();

    // ---- Mask outside body ----
    maskOutsideROI(1);

    // ---- Melanin: Adaptive Thresholding on MW channel ----
    run("Adaptive Thresholding",
        "high_pass=" + MEL_HIGH_PASS +
        " low_pass=" + MEL_LOW_PASS +
        " threshold=" + MEL_THRESHOLD +
        " image=MW");

    filterParticlesFromAT(1, 3, "x1-melf", "x1-melf.shrink", "x1-melf2");

    // ---- Save intermediate ROIs ----
    title = getTitle();
    roiManager("Select", newArray(0, 1, 2, 3));
    roiManager("Save", newOutputFolder + "ROI_" + title + ".zip");

    // ---- Prepare for UV thresholding ----
    roiManager("Select", newArray(2, 3));
    roiManager("Delete");

    selectImage(coneCatchTitle);
    run("Invert LUTs");
    roiManager("Select", 1);

    // ---- UV: Adaptive Thresholding ----
    setSlice(1);
    run("Enhance Contrast...", "saturated=4");
    run("Adaptive Thresholding",
        "high_pass=" + UV_HIGH_PASS +
        " low_pass=" + UV_LOW_PASS +
        " threshold=" + UV_THRESHOLD +
        " image=UV");

    filterParticlesFromAT(1, 3, "x1-uv.2", "x1-uv.2f.shrink", "x1-uv.2f");

    // ---- Resolve mel/UV overlap and create col2 ----
    resolveOverlapAndBuildROIs(newOutputFolder, title);

    // ---- Finalise and measure ----
    finaliseSegmentation(coneCatchTitle, ccName);
    title = measureAndSaveColour(coneCatchTitle, newOutputFolder);

    // Save final ROI set
    roiManager("Select", newArray(0, 1, 2, 3, 4));
    roiManager("Save", newOutputFolder + "ROI_" + title + ".zip");
    roinameh = newOutputFolder + "ROI_" + title + ".zip";

    // ---- Pattern analysis: UV ----
    uvMaskTitle = analysePatternForROI(coneCatchTitle, 1, 2, newOutputFolder);

    // ---- Area of all 4 ROIs ----
    titleNoUV = replace(uvMaskTitle, "-uv.2", "");
    saveAreaAllROIs(coneCatchTitle, newArray(1, 2, 3, 4), newOutputFolder, titleNoUV);

    // ---- Pattern analysis: Melanin ----
    selectWindow(coneCatchTitle);
    title = getTitle();
    roiManager("Select", 3);
    sel = getInfo("selection.name");
    run("Create Mask");
    rename(title + "_" + sel);
    melMaskTitle = getTitle();
    saveAs("PNG", newOutputFolder + melMaskTitle);
    masknameh = newOutputFolder + melMaskTitle + ".png";
    nameh = newOutputFolder + melMaskTitle;

    roiManager("Select", 2);
    run("Analyze Particles...",
        "size=0-Infinity circularity=0.0-1.00 show=Overlay clear summarize composite");
    saveAs("Results", newOutputFolder + "Summary_" + melMaskTitle + ".csv");
    run("Summarize");
    saveAs("Results", newOutputFolder + "Area_by_particle_" + melMaskTitle + ".csv");

    close("Summary_" + melMaskTitle + ".csv");
    closeWindowIfOpen("Results");
    close("Area_by_particle_" + melMaskTitle + ".csv");

    // Clean up
    roiManager("Deselect");
    roiManager("Delete");
    run("Close");
    close(coneCatchTitle);
    close("*png");
}


// =====================================================================================
// PASS 2 — USER-CHOSEN THRESHOLDING
// =====================================================================================
//   Repeats the analysis using user-specified AT parameters and the original
//   duplicate cone-catch image. Also includes interactive pattern cropping.
//
//   Parameters:
//     ccName, coneCatchTitle : will be reassigned from the duplicate image
//     newOutputFolder        : base output folder (a subfolder is created)
//     roinameh               : path to the ROI ZIP from Pass 1
// =====================================================================================
function runPass2(ccName, parentOutputFolder) {

    newOutputFolder = parentOutputFolder + "/pattern_measurements/";
    File.makeDirectory(newOutputFolder);

    // Activate the duplicate cone-catch saved at the start
    selectWindow(ccName + "cc-ori");
    rename(ccName + "cc");
    coneCatchTitle = getTitle();

    // ---- Recover the body-region ROI from Pass 1 ----
    // We scan the saved ROIs and keep only "x1-all2" (the whole-body ROI)
    run("ROI Manager...");
    // Find and open the most recent ROI file from parent folder
    parentList = getFileList(parentOutputFolder);
    roinameh = "";
    for (f = 0; f < parentList.length; f++) {
        if (startsWith(parentList[f], "ROI_") && endsWith(parentList[f], ".zip")) {
            roinameh = parentOutputFolder + parentList[f];
        }
    }
    roiManager("Open", roinameh);
    roiManager("Show All");

    // Remove all ROIs except "x1-all2"
    nroihc = roiManager("count");
    for (ihc = nroihc - 1; ihc > 0; ihc--) {
        roiManager("Select", ihc);
        rName = Roi.getName();
        if (matches(rName, "x1-all2")) {
            continue;
        } else {
            roiManager("Delete");
        }
    }

    // ---- Apply scale ----
    applyScale();

    // ---- Rename body region ----
    selectWindow(coneCatchTitle);
    roiManager("Select", 1);
    roiManager("Rename", "x1");

    // ---- Mask outside with enlarge/shrink padding ----
    maskOutsideROIWithEnlarge(1, ENLARGE_OFFSET);
    roiManager("Select", 1);

    // ---- Interactive Adaptive Thresholding for melanin ----
    askAdaptiveThresholdParams();
    File.append(_atArguments, newOutputFolder + "Thresholding_values.txt");

    // Shrink ROI back and re-mask
    shrinkBackROI(1, ENLARGE_OFFSET);

    // ---- Filter melanin particles ----
    filterParticlesFromAT(1, 3, "x1-melf", "x1-melf.shrink", "x1-melf2");

    // ---- Build xanthophore (non-melanin body) ROI ----
    melRoiIdx = 3;
    nAfterFilter = roiManager("count");
    if (nAfterFilter > 3) {
        // Create xanthophore = x1 XOR melf
        roiManager("Select", newArray(1, melRoiIdx));
        roiManager("XOR");
        roiManager("Add");
        roiManager("Select", nAfterFilter);
        roiManager("Rename", "x1-xanf");

        // Rearrange so mel comes after xan
        roiManager("Select", 2);
        roiManager("Delete");

        roiManager("Select", 2);
        roiManager("Add");
        roiManager("Select", 2);
        roiManager("Delete");
    }

    // ---- Save intermediate ROIs ----
    title = getTitle();
    roiManager("Select", newArray(0, 1, 2, 3));
    roiManager("Save", newOutputFolder + "ROI_" + title + ".zip");

    // ---- Prepare for UV thresholding ----
    roiManager("Select", newArray(2, 3));
    roiManager("Delete");

    selectImage(coneCatchTitle);
    run("Invert LUTs");
    roiManager("Select", 1);

    // ---- UV Adaptive Thresholding ----
    setSlice(1);
    run("Enhance Contrast...", "saturated=4");
    run("Adaptive Thresholding",
        "high_pass=" + UV_HIGH_PASS +
        " low_pass=" + UV_LOW_PASS +
        " threshold=" + UV_THRESHOLD +
        " image=UV");

    if (roiManager("count") == 4) {
        // UV AT produced a result — filter it
        filterParticlesFromAT(1, 3, "x1-uv.2", "x1-uv.2f.shrink", "x1-uv.2f");
        resolveOverlapAndBuildROIs(newOutputFolder, title);
    } else {
        // No UV ROI was created
        handleNoUVParticlesSecondPass(newOutputFolder, title);
    }

    // ---- Define named indices for clarity ----
    BAR = 0;  UV = 1;  X1 = 2;  MEL = 3;  COL = 4;

    // ---- Finalise segmentation ----
    selectImage(coneCatchTitle);
    run("Invert LUTs");
    roiManager("Select", X1);
    roiManager("Rename", "x1-all2");
    roiManager("Show None");
    run("Set Measurements...", "display redirect=None decimal=3");
    selectImage(ccName);

    waitForUser("Examine segmentation",
        "The multispectral wizard lizard waved its wand\n" +
        "to unweave the wyrm's wavebands\n" +
        "Shall the incantations proceed?");

    // ---- Save colour measurements ----
    selectWindow("Log");
    saveAs("Text", newOutputFolder + coneCatchTitle + "_" + _scaleInfo + ".txt");

    selectWindow(coneCatchTitle);
    run("Measure ROIs");

    title = getTitle();
    saveAs("Results", newOutputFolder + "Colour_" + title + ".csv");

    roiManager("Select", newArray(1, roiManager("count") - 1));
    roiManager("Save", newOutputFolder + "ROI_" + title + ".zip");
    roinameh2 = newOutputFolder + "ROI_" + title + ".zip";

    // ---- Pattern analysis: UV ----
    uvMaskTitle = analysePatternForROI(coneCatchTitle, UV, X1, newOutputFolder);

    // ---- Area of all ROIs ----
    titleNoUV = replace(uvMaskTitle, "-uv.2", "");
    saveAreaAllROIs(coneCatchTitle, newArray(UV, X1, MEL, COL), newOutputFolder, titleNoUV);

    // ---- Pattern analysis: Melanin ----
    run("Set Measurements...", "area perimeter bounding fit shape feret's display redirect=None decimal=3");
    selectWindow(coneCatchTitle);
    title = getTitle();
    roiManager("Select", MEL);
    sel = getInfo("selection.name");
    run("Create Mask");
    rename(title + "_" + sel);
    melMaskTitle = getTitle();
    saveAs("PNG", newOutputFolder + melMaskTitle);
    masknameh = newOutputFolder + melMaskTitle + ".png";
    nameh = newOutputFolder + melMaskTitle;

    roiManager("Select", X1);
    run("Analyze Particles...",
        "size=0-Infinity circularity=0.0-1.00 show=Overlay clear summarize composite");
    saveAs("Results", newOutputFolder + "Summary_" + melMaskTitle + ".csv");
    run("Summarize");
    saveAs("Results", newOutputFolder + "Area_by_particle_" + melMaskTitle + ".csv");

    close("Summary_" + melMaskTitle + ".csv");
    closeWindowIfOpen("Results");
    close("Area_by_particle_" + melMaskTitle + ".csv");

    roiManager("Deselect");
    roiManager("Delete");
    close("*");

    // ---- Interactive pattern cropping ----
    userCropPattern(masknameh, nameh, roinameh2);
}


// =====================================================================================
// MAIN MACRO
// =====================================================================================
macro "Multispectral Lizard Wizard" {

    // ---- Select input and output directories ----
    input  = replace(getDirectory("Choose input Directory"),  "\\", "/");
    output = replace(getDirectory("Choose output Directory"), "\\", "/");
    list   = getFileList(input);

    // ---- Process each .mspec file ----
    for (i = 0; i < list.length; i++) {

        if (!endsWith(list[i], ".mspec")) continue;

        ccName = replace(list[i], ".mspec", "");
        newOutputFolder = output + ccName + "cc/";

        // Skip already-processed specimens
        if (File.isDirectory(newOutputFolder)) {
            print("Folder already exists: " + newOutputFolder);
            continue;
        }

        File.makeDirectory(newOutputFolder);

        // ---- Load and convert to cone catch ----
        path = input + list[i];
        run("Load Multispectral Image",
            "select=[" + path + "] image=[Linear Normalised Reflectance Stack]");
        run("Convert to Cone Catch",
            "model=[" + CONE_CATCH_MODEL + "]" +
            " desaturate desaturation=" + DESATURATION +
            " remove replace=" + REPLACE_VALUE);
        run("Hide Overlay");
        setSlice(3);

        // Keep an original duplicate for the second pass
        rename(ccName + "cc-ori");
        run("Duplicate...", "duplicate");
        rename(ccName + "cc");
        coneCatchTitle = getTitle();

        // ---- Set scale interactively ----
        setTool("line");
        makeLine(SCALE_LINE_X1, SCALE_LINE_Y1, SCALE_LINE_X2, SCALE_LINE_Y2);
        waitForUser("Set Scale", "Draw a line and click OK or press cancel to stop");
        getScaleFromSelection();

        // ---- Pass 1: Default thresholding ----
        runPass1(ccName, coneCatchTitle, newOutputFolder);

        // ---- Pass 2: User-chosen thresholding + pattern cropping ----
        runPass2(ccName, newOutputFolder);
    }

    waitForUser("Congratulations, you've reached the end of the script!",
        "It's 2046, the world is a barren and toxic wasteland after three decades of water wars\n" +
        "(catastrophic atomic fallout caused the 2027-2037 decade to unfold twice due to a temporal wormhole).\n" +
        "Podarcis is just a name that brings you sweet memories of rare feasts in the early days of the apocalypse.\n" +
        "Damn, they were tasty.\n" +
        "And colourful.\n" +
        "Green ones were easy to spot against the dull gray ash that covered the dry Mediterranean basin.\n" +
        "You need to quit all that daydreaming tho, if you really want to save the kid.\n" +
        "Ready your machete and come with me.\n" +
        "We must leave the safehouse and collect berries.");
}

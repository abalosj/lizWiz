// =====================================================================================
// Multispectral Lizard Wizard — Unified Library
// =====================================================================================
//
// PURPOSE:
//   Extract colour and pattern variables from .mspec images generated with the
//   MICA toolbox plugin for ImageJ.
//
// This file contains TWO macros that share a common function library:
//   1. "Multispectral Lizard Wizard"       — Dorso-ventral analysis (2-pass)
//   2. "Multispectral Lizard Wizard-lat"   — Lateral analysis (OVS + Flank, 2-pass)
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
// AUTHORS:
//   - Javier Abalos (Original)
//   - Halley Cano-Fernández
//
// =====================================================================================


// =====================================================================================
// CONFIGURATION — Edit these constants to adjust default behaviour
// =====================================================================================

// Cone-catch model used for spectral conversion
var CONE_CATCH_MODEL = "Olympus 0 Silver Novoflex D65 to 4tramos D65";
var DESATURATION     = 0.010;
var REPLACE_VALUE    = 0.001;

// Default adaptive-thresholding parameters for melanin (MW channel)
var MEL_HIGH_PASS  = 36;
var MEL_LOW_PASS   = 16;
var MEL_THRESHOLD  = 0.90;

// Default adaptive-thresholding parameters for UV channel
var UV_HIGH_PASS   = 16;
var UV_LOW_PASS    = 150;
var UV_THRESHOLD   = 0.77;

// Minimum particle area (mm²) to keep after filtering
var MIN_PARTICLE_AREA = 0.08;

// Shrink factor when no particles are found (creates a near-zero placeholder ROI)
var SHRINK_FACTOR = 0.001;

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

// Flank scale factor for computing flank region from lateral
var FLANK_SCALE_FACTOR = 1.2;


// =====================================================================================
// GLOBAL STATE  (ImageJ macro language has no multi-return; globals bridge functions)
// =====================================================================================
var _scaleLength  = 0;
var _rulerLength  = 0;
var _scaleInfo    = "";
var _atArguments  = "";


// #####################################################################################
//
//                         SHARED HELPER FUNCTIONS
//
//   Used by both DorVen and Lateral macros
//
// #####################################################################################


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
// findLargestParticleIndex(nSkipRows)
//   Scans the current Results table (excluding the last nSkipRows rows) to find
//   the row with the largest "Area" value.
//   Returns the row index (0-based).
// -------------------------------------------------------------------------------------
function findLargestParticleIndex(nSkipRows) {
    maxArea = -1;
    idx = -1;
    for (n = 0; n < nResults - nSkipRows; n++) {
        area = getResult("Area", n);
        if (area > maxArea) {
            maxArea = area;
            idx = n;
		}
	}
    return idx;
}


// -------------------------------------------------------------------------------------
// getScaleFromSelection()
//   Measures the current selection (line or bounding box) and asks the user for
//   the known physical length.
//
//   Sets globals: _scaleLength, _rulerLength, _scaleInfo
// -------------------------------------------------------------------------------------
function getScaleFromSelection() {
    if (selectionType() == 5 || selectionType() == 6) {
        getSelectionCoordinates(xCoords, yCoords);
        _scaleLength = pow(pow(xCoords[0] - xCoords[1], 2) + pow(yCoords[0] - yCoords[1], 2), 0.5);
		} else {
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
    applyScale();
}


// -------------------------------------------------------------------------------------
// applyScale()
//   (Re-)applies the previously determined scale to the current image.
// -------------------------------------------------------------------------------------
function applyScale() {
    run("Set Scale...", "distance=" + _scaleLength + " known=" + _rulerLength + " pixel=1 unit=mm global");
}


// -------------------------------------------------------------------------------------
// loadAndConvertToConeCatch(inputPath, ccName)
//   Loads an .mspec file, converts to cone catch, creates an original-backup
//   duplicate ("ccName+cc-ori") and a working copy ("ccName+cc").
//   Returns the title of the working copy via getTitle().
// -------------------------------------------------------------------------------------
function loadAndConvertToConeCatch(inputPath, ccName) {
    run("Load Multispectral Image",
	"select=[" + inputPath + "] image=[Linear Normalised Reflectance Stack]");
    run("Convert to Cone Catch",
        "model=[" + CONE_CATCH_MODEL + "]" +
        " desaturate desaturation=" + DESATURATION +
	" remove replace=" + REPLACE_VALUE);
    run("Hide Overlay");
    setSlice(3);
	
    // Keep an untouched backup for the second pass
    rename(ccName + "cc-ori");
    run("Duplicate...", "duplicate");
    rename(ccName + "cc");
}


// -------------------------------------------------------------------------------------
// promptScaleSelection()
//   Shows the line tool with default coordinates and waits for the user to draw
//   a scale line, then calls getScaleFromSelection().
// -------------------------------------------------------------------------------------
function promptScaleSelection() {
    setTool("line");
    makeLine(SCALE_LINE_X1, SCALE_LINE_Y1, SCALE_LINE_X2, SCALE_LINE_Y2);
    waitForUser("Set Scale", "Draw a line and click OK or press cancel to stop");
    getScaleFromSelection();
}


// -------------------------------------------------------------------------------------
// selectBodyRegion(regionName)
//   Lets the user draw or adjust a polygon ROI for the body region.
//   Adds it to the ROI Manager at position 1 with the given name.
// -------------------------------------------------------------------------------------
function selectBodyRegion(regionName) {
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
    roiManager("Rename", regionName);
}


// -------------------------------------------------------------------------------------
// maskOutsideROI(roiIndex)
//   Sets all pixels outside the given ROI to NaN across the entire stack.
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
//   Enlarges the ROI by `offset` pixels, then masks outside.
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
//   Shrinks the ROI back by `offset` pixels and masks outside again.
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
// filterParticlesFromAT(wholeRoiIndex, atRoiIndex, filteredName, shrinkName, smallName)
//
//   Core particle-filtering routine used after every Adaptive Thresholding step.
//   Handles three cases:
//     1. Particles above MIN_PARTICLE_AREA  → combine into one ROI (filteredName)
//     2. Zero particles at all              → shrink placeholder ROI (shrinkName)
//     3. Only small particles               → keep the largest one   (smallName)
//
//   After this function the AT ROI at `atRoiIndex` is replaced by a single
//   filtered ROI at the same position.
//
//   Used by: DorVen (both passes), Lateral (both passes)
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
		
        roiManager("select", indexes);
        roiManager("Combine");
        roiManager("Add");
		
        roiManager("Select", indexes);
        roiManager("Delete");
		
        roiManager("Select", nPreExistingROIs);
        roiManager("Rename", filteredName);
        roiManager("Select", atRoiIndex);
        roiManager("Delete");
		
		} else {
        // No particles above minimum area — run unfiltered analysis
        roiManager("Select", wholeRoiIndex);
        run("Analyze Particles...", "circularity=0.00-1.00 show=Overlay summarize add composite");
		
        nParticlesCheck = nResults;
		
        if (nParticlesCheck == 0) {
            // --- Case 2: Absolutely no particles — create a tiny placeholder ---
            print("Zero particles in AT for " + filteredName + " --- creating placeholder");
			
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
            print("Only small particles found for " + filteredName + " --- retaining largest");
			
            run("Summarize");
            // After Summarize, the last 4 rows are Mean, SD, Max, Min
            idx = findLargestParticleIndex(4);
			
            roiManager("Select", idx + nPreExistingROIs);
            roiManager("Add");
			
            // Delete all small-particle ROIs
            nRois = roiManager("Count");
            deleteRoi = newArray(nRois - nPreExistingROIs - 1);
            for (p = 0; p < deleteRoi.length; p++) {
                deleteRoi[p] = p + nPreExistingROIs;
			}
            roiManager("Select", deleteRoi);
            roiManager("Delete");
			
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
// fixMelUvOverlap(roiFilePath, melName, colName)
//
//   Resolves the possible overlap between melanin and UV ROIs and creates
//   corrected "mel2" and "col2" ROIs.
//
//   Expects before call: ROI Manager contains [scale, UV_contour, ...]
//   After call:   ROI Manager contains [scale, UV, area, mel2, col2]
//
//   Parameters:
//     roiFilePath : path to the ROI ZIP with [scale, area, col, mel]
//     melName     : name for the corrected melanin ROI (e.g. "x1-mel2", "lat-mel2")
//     colName     : name for the corrected colour ROI  (e.g. "x1-col2", "lat-col2")
//
//   Used by: DorVen (both passes) and Lateral (both passes)
// -------------------------------------------------------------------------------------
function fixMelUvOverlap(roiFilePath, melName, colName) {
	
    // Load the melanin-based ROIs [scale, area, col, mel]
    roiManager("Open", roiFilePath);
	
    // Check for overlap between UV (index 1) and mel (index 5)
    roiManager("Select", newArray(1, 5));
    roiManager("AND");
	
    if (selectionType() > -1) {
        // --- Overlap exists ---
        print("Overlap Found between UV and MEL");
		
        roiManager("Add");
        roiManager("Select", 6);
        roiManager("Rename", "overlap");
		
        // mel2 = melanin XOR overlap
        roiManager("Select", newArray(5, 6));
        roiManager("XOR");
        roiManager("Add");
        roiManager("Select", 7);
        roiManager("Rename", melName);
		
        // col2 = whole body XOR UV XOR mel2
        roiManager("Select", newArray(1, 3, 7));
        roiManager("XOR");
        roiManager("Add");
        roiManager("Select", 8);
        roiManager("Rename", colName);
		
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
		
        // Reload to get correct ordering
        roiManager("Open", roiFilePath);
        roiManager("Select", newArray(4, 5, 7));
        roiManager("Delete");
		
        roiManager("Select", 3);
        roiManager("Rename", melName);
        roiManager("Select", 4);
        roiManager("Rename", colName);
		
        // col2 still includes UV — remove via XOR
        roiManager("Select", newArray(1, 2, 3));
        roiManager("XOR");
        roiManager("Add");
        roiManager("Select", 5);
        roiManager("Rename", colName);
        roiManager("Select", 4);
        roiManager("Delete");
	}
}


// -------------------------------------------------------------------------------------
// runDefaultMelAT()
//   Runs Adaptive Thresholding with default melanin parameters on the MW channel.
// -------------------------------------------------------------------------------------
function runDefaultMelAT() {
    run("Adaptive Thresholding",
        "high_pass=" + MEL_HIGH_PASS +
        " low_pass=" + MEL_LOW_PASS +
        " threshold=" + MEL_THRESHOLD +
	" image=MW");
}


// -------------------------------------------------------------------------------------
// runDefaultUvAT()
//   Prepares the UV slice and runs Adaptive Thresholding with default UV parameters.
// -------------------------------------------------------------------------------------
function runDefaultUvAT() {
    setSlice(1);
    run("Enhance Contrast...", "saturated=4");
    run("Adaptive Thresholding",
        "high_pass=" + UV_HIGH_PASS +
        " low_pass=" + UV_LOW_PASS +
        " threshold=" + UV_THRESHOLD +
	" image=UV");
}


// -------------------------------------------------------------------------------------
// askAdaptiveThresholdParams(channel, defaultHP, defaultLP, defaultTH)
//
//   Interactive loop: lets the user try different AT parameters until satisfied.
//   Sets global _atArguments to the final argument string.
//
//   Parameters:
//     channel   : "MW" or "UV"
//     defaultHP : default high-pass value
//     defaultLP : default low-pass value
//     defaultTH : default threshold value
// -------------------------------------------------------------------------------------
function askAdaptiveThresholdParams(channel, defaultHP, defaultLP, defaultTH) {
    OKparams = false;
    while (OKparams == false) {
        Dialog.create("Adaptive Thresholding (" + channel + ")");
        Dialog.addNumber("High_Pass", defaultHP);
        Dialog.addNumber("Low_Pass",  defaultLP);
        Dialog.addNumber("Threshold", defaultTH);
        Dialog.show();
		
        hp = Dialog.getNumber();
        lp = Dialog.getNumber();
        th = Dialog.getNumber();
		
        _atArguments = "high_pass=" + hp + " low_pass=" + lp + " threshold=" + th + " image=" + channel;
        print(_atArguments);
        run("Adaptive Thresholding", _atArguments);
		
        Dialog.create("Adaptive Thresholding (" + channel + ")");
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


// -------------------------------------------------------------------------------------
// analysePatternForROI(coneCatchTitle, roiIndex, wholeRoiIndex, outputFolder)
//
//   Creates a binary mask for the given ROI, runs particle analysis within the
//   whole-body region, and saves summary + per-particle CSV files and a PNG mask.
//   Returns the mask title string.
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
// saveAreaAllROIs(roiIndices, outputFolder, baseName)
//   Measures area for a set of ROIs and saves the results.
// -------------------------------------------------------------------------------------
function saveAreaAllROIs(roiIndices, outputFolder, baseName) {
    run("Set Measurements...", "area display redirect=None decimal=3");
    roiManager("Select", roiIndices);
    roiManager("Multi Measure");
    saveAs("Results", outputFolder + "Area_all_rois_" + baseName + ".csv");
    close("Area_all_rois_*");
}


// -------------------------------------------------------------------------------------
// analyzeParticlesOnMasks(coneCatchTitle, newOutputFolder)
//
//   Performs particle analysis on binary masks for both UV (index 1) and
//   melanin (index 3) ROIs within the whole-body region (index 2).
//   Saves PNG masks, summary CSVs, per-particle CSVs, and combined area CSV.
//   Cleans up all ROIs at the end.
//
//   Used by: Lateral macro (OVS and Flank sub-regions)
// -------------------------------------------------------------------------------------
function analyzeParticlesOnMasks(coneCatchTitle, newOutputFolder) {
	
    // ---- UV pattern analysis ----
    uvMaskTitle = analysePatternForROI(coneCatchTitle, 1, 2, newOutputFolder);
	
    // ---- Area of all 4 ROIs ----
    titleBase = replace(uvMaskTitle, "-uv.2", "");
    titleBase = replace(titleBase, "-NOuv.2", "");
    saveAreaAllROIs(newArray(1, 2, 3, 4), newOutputFolder, titleBase);
	
    // ---- Melanin pattern analysis ----
    run("Set Measurements...", "area perimeter bounding fit shape feret's display redirect=None decimal=3");
    selectWindow(coneCatchTitle);
    title = getTitle();
    roiManager("Select", 3);
    sel = getInfo("selection.name");
    run("Create Mask");
    rename(title + "_" + sel);
    melTitle = getTitle();
    saveAs("PNG", newOutputFolder + melTitle);
	
    roiManager("Select", 2);
    run("Analyze Particles...",
	"size=0-Infinity circularity=0.0-1.00 show=Overlay clear summarize composite");
    saveAs("Results", newOutputFolder + "Summary_" + melTitle + ".csv");
    run("Summarize");
    saveAs("Results", newOutputFolder + "Area_by_particle_" + melTitle + ".csv");
	
    close("Summary_" + melTitle + ".csv");
    close("Area_by_particle_" + melTitle + ".csv");
    closeWindowIfOpen("Results");
    roiManager("Deselect");
    roiManager("Delete");
}


// -------------------------------------------------------------------------------------
// extractSubRegionROIs(prefix, label)
//
//   Intersects UV (1), area (2), melanin (3), colour (4) ROIs with a sub-region
//   ROI (5) to produce sub-region-specific ROIs.
//   Deletes the whole-area ROIs (1-5) afterwards.
//
//   Used by: Lateral macro (OVS and Flank extraction)
// -------------------------------------------------------------------------------------
function extractSubRegionROIs(prefix, label) {
	
    // UV ∩ sub-region
    roiManager("Select", newArray(1, 2, 5));
    roiManager("AND");
    if (selectionType() > -1) {
        roiManager("Add");
        roiManager("Select", 6);
        roiManager("Rename", prefix + "-uv.2");
        print("UV in " + label);
		} else {
        roiManager("Select", newArray(2, 5));
        roiManager("AND");
        roiManager("Add");
        roiManager("Select", 6);
        roiManager("Rename", prefix + "-NOuv.2");
        print("NO UV in " + label);
	}
	
    // Area ∩ sub-region
    roiManager("Select", newArray(2, 5));
    roiManager("AND");
    roiManager("Add");
    roiManager("Select", 7);
    roiManager("Rename", prefix + "-all2");
	
    // Melanin ∩ sub-region
    roiManager("Select", newArray(2, 3, 5));
    roiManager("AND");
    if (selectionType() > -1) {
        roiManager("Add");
        roiManager("Select", 8);
        roiManager("Rename", prefix + "-mel2");
        print("Mel in " + label);
		} else {
        roiManager("Select", newArray(2, 5));
        roiManager("AND");
        roiManager("Add");
        roiManager("Select", 8);
        roiManager("Rename", prefix + "-NOmel2");
        print("NO Mel in " + label);
	}
	
    // Colour ∩ sub-region
    roiManager("Select", newArray(2, 4, 5));
    roiManager("AND");
    if (selectionType() > -1) {
        roiManager("Add");
        roiManager("Select", 9);
        roiManager("Rename", prefix + "-col2");
        roiManager("Show None");
        print("Col in " + label);
		} else {
        roiManager("Select", newArray(2, 5));
        roiManager("AND");
        roiManager("Add");
        roiManager("Select", 9);
        roiManager("Rename", prefix + "-NOcol2");
        print("NO Col in " + label);
	}
	
    // Delete whole-area ROIs
    roiManager("Select", newArray(1, 2, 3, 4, 5));
    roiManager("Delete");
}


// -------------------------------------------------------------------------------------
// measureSubRegion(coneCatchTitle, newOutputFolder, regionSuffix)
//
//   Measures cone-catch colour for the current sub-region ROIs (0-4),
//   saves colour CSV and ROI ZIP. Returns the image title.
//
//   Used by: Lateral macro (OVS and Flank)
// -------------------------------------------------------------------------------------
function measureSubRegion(coneCatchTitle, newOutputFolder, regionSuffix) {
    selectImage(coneCatchTitle);
    roiManager("Select", 2);
    roiManager("Rename", regionSuffix + "-all2");
    roiManager("Show None");
    run("Set Measurements...", "display redirect=None decimal=3");
	
    selectWindow(coneCatchTitle);
    run("Measure ROIs");
	
    title = getTitle();
    saveAs("Results", newOutputFolder + "Colour_" + title + "_" + regionSuffix + ".csv");
    roiManager("Select", newArray(0, 1, 2, 3, 4));
    roiManager("Save", newOutputFolder + "ROI_" + title + "_" + regionSuffix + ".zip");
	
    return title;
}


// -------------------------------------------------------------------------------------
// extractFlankFromLateral(coneCatchTitle, newOutputFolder, title)
//
//   Extracts the Flank sub-region from the Lateral view by:
//     1. Duplicating the image
//     2. Loading lateral + OVS ROIs
//     3. Scaling lateral to create a bounding region
//     4. Subtracting OVS from the bounding region
//     5. Intersecting with lateral to get the flank
//     6. Calling extractSubRegionROIs("flk", "Flank")
//
//   Used by: Lateral macro (both passes)
// -------------------------------------------------------------------------------------
function extractFlankFromLateral(coneCatchTitle, newOutputFolder, title) {
	
    selectWindow(coneCatchTitle);
    title = getTitle();
	
    // Duplicate image for flank extraction
    run("Duplicate...", "ignore duplicate");
    selectImage(coneCatchTitle + "-1");
	
    // Default polygon for reference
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
	
    // Load lateral + OVS ROIs
    roiManager("Open", newOutputFolder + "ROI_" + title + "_lat.zip");
    roiManager("Open", newOutputFolder + "ROI_" + title + "_ovs.zip");
    roiManager("Select", 6);
    roiManager("Delete");
	
    // Scale lateral region to create bounding region for flank
    roiManager("Show None");
    roiManager("Select", 2);
    run("Scale... ", "x=" + FLANK_SCALE_FACTOR + " y=" + FLANK_SCALE_FACTOR + " centered");
    roiManager("Add");
    roiManager("Select", 10);
    roiManager("Rename", "ff");
	
    // Subtract OVS from flank bounding region
    roiManager("Select", newArray(5, 10));
    roiManager("AND");
    roiManager("Add");
    roiManager("Select", 11);
    roiManager("Rename", "overlap_ff_oo");
	
    roiManager("Select", newArray(10, 11));
    roiManager("XOR");
    roiManager("Add");
    roiManager("Select", 12);
    roiManager("Rename", "ff_no_oo");
	
    // Intersect with lateral to get final flank region
    roiManager("Select", newArray(2, 12));
    roiManager("AND");
    roiManager("Add");
    roiManager("Select", 13);
    roiManager("Rename", "ff_no_oo_no_lat");
	
    // Delete construction ROIs
    roiManager("Select", newArray(5, 6, 7, 8, 9, 10, 11, 12));
    roiManager("Delete");
	
    // Extract sub-region ROIs for flank
    extractSubRegionROIs("flk", "Flank");
}


// -------------------------------------------------------------------------------------
// userCropPattern(maskFilePath, maskBaseName, roiFilePath)
//   Lets the user select a rectangular crop from the melanin mask for pattern
//   extraction. Loops until satisfied or cancelled.
//   Used by: DorVen macro (Pass 2)
// -------------------------------------------------------------------------------------
function userCropPattern(maskFilePath, maskBaseName, roiFilePath) {
    OKcrop = false;
    while (OKcrop == false) {
        open(maskFilePath);
        run("ROI Manager...");
        roiManager("Open", roiFilePath);
		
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
            OKcrop = true;
		}
	}
    roiManager("Deselect");
    roiManager("Delete");
    close("*");
}


// -------------------------------------------------------------------------------------
// saveLogAndColour(coneCatchTitle, outputFolder)
//   Saves the Log window and measures + saves colour CSV. Returns image title.
// -------------------------------------------------------------------------------------
function saveLogAndColour(coneCatchTitle, outputFolder) {
    selectWindow("Log");
    saveAs("Text", outputFolder + coneCatchTitle + "_" + _scaleInfo + ".txt");
	
    selectWindow(coneCatchTitle);
    run("Measure ROIs");
	
    title = getTitle();
    saveAs("Results", outputFolder + "Colour_" + title + ".csv");
    return title;
}


// -------------------------------------------------------------------------------------
// saveMelPatternAnalysis(coneCatchTitle, melRoiIdx, wholeRoiIdx, outputFolder)
//   Creates mask, runs particle analysis for melanin, saves results.
//   Returns array-like info via globals since IJM only returns one value.
//   Sets: _melMaskFilePath, _melMaskBaseName
// -------------------------------------------------------------------------------------
var _melMaskFilePath = "";
var _melMaskBaseName = "";

function saveMelPatternAnalysis(coneCatchTitle, melRoiIdx, wholeRoiIdx, outputFolder) {
    run("Set Measurements...", "area perimeter bounding fit shape feret's display redirect=None decimal=3");
    selectWindow(coneCatchTitle);
    title = getTitle();
    roiManager("Select", melRoiIdx);
    sel = getInfo("selection.name");
    run("Create Mask");
    rename(title + "_" + sel);
    melMaskTitle = getTitle();
    saveAs("PNG", outputFolder + melMaskTitle);
    _melMaskFilePath = outputFolder + melMaskTitle + ".png";
    _melMaskBaseName = outputFolder + melMaskTitle;
	
    roiManager("Select", wholeRoiIdx);
    run("Analyze Particles...",
	"size=0-Infinity circularity=0.0-1.00 show=Overlay clear summarize composite");
    saveAs("Results", outputFolder + "Summary_" + melMaskTitle + ".csv");
    run("Summarize");
    saveAs("Results", outputFolder + "Area_by_particle_" + melMaskTitle + ".csv");
	
    close("Summary_" + melMaskTitle + ".csv");
    closeWindowIfOpen("Results");
    close("Area_by_particle_" + melMaskTitle + ".csv");
}


// #####################################################################################
//
//                      DORVEN-SPECIFIC FUNCTIONS
//
// #####################################################################################


// -------------------------------------------------------------------------------------
// handleNoUVParticlesSecondPass(outputFolder, title)
//   When Pass 2 UV AT finds no UV ROI at all, creates a dummy UV ROI and
//   rearranges the ROI manager to: [scale, uv, x1, mel, col].
// -------------------------------------------------------------------------------------
function handleNoUVParticlesSecondPass(outputFolder, title) {
    print("NO UV particles found by Adaptive Thresholding");
	
    roiManager("Select All");
    roiManager("Delete");
	
    roiManager("Open", outputFolder + "ROI_" + title + ".zip");
	
    // Tiny dummy UV ROI
    makeRectangle(0, 0, 10, 10);
    roiManager("Add");
    roiManager("Select", roiManager("Count") - 1);
    roiManager("Rename", "x1-uv.2f.shrink");
	
    // Rearrange into correct order
    roiManager("Select", 1);  roiManager("Add");
    roiManager("Select", 2);  roiManager("Add");
    roiManager("Select", 3);  roiManager("Add");
    roiManager("Select", 3);  roiManager("Delete");
    roiManager("Select", 2);  roiManager("Delete");
    roiManager("Select", 1);  roiManager("Delete");
	
    roiManager("Select", 4);  roiManager("Rename", "x1-mel2");
    roiManager("Select", 3);  roiManager("Rename", "x1-col2");
	
    roiManager("Select", 3);  roiManager("Add");
    roiManager("Select", 3);  roiManager("Delete");
}


// -------------------------------------------------------------------------------------
// resolveOverlapAndBuildROIs(outputFolder, title)
//   Wrapper that removes intermediate ROIs, then delegates to fixMelUvOverlap
//   with DorVen-specific ROI names.
// -------------------------------------------------------------------------------------
function resolveOverlapAndBuildROIs(outputFolder, title) {
    // Remove redundant intermediate ROIs first
    roiManager("Select", newArray(1, 2));
    roiManager("Delete");
	
    fixMelUvOverlap(outputFolder + "ROI_" + title + ".zip", "x1-mel2", "x1-col2");
}


// -------------------------------------------------------------------------------------
// finaliseSegmentation(coneCatchTitle, ccName)
//   Restores normal LUT, renames whole-body ROI, prompts for inspection.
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


// =====================================================================================
// DorVen PASS 1 — DEFAULT THRESHOLDING
// =====================================================================================
function runDorVenPass1(ccName, coneCatchTitle, newOutputFolder) {
	
    selectWindow(coneCatchTitle);
    selectBodyRegion("x1");
    maskOutsideROI(1);
	
    // ---- Melanin AT ----
    runDefaultMelAT();
    filterParticlesFromAT(1, 3, "x1-melf", "x1-melf.shrink", "x1-melf2");
	
    // ---- Save intermediate ROIs ----
    title = getTitle();
    roiManager("Select", newArray(0, 1, 2, 3));
    roiManager("Save", newOutputFolder + "ROI_" + title + ".zip");
	
    // ---- UV AT ----
    roiManager("Select", newArray(2, 3));
    roiManager("Delete");
    selectImage(coneCatchTitle);
    run("Invert LUTs");
    roiManager("Select", 1);
	
    runDefaultUvAT();
    filterParticlesFromAT(1, 3, "x1-uv.2", "x1-uv.2f.shrink", "x1-uv.2f");
	
    // ---- Resolve overlap ----
    resolveOverlapAndBuildROIs(newOutputFolder, title);
	
    // ---- Finalise and measure ----
    finaliseSegmentation(coneCatchTitle, ccName);
    title = saveLogAndColour(coneCatchTitle, newOutputFolder);
	
    roiManager("Select", newArray(0, 1, 2, 3, 4));
    roiManager("Save", newOutputFolder + "ROI_" + title + ".zip");
	
    // ---- Pattern analysis: UV ----
    uvMaskTitle = analysePatternForROI(coneCatchTitle, 1, 2, newOutputFolder);
    titleNoUV = replace(uvMaskTitle, "-uv.2", "");
    saveAreaAllROIs(newArray(1, 2, 3, 4), newOutputFolder, titleNoUV);
	
    // ---- Pattern analysis: Melanin ----
    saveMelPatternAnalysis(coneCatchTitle, 3, 2, newOutputFolder);
	
    // ---- Clean up ----
    roiManager("Deselect");
    roiManager("Delete");
    run("Close");
    close(coneCatchTitle);
    close("*png");
}


// =====================================================================================
// DorVen PASS 2 — USER-CHOSEN THRESHOLDING
// =====================================================================================
function runDorVenPass2(ccName, parentOutputFolder) {
	
    newOutputFolder = parentOutputFolder + "/pattern_measurements/";
    File.makeDirectory(newOutputFolder);
	
    // ---- Activate the backup cone-catch ----
    selectWindow(ccName + "cc-ori");
    rename(ccName + "cc");
    coneCatchTitle = getTitle();
	
    // ---- Recover body-region ROI from Pass 1 ----
    run("ROI Manager...");
    parentList = getFileList(parentOutputFolder);
    roinameh = "";
    for (f = 0; f < parentList.length; f++) {
        if (startsWith(parentList[f], "ROI_") && endsWith(parentList[f], ".zip")) {
            roinameh = parentOutputFolder + parentList[f];
		}
	}
    roiManager("Open", roinameh);
    roiManager("Show All");
	
    // Keep only "x1-all2"
    nroihc = roiManager("count");
    for (ihc = nroihc - 1; ihc > 0; ihc--) {
        roiManager("Select", ihc);
        rName = Roi.getName();
        if (matches(rName, "x1-all2")) continue;
        roiManager("Delete");
	}
	
    applyScale();
	
    selectWindow(coneCatchTitle);
    roiManager("Select", 1);
    roiManager("Rename", "x1");
	
    // ---- Interactive Mel AT with enlargement ----
    maskOutsideROIWithEnlarge(1, ENLARGE_OFFSET);
    roiManager("Select", 1);
	
    askAdaptiveThresholdParams("MW", MEL_HIGH_PASS, MEL_LOW_PASS, MEL_THRESHOLD);
    File.append(_atArguments, newOutputFolder + "Thresholding_values.txt");
	
    shrinkBackROI(1, ENLARGE_OFFSET);
	
    filterParticlesFromAT(1, 3, "x1-melf", "x1-melf.shrink", "x1-melf2");
	
    // ---- Build xanthophore ROI ----
    nAfterFilter = roiManager("count");
    if (nAfterFilter > 3) {
        roiManager("Select", newArray(1, 3));
        roiManager("XOR");
        roiManager("Add");
        roiManager("Select", nAfterFilter);
        roiManager("Rename", "x1-xanf");
		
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
	
    // ---- UV AT ----
    roiManager("Select", newArray(2, 3));
    roiManager("Delete");
    selectImage(coneCatchTitle);
    run("Invert LUTs");
    roiManager("Select", 1);
	
    runDefaultUvAT();
	
    if (roiManager("count") == 4) {
        filterParticlesFromAT(1, 3, "x1-uv.2", "x1-uv.2f.shrink", "x1-uv.2f");
        resolveOverlapAndBuildROIs(newOutputFolder, title);
		} else {
        handleNoUVParticlesSecondPass(newOutputFolder, title);
	}
	
    // ---- Named indices ----
    UV = 1;  X1 = 2;  MEL = 3;  COL = 4;
	
    // ---- Finalise ----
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
	
    // ---- Save colour ----
    selectWindow("Log");
    saveAs("Text", newOutputFolder + coneCatchTitle + "_" + _scaleInfo + ".txt");
    selectWindow(coneCatchTitle);
    run("Measure ROIs");
    title = getTitle();
    saveAs("Results", newOutputFolder + "Colour_" + title + ".csv");
	
    roiManager("Select", newArray(1, roiManager("count") - 1));
    roiManager("Save", newOutputFolder + "ROI_" + title + ".zip");
    roinameh2 = newOutputFolder + "ROI_" + title + ".zip";
	
    // ---- UV pattern analysis ----
    uvMaskTitle = analysePatternForROI(coneCatchTitle, UV, X1, newOutputFolder);
    titleNoUV = replace(uvMaskTitle, "-uv.2", "");
    saveAreaAllROIs(newArray(UV, X1, MEL, COL), newOutputFolder, titleNoUV);
	
    // ---- Mel pattern analysis ----
    saveMelPatternAnalysis(coneCatchTitle, MEL, X1, newOutputFolder);
	
    roiManager("Deselect");
    roiManager("Delete");
    close("*");
	
    // ---- Interactive pattern cropping ----
    userCropPattern(_melMaskFilePath, _melMaskBaseName, roinameh2);
}


// #####################################################################################
//
//                       LATERAL-SPECIFIC FUNCTIONS
//
// #####################################################################################


// -------------------------------------------------------------------------------------
// runLatSegmentation(coneCatchTitle, newOutputFolder, melFilterName1, melFilterName2, uvName)
//
//   Core segmentation for Lateral: Mel AT → filter → save → UV AT → filter →
//   delete redundant → fix overlap. Used by both Lat passes.
//
//   Returns the image title after segmentation.
// -------------------------------------------------------------------------------------
function runLatSegmentation(coneCatchTitle, newOutputFolder, melFilterName1, melFilterName2, uvName) {
	
    // ---- Melanin AT ----
    runDefaultMelAT();
    filterParticlesFromAT(1, 3, melFilterName1, melFilterName1 + ".shrink", melFilterName2);
	
    // ---- Save intermediate ROIs ----
    title = getTitle();
    roiManager("Select", newArray(0, 1, 2, 3));
    roiManager("Save", newOutputFolder + "ROI_" + title + ".zip");
	
    // ---- UV AT ----
    roiManager("Select", newArray(2, 3));
    roiManager("Delete");
	
    run("Duplicate...", "ignore duplicate");
    selectImage(coneCatchTitle + "-1");
    run("Invert LUTs");
    roiManager("Select", 1);
	
    runDefaultUvAT();
    filterParticlesFromAT(1, 3, uvName, uvName, "UV");
	
    // ---- Delete redundant, fix overlap ----
    roiManager("Select", newArray(1, 2));
    roiManager("Delete");
	
    fixMelUvOverlap(newOutputFolder + "ROI_" + title + ".zip", "lat-mel2", "lat-col2");
	
    return title;
}


// -------------------------------------------------------------------------------------
// processOVSRegion(coneCatchTitle, newOutputFolder, title)
//   Prompts user to select OVS, extracts sub-region ROIs, measures and saves.
// -------------------------------------------------------------------------------------
function processOVSRegion(coneCatchTitle, newOutputFolder, title) {
    selectWindow(coneCatchTitle);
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
    roiManager("Show None");
    waitForUser("Select OVS AREA", "Select the OVS ROI (OUTSIDE OF LATERAL ROI)\nand click OK or press cancel to stop");
    roiManager("Add");
    roiManager("Select", 5);
    roiManager("Rename", "oo");
    roiManager("Select", newArray(0, 1, 2, 3, 4, 5));
    roiManager("Save", newOutputFolder + "ROI_" + title + "_lat.zip");
	
    extractSubRegionROIs("ovs", "OVS");
	
    // Close duplicate if open
    closeWindowIfOpen(coneCatchTitle + "-1");
	
    title = measureSubRegion(coneCatchTitle, newOutputFolder, "ovs");
    analyzeParticlesOnMasks(coneCatchTitle, newOutputFolder);
	
    return title;
}


// -------------------------------------------------------------------------------------
// processOVSRegionFromSaved(coneCatchTitle, newOutputFolder, ooFilePath)
//   Like processOVSRegion but loads the OVS ROI from a previously saved file
//   instead of prompting the user. Used in Pass 2.
// -------------------------------------------------------------------------------------
function processOVSRegionFromSaved(coneCatchTitle, newOutputFolder, ooFilePath) {
    selectWindow(coneCatchTitle);
	
    run("ROI Manager...");
    roiManager("Open", ooFilePath);
	
    extractSubRegionROIs("ovs", "OVS");
	
    closeWindowIfOpen(coneCatchTitle + "-1");
	
    title = measureSubRegion(coneCatchTitle, newOutputFolder, "ovs");
    analyzeParticlesOnMasks(coneCatchTitle, newOutputFolder);
	
    return title;
}


// -------------------------------------------------------------------------------------
// processFlankRegion(coneCatchTitle, newOutputFolder, title)
//   Extracts flank, measures, saves, consolidates all ROIs.
// -------------------------------------------------------------------------------------
function processFlankRegion(coneCatchTitle, newOutputFolder, title) {
	
    extractFlankFromLateral(coneCatchTitle, newOutputFolder, title);
	
    // Finalise flank
    selectImage(coneCatchTitle);
    roiManager("Select", 2);
    roiManager("Rename", "flk-all2");
    roiManager("Show None");
    run("Set Measurements...", "display redirect=None decimal=3");
	
    close(coneCatchTitle + "-1");
	
    // Save log
    selectWindow("Log");
    saveAs("Text", newOutputFolder + coneCatchTitle + "_" + _scaleInfo + ".txt");
	
    // Measure and save
    selectWindow(coneCatchTitle);
    run("Measure ROIs");
    title = getTitle();
    saveAs("Results", newOutputFolder + "Colour_" + title + "_flk.csv");
    roiManager("Select", newArray(0, 1, 2, 3, 4));
    roiManager("Save", newOutputFolder + "ROI_" + title + "_flk.zip");
	
    // Consolidate all ROI sets into one master ZIP
    roiManager("Deselect");
    roiManager("Delete");
    roiManager("Open", newOutputFolder + "ROI_" + title + "_lat.zip");
    roiManager("Open", newOutputFolder + "ROI_" + title + "_ovs.zip");
    roiManager("Open", newOutputFolder + "ROI_" + title + "_flk.zip");
    roiManager("Save", newOutputFolder + "ROI_" + title + ".zip");
	
    // Load flank ROIs for pattern analysis
    roiManager("Deselect");
    roiManager("Delete");
    roiManager("Open", newOutputFolder + "ROI_" + title + "_flk.zip");
	
    analyzeParticlesOnMasks(coneCatchTitle, newOutputFolder);
}


// =====================================================================================
// Lateral PASS 1 — DEFAULT THRESHOLDING
// =====================================================================================
function runLatPass1(ccName, coneCatchTitle, newOutputFolder) {
	
    // ---- Body region selection ----
    selectWindow(coneCatchTitle);
    selectBodyRegion("lat");
    maskOutsideROI(1);
	
    // ---- Segmentation (mel + UV + overlap) ----
    title = runLatSegmentation(coneCatchTitle, newOutputFolder, "flk-melf", "flk-melf2", "lat-uv.2");
	
    // ---- OVS ----
    title = processOVSRegion(coneCatchTitle, newOutputFolder, title);
	
    // ---- Flank ----
    processFlankRegion(coneCatchTitle, newOutputFolder, title);
	
    // ---- Clean up ----
    run("Close");
    close(coneCatchTitle);
    close("*png");
}


// =====================================================================================
// Lateral PASS 2 — USER-CHOSEN THRESHOLDING
// =====================================================================================
function runLatPass2(ccName, parentOutputFolder) {
	
    newOutputFolder = parentOutputFolder + "/pattern_measurements/";
    File.makeDirectory(newOutputFolder);
	
    // ---- Activate backup cone-catch ----
    selectWindow(ccName + "cc-ori");
    rename(ccName + "cc");
    coneCatchTitle = getTitle();
    title = coneCatchTitle;
	
    // ---- Save the OVS ROI from Pass 1 for reuse ----
    run("ROI Manager...");
    roiManager("Open", parentOutputFolder + "ROI_" + title + "_lat.zip");
    roiManager("Select", newArray(0, 1, 2, 3, 4));
    roiManager("Delete");
    roiManager("Save", parentOutputFolder + "ROI_" + title + "_oo.zip");
	
    // ---- Load lateral ROI ----
    roiManager("Delete");
    roiManager("Open", parentOutputFolder + "ROI_" + title + "_lat.zip");
    roiManager("Show All");
	
    // Keep only "lat"
    nRoisToClean = roiManager("count");
    for (iRoi = nRoisToClean - 1; iRoi > 0; iRoi--) {
        roiManager("Select", iRoi);
        rName = Roi.getName();
        if (matches(rName, "lat")) continue;
        roiManager("Delete");
	}
	
    applyScale();
	
    selectWindow(coneCatchTitle);
    roiManager("Select", 1);
    roiManager("Rename", "lat");
	
    // ---- Duplicate for later UV processing ----
    run("Duplicate...", "ignore duplicate");
    selectWindow(coneCatchTitle);
	
    // ---- Interactive Mel AT with enlargement ----
    maskOutsideROIWithEnlarge(1, ENLARGE_OFFSET);
    roiManager("Select", 1);
	
    askAdaptiveThresholdParams("MW", MEL_HIGH_PASS, MEL_LOW_PASS, MEL_THRESHOLD);
    File.append(_atArguments, newOutputFolder + "Thresholding_values_mel.txt");
	
    shrinkBackROI(1, ENLARGE_OFFSET);
	
    // ---- Filter Mel particles ----
    filterParticlesFromAT(1, 3, "flk-melf", "flk-melf.shrink", "flk-melf2");
	
    // ---- Save intermediate ROIs ----
    title = getTitle();
    roiManager("Select", newArray(0, 1, 2, 3));
    roiManager("Save", newOutputFolder + "ROI_" + title + ".zip");
	
    // ---- Prepare for interactive UV AT ----
    roiManager("Select", newArray(2, 3));
    roiManager("Delete");
    roiManager("Deselect");
    roiManager("Delete");
    roiManager("Open", newOutputFolder + "ROI_" + title + ".zip");
    roiManager("Select", newArray(2, 3));
    roiManager("Delete");
	
    selectImage(coneCatchTitle + "-1");
    run("Invert LUTs");
    setSlice(1);
    run("Enhance Contrast...", "saturated=4");
	
    // Enlarge for UV AT
    maskOutsideROIWithEnlarge(1, ENLARGE_OFFSET);
    roiManager("Select", 1);
	
    // ---- Interactive UV AT ----
    askAdaptiveThresholdParams("UV", UV_HIGH_PASS, UV_LOW_PASS, UV_THRESHOLD);
    File.append(_atArguments, newOutputFolder + "Thresholding_values_uv.txt");
	
    shrinkBackROI(1, ENLARGE_OFFSET);
	
    // ---- Filter UV particles ----
    filterParticlesFromAT(1, 3, "lat-uv.2", "lat-uv.2.shrink", "lat-uv.2");
	
    // ---- Delete redundant, fix overlap ----
    roiManager("Select", newArray(1, 2));
    roiManager("Delete");
	
    fixMelUvOverlap(newOutputFolder + "ROI_" + title + ".zip", "lat-mel2", "lat-col2");
	
    // ---- Save 2nd-pass LAT ROIs with OVS appended ----
    roiManager("Open", parentOutputFolder + "ROI_" + title + "_oo.zip");
    roiManager("Select", newArray(0, 1, 2, 3, 4, 5));
    roiManager("Save", newOutputFolder + "ROI_" + title + "_lat.zip");
    roiManager("Select", 5);
    roiManager("Delete");
	
    // ---- OVS (from saved) ----
    selectWindow(coneCatchTitle);
    title = processOVSRegionFromSaved(coneCatchTitle, newOutputFolder,
	parentOutputFolder + "ROI_" + title + "_oo.zip");
	
    // ---- Flank ----
    processFlankRegion(coneCatchTitle, newOutputFolder, title);
	
    close("*");
}

// ---- How to act if image is dorsal or ventral (initially selected ROI is not subdivided) ----
function runDorVenWizard() {
    input  = replace(getDirectory("Choose input Directory"),  "\\", "/");
    output = replace(getDirectory("Choose output Directory"), "\\", "/");
    list   = getFileList(input);
	
    for (i = 0; i < list.length; i++) {
        if (!endsWith(list[i], ".mspec")) continue;
		
        ccName = replace(list[i], ".mspec", "");
        newOutputFolder = output + ccName + "cc/";
		
        if (File.isDirectory(newOutputFolder)) {
            print("Folder already exists: " + newOutputFolder);
            continue;
		}
        File.makeDirectory(newOutputFolder);
		
        path = input + list[i];
        loadAndConvertToConeCatch(path, ccName);
        coneCatchTitle = getTitle();
		
        promptScaleSelection();
		
        runDorVenPass1(ccName, coneCatchTitle, newOutputFolder);
        runDorVenPass2(ccName, newOutputFolder);
	}
	
        waitForUser("Congratulations, you've reached the end of the script!",
        "It's 2046, the world is a barren and toxic wasteland after three decades of water wars\n" +
        "(catastrophic atomic fallout caused the 2027-2037 decade to unfold twice due to a temporal wormhole).\n" +
        "Podarcis is just a name that brings you sweet memories of rare feasts in the early days of the apocalypse.\n" +
        "Damn, they were tasty.\nAnd colourful.\n" +
        "Green ones were easy to spot against the dull gray ash that covered the dry Mediterranean basin.\n" +
        "You need to quit all that daydreaming tho, if you really want to save the kid.\n" +
	"Ready your machete and come with me.\nWe must leave the safehouse and collect berries.");
}

// ---- How to act if image is dorsal or ventral (initially selected ROI is not subdivided) ----
function runLatWizard() {
    input  = replace(getDirectory("Choose input Directory"),  "\\", "/");
    output = replace(getDirectory("Choose output Directory"), "\\", "/");
    list   = getFileList(input);
	
    for (i = 0; i < list.length; i++) {
        if (!endsWith(list[i], ".mspec")) continue;
		
        ccName = replace(list[i], ".mspec", "");
        newOutputFolder = output + ccName + "cc/";
		
        if (File.isDirectory(newOutputFolder)) {
            print("Folder already exists: " + newOutputFolder);
            continue;
		}
        File.makeDirectory(newOutputFolder);
		
        path = input + list[i];
        loadAndConvertToConeCatch(path, ccName);
        coneCatchTitle = getTitle();
		
        promptScaleSelection();
		
        runLatPass1(ccName, coneCatchTitle, newOutputFolder);
        runLatPass2(ccName, newOutputFolder);
	}
	
        waitForUser("Congratulations, you've reached the end of the script!",
        "It's 2046, the world is a barren and toxic wasteland after three decades of water wars\n" +
        "(catastrophic atomic fallout caused the 2027-2037 decade to unfold twice due to a temporal wormhole).\n" +
        "Podarcis is just a name that brings you sweet memories of rare feasts in the early days of the apocalypse.\n" +
        "Damn, they were tasty.\nAnd colourful.\n" +
        "Green ones were easy to spot against the dull gray ash that covered the dry Mediterranean basin.\n" +
        "You need to quit all that daydreaming tho, if you really want to save the kid.\n" +
	"Ready your machete and come with me.\nWe must leave the safehouse and collect berries.");
}

// #####################################################################################
//
//                           MACRO ENTRY POINTS
//
// #####################################################################################


macro "Multispectral Lizard Wizard (Launcher)" {

    Dialog.create("Choose view");
    Dialog.addChoice("Image type:", newArray(
        "Dorsal/Ventral (Dor-Ven)",
        "Lateral (Lat)"
    ), "Dorsal/Ventral (Dor-Ven)");
    Dialog.show();

    choice = Dialog.getChoice();

    if (choice == "Dorsal/Ventral (Dor-Ven)") {
        runDorVenWizard();
    } else {
        runLatWizard();
    }

}

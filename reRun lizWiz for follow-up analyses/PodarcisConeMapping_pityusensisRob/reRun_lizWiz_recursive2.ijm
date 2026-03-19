// MASTER: recursively process .mspec files
// - chooses DorVen if any path segment is D/d/V/v
// - chooses Lat if any path segment is LI/LD/li/ld/l/r/L/R
// - finds ROI zip in mirrored folder under ROI root (fallback to global search)
// - mirrors folder structure into output root
//
// IMPORTANT: set these to the actual paths of your two worker macros:
LAT_MACRO_PATH  = "C:/Users/abalo/Desktop/ImageJ/plugins/reRun_lizWiz_lat_pitRob.ijm";
DORVEN_MACRO_PATH = "C:/Users/abalo/Desktop/ImageJ/plugins/reRun_lizWiz_DorVen_pitRob.ijm";



macro "Rerun_MLW_MASTER_recursive_auto" {
	
    mspecRoot = getDirectory("Choose MAIN .mspec root folder");
    roiRoot   = getDirectory("Choose MAIN ROI .zip root folder");
    outRoot   = getDirectory("Choose MAIN output folder");
	
    mspecRoot = replace(mspecRoot, "\\", "/");
    roiRoot   = replace(roiRoot, "\\", "/");
    outRoot   = replace(outRoot, "\\", "/");
	
    if (!endsWith(mspecRoot, "/")) mspecRoot += "/";
    if (!endsWith(roiRoot, "/")) roiRoot += "/";
    if (!endsWith(outRoot, "/")) outRoot += "/";
	
    // Recursively list all mspec files
    mspecFiles = newArray();
    mspecFiles = _listFilesRecursive(mspecRoot, ".mspec", mspecFiles);
	
    // Optional: cache all zips for fallback searching
    allZips = newArray();
    allZips = _listFilesRecursive(roiRoot, ".zip", allZips);
	
    print("Found .mspec files: " + mspecFiles.length);
	
    for (i=0; i<mspecFiles.length; i++) {
        showProgress(i+1, mspecFiles.length);
		
		mspecPath = mspecFiles[i];
        mspecPath = replace(mspecPath, "\\", "/");
		
        mode = _decideModeFromPath(mspecPath);
		
        relDir = _relativeDir(mspecRoot, mspecPath);
        baseName = replace(File.getName(mspecPath), ".mspec", "");
		
		outFolder = outRoot + relDir + baseName + "cc/";
		
		// check if output already contains a Colour_*.csv file
		skipFile = false;
		
		if (File.isDirectory(outFolder)) {
			
			files = getFileList(outFolder);
			
			for (k = 0; k < files.length; k++) {
				
				if (startsWith(files[k], "Colour_") && endsWith(files[k], ".csv")) {
					skipFile = true;
					break;
				}
				
			}
		}
		
		if (skipFile) {
			print("SKIP (Colour csv already exists): " + outFolder);
			continue;
		}
		
		// otherwise create folder and proceed
		_makeDirs(outFolder);
		
        // IMPORTANT: ROI zip name is based on mspec basename, not probe coneCatchTitle
        roiFilename = "ROI_" + baseName + "cc.zip";
		
        // First try mirrored folder
        roiCandidate = roiRoot + relDir + baseName + "cc/" + roiFilename;
        roiCandidate = replace(roiCandidate, "//", "/");
		
        roiZipPath = "";
        if (File.exists(roiCandidate)) {
            roiZipPath = roiCandidate;
			} else {
            roiZipPath = _findByFilename(allZips, roiFilename);
		}
		
        if (roiZipPath=="") {
            print("SKIP (ROI not found): " + roiFilename + " for " + mspecPath);
            continue;
		}
		
        arg = mspecPath + "|" + roiZipPath + "|" + outFolder;
		
        if (mode=="LAT") {
			print("mode = " + mode);
			print("LAT macro path = " + LAT_MACRO_PATH);
			print("DORVEN macro path = " + DORVEN_MACRO_PATH);
			print("arg = " + arg);
            runMacro(LAT_MACRO_PATH, arg);
			} else if (mode=="DORVEN") {
			print("mode = " + mode);
			print("LAT macro path = " + LAT_MACRO_PATH);
			print("DORVEN macro path = " + DORVEN_MACRO_PATH);
			print("arg = " + arg);
            runMacro(DORVEN_MACRO_PATH, arg);
			} else {
            print("SKIP (could not determine mode): " + mspecPath);
		}
	}
	
    print("DONE.");
}

// ------------- Modify relDir in filepath for mspecs to fit string "out" in filepath for ROI lookup -----------------

function _mapRelDirForRois(relDir) {

    parts = split(relDir, "/");

    // last meaningful folder
    idx = parts.length - 2;
    last = parts[idx];

    // map mspec folder names to ROI folder names
    if (last=="D" || last=="d") parts[idx] = "Output D";
    else if (last=="V" || last=="v") parts[idx] = "Output V";
    else if (last=="LI" || last=="li") parts[idx] = "Output LI";
    else if (last=="LD" || last=="ld") parts[idx] = "Output LD";
    else if (last=="L" || last=="l") parts[idx] = "Output LI";
    else if (last=="R" || last=="r") parts[idx] = "Output LD";

    else if (last=="_d_") parts[idx] = "out_d";
    else if (last=="_v_") parts[idx] = "out_v";
    else if (last=="_l_") parts[idx] = "out_l";
    else if (last=="_r_") parts[idx] = "out_r";

    // already ROI-style names: leave unchanged
    else if (last=="Output D" || last=="Output V" || last=="Output LI" || last=="Output LD" ||
             last=="out_d" || last=="out_v" || last=="out_l" || last=="out_r") {
        parts[idx] = last;
    }

    newPath = "";
    for (m = 0; m < parts.length; m++) {
        if (parts[m]!="") newPath = newPath + parts[m] + "/";
    }

    return newPath;
}

// -------------------- Mode decision --------------------
function _decideModeFromPath(path) {
    seg = split(path, "/");

    hasDorVen = false;
    hasLat = false;

    for (k = 0; k < seg.length; k++) {
        s = seg[k];

        // Dorso-ventral folder names
        if (s=="D" || s=="d" || s=="V" || s=="v" ||
            s=="_d_" || s=="_v_" ||
            s=="Output D" || s=="Output V" ||
            s=="out_d" || s=="out_v") {
            hasDorVen = true;
        }

        // Lateral folder names
        if (s=="LI" || s=="LD" || s=="li" || s=="ld" ||
            s=="L" || s=="R" || s=="l" || s=="r" ||
            s=="_l_" || s=="_r_" ||
            s=="Output LI" || s=="Output LD" ||
            s=="out_l" || s=="out_r") {
            hasLat = true;
        }
    }

    if (hasLat) return "LAT";
    if (hasDorVen) return "DORVEN";

    return "UNKNOWN";
}


// -------------------- Recursive listing --------------------
function _listFilesRecursive(root, ext, acc) {
    list = getFileList(root);
    for (i=0; i<list.length; i++) {
        p = root + list[i];
        p = replace(p, "\\", "/");
		
        if (File.isDirectory(p)) {
            if (!endsWith(p, "/")) p += "/";
            acc = _listFilesRecursive(p, ext, acc);
			} else {
            if (endsWith(list[i], ext)) {
                acc = Array.concat(acc, newArray(p));
			}
		}
	}
    return acc;
}


// -------------------- Relative directory --------------------
function _relativeDir(root, fullPath) {
    // root ends with "/"
    parent = File.getParent(fullPath);
    parent = replace(parent, "\\", "/");
    if (!endsWith(parent, "/")) parent += "/";
	
    rel = replace(parent, root, "");
    if (rel==parent) {
        // root not found (shouldn't happen)
        rel = "";
	}
    if (rel!="" && !endsWith(rel, "/")) rel += "/";
    return rel;
}


// -------------------- Find filename in cached list --------------------
function _findByFilename(paths, filename) {
    for (i=0; i<paths.length; i++) {
        p = paths[i];
        if (endsWith(p, "/" + filename)) return p;
	}
    return "";
}


// -------------------- Make nested directories --------------------
function _makeDirs(path) {
    path = replace(path, "\\", "/");
    // remove trailing slash for building
    tmp = path;
    if (endsWith(tmp, "/")) tmp = substring(tmp, 0, lengthOf(tmp)-1);
	
    parts = split(tmp, "/");
    cur = "";
	
    // Handle absolute unix-like paths
    if (startsWith(path, "/")) cur = "/";
	
    for (i=0; i<parts.length; i++) {
        if (parts[i]=="") continue;
        cur = cur + parts[i] + "/";
        if (!File.exists(cur)) File.makeDirectory(cur);
	}
}


// -------------------- Probe coneCatchTitle --------------------
function _probeConeCatchTitle(mspecPath) {
    // Adjust these to match what your worker macros do
    run("Load Multispectral Image", "select=[" + mspecPath + "] image=[Linear Normalised Reflectance Stack]");
    run("Convert to Cone Catch", "model=[Olympus 0 Silver Novoflex D65 to Pmuralis cons D65] desaturate desaturation=0.010 remove replace=0.001");
    title = getTitle();
	
    // cleanup
    close("*");
    roiManager("Reset");
	
    return title;
}


//SKIP (ROI not found): ROI_x_vau_2023_ou_b4_l_ Olympus 0 Silver Novoflex D65 to Pmuralis cons D65.zip for C:/Users/abalo/Desktop/reRun_MLW-DorVEn_testPics/mspecs/Ou/LI/x_vau_2023_ou_b4_l_.mspec

// SKIP (ROI not found): ROI_x_vau_2023_ou_e34_d_ Olympus 0 Silver Novoflex D65 to Pmuralis cons D65.zip for C:/Users/abalo/Desktop/reRun_MLW-DorVEn_testPics/mspecs/Ou/D/x_vau_2023_ou_e34_d_.mspec



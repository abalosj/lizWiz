// MASTER: recursively process .mspec files
// - chooses DorVen if any path segment is D/d/V/v
// - chooses Lat if any path segment is LI/LD/li/ld/l/r/L/R
// - finds ROI zip in mirrored folder under ROI root (fallback to global search)
// - writes outputs into:
//   outRoot / population / renamed orientation folder / baseNamecc /
//
// IMPORTANT: set these to the actual paths of your two worker macros:
LAT_MACRO_PATH    = "C:/Users/abalo/Desktop/ImageJ/plugins/reRun_lizWiz_lat_pitRob.ijm";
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

    mspecFiles = newArray();
    mspecFiles = _listFilesRecursive(mspecRoot, ".mspec", mspecFiles);

    allZips = newArray();
    allZips = _listFilesRecursive(roiRoot, ".zip", allZips);

    print("Found .mspec files: " + mspecFiles.length);

    for (i = 0; i < mspecFiles.length; i++) {
        showProgress(i + 1, mspecFiles.length);

        mspecPath = mspecFiles[i];
        mspecPath = replace(mspecPath, "\\", "/");

        mode = _decideModeFromPath(mspecPath);

        relDir = _relativeDir(mspecRoot, mspecPath);
        baseName = replace(File.getName(mspecPath), ".mspec", "");

        outRelDir = _mapRelDirForOutput(relDir);

        outFolder = outRoot + outRelDir + baseName + "cc/";
        outFolder = replace(outFolder, "//", "/");

        print("--------------------------------------------------");
        print("mspecPath  = " + mspecPath);
        print("mode       = " + mode);
        print("relDir     = " + relDir);
        print("outRelDir  = " + outRelDir);
        print("baseName   = " + baseName);
        print("outFolder  = " + outFolder);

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

        _makeDirs(outFolder);

        // Optional debug file to prove where master is writing
        // File.saveString("MASTER TEST", outFolder + "MASTER_TEST.txt");

        roiFilename = "ROI_" + baseName + "cc.zip";

        // ROI lookup still uses original mirrored mspec structure
        roiCandidate = roiRoot + relDir + baseName + "cc/" + roiFilename;
        roiCandidate = replace(roiCandidate, "//", "/");

        print("roiFilename = " + roiFilename);
        print("roiCandidate = " + roiCandidate);

        roiZipPath = "";
        if (File.exists(roiCandidate)) {
            roiZipPath = roiCandidate;
            print("ROI found by mirrored path.");
        } else {
            roiZipPath = _findByFilename(allZips, roiFilename);
            if (roiZipPath != "") {
                print("ROI found by fallback search: " + roiZipPath);
            }
        }

        if (roiZipPath == "") {
            print("SKIP (ROI not found): " + roiFilename + " for " + mspecPath);
            continue;
        }

        arg = mspecPath + "|" + roiZipPath + "|" + outFolder;

        print("LAT macro path    = " + LAT_MACRO_PATH);
        print("DORVEN macro path = " + DORVEN_MACRO_PATH);
        print("arg               = " + arg);

        if (mode == "LAT") {
            runMacro(LAT_MACRO_PATH, arg);
        } else if (mode == "DORVEN") {
            runMacro(DORVEN_MACRO_PATH, arg);
        } else {
            print("SKIP (could not determine mode): " + mspecPath);
        }
    }

    print("DONE.");
}


// map relative directory for output ----
function _mapRelDirForOutput(relDir) {

    relDir = replace(relDir, "\\", "/");
    if (!startsWith(relDir, "/")) relDir = "/" + relDir;
    if (!endsWith(relDir, "/")) relDir = relDir + "/";

    relDir = replace(relDir, "/D/",  "/Output D/");
    relDir = replace(relDir, "/d/",  "/Output D/");

    relDir = replace(relDir, "/V/",  "/Output V/");
    relDir = replace(relDir, "/v/",  "/Output V/");

    relDir = replace(relDir, "/LI/", "/Output LI/");
    relDir = replace(relDir, "/li/", "/Output LI/");

    relDir = replace(relDir, "/LD/", "/Output LD/");
    relDir = replace(relDir, "/ld/", "/Output LD/");

    relDir = replace(relDir, "/L/",  "/Output LI/");
    relDir = replace(relDir, "/l/",  "/Output LI/");

    relDir = replace(relDir, "/R/",  "/Output LD/");
    relDir = replace(relDir, "/r/",  "/Output LD/");

    relDir = replace(relDir, "/_d_/", "/out_d/");
    relDir = replace(relDir, "/_v_/", "/out_v/");
    relDir = replace(relDir, "/_l_/", "/out_l/");
    relDir = replace(relDir, "/_r_/", "/out_r/");

    if (startsWith(relDir, "/")) {
        relDir = substring(relDir, 1);
    }

    return relDir;
}


// decide mode from path ----
function _decideModeFromPath(path) {
    seg = split(path, "/");

    hasDorVen = false;
    hasLat = false;

    for (k = 0; k < seg.length; k++) {
        s = seg[k];

        if (s == "D" || s == "d" || s == "V" || s == "v" ||
            s == "_d_" || s == "_v_" ||
            s == "Output D" || s == "Output V" ||
            s == "out_d" || s == "out_v") {
            hasDorVen = true;
        }

        if (s == "LI" || s == "LD" || s == "li" || s == "ld" ||
            s == "L" || s == "R" || s == "l" || s == "r" ||
            s == "_l_" || s == "_r_" ||
            s == "Output LI" || s == "Output LD" ||
            s == "out_l" || s == "out_r") {
            hasLat = true;
        }
    }

    if (hasLat) return "LAT";
    if (hasDorVen) return "DORVEN";

    return "UNKNOWN";
}


// recursively list files ----
function _listFilesRecursive(root, ext, acc) {
    list = getFileList(root);

    for (i = 0; i < list.length; i++) {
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


// get relative directory ----
function _relativeDir(root, fullPath) {
    parent = File.getParent(fullPath);
    parent = replace(parent, "\\", "/");
    if (!endsWith(parent, "/")) parent += "/";

    rel = replace(parent, root, "");
    if (rel == parent) rel = "";

    if (rel != "" && !endsWith(rel, "/")) rel += "/";

    return rel;
}


// find filename in cached list ----
function _findByFilename(paths, filename) {
    for (i = 0; i < paths.length; i++) {
        p = paths[i];
        if (endsWith(p, "/" + filename)) return p;
    }
    return "";
}


// make nested directories ----
function _makeDirs(path) {
    path = replace(path, "\\", "/");

    tmp = path;
    if (endsWith(tmp, "/")) tmp = substring(tmp, 0, lengthOf(tmp) - 1);

    parts = split(tmp, "/");
    cur = "";

    if (startsWith(path, "/")) cur = "/";

    for (i = 0; i < parts.length; i++) {
        if (parts[i] == "") continue;
        cur = cur + parts[i] + "/";
        if (!File.exists(cur)) File.makeDirectory(cur);
    }
}


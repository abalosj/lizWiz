//// The objective of this macro is to obtain variables of colour and pattern from .mspec images generated 
//// with the MICAtoolbox plugin of ImageJ.

//// Requires a folder with raw images and .mspec files.

//// Output consists of several files that can be used to run further automatic analyses

macro "lizView_Launcher" {

    // --- set where your macros are ---
	inputPlug = getDirectory("Select your ImageJ <plugins> folder");
	// Replace backslashes with forward slashes in the input path
    inputPlug = replace(inputPlug, "\\", "/");
    dorvenFile = inputPlug + "lizWiz-DorVen_cropHC6.ijm";
    latFile    = inputPlug + "MLW-Lat_customAT_mdl.ijm";

    // safety: ImageJ prefers forward slashes
    dorvenFile = replace(dorvenFile, "\\", "/");
    latFile    = replace(latFile, "\\", "/");

    Dialog.create("Choose view");
    Dialog.addChoice("Image type:", newArray(
        "Ventral/Dorsal (one ROI)",
        "Lateral (one ROI, later subdivided into two)"
    ), "Ventral/Dorsal (one ROI)");
    Dialog.show();

    choice = Dialog.getChoice();

    if (choice == "Ventral/Dorsal (one ROI)") {
        if (!File.exists(dorvenFile)) exit("Cannot find: " + dorvenFile);
        runMacro(dorvenFile);  // runs it exactly like opening/running the macro
    } else {
        if (!File.exists(latFile)) exit("Cannot find: " + latFile);
        runMacro(latFile);
    }
}

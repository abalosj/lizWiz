
//// The objective of this macro is to re-analyse .mpsec images that have been already processed by the MLW-dorven and obtain the same output files we got from running the mlw the first time, but based on a different mapping function.

//// Requires a folder with raw images and .mspec files.

////  Requires another folder with output data from the MLW-lattt

//// Output consists of several files that can be used to run further automatic analyses

//// Modofy the desired mapping fucntion at lines 61:65


macro "Rerun_mlw_DorVen" {
	
	/////////////////////////////// DETERMINE INPUT AND OUTPUT FOLDERS ////////////////////////////////////////
	
	// Choose directory with images
    input = getDirectory("Choose input Directory (with .mspec files)");
	// Replace backslashes with forward slashes in the input path
    input = replace(input, "\\", "/");
    
	// Choose directory with ROIs
	
	input_rois = getDirectory("Choose input_ROI Directory (with .zip files");
	output = replace(input_rois , "\\", "/");
	list_rois = getFileList(input_rois);
	
	// Choose output directory
	output = getDirectory("Choose output Directory");
    output = replace(output , "\\", "/");
	// Creates a list with the names of the files in the input folder
    list = getFileList(input);
    
	/////////////////////////////// LOAD .MSPEC FILES AND APPLY CONE-MAPPING FUNCTION /////////////////////////////////
    for (i = 0; i < list.length; i++) {
		
		// Keeps only the names of the files that end in .mspec
        if (endsWith(list[i], ".mspec")) {
			
			// Stores the name of the mspec file without .mspec and adding cc
			ccName= replace(list[i], ".mspec","");
			newOutputFolder = output + ccName +"cc" +"/"; // If this gives problems, comment out and use line below
			// newOutputFolder = output + ccName +"_cc" +"/"; // If line 40 gives problem, un-comment this line and commnet line 40 out (write // at the start of the line).
			
			
			
			// Check if the directory exists
			if (!File.isDirectory(newOutputFolder)) {
				// If directory does not exist, create it and then proceed to load multispectral image
				File.makeDirectory(newOutputFolder);
				
				// Loads one Multispectral Image by concatenating its pathfile to the name of the image
				path = input + list[i];
				
				run("Load Multispectral Image", "select=[" + path + "] image=[Linear Normalised Reflectance Stack]");
				// Print the path of the loaded image
				//            print(path);
				
				
				// Converts the image into a cone catch            
				run("Convert to Cone Catch", "model=[Olympus 0 Silver Novoflex D65 to Pmuralis cons D65] desaturate desaturation=0.010 remove replace=0.001");
				run("Hide Overlay");
				setSlice(3);
				
				//run("Convert to Cone Catch", "model=[Olympus 0 Silver Novoflex D65 to 4tramos D65] desaturate desaturation=0.010 remove replace=0.001");
				
				
				// This step removes the rather long specifications of the cone catch model (e.g. Olympus 0 Silver Novoflex D65 to 4tramos D65) and adds _cc to discern from the .mspec
				rename(ccName+"cc"); // If your .mspec names end with a _
				// rename(ccName+"_cc"); // If your .mspec names do not end with a _
				
				// Saves the name of the cone catch image as an object to use later to save tables with
				// unique lizard names in their file name
				coneCatchTitle = getTitle();
				
				
				/////////// LOAD ROIS //////////////////////////////
				
				// Flag to indicate if the file is found
				foundFile = false;
				
				// Takes a directory containing sub-directories, loads them in sorted order and looks for the file in one of the subdirectories
				for (j = 0; j < list_rois.length; j++) {
					
					showProgress(j + 1, list_rois.length);
					subdir = input_rois + list_rois[j];
					
					// Check if the item in the list is a directory before processing
					if (File.isDirectory(subdir)) {
						// Check if the required file exists in this subdirectory
						if (File.exists(subdir + "/ROI_" + coneCatchTitle + ".zip")) {
							// Call the Myoperation function for the subdirectory where the file is found
							
							
							// Set flag to true indicating file was found
							foundFile = true; 
							//break; // Stop the loop as the file was found in one of the subdirectories
							
							// Load the ROI and contours matching the conecatch folder (NEW)
							roiManager("Open", subdir + "ROI_" + coneCatchTitle + ".zip");
							
							// Delete ROIs based on old mapping function (NEW)
							roiManager("Select", newArray(1,3,4));
							roiManager("Delete");
							
							////////////////// DELETE EVERYTHING OUTSIDE THE ROI TO AVOID PROBLEMS //////////////////////////////////////
							// Set the pixel values outside of the flk ROI as NaN. 
							// This is because ImageJ performs poorly with ROIs that are concave (dorsums are convex, but flanks can be concave)
							roiManager("Select", 1);
							run("Make Inverse");
							run("Set...", "value=NaN stack");
							run("Make Inverse");
							roiManager("Show None");

							///////////////////// RUN ADAPTIVE THRESHOLDING ON MW SLICE TO FIND MELANIN PATCHES ////////////////////////////
							// Run Adaptive thresholding to find melanin patches
							run("Adaptive Thresholding", "high_pass=36 low_pass=16 threshold=0.90 image=MW");
							//waitForUser("Adaptive Thresholding","Try different parameters until satisfied and click OK or press cancel to stop");
							
							//////////////////////// FILTER AT ON MELANIN BY SIZE AND CIRCULARITY ////////////////
							
							// Filter the selection by size, eliminating particles smaller than 0.08 and with circularity smaller than 0.05
							
							// Set the measurements for Particle analysis
							run("Set Measurements...", "area perimeter bounding fit shape feret's display redirect=None decimal=3");
							
							if (nImages>0) {
								// Get the number of ROIs currently in the ROI Manager
								nPreExistingROIs = roiManager("count");
								
								// Select a single ROI
								roiManager("Select", 3);  // As long as roi of interest is in index =3
								
								// Create a mask from the selected ROI
								run("Create Mask");
								
								// Select the whole area ROI
								roiManager("Select", 1);
								
								// Analyze particles, excluding small particles based on size and circularity
								run("Analyze Particles...", "size=0.08-Infinity circularity=0.00-1.00 show=[Overlay Masks] add composite");
								
								// Get the number of ROIs in the ROI Manager after particle analysis
								nParticles = roiManager("count");
								
								//  Check if any particles pass the cut
								
								particle_diff= nParticles-nPreExistingROIs;
								
								if (particle_diff > 0) {
									
									/////////////// IF SOME MEL PARTICLES PASS THE CUT ////////////////////
									
									print("Mel particles found");
									
									// Create an array to store the indexes of the added ROIs
									indexes = newArray(nParticles - nPreExistingROIs);
									
									// Fill the array with indexes of added ROIs
									for (j = nPreExistingROIs; j < nParticles; j++) {
										indexes[j - nPreExistingROIs] = j;
									}
									
									// Select all the newly added ROIs using the array of indexes
									roiManager("select", indexes);
									
									// Combine the selected ROIs into a single ROI named "x1-melf"
									roiManager("Combine");
									roiManager("Add");
									
									// Delete the ROIs corresponding to the particles
									roiManager("Select", indexes);
									roiManager("Delete");
									
									// Rename the newly generated ROI to "x1-melf"
									roiManager("Select", 4);
									roiManager("Rename", "x1-melf");
									// Delete first unfiltered AT
									roiManager("Select",3);
									roiManager("Delete");
									
									
									///////////////////// IF NO MEL PARTICLES PASS THE CUT /////////////////////////////////
									
									
									} else {
									
									// If no particles are larger than 0.08
									
									
									//  Select whole area	
									roiManager("Select", 1);
									
									// run an Analyze particles to exclude nothing
									run("Analyze Particles...", "circularity=0.00-1.00  show=Overlay summarize add composite");
									
									
									// Get the number of particles detected after analysis
									nParticles_check = nResults;
									
									// Check if mel contour contains no particles
									if (nParticles_check == 0) {
										
										print("Zero Mel particles in AT --- Shrinking whole ROI by 0.001"); //
										
										// Selecting whole ROI and scaling it down to save it
										roiManager("Select", 1);
										run("Scale... ", "x=0.001 y=0.001 centered");
										roiManager("Add");
										roiManager("Select", 4);
										roiManager("Rename", "x1-melf.shrink");
										roiManager("Select", 3);
										roiManager("Delete");
										
										// Close summary window
										selectWindow("Summary");
										run("Close");
										
										
										} else {
										
										// If at least one uv particle smaller than 0.08 mm2 is found
										print("Only small Mel particles found---Retaining largest particle");
										
										run("Summarize");
										
										// Run a loop on the table with the areas of each particle to find the larger one
										// First area will be compared with an area value of -1 (to make sure it is impossible that no particle is found to be the largest
										// Initial maxArea set to -1
										maxArea = -1;
										// First index is set to -1 to make sure all particles are compared
										idx = -1; 
										
										// For each particle generated (excluding the last 4 entries in the result table, which are Mean, SD, Max and Min
										for(n=0; n<nResults - 4; n++) {  
											// Get the value corresponding to the n row in the "Area" column of the table named Results
											area = getResult("Area", n);
											// If area is larger than maxArea, rewrite maxArea and idx (row index in the Results table)  
											if (area > maxArea){
												maxArea = area;
												idx = n;
											}
										}
										
										// Select the largest and add it to roimanager
										roiManager("Select", idx + 4);
										roiManager("Add");
										
										
										
										// Retrive the number of ROIs in the roi manager
										nRois = roiManager("Count");
										// Create an empty array with a lenght equal to nRois -5
										deleteRoi = newArray(nRois - 5);
										// Loop that fills deleteRoi with indices starting from 4 and up to nRois-1
										// While p< nRois-5, add a value to the array corresponding to p +4 
										// (eg. nRois =10, p =4, value 8 (4+4) is added to the array because p= 4 <  5 (nRois-5). 
										// Will stop at p = 5 because 5 !< 5)
										for (p=0; p<nRois-5; p++){
											deleteRoi[p] = p + 4;
										}
										
										// Select and delete the particles ROIs in the roimanager
										roiManager("Select", deleteRoi);
										roiManager("Delete");
										
										// Rename the new mel contour (corresponding to largest particle)
										roiManager("Select", 4);
										roiManager("Rename", "x1-melf2");     ///////// Change name to melf2		
										
										// Delete old mel	
										roiManager("Select", 3);
										roiManager("Delete");
										
										
										
										// Close summary and results table
										
										// Check if "Results" window is open before attempting to close it
										if (isOpen("Results")==1) {
											// Close the "Results" window
											selectWindow("Results");
											run("Close");
											selectWindow("Summary");
											run("Close");
											} else {
											
											selectWindow("Summary");
											run("Close");
											
											
										}
									}
									
									
								}
								
								// Close Mask
								
								selectImage("Mask");
								close;
							}
							
							////////////////////// FIRST SAVE OF THE ROIS FOR LATER USE ////////////////////
							
							
							
							// Save ROIs with the name of the active image.
							
							title = getTitle();
							roiManager("Select", newArray(0, 1, 2,3));
							roiManager("Save", newOutputFolder + "ROI_" + title + ".zip");
							
							// Delete the ROIs based on melanin to run another AT to find ROIs based on UV
							roiManager("Select", newArray(2,3));
							roiManager("Delete");
							
							// Invert the LUTs to keep pixel values but invert appeareance (AT detects dark areas)
							selectImage(coneCatchTitle);
							run("Invert LUTs");
							roiManager("Select", 1);
							
							
							///////////////////// RUN ADAPTIVE THRESHOLDING ON UV SLICE TO FIND UV CONTOUR ////////////////////////////
							
							// AT that works kind of nice with UV spots
							setSlice(1);
							run("Enhance Contrast...", "saturated=4");
							run("Adaptive Thresholding", "high_pass=16 low_pass=150 threshold=0.77 image=UV");
							
							
							///////////////////// FILTER UV AT BY SIZE AND CIRCULARITY ///////////////////////////
							
							////// ANNOTATION OF THIS PART IS BETTER EXPLAINED IN THE UPPER PART 
							///// CHECK AT LINES 127-265
							
							// Filter the selection by size, eliminating particles smaller than 0.08 and with circularity smaller than 0.05
							
							// Set the measurements for Particle analysis
							run("Set Measurements...", "area perimeter bounding fit shape feret's display redirect=None decimal=3");
							
							if (nImages>0) {
								// Get the number of ROIs currently in the ROI Manager
								nPreExistingROIs = roiManager("count");
								
								// Select a single ROI
								roiManager("Select", 3);  // As long as roi of interest is in index =3
								
								// Create a mask from the selected ROI
								run("Create Mask");
								
								// Select the whole ROI
								roiManager("Select", 1);  
								
								// Analyze particles, excluding small particles based on size and circularity
								run("Analyze Particles...", "size=0.08-Infinity circularity=0.00-1.00 show=[Overlay Masks] add composite");
								
								// Get the number of ROIs in the ROI Manager after particle analysis
								nParticles = roiManager("count");
								
								//  Check if any particles pass the cut
								
								particle_diff= nParticles-nPreExistingROIs;
								
								// If some particles pass the cut of being larger than 0.08 mm2
								
								if (particle_diff > 0) {
									
									print("UV particles found");
									
									// Create an array to store the indexes of the added ROIs
									indexes = newArray(nParticles - nPreExistingROIs);
									
									// Fill the array with indexes of added ROIs
									for (s = nPreExistingROIs; s < nParticles; s++) {
										indexes[s - nPreExistingROIs] = s;
									}
									
									// Select all the newly added ROIs using the array of indexes
									roiManager("select", indexes);
									
									// Combine the selected ROIs into a single ROI named "x1-uv.2"
									roiManager("Combine");
									roiManager("Add");
									
									// Delete the ROIs corresponding to the particles
									roiManager("select", indexes);
									roiManager("Delete");
									
									// Rename the newly generated ROI to "x1-uv.2"
									roiManager("Select", 4);
									roiManager("Rename", "x1-uv.2");
									// Delete first unfiltered AT
									roiManager("Select",3);
									roiManager("Delete");
									
									} else {
									
									// If no particles are larger than 0.08
									
									
									//  Select whole area	
									roiManager("Select", 1);
									run("Analyze Particles...", "circularity=0.00-1.00  show=Overlay summarize add composite");
									
									
									// Get the number of particles detected after analysis
									nParticles_check = nResults;
									
									// Check if no particles were found
									if (nParticles_check == 0) {
										
										print("Zero UV particles in AT --- Shrinking whole ROI by 0.001"); //
										roiManager("Select", 1);
										run("Scale... ", "x=0.001 y=0.001 centered");
										roiManager("Add");
										roiManager("Select", 4);
										roiManager("Rename", "x1-uv.2f.shrink");
										roiManager("Select", 3);
										roiManager("Delete");
										
										selectWindow("Summary");
										run("Close");
										
										
										} else {
										
										print("Only small uv particles found---Retaining largest particle");
										
										run("Summarize");
										
										
										// Run a loop on the table with the areas of each particle to find the larger one
										// First area will be compared with an area value of -1 (to make sure it is impossible that no particle is found to be the largest
										// Initial maxArea set to -1
										maxArea = -1;
										// First index is set to -1 to make sure all particles are compared
										idx = -1; 
										
										// For each particle generated (excluding the last 4 entries in the result table, which are Mean, SD, Max and Min
										for(n=0; n<nResults - 4; n++) {  
											// Get the value corresponding to the n row in the "Area" column of the table named Results
											area = getResult("Area", n);
											// If area is larger than maxArea, rewrite maxArea and idx (row index in the Results table)  
											if (area > maxArea){
												maxArea = area;
												idx = n;
											}
										}
										
										// Select the largest and add it to roimanager
										roiManager("Select", idx + 4);
										roiManager("Add");
										
										
										
										// Retrive the number of ROIs in the roi manager
										nRois = roiManager("Count");
										// Create an empty array with a lenght equal to nRois -5
										deleteRoi = newArray(nRois - 5);
										// Loop that fills deleteRoi with indices starting from 4 and up to nRois-1
										// While p< nRois-5, add a value to the array corresponding to p +4 
										// (eg. nRois =10, p =4, value 8 (4+4) is added to the array because p= 4 <  5 (nRois-5). 
										// Will stop at p = 5 because 5 !< 5)
										for (p=0; p<nRois-5; p++){
											deleteRoi[p] = p + 4;
										}
										
										// Select and delete the particles ROIs in the roimanager
										roiManager("Select", deleteRoi);
										roiManager("Delete");
										
										// Rename the new uv contour (corresponding to largest particle)
										roiManager("Select", 4);
										roiManager("Rename", "x1-uv.2f");     ///////// Change name to uvf		
										
										// Delete old uv	
										roiManager("Select", 3);
										roiManager("Delete");
										
										
										
										// Close summary and results table
										
										// Check if "Results" window is open before attempting to close it
										if (isOpen("Results")==1) {
											// Close the "Results" window
											selectWindow("Results");
											run("Close");
											selectWindow("Summary");
											run("Close");
											} else {
											
											selectWindow("Summary");
											run("Close");
											
											
										}
									}
									
									
								}
								// Close Mask
								
								selectImage("Mask");
								close;
							}
							
							//////////////// DELETE THE ROIS THAT ARE REDUNDANT WITH THOSE GENERATED IN THE AT ON THE MW SLICE (MELANIN) /////////////////
							
							
							// Keep and rename the ROI corresponding to UV spots
							roiManager("Select", newArray(1,2));
							roiManager("Delete");
							
							
							
							////////// FIXING THE POSSIBLE OVERLAP BETWEEN MEL AND UV TO CREATE A ROI CORRESPONDING TO THE NON-UV NON-MEL SURFACE OF THE LIZARD ///////////////////
							///////// CREATE COL2 ////////////////////////
							
							// Load the ROIs based on melanin 
							roiManager("Open", newOutputFolder + "ROI_" + title + ".zip");
							
							// Save the number of ROIs at this point
							n_count = roiManager("Count");
							
							// Select uv contour and mel contour (from AT on MW)
							roiManager("Select", newArray(1, 5));
							
							// Check for overlap between ROIs 1 (uv) and 5 (mel based on mw)
							roiManager("Select", newArray(1, 5)); 
							roiManager("AND");
							
							/////// WHAT HAPPENS IF THERE IS AN OVERLAP /////////////////
							
							// selectionType returns the selection type, 
							// where 0=rectangle, 1=oval, 2=polygon, 3=freehand, 4=traced, 5=straight line, 6=segmented line, 7=freehand line, 8=angle, 9=composite and 10=point. 
							// Returns -1 if there is no selection
							if (selectionType()>-1){
								
								// Add to ROImanager
								roiManager("Add");
								
								// Select the new ROi and rename
								roiManager("Select", 6);
								roiManager("Rename", "overlap");
								
								// Select overlap and melanin (based on MW)
								roiManager("Select", newArray(5,6));
								
								// Create a contour including both mel1 and overlap, except the pixels where they overlap, save as Mel2
								roiManager("XOR");
								roiManager("Add");
								roiManager("Select", 7);
								roiManager("Rename", "x1-mel2");
								
								// Select UV, x1, and mel2 contours and create a contour with the parts where they do not overlap, rename as col2
								roiManager("Select", newArray(1,3,7));
								roiManager("XOR");
								roiManager("Add");
								roiManager("Select", 8);
								roiManager("Rename", "x1-col2");
								
								// Select the old and not useful contours and delete them
								roiManager("Select", newArray(2,4,5,6));
								roiManager("Delete");
								
								// Print that there is overlap
								print("Overlap Found between UV and MEL");
								
								///////// WHAT HAPPENS IF THERE IS NO OVERLAP BETWEEN UV AND MEL CONTOURS	/////////////////7
								
								} else { 
								
								// Print there is no overlap
								print("No overlap found between UV and MEL");
								
								// Delete Scale bar 2
								roiManager("Select", 2);
								roiManager("Delete");
								
								// Delete col and open again to have scale bar, uv, x1, mel, col (order is reversed without this step)
								// This step is necessary because the indices for selecting ROIs in the manager are hardcoded
								roiManager("Select", 3);
								roiManager("Delete");
								roiManager("Open", newOutputFolder + "ROI_" + title + ".zip");
								roiManager("Select", newArray(4,5,7));
								roiManager("Delete");
								roiManager("Select", 3);
								roiManager("Rename", "x1-mel2");
								roiManager("Select", 4);
								roiManager("Rename", "x1-col2");
								
								// We still have to filter col2 (which includes uv but not mel)
								// Select uv and col2
								roiManager("Select", newArray(1,2,3));
								roiManager("XOR");
								roiManager("Add");
								roiManager("Select", 5);
								roiManager("Rename", "x1-col2");
								roiManager("Select", 4);
								roiManager("Delete");
							}
							
							
							/////// SEGMENTATION IS FINISHED AND READY FOR INSPECTION AND SAVING AS ANNOTATION////////////////
							
							
							// Turn back to normal appearance, because humans (unlike robots) prefer the beauty of unaltered nature
							selectImage(coneCatchTitle);
							run("Invert LUTs");
							roiManager("Select", 2);
							roiManager("Rename", "x1-all2");
							roiManager("Show None");
							run("Set Measurements...", "display redirect=None decimal=3");
							selectImage(ccName);
							
							
							//waitForUser("Examine segmentation","The multispectral wizard lizard waved its wand\nto unweave the wyrm's wavebands\nShall the incantations proceed?");
							
							// Store the scale info as a string (NEW)
							roiManager("Select", 0);
							scale_info = getInfo("selection.name");
							
							// Select Log window and save
							selectWindow("Log");
							saveAs("Text", newOutputFolder+coneCatchTitle +"_"+scale_info+".txt");
							
							// Measure the 4 ROIs
							selectWindow(coneCatchTitle);
							run("Measure ROIs");
							
							// Save Results table and the ROIs with the name of the active image.
							
							title = getTitle();
							saveAs("Results", newOutputFolder + "Colour_" + title + ".csv");
							roiManager("Select", newArray(0, 1, 2, 3, 4));
							roiManager("Save", newOutputFolder + "ROI_" + title + ".zip");
							
							
							/////////// ANALYSE PARTICLES FOR PATTERN ANALYSIS ON BINARY MASKS /////////////////
							
							run("Set Measurements...", "area perimeter bounding fit shape feret's display redirect=None decimal=3");
							
							// Analyze Particles for UV ROIs (selected based on its index position in the roi manager) 
							
							// Get the title of conecatchimage (I could use coneCatchImge but I coded this redundant part)
							title = getTitle();
							
							// Select uv roi
							roiManager("Select", 1);
							
							// Store the name of the roi
							sel = getInfo("selection.name");
							
							// Create a binary mask of the uv roi
							run("Create Mask");
							
							// Rename with name of the image + uv roi name 
							rename(title + "_" + sel); 
							
							// Store the name of the mask
							title = getTitle();
							
							// Save the mask as a png named as the mask
							saveAs("PNG", newOutputFolder +title); 
							
							// Select the whole ROI x1
							roiManager("Select", 2);
							
							// Run analyze particles with no filter
							run("Analyze Particles...", "size=0-Infinity circularity=0.0-1.00 show=Overlay clear summarize composite");
							// waitForUser("Repeat Analyze Particles?","Repeat with other parameters if not satisfied");
							// Repeat with other parameters by erasing the summary table and running Analyse> Analyse Particles if not satisfied
							
							// 	Saving whole contour particle analysis in a .csv file
							saveAs("Results", newOutputFolder + "Summary_" + title + ".csv");
							
							// Obtain pattern metrics for each particle
							run("Summarize");
							
							// Save Area by particle analysis in a .csv file
							saveAs("Results", newOutputFolder + "Area_by_particle_" + title + ".csv");
							
							// Close Tables
							close("Summary_" + title + ".csv");
							close("Area_by_particle_" + title + ".csv");
							
							// Area of each of the four ROIs
							run("Set Measurements...", "area display redirect=None decimal=3");
							roiManager("Select", newArray(1,2,3,4));
							roiManager("Multi Measure");
							title_sin_uv=replace(title, "-uv.2","");
							saveAs("Results", newOutputFolder + "Area_all_rois_" + title_sin_uv + ".csv");	
							close("Area_all_rois_" + title + ".csv");
							
							
							// Analyze Particles for mel ROI (selected based on its index position in the roi manager) 
							
							// Annotations for this chunk follow the structure of lines 551-604
							run("Set Measurements...", "area perimeter bounding fit shape feret's display redirect=None decimal=3");
							selectWindow(coneCatchTitle);
							title = getTitle();
							roiManager("Select", 3);
							sel = getInfo("selection.name");
							run("Create Mask");
							rename(title + "_" + sel);
							title = getTitle();
							saveAs("PNG", newOutputFolder +title);
							roiManager("Select", 2);
							run("Analyze Particles...", "size=0-Infinity circularity=0.0-1.00 show=Overlay clear summarize composite");
							//   waitForUser("Repeat Analyze Particles?","Repeat with other parameters if not satisfied");
							// Repeat with other parameters by erasing the summary table and running Analyse> Analyse Particles if not satisfied
							// Saving the results
							saveAs("Results", newOutputFolder + "Summary_" + title + ".csv");	
							run("Summarize");
							saveAs("Results", newOutputFolder + "Area_by_particle_" + title + ".csv");
							close("Summary_" + title + ".csv");
							close("Results");
							close("Area_by_particle_" + title + ".csv");
							roiManager("Deselect");
							roiManager("Delete");
							close("*");
						}
					}
					}
				if (!foundFile) {
					print("File not found in any subdirectory." + newOutputFolder);
					selectWindow("Log");
					saveAs("Text", newOutputFolder+coneCatchTitle +"_"+"Log_NOT IN INPUT ROIs"+".txt");
					close("*");
					
					
					
				}				
				
				}else{
				print("Folder already exists: " + newOutputFolder);
				// You can add further actions if the folder already exists, or continue to the next iteration of the loop
				// Close the current image
				continue; // Skip to the next iteration of the loop
			}
		}
	}
	waitForUser("Congratulations, you've reached the end of the script!","It's 2046, the world is a barren and toxic wasteland after three decades of water wars\n(catastrophic atomic fallout caused the 2027-2037 decade to unfold twice due to a temporal wormhole).\nPodarcis is just a name that brings you sweet memories of rare feasts in the early days of the apocalypse.\nDamn, they were tasty.\nAnd colourful.\nGreen ones were easy to spot against the dull gray ash that covered the dry Mediterranean basin.\nYou need to quit all that daydreaming tho, if you really want to save the kid.\nReady your machete and come with me.\nWe must leave the safehouse and collect berries.");
}

#  if (!foundFile) {
	#  	print("File not found in any subdirectory." + newOutputFolder);
	#  	selectWindow("Log");
	#  	saveAs("Text", newOutputFolder+coneCatchTitle +"_"+"Log_NOT IN INPUT ROIs"+".txt");
	#  	close("*");
	#  }
	# 
	# }else{
	# print("Folder already exists: " + newOutputFolder);
	# // You can add further actions if the folder already exists, or continue to the next iteration of the loop
	# // Close the current image
	# continue; // Skip to the next iteration of the loop
	# }
	# }
	# }
	# }
	
	# AbortControllerA
	# fallout
	# falloutf
	# falloutf
	# falloutf
	# falloutf
	# falloutf
	# 
	# falloutf
	# falloutf
	# falloutf
	# fallout
	
	
	
	
	
	
	

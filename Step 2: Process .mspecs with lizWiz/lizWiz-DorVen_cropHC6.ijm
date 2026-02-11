
//// The objective of this macro is to obtain variables of colour and pattern from .mspec images generated 
//// with the MICAtoolbox plugin of ImageJ.

//// Requires a folder with raw images and .mspec files.

//// Output consists of several files that can be used to run further automatic analyses


macro "Multispectral Lizard Wizard" {
	
	/////////////////////////////// DETERMINE INPUT AND OUTPUT FOLDER ////////////////////////////////////////
    input = getDirectory("Choose input Directory");
	// Replace backslashes with forward slashes in the input path
    input = replace(input, "\\", "/");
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
			newOutputFolder = output + ccName +"cc" +"/";
			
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
				run("Convert to Cone Catch", "model=[Olympus 0 Silver Novoflex D65 to 4tramos D65] desaturate desaturation=0.010 remove replace=0.001");
				run("Hide Overlay");
				setSlice(3);
				
				
				// This step removes the rather long specifications of the cone catch model (e.g. Olympus 0 Silver Novoflex D65 to 4tramos D65) and adds _cc to discern from the .mspec
				
				rename(ccName+"cc-ori"); // If your .mspec names end with a _
				// HC 14-10-25 make a duplicate so we can reuse the ConeCatch the second time we run calculations with custom thresholding
				run("Duplicate...", "duplicate");
				// rename(ccName+"_cc"); // If your .mspec names do not end with a _
				rename(ccName+"cc");
				// Saves the name of the cone catch image as an object to use later to save tables with
				// unique lizard names in their file name
				coneCatchTitle = getTitle();
				
				
				//////////////////////// SET SCALE AND SAVE THE INFORMATION AS A ROI ////////////////////////////////
				// Set the scale 
				
				setTool("line");
				makeLine(744, 576, 1392, 588);
				waitForUser("Set Scale","Draw a line and click OK or press cancel to stop");
				
				// In the next menu you should set the known distance of the ruler
				// Part of this script I adapted from the one included in MICA and head-butted my head on the screen until it worked
				
				
				// Gets the lenght of the line tool and stores it as an objecta named scaleLenght
				
				if(selectionType() == 5 || selectionType() == 6){ // straight line - calculate pythagorean distance
					getSelectionCoordinates(xCoords, yCoords);
					scaleLength = pow(pow(xCoords[0]-xCoords[1],2) + pow(yCoords[0]-yCoords[1],2), 0.5);
					} else { // other shape (hopefully square or circle for ball bearing etc..) so take average bounds
					waitForUser("The selection isn't a line, so the tool will take the average bounds (w+h)/2");
					getSelectionBounds(x, y, selWidth, selHeight);
					scaleLength = (selWidth + selHeight)/2;
				}
				
				// Creates a dialog box to ask you what is the known distance in mm
				
				Dialog.create("Scale Bar");
				Dialog.addMessage("How long is the scale bar?");
				Dialog.addNumber("Length, diameter or bounding box dimensions (e.g. in mm)", 10);
				Dialog.show();
				
				// Stores the known distance in mm as an object called rulerLength
				
				rulerLength = Dialog.getNumber();
				
				// Adds the scale bar to the ROI manager and sets the measurements based on the specified info
				if(rulerLength >= 0 || rulerLength <= 0){
					roiManager("Add");
					roiManager("Select", 0);
					roiManager("Rename", "Scale Bar_" + scaleLength + "_" + rulerLength);
					scale_info = getInfo("selection.name");
					selColour = "red";
					run("Labels...", "color=white font=12 show use draw");
					print(scale_info);
					//	selectWindow("Log");
					//	saveAs("Text", newOutputFolder+coneCatchTitle +"_"+scale_info+".txt");
					run("Set Scale...", "distance=scaleLength known=rulerLength pixel=1 unit=mm global");
				}	else waitForUser("Error","Please only enter numbers in the scale bar length");
				//	close("*");
				
				
				////////////////////////////////// CREATE THE POLYGON CORRESPONDING TO THE BODY REGION //////////////////////////////////////
				// Select the window with the conecatch image 
				selectWindow(coneCatchTitle);
				// Selects the polygon tool to delineate the ROI
				
				setTool("polygon");
				
				makePolygon(1170,1104,1134,1290,1104,1440,1122,1566,1176,1620,1518,1638,2010,1572,2424,1536,2850,1482,3120,1452,3378,1392,3684,1386,3900,1362,3948,900,3714,822,3264,786,2856,774,2646,780,2208,846,1812,900,1572,948,1368,984);
				waitForUser("Select areas","Select the ROI and click OK or press cancel to stop");
				roiManager("Add");
				roiManager("Select", 1);
				roiManager("Rename", "x1");
				
				
				////////////////// DELETE EVERYTHING OUTSIDE THE ROI TO AVOID PROBLEMS //////////////////////////////////////
				// Set the pixel values outside of the x1 ROI as NaN. 
				// This is because ImageJ performs poorly with ROIs that are concave (dorsums are convex, but flanks can be concave)
				roiManager("Select", 1);
				run("Make Inverse");
				run("Set...", "value=NaN stack");
				run("Make Inverse");
				roiManager("Show None");
				
				
				///////////////////// RUN ADAPTIVE THRESHOLDING ON MW SLICE TO FIND MELANIN PATCHES ////////////////////////////
				// Run Adaptive thresholding to find melanin patches
				run("Adaptive Thresholding", "high_pass=36 low_pass=16 threshold=0.90 image=MW");
				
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
				
				
				waitForUser("Examine segmentation","The multispectral wizard lizard waved its wand\nto unweave the wyrm's wavebands\nShall the incantations proceed?");
				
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

				// HCF 15-08-2025 Save the name of the file with the ROIs for cropping
				roinameh = newOutputFolder + "ROI_" + title + ".zip";
				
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
				
				// HCF 15-08-2025 Save the name of the png file for cropping
				masknameh = newOutputFolder + title + ".png";
				nameh= newOutputFolder + title;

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
				run("Close"); 
				close(coneCatchTitle);
				close("*png");

                ///////////////////////////////////////////////////////////////////////////////////////////////////////////
				//////////////// NOW WE REPEAT EVERYTHING, BUT WITH USER-CHOSEN ADAPTATIVE THRESHOLDING ///////////////////
				///////////////////////////////////////////////////////////////////////////////////////////////////////////
				//// Copied and adapted for pattern detection by Halley Cano-Fernandez 17/09/2025

				// create new output directory within the old one
				oldOutputFolder=newOutputFolder ;
				newOutputFolder=oldOutputFolder + "/pattern_measurements/" ;
				File.makeDirectory(newOutputFolder);
				
				// Selects and renames the ConeCatch duplicate that we did at the beginning
				selectWindow(ccName+"cc-ori");
				rename(ccName+"cc");
				
				// Saves the name of the cone catch image as an object to use later to save tables with
				// unique lizard names in their file name
				coneCatchTitle = getTitle();

				// Recover the ROIs for the scale and the dorsal region
                run("ROI Manager...");
                roiManager("Open", roinameh);
                roiManager("Show All");
				nroihc=roiManager("count");
				for (ihc = nroihc-1; ihc>0; ihc--){
				    roiManager("Select", ihc);
					rName = Roi.getName(); 
		            if (matches(rName, "x1-all2")) { 
			            continue; 
		            }else{
                        roiManager("Delete");
					} 
                    
				}
				
				//////////////////////// SET SCALE AND SAVE THE INFORMATION AS A ROI ////////////////////////////////
				// Set the scale 


				run("Set Scale...", "distance=scaleLength known=rulerLength pixel=1 unit=mm global");
				
				
				////////////////////////////////// CREATE THE POLYGON CORRESPONDING TO THE BODY REGION //////////////////////////////////////
				// Select the window with the conecatch image 
				selectWindow(coneCatchTitle);
				roiManager("Select", 1);
				roiManager("Rename", "x1");
				
				
				////////////////// DELETE EVERYTHING OUTSIDE THE ROI TO AVOID PROBLEMS //////////////////////////////////////
				// Set the pixel values outside of the x1 ROI as NaN. 
				// This is because ImageJ performs poorly with ROIs that are concave (dorsums are convex, but flanks can be concave)
				roiManager("Select", 1);
				run("Enlarge...", "enlarge=2");
				roiManager("Update");
				run("Make Inverse");
				run("Set...", "value=NaN stack");
				run("Make Inverse");
				roiManager("Show None");

				roiManager("Select", 1);
				
				
				///////////////////// RUN ADAPTIVE THRESHOLDING ON MW SLICE TO FIND MELANIN PATCHES ////////////////////////////
				// Run Adaptive thresholding to find melanin patches
				OKich=false;
				while(OKich==false){
				    Dialog.create("Adaptive Thresholding");
	                    Dialog.addNumber("High_Pass", 36);
	                    Dialog.addNumber("Low_Pass", 16);
	                    Dialog.addNumber("Threshold", 0.90);
	                Dialog.show();
                    highPasshc = Dialog.getNumber();
                    lowPasshc = Dialog.getNumber();
                    thresholdhc = Dialog.getNumber();
				    arguments= "high_pass=" + highPasshc + " low_pass=" + lowPasshc + " threshold=" + thresholdhc + " image=MW";
					print(arguments);
				    run("Adaptive Thresholding", arguments);

				    Dialog.create("Adaptive Thresholding");
		               Dialog.addCheckbox("is this ok?", false);
	                Dialog.show();
					OKich= Dialog.getCheckbox();
					if (OKich==false){
                       roiManager("Select", 3);
					   roiManager("Delete");
                       roiManager("Select", 2);
					   roiManager("Delete");
					}
				}
				File.append(arguments, newOutputFolder + "Thresholding_values.txt"); 
				roiManager("Select", 1);
				run("Enlarge...", "enlarge=-2");
				roiManager("Update");
				run("Make Inverse");
				run("Set...", "value=NaN stack");
				run("Make Inverse");
				roiManager("Show None");


				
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

						
						roiManager("Select",newArray(1,3));
						roiManager("XOR");
						roiManager("Add");
						roiManager("Select", 4);
						roiManager("Rename", "x1-xanf");
						roiManager("Select",2);
						roiManager("Delete");

						
						roiManager("Select", 2);
						roiManager("Add");
						roiManager("Select", 2);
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
				
				
				
				// Save ROIs with the name of the act
				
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
				if (roiManager("count")==4){
				
				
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
				}else{
				    print("NO UV particles found by Adaptative thresholding");
					// Delete previous rois and open again to have scale bar, x1, mel, col 
					roiManager("Select All");
					roiManager("Delete");
					// Load the ROIs based on melanin 
				    roiManager("Open", newOutputFolder + "ROI_" + title + ".zip");
                    
					// Make a dummy small ROI for UV
                    makeRectangle(0, 0, 10, 10);
					roiManager("Add");
					roiManager("Select", roiManager("Count")-1);
					roiManager("Rename", "x1-uv.2f.shrink");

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
					
					roiManager("Select", 3);
					roiManager("Add");
					roiManager("Select", 3);
					roiManager("Delete");
                    
				
				}
				
				bar=0; uv=1; x1=2; mel=3; col=4; 
				/////// SEGMENTATION IS FINISHED AND READY FOR INSPECTION AND SAVING AS ANNOTATION////////////////
				
				
				// Turn back to normal appearance, because humans (unlike robots) prefer the beauty of unaltered nature
				selectImage(coneCatchTitle);
				run("Invert LUTs");
				roiManager("Select", x1);
				roiManager("Rename", "x1-all2");
				roiManager("Show None");
				run("Set Measurements...", "display redirect=None decimal=3");
				selectImage(ccName);
				
				
				waitForUser("Examine segmentation","The multispectral wizard lizard waved its wand\nto unweave the wyrm's wavebands\nShall the incantations proceed?");
				
				// Select Log window and save
				selectWindow("Log");
				saveAs("Text", newOutputFolder+coneCatchTitle +"_"+scale_info+".txt");
				
				// Measure the 4 ROIs
				selectWindow(coneCatchTitle);
				run("Measure ROIs");
				
				// Save Results table and the ROIs with the name of the active image.
				
				title = getTitle();
				saveAs("Results", newOutputFolder + "Colour_" + title + ".csv");
				roiManager("Select", newArray(1, roiManager("count") - 1));
				roiManager("Save", newOutputFolder + "ROI_" + title + ".zip");

				// HCF 15-08-2025 Save the name of the file with the ROIs for cropping
				roinameh = newOutputFolder + "ROI_" + title + ".zip";
				
				/////////// ANALYSE PARTICLES FOR PATTERN ANALYSIS ON BINARY MASKS /////////////////
				
				run("Set Measurements...", "area perimeter bounding fit shape feret's display redirect=None decimal=3");
				
				// Analyze Particles for UV ROIs (selected based on its index position in the roi manager) 
				
				// Get the title of conecatchimage (I could use coneCatchImge but I coded this redundant part)
				title = getTitle();
				

			    // Select uv roi
			    roiManager("Select", uv);
			   	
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
				roiManager("Select", x1);
				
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
				   
				roiManager("Select", newArray(uv, x1, mel, col));
				roiManager("Multi Measure");
				title_sin_uv=replace(title, "-uv.2","");
				saveAs("Results", newOutputFolder + "Area_all_rois_" + title_sin_uv + ".csv");	
				close("Area_all_rois_" + title + ".csv");

				
				
				// Analyze Particles for mel ROI (selected based on its index position in the roi manager) 
				
				// Annotations for this chunk follow the structure of lines 551-604
				run("Set Measurements...", "area perimeter bounding fit shape feret's display redirect=None decimal=3");
				selectWindow(coneCatchTitle);
				title = getTitle();
				roiManager("Select", mel);
				sel = getInfo("selection.name");
				run("Create Mask");
				rename(title + "_" + sel);
				title = getTitle();
				saveAs("PNG", newOutputFolder +title);
				
				// HCF 15-08-2025 Save the name of the png file for cropping
				masknameh = newOutputFolder + title + ".png";
				nameh= newOutputFolder + title;

				roiManager("Select", x1);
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

				// HCF 15-08-2025 Cropping the pattern in a squared image
				OKjch=false;
				while(OKjch==false){
				   open (masknameh);
                   run("ROI Manager...");
                   roiManager("Open", roinameh);
				   roiManager("Select", 0);
				   roiManager("Delete");
				   roiManager("Select", 0);
				   roiManager("Delete");
				   roiManager("Select", 0);
				   roiManager("Delete");
				   roiManager("Select", 0);
				   roiManager("Delete");
                   roiManager("Show All");
                   setTool("Rectangular");
                   waitForUser("select area");
				
                   
                   if (selectionType() == 0) {
                      run("Crop");
					  Dialog.create("Pattern extraction");
		              Dialog.addCheckbox("is this ok?", false);
	                  Dialog.show();
					  OKjch= Dialog.getCheckbox();
					  if (OKjch==true){
                         saveAs("PNG", nameh + "_pat");
					  }else{
				         roiManager("Deselect");
				         roiManager("Delete");
				         close("*");
					  }
                   }else{
					  OKjch=true;
					  continue;
				   }
				}
				roiManager("Deselect");
				roiManager("Delete");
				close("*");
				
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


//// Congratulations, you reached the end of the script. 
//// It's 2046, the world is a barren and toxic wasteland after three decades of water wars.
//// Podarcis is just a name that brings you sweet memories of rare feasts in the early days of the apocalypse
//// Damn, they were tasty. And colourful. Green ones were easy to spot against the dull gray ash that covered the dry mediterranean basin.
//// Ready your machete and come with me. We need to leave the safehouse and collect berries.
//// 

///// Useful things ////////////////

// Useful loop to code script that need imagej to remember names of objects and use them in following steps
//if (nImages>0) {
//output = getDirectory("Choose output Directory");
//	rename("culo_cc");
//title = getTitle();
//print(output + "ROI_" + title + ".zip");
//roiManager("Open", output + "ROI_" + title + ".zip");
//}



// https://petebankhead.gitbooks.io/imagej-intro/content/chapters/rois/rois.html

// https://forum.image.sc/t/how-to-write-a-macro-to-skip-and-continue-if-no-roi-can-be-created/81426/2

//   \n     Use this to make a new line in a dialog box


// You have the option to select “Composite ROIs”. With this being checked, the ROI of the overlay masks will match the “include holes” option, i.e. holes will not be colored. Keeping “Composite ROIs” unchecked will lead to fully filled and colored ROIs, irrespective of the “include holes” option, as in thread-opening case.
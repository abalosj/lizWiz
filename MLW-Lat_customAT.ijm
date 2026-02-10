
//// The objective of this macro is to obtain variables of colour and pattern from .mspec images generated 
//// with the MICAtoolbox plugin of ImageJ.

//// Requires a folder with raw images and .mspec files.

//// Output consists of several files that can be used to run further automatic analyses


macro "Multispectral Lizard Wizard-lat" {
	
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
				
				// LEGACY VERSION
				// rename(ccName+"cc"); // If your .mspec names end with a _
				// rename(ccName+"_cc"); // If your .mspec names do not end with a _
				
				// Saves the name of the cone catch image as an object to use later to save tables with
				// unique lizard names in their file name
				// coneCatchTitle = getTitle();
				
				
				// New 2026 Version (Jabalos - 06-02-2026)
				// Keep an untouched copy of the ccImage
				rename(ccName+"cc-ori");     // If your .mspec names end with a _ // keep an untouched copy around
				// Create a duplicate of the ccImage
				run("Duplicate...", "duplicate");
				// Name the duplicate, which will be the working one
				rename(ccName+"cc");         // this is the “working” one
				// Store the name of the ccName+cc as coneCatchTitle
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
				Dialog.addNumber("Length, diameter or bounding box dimensions (e.g. in mm)", 0);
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
				roiManager("Rename", "lat");
				
				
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
				
				// Filter the selection by size, eliminating particles smaller than 0.08 and with circularity smaller than 0.03
				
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
						
						// Combine the selected ROIs into a single ROI named "flk-melf"
						roiManager("Combine");
						roiManager("Add");
						
						// Delete the ROIs corresponding to the particles
						roiManager("Select", indexes);
						roiManager("Delete");
						
						// Rename the newly generated ROI to "flk-melf"
						roiManager("Select", 4);
						roiManager("Rename", "flk-melf");
						// Delete first unfiltered AT
						roiManager("Select",3);
						roiManager("Delete");
						
						
						///////////////////// IF NO MEL PARTICLES PASS THE CUT /////////////////////////////////
						} else {
						
						
						print("Only small mel particles found---Retaining largest particle");
						
						//  Select whole area	
						roiManager("Select", 1);
						//	run("Analyze Particles...", "  show=Overlay summarize add composite");
						
						// run an Analyze particles to exclude only things with a very non-circular shape (e.g. weird edge lines)
						run("Analyze Particles...", "circularity=0.00-1.00  show=Overlay summarize add composite");
						run("Summarize");
						
						// Run a loop on the table with the areas of each particle to find the larger one
						// First area will be compared with an area value of -1 (to make sure it is impossible that no particle is found to be the largest
						maxArea = -1; 
						// First index is set to -1 to make sure all particles are compared
						idx = -1; 
						// For each particle generated (excluding the first 4, which are scale bar, flk, flk-col and flk-mel
						for(n=0; n<nResults - 4; n++) {  
							// Get the value corresponding to the n row in the "Area" column of the table named Results
							area = getResult("Area", n);
							// If area is larger than maxArea, rewrite maxArea and idx (row index in the Results table)  
							if (area > maxArea){
								maxArea = area;
								idx = n;
							}
						}
						
						// Select the largest particle (corresponding to index idx+4) and add it to roimanager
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
						roiManager("Rename", "flk-melf2");     ///////// Change name to melf2		
						
						// Delete old mel		
						roiManager("Select", 3);
						roiManager("Delete");
						
						
						
						// Close summary and results table
						selectWindow("Results");
						run("Close");
						selectWindow("Summary");
						run("Close");
						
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
				
				// Duplicate image 
				run("Duplicate...", "ignore duplicate");
				
				// Invert the LUTs to keep pixel values but invert appeareance (AT detects dark areas)
				selectImage(coneCatchTitle+"-1");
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
				
				// Filter the selection by size, eliminating particles smaller than 0.08 and with circularity smaller than 0.03
				
				// Set the measurements for Particle analysis
				run("Set Measurements...", "area perimeter bounding fit shape feret's display redirect=None decimal=3");
				
				if (nImages>0) {
					// Get the number of ROIs currently in the ROI Manager
					nPreExistingROIs = roiManager("count");
					
					// Select a single ROI
					roiManager("Select", 3);  // As long as roi of interest is in index =3
					
					// Create a mask from the selected ROI
					run("Create Mask");
					
					// Analyze particles, excluding small particles based on size and circularity
					run("Analyze Particles...", "size=0.08-Infinity circularity=0.00-1.00 show=[Overlay Masks] add composite");
					
					// Get the number of ROIs in the ROI Manager after particle analysis
					nParticles = roiManager("count");
					
					//  Check if any particles pass the cut
					
					particle_diff= nParticles-nPreExistingROIs;
					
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
						
						// Combine the selected ROIs into a single ROI named "flk-uv.2"
						roiManager("Combine");
						roiManager("Add");
						
						// Delete the ROIs corresponding to the particles
						roiManager("select", indexes);
						roiManager("Delete");
						
						// Rename the newly generated ROI to "flk-uv.2"
						roiManager("Select", 4);
						roiManager("Rename", "lat-uv.2");
						// Delete first unfiltered AT
						roiManager("Select",3);
						roiManager("Delete");
						
						} else {
						print("Only small uv particles found---Retaining largest particle");
						
						//  Select whole area	
						roiManager("Select", 1);
						//	run("Analyze Particles...", "  show=Overlay summarize add composite");
						run("Analyze Particles...", "circularity=0.00-1.00  show=Overlay summarize add composite");
						run("Summarize");
						
						
						maxArea = -1; // Initial maxArea set to 1
						idx = -1; 
						
						// Please explain what this does	
						for(n=0; n<nResults - 4; n++) { 
							
							// Get the value of the column area corresponding to the row n 		
							area = getResult("Area", n);
							// Check if area is larger than previously found maxArea
							if (area > maxArea){
								maxArea = area;				
								idx = n;
							}
						}
						
						// Select the largest and add it to roimanager
						roiManager("Select", idx + 4);
						roiManager("Add");
						
						
						
						// Delete the ROIs corresponding to all the particles
						nRois = roiManager("Count");
						deleteRoi = newArray(nRois - 5);
						for (v=0; v<nRois-5; v++){
							deleteRoi[v] = v + 4;
						}
						roiManager("Select", deleteRoi);
						roiManager("Delete");
						
						// Rename the new uv contour (corresponding to largest particle)
						roiManager("Select", 4);
						roiManager("Rename", "lat-uv.2");     ///////// Change name to uvf		
						
						// Delete old uv	
						roiManager("Select", 3);
						roiManager("Delete");
						
						
						
						// Close summary and results table
						selectWindow("Results");
						run("Close");
						selectWindow("Summary");
						run("Close");
						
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
					
					// Create a contour including both mel and overlap, except the pixels where they overlap, save as Mel2
					roiManager("XOR");
					roiManager("Add");
					roiManager("Select", 7);
					roiManager("Rename", "lat-mel2");
					
					// Select UV, flk, and mel2 contours and create a contour with the parts where they do not overlap, rename as col2
					roiManager("Select", newArray(1,3,7));
					roiManager("XOR");
					roiManager("Add");
					roiManager("Select", 8);
					roiManager("Rename", "lat-col2");
					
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
					
					// Delete col and open again to have scale bar, uv, flk, mel, col (order is reversed without this step)
					// This step is necessary because the indices for selecting ROIs in the manager are hardcoded
					roiManager("Select", 3);
					roiManager("Delete");
					roiManager("Open", newOutputFolder + "ROI_" + title + ".zip");
					roiManager("Select", newArray(4,5,7));
					roiManager("Delete");
					roiManager("Select", 3);
					roiManager("Rename", "lat-mel2");
					roiManager("Select", 4);
					roiManager("Rename", "lat-col2");
					
					// We still have to filter col2 (which includes uv but not mel)
					// Select uv and col2
					roiManager("Select", newArray(1,2,3));
					roiManager("XOR");
					roiManager("Add");
					roiManager("Select", 5);
					roiManager("Rename", "lat-col2");
					roiManager("Select", 4);
					roiManager("Delete");
					roiManager("Select", newArray(0,1,2,3,4));
					roiManager("Save", newOutputFolder + "ROI_" + title + ".zip");
				}
				
				
				
				
				
				//////// RESEGMENT THE LATERAL TO SPLIT OVS FROM FLANK (KEEPING OVS) /////////////////////
				
				
				// Select the window with the conecatch image 
				selectWindow(coneCatchTitle);
				//run("Invert LUTs");
				
				// Selects the polygon tool to delineate the ROI, rename, and save for future use
				setTool("polygon");
				makePolygon(1170,1104,1134,1290,1104,1440,1122,1566,1176,1620,1518,1638,2010,1572,2424,1536,2850,1482,3120,1452,3378,1392,3684,1386,3900,1362,3948,900,3714,822,3264,786,2856,774,2646,780,2208,846,1812,900,1572,948,1368,984);
				roiManager("Show None");
				waitForUser("Select OVS AREA","Select the OVS ROI (OUTSIDE OF LATERAL ROI)\nand click OK or press cancel to stop");
				roiManager("Add");
				roiManager("Select", 5);
				roiManager("Rename", "oo");
				roiManager("Select", newArray(0,1,2,3,4,5)); roiManager("Save", newOutputFolder + "ROI_" + title + "_lat.zip");
				
				// UV spots included within ovs roi
				roiManager("Select", newArray(1,2,5));
				roiManager("AND");
				if (selectionType()>-1){
					roiManager("Add");
					roiManager("Select", 6);
					roiManager("Rename", "ovs-uv.2");
					print("UV in OVS");
					}else{ 
					roiManager("Select", newArray(2,5));
					roiManager("AND");
					roiManager("Add");
					roiManager("Select", 6);
					roiManager("Rename", "ovs-NOuv.2");
					print("NO UV in OVS");
				}
				
				// Saving the OVS roi
				roiManager("Select", newArray(2,5));
				roiManager("AND");
				roiManager("Add");
				roiManager("Select", 7);
				roiManager("Rename", "ovs-all2");
				
				// Saving the melanin ROI
				roiManager("Select", newArray(2,3,5));
				roiManager("AND");
				if (selectionType()>-1){
					roiManager("Add");
					roiManager("Select", 8);
					roiManager("Rename", "ovs-mel2");
					print("Mel in OVS");
					}else{ 
					roiManager("Select", newArray(2,5));
					roiManager("AND");
					roiManager("Add");
					roiManager("Select", 8);
					roiManager("Rename", "ovs-NOmel2");
					print("NO mel in OVS");
				}
				
				
				
				// Saving the colour ROI
				roiManager("Select", newArray(2,4,5));
				roiManager("AND");
				if (selectionType()>-1){
					roiManager("Add");
					roiManager("Select", 9);
					roiManager("Rename", "ovs-col2");
					print("Col in OVS");
					}else{ 
					roiManager("Select", newArray(2,5));
					roiManager("AND");
					roiManager("Add");
					roiManager("Select", 9);
					roiManager("Rename", "ovs-NOcol2");
					print("NO col in OVS");
				}
				
				// Delete ROIs based on the whole lateral area
				roiManager("Select", newArray(1,2,3,4,5));
				roiManager("Delete");
				
				
				/////// OVS SEGMENTATION IS FINISHED AND READY FOR INSPECTION AND SAVING AS ANNOTATION////////////////
				
				// Turn back to normal appearance, because humans (unlike robots) prefer the beauty of unaltered nature
				selectImage(coneCatchTitle);
				//run("Invert LUTs");
				roiManager("Select", 2);
				roiManager("Rename", "ovs-all2");
				//roiManager("Select", 1);
				//roiManager("Rename", "ovs-uv.2");
				roiManager("Show None");
				run("Set Measurements...", "display redirect=None decimal=3");
				
				
				// waitForUser("Examine segmentation","The multispectral wizard lizard waved its wand\nto unweave the wyrm's (OVS) wavebands\nShall the incantations proceed?");
				
				// Close duplicate of cone catch image
				close(coneCatchTitle+"-1");
				
				// Select Log window and save
				//selectWindow("Log");
				//saveAs("Text", newOutputFolder+coneCatchTitle +"_"+scale_info+"_ovs.txt");
				
				// Measure the 4 ROIs
				selectWindow(coneCatchTitle);
				run("Measure ROIs");
				
				// Save Results table and the ROIs with the name of the active image.
				
				title = getTitle();
				saveAs("Results", newOutputFolder + "Colour_" + title + "_ovs.csv");
				roiManager("Select", newArray(0, 1, 2, 3, 4));
				roiManager("Save", newOutputFolder + "ROI_" + title + "_ovs.zip");
				
				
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
				
				// Select the whole ROI flk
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
				title_sin_uv = replace(title, "-uv.2","");
				title_sin_uv = replace(title, "-NOuv.2","");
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
				roiManager("Deselect");
				roiManager("Delete");
				//close("*");
				
				
				
				
				
				//////// RE-SEGMENT THE LATERAL TO SPLIT FLANK FROM OVS (KEEPING FLANK) /////////////////////
				
				
				// Select the window with the conecatch image 
				selectWindow(coneCatchTitle);
				title=getTitle();
				
				// Duplicate image 
				run("Duplicate...", "ignore duplicate");
				selectImage(coneCatchTitle+"-1");
				
				// Selects the polygon tool to delineate the ROI
				setTool("polygon");
				makePolygon(1170,1104,1134,1290,1104,1440,1122,1566,1176,1620,1518,1638,2010,1572,2424,1536,2850,1482,3120,1452,3378,1392,3684,1386,3900,1362,3948,900,3714,822,3264,786,2856,774,2646,780,2208,846,1812,900,1572,948,1368,984);
				
				// Load the ROIS from whole lateral side and OVS
				
				roiManager("Open", newOutputFolder + "ROI_" + title + "_lat.zip");
				roiManager("Open", newOutputFolder + "ROI_" + title + "_ovs.zip");
				roiManager("Select",6);
				roiManager("Delete");
				
				// Uses the scaled x1.2 version of lat to segment flank ROI out of Lat
				roiManager("Show None");
				roiManager("Select",2);
				run("Scale... ", "x=1.2 y=1.2 centered");
				roiManager("Add");
				// Aks user to define flank ROI and rename as ff
				//waitForUser("Select Flank AREA","Select the flank ROI (OUTSIDE OF LATERAL ROI AND OVS ROI)\nand click OK or press cancel to stop");
				//roiManager("Add");
				roiManager("Select", 10);
				roiManager("Rename", "ff");
				
				
				
				// Take OVS and LAT ROIs out from ff
				
				roiManager("Select", newArray(5,10));
				roiManager("AND");
				roiManager("Add");
				roiManager("Select", 11);
				roiManager("Rename", "overlap_ff_oo");
				roiManager("Select", newArray(10,11));
				roiManager("XOR");
				roiManager("Add");
				roiManager("Select", 12);
				roiManager("Rename", "ff_no_oo");
				roiManager("Select", newArray(2,12));
				roiManager("AND");
				roiManager("Add");
				roiManager("Select", 13);
				roiManager("Rename", "ff_no_oo_no_lat");
				
				
				// Obtain flank ROIs
				
				// Delete ROIs used to obtain ff (OVS, lat, and overlap ROIs)
				roiManager("Select", newArray(5,6,7,8,9,10,11,12));
				roiManager("Delete");
				
				// Get uv ROI
				roiManager("Select", newArray(1,2,5));
				roiManager("AND");
				if (selectionType()>-1){
					roiManager("Add");
					roiManager("Select", 6);
					roiManager("Rename", "flk-uv.2");
					print("UV in Flank");
					}else{ 
					roiManager("Select", newArray(2,5));
					roiManager("AND");
					roiManager("Add");
					roiManager("Select", 6);
					roiManager("Rename", "flk-NOuv.2");
					print("NO UV in Flank");
				}				
				
				
				// Get Flank ROI (matches with ff, but just for consistency with code on the OVS roi)
				roiManager("Select", newArray(2,5));
				roiManager("AND");
				roiManager("Add");
				roiManager("Select", 7);
				roiManager("Rename", "flk-all2");
				
				// Get melanin ROI
				roiManager("Select", 5);
				roiManager("Select", newArray(2,3,5));
				roiManager("AND");
				if (selectionType()>-1){
					roiManager("Add");
					roiManager("Select", 8);
					roiManager("Rename", "flk-mel2");
					print("Mel in Flank");
					}else{ 
					roiManager("Select", newArray(2,5));
					roiManager("AND");
					roiManager("Add");
					roiManager("Select", 8);
					roiManager("Rename", "flk-NOmel2");
					print("NO Mel in Flank");
				}
				
				// Get colur ROI
				roiManager("Select", 5);
				roiManager("Select", newArray(2,4,5));
				roiManager("AND");
				if (selectionType()>-1){
					roiManager("Add");
					roiManager("Select", 9);
					roiManager("Rename", "flk-col2");
					roiManager("Show None");
					print("Col in Flank");
					}else{ 
					roiManager("Select", newArray(2,5));
					roiManager("AND");
					roiManager("Add");
					roiManager("Select", 9);
					roiManager("Rename", "flk-NOcol2");
					print("NO Col in Flank");
				}
				
				// Delete WHOLE FLANK ROIs
				roiManager("Select", newArray(1,2,3,4,5));
				roiManager("Delete");
				
				
				
				/////// FLANK SEGMENTATION IS FINISHED AND READY FOR INSPECTION AND SAVING AS ANNOTATION////////////////
				
				// Select .mspec image for visualization
				selectImage(coneCatchTitle);
				// Turn back to normal appearance, because humans (unlike robots) prefer the beauty of unaltered nature
				//run("Invert LUTs");
				
				// Rename ROIs
				roiManager("Select", 2);
				roiManager("Rename", "flk-all2");
				//roiManager("Select", 1);
				//roiManager("Rename", "flk-uv.2");
				roiManager("Show None");
				run("Set Measurements...", "display redirect=None decimal=3");
				
				
				// waitForUser("Examine segmentation","The multispectral wizard lizard waved its wand\nto unweave the wyrm's (flank) wavebands\nShall the incantations proceed?");
				
				// Close duplicate of cone cacth image
				close(coneCatchTitle+"-1");
				
				// Select Log window and save
				selectWindow("Log");
				saveAs("Text", newOutputFolder+coneCatchTitle +"_"+scale_info+".txt");
				
				// Measure the 4 ROIs
				selectWindow(coneCatchTitle);
				run("Measure ROIs");
				
				// Save Results table and the ROIs with the name of the active image.
				
				title = getTitle();
				saveAs("Results", newOutputFolder + "Colour_" + title + "_flk.csv");
				roiManager("Select", newArray(0, 1, 2, 3, 4));
				roiManager("Save", newOutputFolder + "ROI_" + title + "_flk.zip");
				
				////////// SAVE ALL THE ROIS TOGETHER OVERWRITING THE UNFILTERED ROIS ON MELANIN ///////////
				roiManager("Deselect");
				roiManager("Delete");
				roiManager("Open", newOutputFolder + "ROI_" + title + "_lat.zip");
				roiManager("Open", newOutputFolder + "ROI_" + title + "_ovs.zip");
				roiManager("Open", newOutputFolder + "ROI_" + title + "_flk.zip");
				roiManager("Save", newOutputFolder + "ROI_" + title + ".zip");
				roiManager("Deselect");
				roiManager("Delete");
				roiManager("Open", newOutputFolder + "ROI_" + title + "_flk.zip");
				
				
				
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
				
				// Select the whole ROI flk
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
				title_sin_uv = replace(title, "-uv.2","");
				title_sin_uv = replace(title, "-NOuv.2","");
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
				close("Area_by_particle_" + title + ".csv");
				close("Results");
				roiManager("Deselect");
				roiManager("Delete");
				// close("*");
				
				// Close things and copy of the coneCatch used until now (Modified Jabalos 07-02-2026)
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
				title = getTitle();

				// Recover the ROIs for the lat region
				//Save oo roi for later use
				run("ROI Manager...");
				roiManager("Open", oldOutputFolder + "ROI_" + title + "_lat.zip");
				roiManager("Select", newArray(0, 1, 2, 3, 4));
				roiManager("Delete");
				roiManager("Save", oldOutputFolder + "ROI_" + title + "_oo.zip");
				
				// Open lat ROIS
				roiManager("Delete");
				roiManager("Open", oldOutputFolder + "ROI_" + title + "_lat.zip");
				// roiManager("Save", newOutputFolder + "ROI_" + title + "_lat.zip");
            
                roiManager("Show All");
				nroihc=roiManager("count");
				for (ihc = nroihc-1; ihc>0; ihc--){
				    roiManager("Select", ihc);
					rName = Roi.getName(); 
		            if (matches(rName, "lat")) { 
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
				roiManager("Rename", "lat");
				
				// Duplicate image 
				run("Duplicate...", "ignore duplicate");
				selectWindow(coneCatchTitle);
				
				////////////////// DELETE EVERYTHING OUTSIDE THE ROI TO AVOID PROBLEMS //////////////////////////////////////
				// Set the pixel values outside of the flk ROI as NaN. 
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
				File.append(arguments, newOutputFolder + "Thresholding_values_mel.txt"); 
				roiManager("Select", 1);
				run("Enlarge...", "enlarge=-2");
				roiManager("Update");
				run("Make Inverse");
				run("Set...", "value=NaN stack");
				run("Make Inverse");
				roiManager("Show None");
				
				
				OKich=false;
				
				//////////////////////// FILTER AT ON MELANIN BY SIZE AND CIRCULARITY ////////////////
				
				// Filter the selection by size, eliminating particles smaller than 0.08 and with circularity smaller than 0.03
				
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
						
						// Combine the selected ROIs into a single ROI named "flk-melf"
						roiManager("Combine");
						roiManager("Add");
						
						// Delete the ROIs corresponding to the particles
						roiManager("Select", indexes);
						roiManager("Delete");
						
						// Rename the newly generated ROI to "flk-melf"
						roiManager("Select", 4);
						roiManager("Rename", "flk-melf");
						// Delete first unfiltered AT
						roiManager("Select",3);
						roiManager("Delete");
						
						
						///////////////////// IF NO MEL PARTICLES PASS THE CUT /////////////////////////////////
						} else {
						
						
						print("Only small mel particles found---Retaining largest particle");
						
						//  Select whole area	
						roiManager("Select", 1);
						//	run("Analyze Particles...", "  show=Overlay summarize add composite");
						
						// run an Analyze particles to exclude only things with a very non-circular shape (e.g. weird edge lines)
						run("Analyze Particles...", "circularity=0.00-1.00  show=Overlay summarize add composite");
						run("Summarize");
						
						// Run a loop on the table with the areas of each particle to find the larger one
						// First area will be compared with an area value of -1 (to make sure it is impossible that no particle is found to be the largest
						maxArea = -1; 
						// First index is set to -1 to make sure all particles are compared
						idx = -1; 
						// For each particle generated (excluding the first 4, which are scale bar, flk, flk-col and flk-mel
						for(n=0; n<nResults - 4; n++) {  
							// Get the value corresponding to the n row in the "Area" column of the table named Results
							area = getResult("Area", n);
							// If area is larger than maxArea, rewrite maxArea and idx (row index in the Results table)  
							if (area > maxArea){
								maxArea = area;
								idx = n;
							}
						}
						
						// Select the largest particle (corresponding to index idx+4) and add it to roimanager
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
						roiManager("Rename", "flk-melf2");     ///////// Change name to melf2		
						
						// Delete old mel		
						roiManager("Select", 3);
						roiManager("Delete");
						
						
						
						// Close summary and results table
						selectWindow("Results");
						run("Close");
						selectWindow("Summary");
						run("Close");
						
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
				roiManager("Deselect");
				roiManager("Delete");
				
				roiManager("Open", newOutputFolder + "ROI_" + title + ".zip");
				roiManager("Select", newArray(0, 1, 2,3));
				roiManager("Select", newArray(2,3));
				roiManager("Delete");
				
				
				// Duplicate image 
				// run("Duplicate...", "ignore duplicate");
				
				// Invert the LUTs to keep pixel values but invert appeareance (AT detects dark areas)
				selectImage(coneCatchTitle+"-1");
				run("Invert LUTs");
				
				// AT that works kind of nice with UV spots
				setSlice(1);
				run("Enhance Contrast...", "saturated=4");

				// --- FORCE x1 enlarged BEFORE UV AT ---
				roiManager("Select", 1);
				run("Enlarge...", "enlarge=2");
				roiManager("Update");
				run("Make Inverse");
				run("Set...", "value=NaN stack");
				run("Make Inverse");
				roiManager("Show None");

				roiManager("Select", 1);

				
				///////////////////// RUN ADAPTIVE THRESHOLDING ON UV SLICE TO FIND UV CONTOUR ////////////////////////////
				

				
				OKich=false;
				while(OKich==false){
					    Dialog.create("Adaptive Thresholding");
	                    Dialog.addNumber("High_Pass", 16);
	                    Dialog.addNumber("Low_Pass", 150);
	                    Dialog.addNumber("Threshold", 0.77);
	                Dialog.show();
                    highPasshc = Dialog.getNumber();
                    lowPasshc = Dialog.getNumber();
                    thresholdhc = Dialog.getNumber();
				    arguments= "high_pass=" + highPasshc + " low_pass=" + lowPasshc + " threshold=" + thresholdhc + " image=UV";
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
				File.append(arguments, newOutputFolder + "Thresholding_values_uv.txt"); 
				// --- RESTORE x1 to normal AFTER UV AT ---
				roiManager("Select", 1);
				run("Enlarge...", "enlarge=-2");
				roiManager("Update");
				run("Make Inverse");
				run("Set...", "value=NaN stack");
				run("Make Inverse");
				roiManager("Show None");
				
				

				
				
				///////////////////// FILTER UV AT BY SIZE AND CIRCULARITY ///////////////////////////
				
				////// ANNOTATION OF THIS PART IS BETTER EXPLAINED IN THE UPPER PART 
				///// CHECK AT LINES 127-265
				
				// Filter the selection by size, eliminating particles smaller than 0.08 and with circularity smaller than 0.03
				
				// Set the measurements for Particle analysis
				run("Set Measurements...", "area perimeter bounding fit shape feret's display redirect=None decimal=3");
				
				if (nImages>0) {
					// Get the number of ROIs currently in the ROI Manager
					nPreExistingROIs = roiManager("count");
					
					// Select a single ROI
					roiManager("Select", 3);  // As long as roi of interest is in index =3
					
					// Create a mask from the selected ROI
					run("Create Mask");
					
					// Analyze particles, excluding small particles based on size and circularity
					run("Analyze Particles...", "size=0.08-Infinity circularity=0.00-1.00 show=[Overlay Masks] add composite");
					
					// Get the number of ROIs in the ROI Manager after particle analysis
					nParticles = roiManager("count");
					
					//  Check if any particles pass the cut
					
					particle_diff= nParticles-nPreExistingROIs;
					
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
						
						// Combine the selected ROIs into a single ROI named "flk-uv.2"
						roiManager("Combine");
						roiManager("Add");
						
						// Delete the ROIs corresponding to the particles
						roiManager("select", indexes);
						roiManager("Delete");
						
						// Rename the newly generated ROI to "flk-uv.2"
						roiManager("Select", 4);
						roiManager("Rename", "lat-uv.2");
						// Delete first unfiltered AT
						roiManager("Select",3);
						roiManager("Delete");
						
						} else {
						print("Only small uv particles found---Retaining largest particle");
						
						//  Select whole area	
						roiManager("Select", 1);
						//	run("Analyze Particles...", "  show=Overlay summarize add composite");
						run("Analyze Particles...", "circularity=0.00-1.00  show=Overlay summarize add composite");
						run("Summarize");
						
						
						maxArea = -1; // Initial maxArea set to 1
						idx = -1; 
						
						// Please explain what this does	
						for(n=0; n<nResults - 4; n++) { 
							
							// Get the value of the column area corresponding to the row n 		
							area = getResult("Area", n);
							// Check if area is larger than previously found maxArea
							if (area > maxArea){
								maxArea = area;				
								idx = n;
							}
						}
						
						// Select the largest and add it to roimanager
						roiManager("Select", idx + 4);
						roiManager("Add");
						
						
						
						// Delete the ROIs corresponding to all the particles
						nRois = roiManager("Count");
						deleteRoi = newArray(nRois - 5);
						for (v=0; v<nRois-5; v++){
							deleteRoi[v] = v + 4;
						}
						roiManager("Select", deleteRoi);
						roiManager("Delete");
						
						// Rename the new uv contour (corresponding to largest particle)
						roiManager("Select", 4);
						roiManager("Rename", "lat-uv.2");     ///////// Change name to uvf		
						
						// Delete old uv	
						roiManager("Select", 3);
						roiManager("Delete");
						
						
						
						// Close summary and results table
						selectWindow("Results");
						run("Close");
						selectWindow("Summary");
						run("Close");
						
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
					
					// Create a contour including both mel and overlap, except the pixels where they overlap, save as Mel2
					roiManager("XOR");
					roiManager("Add");
					roiManager("Select", 7);
					roiManager("Rename", "lat-mel2");
					
					// Select UV, flk, and mel2 contours and create a contour with the parts where they do not overlap, rename as col2
					roiManager("Select", newArray(1,3,7));
					roiManager("XOR");
					roiManager("Add");
					roiManager("Select", 8);
					roiManager("Rename", "lat-col2");
					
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
					
					// Delete col and open again to have scale bar, uv, flk, mel, col (order is reversed without this step)
					// This step is necessary because the indices for selecting ROIs in the manager are hardcoded
					roiManager("Select", 3);
					roiManager("Delete");
					roiManager("Open", newOutputFolder + "ROI_" + title + ".zip");
					roiManager("Select", newArray(4,5,7));
					roiManager("Delete");
					roiManager("Select", 3);
					roiManager("Rename", "lat-mel2");
					roiManager("Select", 4);
					roiManager("Rename", "lat-col2");
					
					// We still have to filter col2 (which includes uv but not mel)
					// Select uv and col2
					roiManager("Select", newArray(1,2,3));
					roiManager("XOR");
					roiManager("Add");
					roiManager("Select", 5);
					roiManager("Rename", "lat-col2");
					roiManager("Select", 4);
					roiManager("Delete");
					roiManager("Select", newArray(0,1,2,3,4));
					roiManager("Save", newOutputFolder + "ROI_" + title + ".zip");
				}
				
				// SAVE 2nd-pass LAT ROIs (overwrite the copied 1st-pass lat.zip)
				
				roiManager("Open", oldOutputFolder + "ROI_" + title + "_oo.zip");
				roiManager("Select", newArray(0,1,2,3,4,5)); 
				roiManager("Save", newOutputFolder + "ROI_" + title + "_lat.zip");
				roiManager("Select", 5); 
				roiManager("Delete"); 
				// salvar lat al final del todo por que no entiendo nada
				
				
				//////// RESEGMENT THE LATERAL TO SPLIT OVS FROM FLANK (KEEPING OVS) /////////////////////
				
				
				// Select the window with the conecatch image 
				selectWindow(coneCatchTitle);
				//run("Invert LUTs");
				
				// Get Rois to split OVS from flank
				run("ROI Manager...");
				roiManager("Open", oldOutputFolder + "ROI_" + title + "_oo.zip");
            
			
				// UV spots included within ovs roi
				
				roiManager("Select", newArray(1,2,5));
				roiManager("AND");
				if (selectionType()>-1){
					roiManager("Add");
					roiManager("Select", 6);
					roiManager("Rename", "ovs-uv.2");
					print("UV in OVS");
					}else{ 
					roiManager("Select", newArray(2,5));
					roiManager("AND");
					roiManager("Add");
					roiManager("Select", 6);
					roiManager("Rename", "ovs-NOuv.2");
					print("NO UV in OVS");
				}
				
				// Saving the OVS roi
				roiManager("Select", newArray(2,5));
				roiManager("AND");
				roiManager("Add");
				roiManager("Select", 7);
				roiManager("Rename", "ovs-all2");
				
				// Saving the melanin ROI
				roiManager("Select", newArray(2,3,5));
				roiManager("AND");
				if (selectionType()>-1){
					roiManager("Add");
					roiManager("Select", 8);
					roiManager("Rename", "ovs-mel2");
					print("Mel in OVS");
					}else{ 
					roiManager("Select", newArray(2,5));
					roiManager("AND");
					roiManager("Add");
					roiManager("Select", 8);
					roiManager("Rename", "ovs-NOmel2");
					print("NO mel in OVS");
				}
				
				
				
				// Saving the colour ROI
				roiManager("Select", newArray(2,4,5));
				roiManager("AND");
				if (selectionType()>-1){
					roiManager("Add");
					roiManager("Select", 9);
					roiManager("Rename", "ovs-col2");
					print("Col in OVS");
					}else{ 
					roiManager("Select", newArray(2,5));
					roiManager("AND");
					roiManager("Add");
					roiManager("Select", 9);
					roiManager("Rename", "ovs-NOcol2");
					print("NO col in OVS");
				}
				
				// Delete ROIs based on the whole lateral area
				roiManager("Select", newArray(1,2,3,4,5));
				roiManager("Delete");
				
				
				/////// OVS SEGMENTATION IS FINISHED AND READY FOR INSPECTION AND SAVING AS ANNOTATION////////////////
				
				// Turn back to normal appearance, because humans (unlike robots) prefer the beauty of unaltered nature
				selectImage(coneCatchTitle);
				//run("Invert LUTs");
				roiManager("Select", 2);
				roiManager("Rename", "ovs-all2");
				//roiManager("Select", 1);
				//roiManager("Rename", "ovs-uv.2");
				roiManager("Show None");
				run("Set Measurements...", "display redirect=None decimal=3");
				
				
				// waitForUser("Examine segmentation","The multispectral wizard lizard waved its wand\nto unweave the wyrm's (OVS) wavebands\nShall the incantations proceed?");
				
				// Close duplicate of cone catch image
				close(coneCatchTitle+"-1");
				
				// Select Log window and save
				//selectWindow("Log");
				//saveAs("Text", newOutputFolder+coneCatchTitle +"_"+scale_info+"_ovs.txt");
				
				// Measure the 4 ROIs
				selectWindow(coneCatchTitle);
				run("Measure ROIs");
				
				// Save Results table and the ROIs with the name of the active image.
				
				title = getTitle();
				saveAs("Results", newOutputFolder + "Colour_" + title + "_ovs.csv");
				roiManager("Select", newArray(0, 1, 2, 3, 4));
				roiManager("Save", newOutputFolder + "ROI_" + title + "_ovs.zip");
				
				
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
				
				// Select the whole ROI flk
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
				title_sin_uv = replace(title, "-uv.2","");
				title_sin_uv = replace(title, "-NOuv.2","");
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
				roiManager("Deselect");
				roiManager("Delete");
				//close("*");
				
				
				
				
				
				//////// RE-SEGMENT THE LATERAL TO SPLIT FLANK FROM OVS (KEEPING FLANK) /////////////////////
				
				
				// Select the window with the conecatch image 
				selectWindow(coneCatchTitle);
				title=getTitle();
				
				// Duplicate image 
				run("Duplicate...", "ignore duplicate");
				selectImage(coneCatchTitle+"-1");
				
				// Selects the polygon tool to delineate the ROI
				setTool("polygon");
				makePolygon(1170,1104,1134,1290,1104,1440,1122,1566,1176,1620,1518,1638,2010,1572,2424,1536,2850,1482,3120,1452,3378,1392,3684,1386,3900,1362,3948,900,3714,822,3264,786,2856,774,2646,780,2208,846,1812,900,1572,948,1368,984);
				
				// Load the ROIS from whole lateral side and OVS
				
				roiManager("Open", newOutputFolder + "ROI_" + title + "_lat.zip");
				roiManager("Open", newOutputFolder + "ROI_" + title + "_ovs.zip");
				roiManager("Select",6);
				roiManager("Delete");
				
				// Uses the scaled x1.2 version of lat to segment flank ROI out of Lat
				roiManager("Show None");
				roiManager("Select",2);
				run("Scale... ", "x=1.2 y=1.2 centered");
				roiManager("Add");
				// Aks user to define flank ROI and rename as ff
				//waitForUser("Select Flank AREA","Select the flank ROI (OUTSIDE OF LATERAL ROI AND OVS ROI)\nand click OK or press cancel to stop");
				//roiManager("Add");
				roiManager("Select", 10);
				roiManager("Rename", "ff");
				
				
				
				// Take OVS and LAT ROIs out from ff
				
				roiManager("Select", newArray(5,10));
				roiManager("AND");
				roiManager("Add");
				roiManager("Select", 11);
				roiManager("Rename", "overlap_ff_oo");
				roiManager("Select", newArray(10,11));
				roiManager("XOR");
				roiManager("Add");
				roiManager("Select", 12);
				roiManager("Rename", "ff_no_oo");
				roiManager("Select", newArray(2,12));
				roiManager("AND");
				roiManager("Add");
				roiManager("Select", 13);
				roiManager("Rename", "ff_no_oo_no_lat");
				
				
				// Obtain flank ROIs
				
				// Delete ROIs used to obtain ff (OVS, lat, and overlap ROIs)
				roiManager("Select", newArray(5,6,7,8,9,10,11,12));
				roiManager("Delete");
				
				// Get uv ROI
				roiManager("Select", newArray(1,2,5));
				roiManager("AND");
				if (selectionType()>-1){
					roiManager("Add");
					roiManager("Select", 6);
					roiManager("Rename", "flk-uv.2");
					print("UV in Flank");
					}else{ 
					roiManager("Select", newArray(2,5));
					roiManager("AND");
					roiManager("Add");
					roiManager("Select", 6);
					roiManager("Rename", "flk-NOuv.2");
					print("NO UV in Flank");
				}				
				
				
				// Get Flank ROI (matches with ff, but just for consistency with code on the OVS roi)
				roiManager("Select", newArray(2,5));
				roiManager("AND");
				roiManager("Add");
				roiManager("Select", 7);
				roiManager("Rename", "flk-all2");
				
				// Get melanin ROI
				roiManager("Select", 5);
				roiManager("Select", newArray(2,3,5));
				roiManager("AND");
				if (selectionType()>-1){
					roiManager("Add");
					roiManager("Select", 8);
					roiManager("Rename", "flk-mel2");
					print("Mel in Flank");
					}else{ 
					roiManager("Select", newArray(2,5));
					roiManager("AND");
					roiManager("Add");
					roiManager("Select", 8);
					roiManager("Rename", "flk-NOmel2");
					print("NO Mel in Flank");
				}
				
				// Get colur ROI
				roiManager("Select", 5);
				roiManager("Select", newArray(2,4,5));
				roiManager("AND");
				if (selectionType()>-1){
					roiManager("Add");
					roiManager("Select", 9);
					roiManager("Rename", "flk-col2");
					roiManager("Show None");
					print("Col in Flank");
					}else{ 
					roiManager("Select", newArray(2,5));
					roiManager("AND");
					roiManager("Add");
					roiManager("Select", 9);
					roiManager("Rename", "flk-NOcol2");
					print("NO Col in Flank");
				}
				
				// Delete WHOLE FLANK ROIs
				roiManager("Select", newArray(1,2,3,4,5));
				roiManager("Delete");
				
				
				
				/////// FLANK SEGMENTATION IS FINISHED AND READY FOR INSPECTION AND SAVING AS ANNOTATION////////////////
				
				// Select .mspec image for visualization
				selectImage(coneCatchTitle);
				// Turn back to normal appearance, because humans (unlike robots) prefer the beauty of unaltered nature
				//run("Invert LUTs");
				
				// Rename ROIs
				roiManager("Select", 2);
				roiManager("Rename", "flk-all2");
				//roiManager("Select", 1);
				//roiManager("Rename", "flk-uv.2");
				roiManager("Show None");
				run("Set Measurements...", "display redirect=None decimal=3");
				
				
				// waitForUser("Examine segmentation","The multispectral wizard lizard waved its wand\nto unweave the wyrm's (flank) wavebands\nShall the incantations proceed?");
				
				// Close duplicate of cone cacth image
				close(coneCatchTitle+"-1");
				
				// Select Log window and save
				selectWindow("Log");
				saveAs("Text", newOutputFolder+coneCatchTitle +"_"+scale_info+".txt");
				
				// Measure the 4 ROIs
				selectWindow(coneCatchTitle);
				run("Measure ROIs");
				
				// Save Results table and the ROIs with the name of the active image.
				
				title = getTitle();
				saveAs("Results", newOutputFolder + "Colour_" + title + "_flk.csv");
				roiManager("Select", newArray(0, 1, 2, 3, 4));
				roiManager("Save", newOutputFolder + "ROI_" + title + "_flk.zip");
				
				////////// SAVE ALL THE ROIS TOGETHER OVERWRITING THE UNFILTERED ROIS ON MELANIN ///////////
				roiManager("Deselect");
				roiManager("Delete");
				roiManager("Open", newOutputFolder + "ROI_" + title + "_lat.zip");
				roiManager("Open", newOutputFolder + "ROI_" + title + "_ovs.zip");
				roiManager("Open", newOutputFolder + "ROI_" + title + "_flk.zip");
				roiManager("Save", newOutputFolder + "ROI_" + title + ".zip");
				roiManager("Deselect");
				roiManager("Delete");
				roiManager("Open", newOutputFolder + "ROI_" + title + "_flk.zip");
				
				
				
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
				
				// Select the whole ROI flk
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
				title_sin_uv = replace(title, "-uv.2","");
				title_sin_uv = replace(title, "-NOuv.2","");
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
				close("Area_by_particle_" + title + ".csv");
				close("Results");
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
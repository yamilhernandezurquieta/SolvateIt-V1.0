=================================================================================================
=================================================================================================
====0000000=================000==============================================0000000==000000000==
===000===000================000================================000===========0000000==000000000==
==000=====000===============000================================000=============000=======000=====
=000=======000==============000=============================000000000==========000=======000=====
==0000000===================000=============================000000000==========000=======000=====
=====0000000=====0000000====000=0000========0000==0000000======000====000000===000=======000=====
==========000===000===000===000===000======000===000===000=====000===000==000==000=======000=====
==000======000=000=====000==000====000====000===000=====000====000===0000000===000=======000=====
====000===000===000===000===000=====000==000=====000===00000===000===000=====0000000=====000=====
=====00000000====0000000===00000=====000000=======0000000=000=00000===000000=0000000=====000=====
=================================================================================================

============================What is SolvateIT and how it works?===================================
SolvateIT is a program to form a solvation layer around a solute using only a pdb file of a
solute molecule and a pdb file of a solvent molecule. This program was created to help 
theoretical chemistry scientifics resolving the problem to decide how much molecules use and 
where place the solvent molecules around a solute to analyze correctly the first solvation layer 
around a molecule.
SolvateIT uses an Hybrid Low-Density Network Placement (HLDNP) which combines several techniques:
	1- Different surface formation to guide the solvent molecules placement:
		Creates van der Waal (vdw) spheres around each atom with which form Solvent Exclude 
		Area (SEA). The contourn form by SEA was defined as Solvent Exclude Surface (SES)
		which correspond to the surface where the solvent molecules can not cross. At 0.5
		amstrongs from SES and at 2.1 amstrongs from the atom it is the Solvent Accesible
		Surface (SAS) which correspond to the surface where the solvent molecules will 
		place (This distance will corresponds when the "expansion_sas_factor" parameter
		is setted as 1.5).
	2- Uses of Dual Placement Strategy 70-30.
		Detects SAS regions with low density of solvent molecules and priotitizes this
		regions to place new solvent molecules, versus a network placement method detecting
		solvent molecules already placed and locating new solvents molecules near, this to
		build solvent networks. This istrategy is with a ratius 70-30 respectively. 
	3- Makes an orientation to optimize area to place more solvent molecules.
		When is determined the location of the solvent molecule, it is calculated the
		distance between the atoms of the current solvent molecule with all the atoms of
		all the solvent molecules already placed, if the distance is too short (2.0
		amstrongs) it rotates the current solvent molecule and calculate again the distance
		and so on until there's no short distance or finalize the attempts allowed. If 
		the rotation attemps allowed finalize, try with another location and rotate again
		and so on until there is no short distance or finalize the location attempts 
		allowed.
	4- Uses a penetration prevention system.
		Using different validation under all the code, it is avoid the solvent molecules
		penetration through the SES.

When SolvateIT finalize in VMD Display draw the SEA with transparent grey area, the SES with
blue points and SAS with green points.

============================How to use SolvateIT?===============================================
SolvateIT is formed by four files: "SolvateIt.tcl", "SolvateIt2.tcl", "Starting.tcl" and 
"Run-SolvateIt.bat"

	1- Open SolvateIT.tcl file with text editor.
		1.1- Modify the solute and solvent file names.
		1.2- Modify the name of the outputs files.
		1.3- Determine the parameters values.
	2- Excecute "Run-SolvateIt.bat"

The four files needs to be in the VMD folder, so when "Run-SolvateIt.bat" is excecuted it will open
"Starting.tcl" which open VMD and TK-console and inmediatelly read solvent and solute molecules and
the parameters to subsequently excecute "SolvateIt2.tcl" which contains the code.

======================What do the output files of SolvateIT contain?============================
When SolvateIT finalize there are three output files created:
	R-name.log
	R-name.pdb
	RS-name.pdb

The file R-name.log contains all the information of all the attemps to place the solvent molecules.
The file R-name.pdb contains all the system formed by the solute molecule and all the solvent 
molecules.
The file RS-name.pdb contains the solvent molecules without the solute molecule.

====================What does each parameter handle?============================================
min_atomic_distance 2.7
	Function: Minimum distance (Å) between atoms of different solvent molecules.
	Role: Prevents atomic clashes (e.g., O-O or H-H overlaps in water).
	Typical Values: 2.4–2.7 Å for water (ensures no overlap between oxygen atoms).
	Note: Must exceed the sum of van der Waals radii (e.g., O: 1.52 Å, H: 1.2 Å).

target_distance 2.7
	Function: Ideal distance (Å) between centers of solvent molecules.
	Role: Guides network-based placement (new solvents are placed near existing ones 
	at this distance).
	Water-Specific: Matches O-O distance in liquid water (~2.7–2.8 Å for hydrogen bonding).

coverage_threshold 90.0
	Function: Target % of Solvent Accessible Surface (SAS) covered by solvents.
	Role: Stops placement when SAS coverage reaches this value (e.g., 90% coverage).
	Calculation: coverage = (covered_SAS_points / total_SAS_points) * 100

Solvent_tolerance 0.2
	Dual Role:
	- Minimum gap (Å) between solvent surface and SAS (prevents penetration).
	- Tolerance for target_distance (allows ±0.2 Å deviation).
	Effect: Permits slight adjustments during placement.

probed_radius 1.4
	Function: Radius (Å) of the solvent probe (typically water).
	Role: Used to generate SAS and SES surfaces.
	Standard Value: 1.4 Å (default for water).

expansion_sas_factor 1.5
	Function: Expands SAS radius beyond the probe radius.
	Formula: SAS_radius = atom_radius + (expansion_sas_factor * probe_radius)
	Effect: Creates a "buffer zone" for solvent placement (larger factor = more placement space).

expand_ses_value 1.0
	Function: Expands Solvent Excluded Surface (SES) outward (Å).
	Role: Pushes solvents away from solute atoms to avoid clashes.
	Mechanism: Adjusts points along the surface normal vector.

max_consecutive_failures 100
	Function: Stops placement after this many failed attempts to place a solvent.
	Role: Prevents infinite loops when coverage is hard to achieve.

max_placement_attempts 1500
	Function: Absolute limit on total solvents to attempt placing.
	Role: Ensures the script terminates (even if coverage isn’t reached).

max_rotation_attempts 150
	Function: Max attempts to rotate a solvent per placement trial.
	Role: Optimizes orientation randomly (e.g., hydrogen bonding in water).
	Process: Scores rotations based on interactions (H-bonds, clashes).

====================What to do next SolvateIT finalize?=========================================
Fist it is a recomendation to verify that there are not any solvent molecule too close to solute 
molecule.
Then it is a recomendation to verify that the solvent molecules are not too close each other. This
verification we did using GaussView 6.0, Mercury 2022.3.0 and Avogadro. This is because the defition of
bond distance is different in each software, it is advisable validate the system in the software which will
be use for the first minimization of energy.
If in a software there is found solvent molecules enough close to form an invalid bond, it is necessary
to move it or rotate it to dissapear the invalid bond. This error raises because finalize the attempts
to place the solvent molecules correctly, in this case it is necessary to adjust manually. IMPORTANT: The
error are more frecuently in the highest coveraches (100%). This is because is imposible to reach 100% of
occupation due to the necessary "empty" space between solvent molecules.


======================Please Use this citation =====================================================
Yamil Hernández-Urquieta, Maria Eugenia Castro, & Francisco J. Melendez. (2025). yamilhernandezurquieta/SolvateIt-V1.0: SolvateIt V1.0 (V1.0). Zenodo. https://doi.org/10.5281/zenodo.17612500
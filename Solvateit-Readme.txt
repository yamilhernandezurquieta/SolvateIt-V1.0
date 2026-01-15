=================================================================================================
=================================================================================================
====0000000=================000================================000===========0000000=====000=====
===000===000================000================================000===========0000000=====000=====
==000=====000===============000=============================000000000==========000====000000000==
=000=======000==============000=============================000000000==========000====000000000==
==0000000===================000================================000=============000=======000=====
=====0000000=====0000000====000=0000========0000==0000000======000====000000===000=======000=====
==========000===000===000===000===000======000===000===000=====000===000==000==000=======000=====
==000======000=000=====000==000====000====000===000=====000====000===0000000===000=======000=====
====000===000===000===000===000=====000==000=====000===00000===000===000=====0000000=====000=====
=====00000000====0000000===00000=====000000=======0000000=000==000====000000=0000000=====000=====
=================================================================================================
===============================000===========000==000000=========================================
================================000=========000==000==000========================================
=================================000=======000==000====000=======================================
==================================000=====000=========000========================================
===================================000===000========000==========================================
====================================000=000=======000============================================
=====================================00000======000000000========================================
=================================================================================================

============================What is SolvateIT and how it works?==================================
SolvateIT is a tcl code based in VMD to form a solvation layer around a solute using only a pdb 
file of a solute molecule and a pdb file of a solvent molecule. This program was created in 
Theoretical Chemistry Lab from "Benemérita Universidad Autónoma de Puebla" in Puebla Mexico as a 
contribution to the chemistry community to help in answering the problem to decide how much 
molecules use and where place the solvent molecules around a solute to analyze correctly a solute 
in to the first solvation layer.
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

If the user choosed to visualize the surfaces, when SolvateIT finalize, it will draw the SEA with 
transparent grey area, the SES with blue points and SAS with green points. If the user choose to
the surfaces, so will be save SAS-"name", SES-"name" and SEA-"name", where "name" is the system
name inputted when SolvateIt ask for it.

============================How to use SolvateIT?===============================================
At difference than SolvateIT in its first version which was formed by four files: "SolvateIt.tcl", 
"SolvateIt2.tcl", "Starting.tcl" and "Run-SolvateIt.bat", in the second version of SolvateIt
(SolvateIt-V2) it is form by only one file called "SolvateIt.tcl". To execute SolvateIt-V2 follow
the steps:

	1- Save SolvateIT.tcl in vmd folder.
	2- Excecute VMD
	3- type in the terminal "source SolvateIt.tcl"

Inmediatly will appear the name of the code "SolvateIt" and then appear a pop-up to select the
solute PDB file. After to select the solute appear the question about how many different solvent
types the user want to use to form the first solvation shell. It is possible to select up to three
solvent types. After to select the number of different solvent types, then will be open one, two or
three pop-up to select the different solvent PDB files. Then SolvateIt ask about the total coverage
percentage and then the coverage percentage per solvent type. The next step is answere is the user
want to visualize and/or save the different surfaces (SES, SAS and SEA). After that it is neccesary
write the system name which will be use to name all the output files, and finally appear a summary
of all the options selected. If is type "yes" then SolvateIt start to creates the solvation shell
at total percentage inputted but if it type "no" then SolvateIt is stop.

======================What do the output files of SolvateIT contain?============================
When SolvateIT finalize there are three output files created:
	R-name.log
	R-name.pdb
	RS-name.pdb

The file R-name.log contains all the information of all the attemps to place the solvent molecules.
The file R-name.pdb contains all the system formed by the solute molecule and all the solvent 
molecules.
The file RS-name.pdb contains the solvent molecules without the solute molecule.

If is choosed SolvateIt also save the different surfaces
	SAS-name.xyz
	SES-name.xyz
	SEA-name.xyz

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
	Process: Scores rotations based on interactions (H-bonds, clashes)

======================Please Use this citation =====================================================
Yamil Hernández-Urquieta, Maria Eugenia Castro, & Francisco J. Melendez. (2025). yamilhernandezurquieta/SolvateIt-V1.0: SolvateIt V1.0 (V1.0). Zenodo. https://doi.org/10.5281/zenodo.17612500